/* A23 compact on-screen keyboard for Lomiri / Mir 2.12.
 *
 * Design (chosen after IM-v2 popup and wvkbd both proved unusable here):
 *  - UI is a zwlr_layer_surface_v1 (overlay, keyboard_interactivity=none):
 *    it never steals keyboard focus from the Lomiri shell search box.
 *  - Keys are injected with zwp_virtual_keyboard_v1 using a full XKB keymap,
 *    so they are delivered to whatever surface Mir considers focused.
 *  - Small 480x170 dark panel, pointer + touch input, FIFO command channel.
 *  - No input-method V2 object: it cannot be activated by Lomiri's own QML
 *    text fields (Lomiri uses QPA mirserver, not QtWayland text input).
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
#include <cairo/cairo.h>
#include <xkbcommon/xkbcommon.h>
#include "layer.h"
#include "vk.h"

#define LOG  "/tmp/a23-kbd2.log"
#define FIFO "/run/lomiri/a23-kbd2-fifo"
#define KB_W 640
#define KB_H 170
#define NROWS 5
#define MAXCOLS 13

static void lg(const char *fmt, ...) {
    char b[512]; va_list ap; va_start(ap, fmt);
    vsnprintf(b, sizeof(b), fmt, ap); va_end(ap);
    FILE *f = fopen(LOG, "a");
    if (f) { fprintf(f, "%s\n", b); fclose(f); }
}

static struct wl_display *dpy;
static struct wl_registry *reg;
static struct wl_compositor *comp;
static struct wl_shm *shm;
static struct wl_seat *seat;
static struct zwlr_layer_shell_v1 *lshell;
static struct zwp_virtual_keyboard_manager_v1 *vkmgr;
static struct wl_surface *surface;
static struct zwlr_layer_surface_v1 *lsurf;
static struct wl_pointer *pointer;
static struct wl_touch *touch;
static struct zwp_virtual_keyboard_v1 *vk;

static int configured, visible = 1, need_redraw = 1, remapping = 0;
/* collapsed: HIDE shrinks the panel to a strip at the very bottom instead of
   making it fully transparent.  The strip is the way back in, so the keyboard
   no longer depends on a launcher icon (Lomiri turns a launcher-started
   keyboard into a placeholder splash that spins forever, because a layer
   surface is not a toplevel window). */
static int collapsed = 1;
#define STRIP_H 34
static int ptr_x = -1, ptr_y = -1, ptr_down = 0;
static int touch_x = -1, touch_y = -1;
static int shift_on = 0;

static struct wl_shm_pool *pool;
static struct wl_buffer *wbuf;
static void *shm_mem;
static cairo_surface_t *cs;

typedef struct { const char *label; const char *cmd; } Key;
static const Key KEYS[NROWS][MAXCOLS] = {
    { {"1","1"},{"2","2"},{"3","3"},{"4","4"},{"5","5"},{"6","6"},{"7","7"},{"8","8"},{"9","9"},{"0","0"},{"-","-"},{"=","="},{"BK","BACK"} },
    { {"q","q"},{"w","w"},{"e","e"},{"r","r"},{"t","t"},{"y","y"},{"u","u"},{"i","i"},{"o","o"},{"p","p"},{"[","["},{"]","]"},{"\\","\\"} },
    { {"a","a"},{"s","s"},{"d","d"},{"f","f"},{"g","g"},{"h","h"},{"j","j"},{"k","k"},{"l","l"},{";",";"},{"'","'"},{"ENT","ENTER"},{NULL,NULL} },
    { {"z","z"},{"x","x"},{"c","c"},{"v","v"},{"b","b"},{"n","n"},{"m","m"},{",",","},{".","."},{"/","/"},{"SH","SHIFT"},{"SPC","SPACE"},{NULL,NULL} },
    { {"HIDE","HIDE"},{"TAB","TAB"},{"ESC","ESC"},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL},{NULL,NULL} },
};

/* evdev keycodes for the default xkbcommon "pc105/us" keymap.
   The alphabetic block is NOT contiguous: it follows the QWERTY rows
   (a s d f g h j k l / z x c v b n m), so "30 + (c - 'a')" maps letters
   onto the wrong keys (k -> ', e -> g, s -> b, b -> s, g -> j ...).
   Keep this table explicit. */
static const uint32_t evdev_alpha[26] = {
    /* a   b   c   d   e   f   g   h   i   j   k   l   m */
       30, 48, 46, 32, 18, 33, 34, 35, 23, 36, 37, 38, 50,
    /* n   o   p   q   r   s   t   u   v   w   x   y   z */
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
    if (c == '\\') return 43;
    if (c == ';') return 39;
    if (c == '\'') return 40;
    if (c == '`') return 41;
    if (c == ',') return 51;
    if (c == '.') return 52;
    if (c == '/') return 53;
    if (c == ' ') return 57;
    if (c == '\n') return 28;
    /* Shifted symbols: the shifted glyph lives on the unshifted key. */
    if (c == '~') return 41;
    if (c == '|') return 43;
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
    return 0;
}

/* Symbols that require shift to be held down. */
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

/* Ctrl is held across a single character, the way a terminal expects: the
   panel sends "CTRL+c", we press LeftCtrl, tap c, release.  Without this the
   Ctrl key on the terminal row would be decoration only. */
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

static void draw(void);

static void cmd(const char *s) {
    if (!strcmp(s, "SHOW")) {
        collapsed = 0; visible = 1; need_redraw = 1; lg("SHOW"); return;
    }
    if (!strcmp(s, "HIDE")) {
        /* Shrink to the strip at the bottom rather than going transparent:
           a transparent layer surface has no click target, and the launcher
           icon cannot bring it back without leaving a spinning placeholder. */
        collapsed = 1; visible = 1; need_redraw = 1; lg("HIDE"); return;
    }
    if (!strcmp(s, "QUIT")) { lg("quit"); exit(0); }
    if (!strcmp(s, "BLINK")) {
        /* Visible acknowledgement for the launcher icon.  Never rebuild the
           layer surface: Mir 2.12 drops the bottom anchor for a surface it has
           already arranged, and a new client is placed at the top-left. */
        visible = 0; draw(); wl_display_flush(dpy);
        usleep(160000);
        visible = 1; draw(); wl_display_flush(dpy);
        lg("blink");
        return;
    }
    if (!strcmp(s, "SHIFT")) { shift_on = !shift_on; need_redraw = 1; lg("shift=%d", shift_on); return; }
    if (!strcmp(s, "BACK")) { tap(14, 0); lg("BACK"); return; }
    if (!strcmp(s, "ENTER")) { tap(28, 0); lg("ENTER"); return; }
    if (!strcmp(s, "TAB")) { tap(15, 0); lg("TAB"); return; }
    if (!strcmp(s, "ESC")) { tap(1, 0); lg("ESC"); return; }
    if (!strcmp(s, "UP"))    { tap(103, 0); lg("UP"); return; }
    if (!strcmp(s, "DOWN"))  { tap(108, 0); lg("DOWN"); return; }
    if (!strcmp(s, "LEFT"))  { tap(105, 0); lg("LEFT"); return; }
    if (!strcmp(s, "RIGHT")) { tap(106, 0); lg("RIGHT"); return; }
    if (!strcmp(s, "SPACE")) { tap(57, shift_on); shift_on = 0; need_redraw = 1; lg("SPACE"); return; }
    if (!strncmp(s, "CTRL+", 5) && s[5] && !s[6]) {
        char c = s[5];
        tap_ctrl(char_keycode(c), char_needs_shift(c));
        lg("ctrl %c", c);
        return;
    }
    if (strlen(s) == 1) {
        char c = s[0];
        uint32_t code = char_keycode(c);
        /* Uppercase and shifted symbols arrive as the final glyph, so the
           shift decision is made from the character itself. */
        int need_shift = char_needs_shift(c) || shift_on;
        tap(code, need_shift);
        shift_on = 0; need_redraw = 1;
        lg("char %c code=%u shift=%d", c, code, need_shift);
    }
}

/* ---- layer surface ---- */
static void ls_config(void *d, struct zwlr_layer_surface_v1 *l, uint32_t s, uint32_t w, uint32_t h) {
    lg("configure serial=%u size=%ux%u", s, w, h);
    configured = 1;
    zwlr_layer_surface_v1_ack_configure(l, s);
    if (remapping) { remapping = 0; need_redraw = 1; }
}
static void ls_closed(void *d, struct zwlr_layer_surface_v1 *l) { lg("layer closed"); }
static const struct zwlr_layer_surface_v1_listener lsl = { ls_config, ls_closed };

/* ---- pointer / touch ---- */
static void p_enter(void *d, struct wl_pointer *p, uint32_t s, struct wl_surface *x, wl_fixed_t a, wl_fixed_t b) {}
static void p_leave(void *d, struct wl_pointer *p, uint32_t s, struct wl_surface *x) { ptr_x = ptr_y = -1; }
static void p_motion(void *d, struct wl_pointer *p, uint32_t t, wl_fixed_t a, wl_fixed_t b) {
    ptr_x = wl_fixed_to_int(a); ptr_y = wl_fixed_to_int(b);
}
static int hit(int x, int y, char *out, size_t n) {
    if (x < 0 || y < 0) return 0;
    int r = (y * NROWS) / KB_H;
    if (r < 0 || r >= NROWS) return 0;
    int cols = 0; while (cols < MAXCOLS && KEYS[r][cols].label) cols++;
    if (!cols) return 0;
    int c = (x * cols) / KB_W;
    if (c < 0 || c >= cols) return 0;
    snprintf(out, n, "%s", KEYS[r][c].cmd);
    return 1;
}
static void p_button(void *d, struct wl_pointer *p, uint32_t s, uint32_t t, uint32_t b, uint32_t st) {
    if (b != 0x110) return;
    if (st == 1) { ptr_down = 1; return; }
    if (st == 0 && ptr_down) {
        ptr_down = 0;
        if (collapsed) { collapsed = 0; need_redraw = 1; lg("expand by pointer"); return; }
        char k[32];
        if (hit(ptr_x, ptr_y, k, sizeof(k))) { lg("tap %d,%d -> %s", ptr_x, ptr_y, k); cmd(k); }
    }
}
static void p_axis(void *d, struct wl_pointer *p, uint32_t t, uint32_t a, wl_fixed_t v) {}
static const struct wl_pointer_listener pl = { p_enter, p_leave, p_motion, p_button, p_axis };

static void t_down(void *d, struct wl_touch *t, uint32_t s, uint32_t time, struct wl_surface *x, int32_t id, wl_fixed_t a, wl_fixed_t b) {
    touch_x = wl_fixed_to_int(a); touch_y = wl_fixed_to_int(b);
    if (collapsed) { collapsed = 0; need_redraw = 1; lg("expand by touch"); return; }
    char k[32];
    if (hit(touch_x, touch_y, k, sizeof(k))) { lg("touch %d,%d -> %s", touch_x, touch_y, k); cmd(k); }
}
static void t_up(void *d, struct wl_touch *t, uint32_t s, uint32_t time, int32_t id) { touch_x = touch_y = -1; }
static void t_motion(void *d, struct wl_touch *t, uint32_t time, int32_t id, wl_fixed_t a, wl_fixed_t b) {
    touch_x = wl_fixed_to_int(a); touch_y = wl_fixed_to_int(b);
}
static void t_frame(void *d, struct wl_touch *t) {}
static void t_cancel(void *d, struct wl_touch *t) {}
static void t_shape(void *d, struct wl_touch *t, int32_t id, wl_fixed_t a, wl_fixed_t b) {}
static void t_orientation(void *d, struct wl_touch *t, int32_t id, wl_fixed_t a) {}
static const struct wl_touch_listener tl = { t_down, t_up, t_motion, t_frame, t_cancel, t_shape, t_orientation };

/* ---- registry ---- */
static void glob(void *d, struct wl_registry *r, uint32_t id, const char *n, uint32_t v) {
    if (!strcmp(n, "wl_compositor")) comp = wl_registry_bind(r, id, &wl_compositor_interface, v > 4 ? 4 : v);
    else if (!strcmp(n, "wl_shm")) shm = wl_registry_bind(r, id, &wl_shm_interface, 1);
    else if (!strcmp(n, "wl_seat")) seat = wl_registry_bind(r, id, &wl_seat_interface, v > 7 ? 7 : v);
    else if (!strcmp(n, "zwlr_layer_shell_v1")) lshell = wl_registry_bind(r, id, &zwlr_layer_shell_v1_interface, v > 4 ? 4 : v);
    else if (!strcmp(n, "zwp_virtual_keyboard_manager_v1")) vkmgr = wl_registry_bind(r, id, &zwp_virtual_keyboard_manager_v1_interface, 1);
}
static void erase(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener rl = { glob, erase };

static void make_buffer(void) {
    size_t sz = KB_W * KB_H * 4;
    int fd = memfd_create("kbd", 0);
    ftruncate(fd, sz);
    shm_mem = mmap(NULL, sz, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    pool = wl_shm_create_pool(shm, fd, sz);
    wbuf = wl_shm_pool_create_buffer(pool, 0, KB_W, KB_H, KB_W * 4, WL_SHM_FORMAT_ARGB8888);
    close(fd);
    cs = cairo_image_surface_create_for_data(shm_mem, CAIRO_FORMAT_ARGB32, KB_W, KB_H, KB_W * 4);
}

static void set_input_area(int strip_only) {
    struct wl_region *r = wl_compositor_create_region(comp);
    if (!r) return;
    if (strip_only) wl_region_add(r, 0, KB_H - STRIP_H, KB_W, STRIP_H);
    else            wl_region_add(r, 0, 0, KB_W, KB_H);
    wl_surface_set_input_region(surface, r);
    wl_region_destroy(r);
}

static void draw(void) {
    cairo_t *cr = cairo_create(cs);
    if (!visible) {
        cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR);
        cairo_paint(cr);
        cairo_destroy(cr);
        wl_surface_attach(surface, wbuf, 0, 0);
        wl_surface_damage(surface, 0, 0, KB_W, KB_H);
        wl_surface_commit(surface);
        return;
    }
    if (collapsed) {
        /* Only the bottom strip is opaque; everything above stays clear so the
           desktop shows through, while the strip itself stays clickable. */
        lg("draw collapsed strip");
        set_input_area(1);
        cairo_set_operator(cr, CAIRO_OPERATOR_CLEAR);
        cairo_paint(cr);
        cairo_set_operator(cr, CAIRO_OPERATOR_OVER);
        cairo_set_source_rgb(cr, 0.10, 0.11, 0.14);
        cairo_rectangle(cr, 0, KB_H - STRIP_H, KB_W, STRIP_H);
        cairo_fill(cr);
        cairo_set_source_rgb(cr, 0.55, 0.58, 0.64);
        cairo_set_line_width(cr, 1.0);
        cairo_rectangle(cr, 0.5, KB_H - STRIP_H + 0.5, KB_W - 1, STRIP_H - 1);
        cairo_stroke(cr);
        cairo_select_font_face(cr, "sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
        cairo_set_font_size(cr, 18);
        /* No CJK font on this rootfs: keep the hint ASCII and draw the icon. */
        const char *hint = "Keyboard";
        cairo_text_extents_t ex; cairo_text_extents(cr, hint, &ex);
        double iconw = 34, iconh = 22, gap = 12;
        double x0 = (KB_W - (iconw + gap + ex.width)) / 2;
        double y0 = KB_H - STRIP_H + (STRIP_H - iconh) / 2;
        cairo_set_source_rgb(cr, 0.96, 0.97, 0.99);
        cairo_set_line_width(cr, 2.0);
        cairo_rectangle(cr, x0 + 1, y0 + 1, iconw - 2, iconh - 2);
        cairo_stroke(cr);
        for (int i = 0; i < 4; i++)
            for (int j = 0; j < 2; j++) {
                cairo_rectangle(cr, x0 + 6 + i * 6, y0 + 6 + j * 7, 4, 4);
                cairo_fill(cr);
            }
        cairo_move_to(cr, x0 + iconw + gap, KB_H - STRIP_H / 2 + ex.height / 2 - 1);
        cairo_show_text(cr, hint);
        cairo_destroy(cr);
        wl_surface_attach(surface, wbuf, 0, 0);
        wl_surface_damage(surface, 0, 0, KB_W, KB_H);
        wl_surface_commit(surface);
        return;
    }
    set_input_area(0);
    cairo_set_operator(cr, CAIRO_OPERATOR_OVER);
    /* Keep the lit area small: the user runs this panel at 1/10 backlight to save
       power and objects to a large white block.  Dark panel plus light caps keeps
       contrast high while only the glyphs and caps emit light. */
    cairo_set_source_rgb(cr, 0.04, 0.04, 0.05); cairo_paint(cr);
    float rowh = (float)KB_H / NROWS;
    cairo_select_font_face(cr, "sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 16);
    for (int r = 0; r < NROWS; r++) {
        int cols = 0; while (cols < MAXCOLS && KEYS[r][cols].label) cols++;
        if (!cols) continue;
        float colw = (float)KB_W / cols;
        for (int c = 0; c < cols; c++) {
            int x = c * colw, y = r * rowh;
            const Key *k = &KEYS[r][c];
            int hi = shift_on && !strcmp(k->cmd, "SHIFT");
            int hide = !strcmp(k->cmd, "HIDE");
            if (hi)        cairo_set_source_rgb(cr, 1.00, 0.78, 0.25);
            else if (hide) cairo_set_source_rgb(cr, 0.80, 0.36, 0.38);
            else           cairo_set_source_rgb(cr, 0.96, 0.97, 0.99);
            cairo_rectangle(cr, x + 1, y + 1, colw - 2, rowh - 2); cairo_fill(cr);
            cairo_set_source_rgb(cr, 0.48, 0.50, 0.55);
            cairo_set_line_width(cr, 1.0);
            cairo_rectangle(cr, x + 1.5, y + 1.5, colw - 3, rowh - 3); cairo_stroke(cr);
            cairo_set_source_rgb(cr, 0.04, 0.04, 0.05);
            cairo_text_extents_t ex; cairo_text_extents(cr, k->label, &ex);
            cairo_move_to(cr, x + colw / 2 - ex.width / 2, y + rowh / 2 + ex.height / 2 - 1);
            cairo_show_text(cr, k->label);
        }
    }
    cairo_destroy(cr);
    wl_surface_attach(surface, wbuf, 0, 0);
    wl_surface_damage(surface, 0, 0, KB_W, KB_H);
    wl_surface_commit(surface);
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
    zwp_virtual_keyboard_v1_keymap(vk, 1, fd, len);
    close(fd);
    wl_display_flush(dpy);
    lg("virtual keyboard created");
}

int main(void) {
    /* Wait for the compositor instead of failing fast: under systemd this used
       to exit(1) whenever lomiri was still starting, and Restart=always turned
       that into a loop of half-drawn windows appearing on the screen. */
    int tries = 0;
    while (!(dpy = wl_display_connect(NULL)) && tries++ < 90) sleep(1);
    if (!dpy) { lg("connect fail"); return 1; }
    reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy); wl_display_roundtrip(dpy);
    if (!comp || !shm || !seat || !lshell || !vkmgr) { lg("missing globals"); return 2; }

    int headless = 0;

    pointer = wl_seat_get_pointer(seat);
    wl_pointer_add_listener(pointer, &pl, NULL);
    touch = wl_seat_get_touch(seat);
    if (touch) wl_touch_add_listener(touch, &tl, NULL);
    setup_vk();

    /* A23_KBD_HEADLESS=1 -> no surface at all, just the zwp_virtual_keyboard
       injector fed by the FIFO.  The on-screen keyboard drawn by the shell
       (Components/A23Keyboard.qml) posts its keys over loopback HTTP to the
       bridge, which writes the FIFO; a separate layer surface only ever showed
       up as an empty window on this compositor. */
    headless = getenv("A23_KBD_HEADLESS") != NULL;

    if (!headless) {
        surface = wl_compositor_create_surface(comp);
        lsurf = zwlr_layer_shell_v1_get_layer_surface(lshell, surface, NULL, 3, "a23-keyboard");
        zwlr_layer_surface_v1_add_listener(lsurf, &lsl, NULL);
        zwlr_layer_surface_v1_set_size(lsurf, KB_W, KB_H);
        zwlr_layer_surface_v1_set_anchor(lsurf, 2);
        zwlr_layer_surface_v1_set_margin(lsurf, 0, 0, 0, 0);
        zwlr_layer_surface_v1_set_exclusive_zone(lsurf, 0);
        zwlr_layer_surface_v1_set_keyboard_interactivity(lsurf, 0);
        wl_surface_commit(surface);
        wl_display_roundtrip(dpy);
        if (!configured) { lg("no layer configure"); return 3; }

        make_buffer();
        draw(); need_redraw = 0;
        lg("=== started, visible ===");
    } else {
        lg("=== started, headless injector ===");
    }

    unlink(FIFO);
    if (mkfifo(FIFO, 0600) < 0) { lg("mkfifo fail"); return 4; }
    int fd = open(FIFO, O_RDWR);
    if (fd < 0) { lg("fifo open fail"); return 5; }

    int wfd = wl_display_get_fd(dpy);
    struct pollfd pfd[2] = { { wfd, POLLIN, 0 }, { fd, POLLIN, 0 } };
    while (1) {
        wl_display_flush(dpy);
        if (need_redraw && !headless) { draw(); need_redraw = 0; }
        int r = poll(pfd, 2, -1);
        if (r < 0) { if (errno == EINTR) continue; break; }
        if (pfd[0].revents & POLLIN) {
            /* exit on hangup so systemd restarts us against the new compositor
               after a Lomiri restart, instead of spinning on a dead socket */
            if (wl_display_dispatch(dpy) < 0) break;
        }
        if (pfd[1].revents & POLLIN) {
            char buf[512]; ssize_t n = read(fd, buf, sizeof(buf) - 1);
            if (n > 0) {
                buf[n] = 0;
                char *line = buf;
                while (line && *line) {
                    char *nl = strchr(line, '\n');
                    if (nl) *nl = 0;
                    size_t l = strlen(line);
                    while (l && (line[l-1] == '\r' || line[l-1] == ' ')) line[--l] = 0;
                    if (l) { lg("cmd: %s", line); cmd(line); }
                    line = nl ? nl + 1 : NULL;
                }
            }
        }
    }
    return 0;
}
