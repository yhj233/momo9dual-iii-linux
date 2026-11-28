/* A23 virtual keyboard injector (headless).
 *
 * The visible keyboard is drawn by the Lomiri shell itself
 * (Components/A23Keyboard.qml), so this process must not create any surface at
 * all -- an earlier version drew its own 640x170 layer surface as well, which
 * showed up as a second, clipped keyboard with a drop shadow.
 *
 * All it does: create a zwp_virtual_keyboard_v1, read commands from a FIFO and
 * inject evdev key codes into whatever surface the compositor has focused.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <stdarg.h>
#include <poll.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "layer.h"

#include "vkgen.h"

#define LOG  "/tmp/a23-kbd2.log"
#define FIFO "/run/lomiri/a23-kbd2-fifo"

static void lg(const char *fmt, ...) {
    char b[512]; va_list ap; va_start(ap, fmt);
    vsnprintf(b, sizeof(b), fmt, ap); va_end(ap);
    FILE *f = fopen(LOG, "a");
    if (f) { fprintf(f, "%s\n", b); fclose(f); }
}

static struct wl_display *dpy;
static struct wl_seat *seat;
static struct zwp_virtual_keyboard_manager_v1 *vkmgr;
static struct zwp_virtual_keyboard_v1 *vk;
static struct wl_compositor *comp;
static struct wl_shm *shm;
static struct wl_surface *surface;
static struct zwlr_layer_shell_v1 *lshell;
static struct zwlr_layer_surface_v1 *lsurf;

static void reg_global(void *d, struct wl_registry *r, uint32_t name,
                       const char *iface, uint32_t ver) {
    if (!strcmp(iface, wl_seat_interface.name))
        seat = wl_registry_bind(r, name, &wl_seat_interface, ver < 5 ? ver : 5);
    else if (!strcmp(iface, zwp_virtual_keyboard_manager_v1_interface.name))
        vkmgr = wl_registry_bind(r, name, &zwp_virtual_keyboard_manager_v1_interface, 1);
    else if (!strcmp(iface, wl_compositor_interface.name))
        comp = wl_registry_bind(r, name, &wl_compositor_interface, ver < 4 ? ver : 4);
    else if (!strcmp(iface, wl_shm_interface.name))
        shm = wl_registry_bind(r, name, &wl_shm_interface, 1);
    else if (!strcmp(iface, zwlr_layer_shell_v1_interface.name))
        lshell = wl_registry_bind(r, name, &zwlr_layer_shell_v1_interface, 1);
}
static void reg_remove(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener rl = { reg_global, reg_remove };

/* QWERTY rows are not contiguous in evdev; this table was verified against
   xkb_keymap_key_get_syms_by_level() for all 26 letters. */
static const uint32_t evdev_alpha[26] = {
    30, 48, 46, 32, 18, 33, 34, 35, 23, 36, 37, 38, 50,
    49, 24, 25, 16, 19, 31, 20, 22, 47, 17, 45, 21, 44
};

static uint32_t char_keycode(char c) {
    if (c >= 'a' && c <= 'z') return evdev_alpha[c - 'a'];
    if (c >= 'A' && c <= 'Z') return evdev_alpha[c - 'A'];
    if (c >= '1' && c <= '9') return 2 + (c - '1');
    if (c == '0') return 11;
    if (c == '-') return 12;
    if (c == '=') return 13;
    if (c == '[') return 26;
    if (c == ']') return 27;
    if (c == ';') return 39;
    if (c == '\'') return 40;
    if (c == ',') return 51;
    if (c == '.') return 52;
    if (c == '/') return 53;
    if (c == '\\') return 43;
    if (c == '`') return 41;
    if (c == ' ') return 57;
    if (c == '~') return 41;
    if (c == '!') return 2;
    if (c == '@') return 3;
    if (c == '#') return 4;
    if (c == '$') return 5;
    if (c == '%') return 6;
    if (c == '^') return 7;
    if (c == '&') return 8;
    if (c == '*') return 9;
    if (c == '(') return 10;
    if (c == ')') return 11;
    if (c == '_') return 12;
    if (c == '+') return 13;
    if (c == '{') return 26;
    if (c == '}') return 27;
    if (c == ':') return 39;
    if (c == '"') return 40;
    if (c == '<') return 51;
    if (c == '>') return 52;
    if (c == '?') return 53;
    if (c == '|') return 43;
    return 0;
}

static int char_needs_shift(char c) {
    if (c >= 'A' && c <= 'Z') return 1;
    return strchr("~!@#$%^&*()_+{}|:\"<>?", c) != NULL;
}

static void key_event(uint32_t code, int down) {
    if (!vk || !code) return;
    zwp_virtual_keyboard_v1_key(vk, 0, code, down ? 1 : 0);
}

static void tap(uint32_t code, int with_shift) {
    if (!code) return;
    if (with_shift) key_event(42, 1);
    key_event(code, 1);
    key_event(code, 0);
    if (with_shift) key_event(42, 0);
    wl_display_flush(dpy);
}

static void tap_ctrl(uint32_t code, int with_shift) {
    if (!code) return;
    key_event(29, 1);
    if (with_shift) key_event(42, 1);
    key_event(code, 1);
    key_event(code, 0);
    if (with_shift) key_event(42, 0);
    key_event(29, 0);
    wl_display_flush(dpy);
}

static int shift_on = 0;

static void cmd(const char *s) {
    if (!strcmp(s, "QUIT")) { lg("quit"); exit(0); }
    if (!strcmp(s, "SHOW") || !strcmp(s, "HIDE") || !strcmp(s, "BLINK")
        || !strcmp(s, "RESPAWN")) { lg("%s (no-op, UI lives in the shell)", s); return; }
    if (!strcmp(s, "SHIFT")) { shift_on = !shift_on; lg("shift=%d", shift_on); return; }
    if (!strcmp(s, "BACK"))  { tap(14, 0);  lg("BACK"); return; }
    if (!strcmp(s, "ENTER")) { tap(28, 0);  lg("ENTER"); return; }
    if (!strcmp(s, "TAB"))   { tap(15, 0);  lg("TAB"); return; }
    if (!strcmp(s, "ESC"))   { tap(1, 0);   lg("ESC"); return; }
    if (!strcmp(s, "UP"))    { tap(103, 0); lg("UP"); return; }
    if (!strcmp(s, "DOWN"))  { tap(108, 0); lg("DOWN"); return; }
    if (!strcmp(s, "LEFT"))  { tap(105, 0); lg("LEFT"); return; }
    if (!strcmp(s, "RIGHT")) { tap(106, 0); lg("RIGHT"); return; }
    if (!strcmp(s, "SPACE")) { tap(57, shift_on); shift_on = 0; lg("SPACE"); return; }
    if (!strncmp(s, "CTRL+", 5) && s[5] && !s[6]) {
        char c = s[5];
        tap_ctrl(char_keycode(c), char_needs_shift(c));
        lg("ctrl %c", c);
        return;
    }
    if (strlen(s) == 1) {
        char c = s[0];
        uint32_t code = char_keycode(c);
        int need_shift = char_needs_shift(c) || shift_on;
        tap(code, need_shift);
        shift_on = 0;
        lg("char %c code=%u shift=%d", c, code, need_shift);
    }
}

/* Mir only forwards zwp_virtual_keyboard_v1 key events for a client that owns a
 * *mapped* surface, even though the protocol never references one.  A headless
 * client is accepted and its requests are silently dropped (measured: the
 * injector logged the keys, the focused window received nothing), and a
 * role-less surface is not mapped either.
 *
 * So keep one 1x1 fully transparent layer surface anchored to the bottom edge:
 * it is mapped, it has keyboard_interactivity 0 so it never steals focus, and
 * it is invisible. */
static struct wl_buffer *pxbuf;
static int px_configured;

static void ls_configure(void *d, struct zwlr_layer_surface_v1 *l,
                         uint32_t serial, uint32_t w, uint32_t h) {
    zwlr_layer_surface_v1_ack_configure(l, serial);
    if (!px_configured) {
        px_configured = 1;
        wl_surface_attach(surface, pxbuf, 0, 0);
        wl_surface_damage(surface, 0, 0, 1, 1);
        wl_surface_commit(surface);
        lg("hidden layer mapped %ux%u", w, h);
    }
}
static void ls_closed(void *d, struct zwlr_layer_surface_v1 *l) {
    lg("hidden layer closed");
}
static const struct zwlr_layer_surface_v1_listener lsl = { ls_configure, ls_closed };

static void make_hidden_surface(void) {
    int fd = memfd_create("px", 0);
    if (fd < 0 || ftruncate(fd, 4) < 0) { lg("px fd fail"); return; }
    void *px = mmap(NULL, 4, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (px == MAP_FAILED) { lg("px mmap fail"); close(fd); return; }
    memset(px, 0, 4);                       /* ARGB 0x00000000 */
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, 4);
    pxbuf = wl_shm_pool_create_buffer(pool, 0, 1, 1, 4, WL_SHM_FORMAT_ARGB8888);
    surface = wl_compositor_create_surface(comp);
    struct wl_region *rg = wl_compositor_create_region(comp);
    wl_surface_set_input_region(surface, rg);
    wl_region_destroy(rg);
    lsurf = zwlr_layer_shell_v1_get_layer_surface(lshell, surface, NULL, 3, "a23-vkbd");
    zwlr_layer_surface_v1_add_listener(lsurf, &lsl, NULL);
    zwlr_layer_surface_v1_set_size(lsurf, 1, 1);
    zwlr_layer_surface_v1_set_anchor(lsurf, 2);           /* bottom */
    zwlr_layer_surface_v1_set_exclusive_zone(lsurf, 0);
    zwlr_layer_surface_v1_set_keyboard_interactivity(lsurf, 0);
    wl_surface_commit(surface);
    wl_shm_pool_destroy(pool);
    wl_display_flush(dpy);
    /* Blocking roundtrip so the configure event is handled before the main
       loop starts polling; the loop only wakes on new socket data and would
       otherwise sit on a configure that already arrived. */
    wl_display_roundtrip(dpy);
    lg("hidden 1x1 layer surface requested (configured=%d)", px_configured);
}

static void setup_vk(void) {
    struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
    struct xkb_keymap *km = xkb_keymap_new_from_names(ctx, NULL, XKB_KEYMAP_COMPILE_NO_FLAGS);
    char *buf = xkb_keymap_get_as_string(km, XKB_KEYMAP_FORMAT_TEXT_V1);
    size_t len = strlen(buf) + 1;
    int fd = memfd_create("km", 0);
    if (write(fd, buf, len) < 0) lg("keymap write fail");
    lseek(fd, 0, SEEK_SET);
    vk = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(vkmgr, seat);
    zwp_virtual_keyboard_v1_keymap(vk, 1, fd, (uint32_t) len);
    close(fd);
    wl_display_flush(dpy);
    lg("virtual keyboard created (no surface)");
}

int main(void) {
    dpy = wl_display_connect(NULL);
    if (!dpy) { lg("connect fail"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy);
    wl_display_roundtrip(dpy);
    if (!seat || !vkmgr || !comp || !shm || !lshell) { lg("missing globals"); return 2; }

    make_hidden_surface();
    setup_vk();

    unlink(FIFO);
    if (mkfifo(FIFO, 0600) < 0) { lg("mkfifo fail"); return 4; }
    int fd = open(FIFO, O_RDWR);
    if (fd < 0) { lg("fifo open fail"); return 5; }

    int wfd = wl_display_get_fd(dpy);
    struct pollfd pfd[2] = { { wfd, POLLIN, 0 }, { fd, POLLIN, 0 } };
    lg("=== started, headless ===");
    while (1) {
        wl_display_flush(dpy);
        int r = poll(pfd, 2, -1);
        if (r < 0) { if (errno == EINTR) continue; break; }
        if (pfd[0].revents & POLLIN) wl_display_dispatch(dpy);
        if (pfd[1].revents & POLLIN) {
            char buf[512];
            ssize_t n = read(fd, buf, sizeof(buf) - 1);
            if (n > 0) {
                buf[n] = 0;
                char *line = buf;
                while (line && *line) {
                    char *nl = strchr(line, '\n');
                    if (nl) *nl = 0;
                    size_t l = strlen(line);
                    while (l && (line[l - 1] == '\r' || line[l - 1] == ' ')) line[--l] = 0;
                    if (l) { lg("cmd: %s", line); cmd(line); }
                    line = nl ? nl + 1 : NULL;
                }
            }
        }
    }
    return 0;
}
