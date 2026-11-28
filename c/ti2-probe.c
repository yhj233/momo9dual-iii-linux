/* Minimal zwp_text_input_v2 probe: enable text input and see if Mir activates
   the resident zwp_input_method_v2 client (a23-kbd). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <wayland-client.h>
#include "ti2.h"

static struct wl_display *dpy;
static struct wl_compositor *comp;
static struct wl_seat *seat;
static struct zwp_text_input_manager_v2 *mgr;
static struct zwp_text_input_v2 *ti;
static struct wl_surface *surf;

static void ev_enter(void *d, struct zwp_text_input_v2 *t, struct wl_surface *s) { printf("ENTER\n"); fflush(stdout); }
static void ev_leave(void *d, struct zwp_text_input_v2 *t) { printf("LEAVE\n"); fflush(stdout); }
static void ev_panel(void *d, struct zwp_text_input_v2 *t, uint32_t st) { printf("PANEL %u\n", st); fflush(stdout); }
static void ev_pre(void *d, struct zwp_text_input_v2 *t, const char *a, const char *b, int32_t c, int32_t e) { printf("PRE\n"); fflush(stdout); }
static void ev_style(void *d, struct zwp_text_input_v2 *t, uint32_t a, uint32_t b, uint32_t c) {}
static void ev_precur(void *d, struct zwp_text_input_v2 *t, int32_t a) {}
static void ev_commit(void *d, struct zwp_text_input_v2 *t, const char *a) { printf("COMMIT '%s'\n", a); fflush(stdout); }
static void ev_curs(void *d, struct zwp_text_input_v2 *t, int32_t a, int32_t b) {}
static void ev_mod(void *d, struct zwp_text_input_v2 *t, struct wl_array *a) {}
static void ev_key(void *d, struct zwp_text_input_v2 *t, uint32_t a, uint32_t b, uint32_t c) {}
static void ev_lang(void *d, struct zwp_text_input_v2 *t, const char *a, uint32_t b) {}
static void ev_dir(void *d, struct zwp_text_input_v2 *t, uint32_t a) {}
static void ev_imchanged(void *d, struct zwp_text_input_v2 *t) { printf("IM_CHANGED\n"); fflush(stdout); }
static const struct zwp_text_input_v2_listener til = {
    ev_enter, ev_leave, ev_panel, ev_pre, ev_style, ev_precur, ev_commit,
    ev_curs, ev_mod, ev_key, ev_lang, ev_dir, ev_imchanged
};

static void glob(void *d, struct wl_registry *r, uint32_t id, const char *n, uint32_t v) {
    printf("GLOBAL %s v%u\n", n, v); fflush(stdout);
    if (!strcmp(n, "wl_compositor")) comp = wl_registry_bind(r, id, &wl_compositor_interface, v > 4 ? 4 : v);
    else if (!strcmp(n, "wl_seat")) seat = wl_registry_bind(r, id, &wl_seat_interface, v > 7 ? 7 : v);
    else if (!strcmp(n, "zwp_text_input_manager_v2")) mgr = wl_registry_bind(r, id, &zwp_text_input_manager_v2_interface, 1);
}
static void erase(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener rl = { glob, erase };

int main(int argc, char **argv) {
    int secs = argc > 1 ? atoi(argv[1]) : 10;
    dpy = wl_display_connect(NULL);
    if (!dpy) { printf("connect fail\n"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy); wl_display_roundtrip(dpy);
    if (!comp || !seat || !mgr) { printf("missing globals comp=%p seat=%p mgr=%p\n", comp, seat, mgr); return 2; }
    surf = wl_compositor_create_surface(comp);
    ti = zwp_text_input_manager_v2_get_text_input(mgr, seat);
    zwp_text_input_v2_add_listener(ti, &til, NULL);
    wl_display_roundtrip(dpy);
    printf("enable+show\n"); fflush(stdout);
    zwp_text_input_v2_enable(ti, surf);
    zwp_text_input_v2_show_input_panel(ti);
    zwp_text_input_v2_set_surrounding_text(ti, "", 0, 0);
    zwp_text_input_v2_set_content_type(ti, 0, 0);
    zwp_text_input_v2_commit_state(ti, 1);
    wl_display_flush(dpy);
    sleep(secs);
    printf("done\n");
    return 0;
}
