#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/mman.h>
#include <wayland-client.h>
#include "layer.h"

static struct wl_display *dpy;
static struct wl_compositor *comp;
static struct wl_shm *shm;
static struct zwlr_layer_shell_v1 *lshell;
static struct wl_surface *surf;
static struct zwlr_layer_surface_v1 *ls;
static int configured;

static void cfg(void *d, struct zwlr_layer_surface_v1 *x, uint32_t s, uint32_t w, uint32_t h) {
    configured = 1;
    zwlr_layer_surface_v1_ack_configure(x, s);
}
static void closed(void *d, struct zwlr_layer_surface_v1 *x) {}
static const struct zwlr_layer_surface_v1_listener lsl = { cfg, closed };

static void glob(void *d, struct wl_registry *r, uint32_t id, const char *n, uint32_t v) {
    if (!strcmp(n, "wl_compositor")) comp = wl_registry_bind(r, id, &wl_compositor_interface, v > 4 ? 4 : v);
    else if (!strcmp(n, "wl_shm")) shm = wl_registry_bind(r, id, &wl_shm_interface, 1);
    else if (!strcmp(n, "zwlr_layer_shell_v1")) lshell = wl_registry_bind(r, id, &zwlr_layer_shell_v1_interface, v > 4 ? 4 : v);
}
static void erase(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener rl = { glob, erase };

int main(int argc, char **argv) {
    int secs = argc > 1 ? atoi(argv[1]) : 8;
    dpy = wl_display_connect(NULL);
    if (!dpy) { printf("connect fail\n"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy); wl_display_roundtrip(dpy);
    if (!comp || !shm || !lshell) { printf("missing globals\n"); return 2; }
    surf = wl_compositor_create_surface(comp);
    ls = zwlr_layer_shell_v1_get_layer_surface(lshell, surf, NULL, 3, "a23-kbd-test");
    zwlr_layer_surface_v1_add_listener(ls, &lsl, NULL);
    zwlr_layer_surface_v1_set_size(ls, 480, 180);
    zwlr_layer_surface_v1_set_anchor(ls, 2);
    zwlr_layer_surface_v1_set_exclusive_zone(ls, 0);
    zwlr_layer_surface_v1_set_keyboard_interactivity(ls, 0);
    wl_surface_commit(surf);
    wl_display_roundtrip(dpy);
    printf("configured=%d\n", configured); fflush(stdout);
    int fd = memfd_create("kbd", 0);
    ftruncate(fd, 480 * 180 * 4);
    unsigned char *mem = mmap(NULL, 480 * 180 * 4, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    memset(mem, 0x80, 480 * 180 * 4); /* grey opaque */
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, 480 * 180 * 4);
    struct wl_buffer *buf = wl_shm_pool_create_buffer(pool, 0, 480, 180, 480 * 4, WL_SHM_FORMAT_ARGB8888);
    wl_surface_attach(surf, buf, 0, 0);
    wl_surface_damage(surf, 0, 0, 480, 180);
    wl_surface_commit(surf);
    wl_display_flush(dpy);
    sleep(secs);
    return 0;
}
