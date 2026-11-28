#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <errno.h>
#include <stdarg.h>
#include <poll.h>
#include <sys/stat.h>
#include <wayland-client.h>
#include "im2.h"

#define FIFO "/run/lomiri/a23-im-fifo"
#define LOG  "/tmp/a23-im.log"

static struct wl_display *dpy;
static struct wl_seat *seat;
static struct zwp_input_method_manager_v2 *mgr;
static struct zwp_input_method_v2 *im;
static int active = 0, serial = 0;

static void lg(const char *fmt, ...) {
    char b[512];
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(b, sizeof(b), fmt, ap);
    va_end(ap);
    FILE *f = fopen(LOG, "a");
    if (f) { fprintf(f, "%s\n", b); fclose(f); }
}

static void im_activate(void *d, struct zwp_input_method_v2 *i) {
    active = 1; serial = 0; lg("activate");
}
static void im_deactivate(void *d, struct zwp_input_method_v2 *i) {
    active = 0; lg("deactivate");
}
static void im_done(void *d, struct zwp_input_method_v2 *i) {
    serial++; lg("done serial=%d", serial);
}
static void im_unavailable(void *d, struct zwp_input_method_v2 *i) {
    lg("unavailable");
}
static void noop3(void *d, struct zwp_input_method_v2 *i, const char *t, uint32_t a, uint32_t b) {}
static void noop1(void *d, struct zwp_input_method_v2 *i, uint32_t a) {}
static void noop2(void *d, struct zwp_input_method_v2 *i, uint32_t a, uint32_t b) {}
static const struct zwp_input_method_v2_listener iml = {
    im_activate, im_deactivate, noop3, noop1, noop2, im_done, im_unavailable
};

static void glob(void *d, struct wl_registry *r, uint32_t id, const char *n, uint32_t v) {
    if (!strcmp(n, "wl_seat"))
        seat = wl_registry_bind(r, id, &wl_seat_interface, v > 8 ? 8 : v);
    if (!strcmp(n, "zwp_input_method_manager_v2"))
        mgr = wl_registry_bind(r, id, &zwp_input_method_manager_v2_interface, 1);
}
static void erase(void *d, struct wl_registry *r, uint32_t id) {}
static const struct wl_registry_listener rl = { glob, erase };

/* Handle one command line from the keyboard panel.
   t <text>  commit text
   b         backspace (delete 1 byte before cursor)
   d         delete 1 byte after cursor
   n         newline / Enter
   Plain lines (no prefix) are treated as text. */
static void handle(const char *line) {
    if (!active) { lg("skip (inactive): %s", line); return; }
    if (line[0] == 't' && line[1] == ' ') {
        zwp_input_method_v2_commit_string(im, line + 2);
        lg("commit '%s' serial=%d", line + 2, serial);
    } else if (!strcmp(line, "b")) {
        zwp_input_method_v2_delete_surrounding_text(im, 1, 0);
        lg("backspace serial=%d", serial);
    } else if (!strcmp(line, "d")) {
        zwp_input_method_v2_delete_surrounding_text(im, 0, 1);
        lg("delete-fwd serial=%d", serial);
    } else if (!strcmp(line, "n")) {
        zwp_input_method_v2_commit_string(im, "\n");
        lg("newline serial=%d", serial);
    } else {
        zwp_input_method_v2_commit_string(im, line);
        lg("commit '%s' serial=%d", line, serial);
    }
    zwp_input_method_v2_commit(im, serial);
    wl_display_roundtrip(dpy);
}

int main(void) {
    dpy = wl_display_connect(NULL);
    if (!dpy) { lg("connect fail"); return 1; }
    struct wl_registry *reg = wl_display_get_registry(dpy);
    wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy);
    wl_display_roundtrip(dpy);
    if (!mgr || !seat) { lg("no mgr/seat"); return 2; }

    im = zwp_input_method_manager_v2_get_input_method(mgr, seat);
    zwp_input_method_v2_add_listener(im, &iml, NULL);
    wl_display_roundtrip(dpy);
    lg("=== started ===");

    unlink(FIFO);
    if (mkfifo(FIFO, 0600) < 0) { lg("mkfifo fail"); return 3; }
    int fifo = open(FIFO, O_RDWR);   /* O_RDWR so reader never sees EOF */
    if (fifo < 0) { lg("open fifo fail"); return 4; }

    int wfd = wl_display_get_fd(dpy);
    struct pollfd pfd[2] = { { wfd, POLLIN, 0 }, { fifo, POLLIN, 0 } };
    while (1) {
        wl_display_flush(dpy);
        int r = poll(pfd, 2, -1);
        if (r < 0) { if (errno == EINTR) continue; break; }
        if (pfd[0].revents & POLLIN) wl_display_dispatch(dpy);
        if (pfd[1].revents & POLLIN) {
            char buf[4096];
            ssize_t n = read(fifo, buf, sizeof(buf) - 1);
            if (n > 0) {
                buf[n] = 0;
                while (n > 0 && (buf[n-1] == '\n' || buf[n-1] == '\r')) buf[--n] = 0;
                if (buf[0]) handle(buf);
            }
        }
    }
    lg("=== exited ===");
    return 0;
}
