#define _GNU_SOURCE
/* A23 on-screen keyboard for Lomiri / Mir 2.12.
 *
 * Architecture (verified working on this device):
 *  - The keyboard is a zwp_input_popup_surface_v2 obtained from the resident
 *    zwp_input_method_v2 object.  Mir keeps the text-input focus on the
 *    application when a popup surface is shown (unlike a normal xdg-toplevel,
 *    which steals focus and deactivates the IM).
 *  - Keys commit text via zwp_input_method_v2.commit_string().  wtype is NOT
 *    used: wtype 0.4 uploads a broken minimal keymap that Mir rejects.
 *  - cairo/shm draws the keys; wl_pointer handles taps (no keyboard binding).
 *  - A FIFO lets the launcher/scripts drive keys and show/hide.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <stdarg.h>
#include <poll.h>
#include <sys/mman.h>
#include <wayland-client.h>
#include <cairo/cairo.h>
#include "im2.h"

#define LOG  "/tmp/a23-kbd.log"
#define FIFO "/run/lomiri/a23-kbd-fifo"
#define KB_W 800
#define KB_H 220

static void lg(const char *fmt, ...) {
    char b[512]; va_list ap; va_start(ap, fmt);
    vsnprintf(b, sizeof(b), fmt, ap); va_end(ap);
    FILE *f = fopen(LOG, "a");
    if (f) { fprintf(f, "%s\n", b); fclose(f); }
}

static struct wl_display *dpy, *unused;
static struct wl_registry *reg;
static struct wl_compositor *comp;
static struct wl_shm *shm;
static struct wl_seat *seat;
static struct wl_pointer *pointer;
static struct zwp_input_method_manager_v2 *immgr;
static struct zwp_input_method_v2 *im;
static struct wl_surface *surface;
static struct zwp_input_popup_surface_v2 *popup;

static int active = 0, serial = 0, popup_created = 0, need_redraw = 1;
static int hidden = 0;
static int ptr_x = -1, ptr_y = -1, ptr_down = 0;

static struct wl_shm_pool *pool;
static struct wl_buffer *wbuf;
static void *shm_mem;
static cairo_surface_t *cs;

/* ---- key layout: 5 rows ---- */
#define NROWS 5
#define MAXCOLS 14
typedef struct { const char *label; const char *kind; } Key;
static const Key KEYS[NROWS][MAXCOLS] = {
    { {"1","1"},{"2","2"},{"3","3"},{"4","4"},{"5","5"},{"6","6"},{"7","7"},{"8","8"},{"9","9"},{"0","0"},{"-","-"},{"=","="},{"BK","BACK"},{NULL,NULL} },
    { {"q","q"},{"w","w"},{"e","e"},{"r","r"},{"t","t"},{"y","y"},{"u","u"},{"i","i"},{"o","o"},{"p","p"},{"[","["},{"]","]"},{"\\","\\"},{NULL,NULL} },
    { {"a","a"},{"s","s"},{"d","d"},{"f","f"},{"g","g"},{"h","h"},{"j","j"},{"k","k"},{"l","l"},{";",";"},{"'","'"},{"ENT","ENTER"},{NULL,NULL},{NULL,NULL} },
    { {"z","z"},{"x","x"},{"c","c"},{"v","v"},{"b","b"},{"n","n"},{"m","m"},{",",","},{".","."},{"/","/"},{"SH","SHIFT"},{"SPC","SPACE"},{NULL,NULL},{NULL,NULL} },
    { {"ESC","ESC"},{"TAB","TAB"},{"HIDE","HIDE"},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL} },
};
static int shift_on = 0;

static void im_commit(const char *text) {
    if (!active) { lg("skip inactive: %s", text); return; }
    zwp_input_method_v2_commit_string(im, text);
    zwp_input_method_v2_commit(im, serial);
    wl_display_flush(dpy);
    lg("commit '%s' serial=%d", text, serial);
}

static void im_cmd(const char *cmd) {
    if (!strcmp(cmd, "SHOW")) { hidden = 0; need_redraw = 1; return; }
    if (!strcmp(cmd, "HIDE")) {
        /* hide by attaching a null buffer */
        if (popup_created) { wl_surface_attach(surface, NULL, 0, 0); wl_surface_commit(surface); }
        hidden = 1; lg("hidden"); return;
    }
    if (!strcmp(cmd, "QUIT")) { lg("quit requested"); exit(0); }
    if (!strcmp(cmd, "BACK")) {
        if (!active) return;
        zwp_input_method_v2_delete_surrounding_text(im, 1, 0);
        zwp_input_method_v2_commit(im, serial); wl_display_flush(dpy);
        lg("backspace serial=%d", serial); return;
    }
    if (!strcmp(cmd, "ENTER")) { im_commit("\n"); return; }
    if (!strcmp(cmd, "SPACE")) { im_commit(" "); return; }
    if (!strcmp(cmd, "TAB")) { im_commit("    "); return; }
    if (!strcmp(cmd, "SHIFT")) { shift_on = !shift_on; need_redraw = 1; lg("shift=%d", shift_on); return; }
    if (!strcmp(cmd, "ESC")) return;
    if (strlen(cmd) == 1) {
        char b[2] = { cmd[0], 0 };
        if (shift_on) {
            static const char *lo = "1234567890-=qwertyuiop[]asdfghjkl;'zxcvbnm,./";
            static const char *up = "!@#$%^&*()_+QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?";
            const char *p = strchr(lo, b[0]);
            if (p) b[0] = up[p - lo];
            shift_on = 0; need_redraw = 1;
        }
        im_commit(b);
    }
}

/* ---- IM events ---- */
static void im_activate(void *d, struct zwp_input_method_v2 *i) {
    active = 1; serial = 0; need_redraw = 1; lg("activate");
}
static void im_deactivate(void *d, struct zwp_input_method_v2 *i) {
    active = 0; lg("deactivate");
    if (popup_created) { wl_surface_attach(surface, NULL, 0, 0); wl_surface_commit(surface); }
}
static void im_done(void *d, struct zwp_input_method_v2 *i) { serial++; }
static void im_unavailable(void *d, struct zwp_input_method_v2 *i) { lg("unavailable"); }
static void noop3(void *d, struct zwp_input_method_v2 *i, const char *t, uint32_t a, uint32_t b) {}
static void noop1(void *d, struct zwp_input_method_v2 *i, uint32_t a) {}
static void noop2(void *d, struct zwp_input_method_v2 *i, uint32_t a, uint32_t b) {}
static const struct zwp_input_method_v2_listener iml = {
    im_activate, im_deactivate, noop3, noop1, noop2, im_done, im_unavailable
};
static void popup_rect(void *d, struct zwp_input_popup_surface_v2 *p,
                       int32_t x, int32_t y, int32_t w, int32_t h) {
    lg("rect %d,%d %dx%d", x, y, w, h);
}
static const struct zwp_input_popup_surface_v2_listener popl = { popup_rect };

/* ---- pointer ---- */
static void p_enter(void *d, struct wl_pointer *p, uint32_t s, struct wl_surface *x, wl_fixed_t a, wl_fixed_t b) {}
static void p_leave(void *d, struct wl_pointer *p, uint32_t s, struct wl_surface *x) { ptr_x = ptr_y = -1; }
static void p_motion(void *d, struct wl_pointer *p, uint32_t t, wl_fixed_t a, wl_fixed_t b) {
    ptr_x = wl_fixed_to_int(a); ptr_y = wl_fixed_to_int(b);
}
static int hit_key(int x, int y, char *out, size_t n) {
    if (x < 0 || y < 0) return 0;
    int r = (int)((float)y / ((float)KB_H / NROWS));
    if (r < 0 || r >= NROWS) return 0;
    int cols = 0; while (cols < MAXCOLS && KEYS[r][cols].label) cols++;
    if (!cols) return 0;
    int c = (int)((float)x / ((float)KB_W / cols));
    if (c < 0 || c >= cols) return 0;
    snprintf(out, n, "%s", KEYS[r][c].kind);
    return 1;
}
static void p_button(void *d, struct wl_pointer *p, uint32_t s, uint32_t t, uint32_t b, uint32_t st) {
    if (b != 0x110) return;
    if (st == 1) ptr_down = 1;
    else if (st == 0 && ptr_down) {
        ptr_down = 0;
        char k[32];
        if (hit_key(ptr_x, ptr_y, k, sizeof(k))) { lg("tap %d,%d -> %s", ptr_x, ptr_y, k); im_cmd(k); }
    }
}
static void p_axis(void *d, struct wl_pointer *p, uint32_t t, uint32_t a, wl_fixed_t v) {}
static const struct wl_pointer_listener pl = { p_enter, p_leave, p_motion, p_button, p_axis };

/* ---- registry ---- */
static void glob(void *d, struct wl_registry *r, uint32_t id, const char *n, uint32_t v) {
    if (!strcmp(n, "wl_compositor")) comp = wl_registry_bind(r, id, &wl_compositor_interface, v > 4 ? 4 : v);
    else if (!strcmp(n, "wl_shm")) shm = wl_registry_bind(r, id, &wl_shm_interface, 1);
    else if (!strcmp(n, "wl_seat")) seat = wl_registry_bind(r, id, &wl_seat_interface, v > 7 ? 7 : v);
    else if (!strcmp(n, "zwp_input_method_manager_v2")) immgr = wl_registry_bind(r, id, &zwp_input_method_manager_v2_interface, 1);
}
static void erase(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener rl = { glob, erase };

static int make_buffer(void) {
    size_t sz = KB_W * KB_H * 4;
    int fd = memfd_create("kbd", 0);
    if (fd < 0 || ftruncate(fd, sz) < 0) return -1;
    shm_mem = mmap(NULL, sz, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (shm_mem == MAP_FAILED) { close(fd); return -1; }
    pool = wl_shm_create_pool(shm, fd, sz);
    wbuf = wl_shm_pool_create_buffer(pool, 0, KB_W, KB_H, KB_W * 4, WL_SHM_FORMAT_ARGB8888);
    close(fd);
    cs = cairo_image_surface_create_for_data(shm_mem, CAIRO_FORMAT_ARGB32, KB_W, KB_H, KB_W * 4);
    return 0;
}

static void draw(void) {
    cairo_t *cr = cairo_create(cs);
    cairo_set_source_rgb(cr, 0.12, 0.13, 0.16); cairo_paint(cr);
    float rowh = (float)KB_H / NROWS;
    cairo_select_font_face(cr, "sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_NORMAL);
    cairo_set_font_size(cr, 18);
    for (int r = 0; r < NROWS; r++) {
        int cols = 0; while (cols < MAXCOLS && KEYS[r][cols].label) cols++;
        if (!cols) continue;
        float colw = (float)KB_W / cols;
        for (int c = 0; c < cols; c++) {
            int x = c * colw, y = r * rowh;
            cairo_set_source_rgb(cr, 0.93, 0.93, 0.95);
            cairo_rectangle(cr, x + 2, y + 2, colw - 4, rowh - 4); cairo_fill(cr);
            cairo_set_source_rgb(cr, 0.1, 0.1, 0.12);
            const char *lab = KEYS[r][c].label;
            cairo_text_extents_t ex; cairo_text_extents(cr, lab, &ex);
            cairo_move_to(cr, x + colw/2 - ex.width/2, y + rowh/2 + ex.height/2 - 2);
            cairo_show_text(cr, lab);
        }
    }
    cairo_destroy(cr);
    wl_surface_attach(surface, wbuf, 0, 0);
    wl_surface_damage(surface, 0, 0, KB_W, KB_H);
    wl_surface_commit(surface);
}

int main(void) {
    dpy = wl_display_connect(NULL);
    if (!dpy) { lg("connect fail"); return 1; }
    reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy); wl_display_roundtrip(dpy);
    if (!comp || !shm || !seat || !immgr) { lg("missing globals"); return 2; }

    pointer = wl_seat_get_pointer(seat);
    wl_pointer_add_listener(pointer, &pl, NULL);
    /* never bind wl_keyboard */

    im = zwp_input_method_manager_v2_get_input_method(immgr, seat);
    zwp_input_method_v2_add_listener(im, &iml, NULL);
    wl_display_roundtrip(dpy);

    lg("=== started ===");

    /* A popup surface is invisible while the IM is inactive and becomes
       visible automatically when a text field is focused.  Create it up front
       (do NOT wait for activate: wl_display_dispatch() blocks forever when no
       input field is focused at boot). */
    surface = wl_compositor_create_surface(comp);
    make_buffer();
    popup = zwp_input_method_v2_get_input_popup_surface(im, surface);
    zwp_input_popup_surface_v2_add_listener(popup, &popl, NULL);
    draw(); need_redraw = 0;
    wl_display_roundtrip(dpy);
    popup_created = 1; lg("popup created");

    unlink(FIFO); if (mkfifo(FIFO, 0600) < 0) { lg("mkfifo fail"); return 3; }
    int fd = open(FIFO, O_RDWR);
    if (fd < 0) { lg("fifo open fail"); return 4; }

    int wfd = wl_display_get_fd(dpy);
    struct pollfd pfd[2] = { { wfd, POLLIN, 0 }, { fd, POLLIN, 0 } };
    while (1) {
        wl_display_flush(dpy);
        if (popup_created && need_redraw && !hidden) { draw(); need_redraw = 0; }
        int r = poll(pfd, 2, -1);
        if (r < 0) { if (errno == EINTR) continue; break; }
        if (pfd[0].revents & POLLIN) wl_display_dispatch(dpy);
        if (pfd[1].revents & POLLIN) {
            char buf[512]; ssize_t n = read(fd, buf, sizeof(buf) - 1);
            if (n > 0) {
                buf[n] = 0;
                while (n > 0 && (buf[n-1] == '\n' || buf[n-1] == '\r')) buf[--n] = 0;
                if (buf[0]) { lg("fifo: %s", buf); im_cmd(buf); }
            }
        }
    }
    lg("=== exited ===");
    return 0;
}
