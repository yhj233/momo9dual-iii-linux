/* text-input v2 probe with a real mapped toplevel, to see whether Mir
   activates the resident zwp_input_method_v2 client. */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>
#include <wayland-client.h>
#include "ti2.h"
#include "xdg.h"

static struct wl_display *dpy;
static struct wl_compositor *comp;
static struct wl_shm *shm;
static struct wl_seat *seat;
static struct wl_keyboard *kbd;
static void kb_keymap(void *d, struct wl_keyboard *k, uint32_t f, int32_t fd, uint32_t s) {}
static void kb_enter(void *d, struct wl_keyboard *k, uint32_t s, struct wl_surface *x, struct wl_array *a) { printf("KB_ENTER\n"); fflush(stdout); }
static void kb_leave(void *d, struct wl_keyboard *k, uint32_t s, struct wl_surface *x) {}
static void kb_key(void *d, struct wl_keyboard *k, uint32_t s, uint32_t t, uint32_t code, uint32_t st) { printf("KEY %u %s\n", code, st ? "down" : "up"); fflush(stdout); }
static void kb_mod(void *d, struct wl_keyboard *k, uint32_t s, uint32_t a, uint32_t b, uint32_t c, uint32_t e) {}
static void kb_repeat(void *d, struct wl_keyboard *k, uint32_t a, uint32_t b) {}
static const struct wl_keyboard_listener kbl = { kb_keymap, kb_enter, kb_leave, kb_key, kb_mod, kb_repeat };
static struct zwp_text_input_manager_v2 *mgr;
static struct zwp_text_input_v2 *ti;
static struct wl_surface *surf;
static struct xdg_wm_base *wmbase;
static struct xdg_surface *xs;
static struct xdg_toplevel *top;
static int configured;

static void xdg_ping(void *d, struct xdg_wm_base *w, uint32_t s) { xdg_wm_base_pong(w, s); }
static const struct xdg_wm_base_listener wml = { xdg_ping };
static void xs_config(void *d, struct xdg_surface *x, uint32_t s) { configured = 1; xdg_surface_ack_configure(x, s); }
static const struct xdg_surface_listener xsl = { xs_config };
static void top_config(void *d, struct xdg_toplevel *t, int32_t w, int32_t h, struct wl_array *st) {}
static void top_close(void *d, struct xdg_toplevel *t) {}
static const struct xdg_toplevel_listener topl = { top_config, top_close };

static void ev_enter(void *d, struct zwp_text_input_v2 *t, uint32_t s, struct wl_surface *f) { printf("ENTER serial=%u\n", s); fflush(stdout); }
static void ev_leave(void *d, struct zwp_text_input_v2 *t, uint32_t s, struct wl_surface *f) { printf("LEAVE serial=%u\n", s); fflush(stdout); }
static void ev_panel(void *d, struct zwp_text_input_v2 *t, uint32_t st, int32_t x, int32_t y, int32_t w, int32_t h) { printf("PANEL %u\n", st); fflush(stdout); }
static void ev_pre(void *d, struct zwp_text_input_v2 *t, uint32_t s, const char *a, const char *b) {}
static void ev_sty(void *d, struct zwp_text_input_v2 *t, uint32_t a, uint32_t b, uint32_t c) {}
static void ev_prec(void *d, struct zwp_text_input_v2 *t, int32_t a) {}
static void ev_com(void *d, struct zwp_text_input_v2 *t, uint32_t s, const char *a) { printf("COMMIT '%s'\n", a); fflush(stdout); }
static void ev_cur(void *d, struct zwp_text_input_v2 *t, int32_t a, int32_t b) {}
static void ev_del(void *d, struct zwp_text_input_v2 *t, int32_t a, uint32_t b) {}
static void ev_mod(void *d, struct zwp_text_input_v2 *t, struct wl_array *a) {}
static void ev_key(void *d, struct zwp_text_input_v2 *t, uint32_t a, uint32_t b, uint32_t c, uint32_t e, uint32_t f) {}
static void ev_lang(void *d, struct zwp_text_input_v2 *t, uint32_t s, const char *a) {}
static void ev_dir(void *d, struct zwp_text_input_v2 *t, uint32_t s, uint32_t a) {}
static void ev_cfg(void *d, struct zwp_text_input_v2 *t, int32_t a, int32_t b) {}
static void ev_imch(void *d, struct zwp_text_input_v2 *t, uint32_t s, uint32_t f) { printf("IM_CHANGED\n"); fflush(stdout); }
static const struct zwp_text_input_v2_listener til = {
    ev_enter, ev_leave, ev_panel, ev_pre, ev_sty, ev_prec, ev_com,
    ev_cur, ev_del, ev_mod, ev_key, ev_lang, ev_dir, ev_cfg, ev_imch
};

static void glob(void *d, struct wl_registry *r, uint32_t id, const char *n, uint32_t v) {
    if (!strcmp(n, "wl_compositor")) comp = wl_registry_bind(r, id, &wl_compositor_interface, v > 4 ? 4 : v);
    else if (!strcmp(n, "wl_shm")) shm = wl_registry_bind(r, id, &wl_shm_interface, 1);
    else if (!strcmp(n, "wl_seat")) seat = wl_registry_bind(r, id, &wl_seat_interface, v > 8 ? 8 : v);
    else if (!strcmp(n, "zwp_text_input_manager_v2")) mgr = wl_registry_bind(r, id, &zwp_text_input_manager_v2_interface, 1);
    else if (!strcmp(n, "xdg_wm_base")) wmbase = wl_registry_bind(r, id, &xdg_wm_base_interface, 1);
}
static void erase(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener rl = { glob, erase };

static void map_window(void) {
    int fd = memfd_create("probe", 0);
    ftruncate(fd, 100 * 100 * 4);
    unsigned char *mem = mmap(NULL, 100 * 100 * 4, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    memset(mem, 0x40, 100 * 100 * 4);
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, 100 * 100 * 4);
    struct wl_buffer *buf = wl_shm_pool_create_buffer(pool, 0, 100, 100, 400, WL_SHM_FORMAT_ARGB8888);
    surf = wl_compositor_create_surface(comp);
    xs = xdg_wm_base_get_xdg_surface(wmbase, surf);
    xdg_surface_add_listener(xs, &xsl, NULL);
    top = xdg_surface_get_toplevel(xs);
    xdg_toplevel_add_listener(top, &topl, NULL);
    xdg_toplevel_set_title(top, "ti2 probe");
    wl_surface_attach(surf, buf, 0, 0);
    wl_surface_damage(surf, 0, 0, 100, 100);
    wl_surface_commit(surf);
    wl_display_roundtrip(dpy);
    wl_surface_commit(surf);
    wl_display_roundtrip(dpy);
    printf("mapped configured=%d\n", configured); fflush(stdout);
}

int main(int argc, char **argv) {
    int secs = argc > 1 ? atoi(argv[1]) : 8;
    dpy = wl_display_connect(NULL);
    if (!dpy) { printf("connect fail\n"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy); wl_display_roundtrip(dpy);
    if (!comp || !shm || !seat || !mgr || !wmbase) { printf("missing globals\n"); return 2; }
    xdg_wm_base_add_listener(wmbase, &wml, NULL);
    kbd = wl_seat_get_keyboard(seat);
    wl_keyboard_add_listener(kbd, &kbl, NULL);
    map_window();
    ti = zwp_text_input_manager_v2_get_text_input(mgr, seat);
    zwp_text_input_v2_add_listener(ti, &til, NULL);
    wl_display_roundtrip(dpy);
    printf("enable+show\n"); fflush(stdout);
    zwp_text_input_v2_enable(ti, surf);
    zwp_text_input_v2_show_input_panel(ti);
    zwp_text_input_v2_set_surrounding_text(ti, "", 0, 0);
    zwp_text_input_v2_set_content_type(ti, 0, 0);
    zwp_text_input_v2_update_state(ti, 1, 1);
    wl_display_flush(dpy);
    for (int i = 0; i < secs * 10; i++) {
        wl_display_dispatch(dpy);
        usleep(100000);
    }
    return 0;
}
