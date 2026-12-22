/* SPDX-License-Identifier: MIT */
#define _GNU_SOURCE
#include <errno.h>
#include <signal.h>
#include <spawn.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>

#include "layer-shell.h"

enum { WIDTH = 76, HEIGHT = 48, STRIDE = WIDTH * 4, BYTES = STRIDE * HEIGHT };

struct button {
    struct wl_compositor *compositor;
    struct wl_shm *shm;
    struct wl_seat *seat;
    struct wl_touch *touch;
    struct zwlr_layer_shell_v1 *shell;
    struct wl_surface *surface;
    struct wl_buffer *buffer;
    bool closed;
    bool pressed;
    int32_t contact;
};

static void toggle_overview(void) {
    char *args[] = { "niri", "msg", "action", "toggle-overview", NULL };
    pid_t pid;
    int result = posix_spawn(&pid, "/usr/local/bin/niri", NULL, NULL, args, environ);
    if (result != 0)
        fprintf(stderr, "touch-overview: cannot start Niri IPC: %s\n", strerror(result));
}

static bool inside(wl_fixed_t x, wl_fixed_t y) {
    return x >= 0 && x < wl_fixed_from_int(WIDTH) &&
           y >= 0 && y < wl_fixed_from_int(HEIGHT);
}

static void touch_down(void *data, struct wl_touch *touch, uint32_t serial,
                       uint32_t time, struct wl_surface *surface, int32_t id,
                       wl_fixed_t x, wl_fixed_t y) {
    struct button *button = data;
    if (surface == button->surface && !button->pressed && inside(x, y)) {
        button->pressed = true;
        button->contact = id;
    }
}

static void touch_up(void *data, struct wl_touch *touch, uint32_t serial,
                     uint32_t time, int32_t id) {
    struct button *button = data;
    if (button->pressed && button->contact == id) {
        button->pressed = false;
        toggle_overview();
    }
}

static void touch_motion(void *data, struct wl_touch *touch, uint32_t time,
                         int32_t id, wl_fixed_t x, wl_fixed_t y) {
    struct button *button = data;
    if (button->pressed && button->contact == id && !inside(x, y))
        button->pressed = false;
}

static void touch_frame(void *data, struct wl_touch *touch) {}

static void touch_cancel(void *data, struct wl_touch *touch) {
    struct button *button = data;
    button->pressed = false;
}

static const struct wl_touch_listener touch_listener = {
    .down = touch_down,
    .up = touch_up,
    .motion = touch_motion,
    .frame = touch_frame,
    .cancel = touch_cancel,
};

static void seat_capabilities(void *data, struct wl_seat *seat, uint32_t caps) {
    struct button *button = data;
    if ((caps & WL_SEAT_CAPABILITY_TOUCH) && !button->touch) {
        button->touch = wl_seat_get_touch(seat);
        wl_touch_add_listener(button->touch, &touch_listener, button);
    } else if (!(caps & WL_SEAT_CAPABILITY_TOUCH) && button->touch) {
        wl_touch_destroy(button->touch);
        button->touch = NULL;
        button->pressed = false;
    }
}

static const struct wl_seat_listener seat_listener = {
    .capabilities = seat_capabilities,
};

static void registry_global(void *data, struct wl_registry *registry, uint32_t name,
                            const char *interface, uint32_t version) {
    struct button *button = data;
    if (strcmp(interface, wl_compositor_interface.name) == 0) {
        button->compositor = wl_registry_bind(registry, name, &wl_compositor_interface, 1);
    } else if (strcmp(interface, wl_shm_interface.name) == 0) {
        button->shm = wl_registry_bind(registry, name, &wl_shm_interface, 1);
    } else if (strcmp(interface, wl_seat_interface.name) == 0 && !button->seat) {
        button->seat = wl_registry_bind(registry, name, &wl_seat_interface, 1);
        wl_seat_add_listener(button->seat, &seat_listener, button);
    } else if (strcmp(interface, zwlr_layer_shell_v1_interface.name) == 0) {
        button->shell = wl_registry_bind(registry, name, &zwlr_layer_shell_v1_interface, 1);
    }
}

static void registry_remove(void *data, struct wl_registry *registry, uint32_t name) {}

static const struct wl_registry_listener registry_listener = {
    .global = registry_global,
    .global_remove = registry_remove,
};

static struct wl_buffer *make_icon(struct wl_shm *shm) {
    int fd = memfd_create("t515-touch-overview", MFD_CLOEXEC);
    if (fd < 0)
        return NULL;
    if (ftruncate(fd, BYTES) < 0) {
        close(fd);
        return NULL;
    }
    uint32_t *pixels = mmap(NULL, BYTES, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
    if (pixels == MAP_FAILED) {
        close(fd);
        return NULL;
    }
    for (int y = 0; y < HEIGHT; y++) {
        for (int x = 0; x < WIDTH; x++) {
            bool tile = y >= 13 && y < 35 &&
                        ((x >= 14 && x < 36) || (x >= 40 && x < 62));
            pixels[y * WIDTH + x] = tile ? 0xffeef3ff : 0xff243d6a;
        }
    }
    struct wl_shm_pool *pool = wl_shm_create_pool(shm, fd, BYTES);
    struct wl_buffer *buffer =
        wl_shm_pool_create_buffer(pool, 0, WIDTH, HEIGHT, STRIDE, WL_SHM_FORMAT_XRGB8888);
    wl_shm_pool_destroy(pool);
    munmap(pixels, BYTES);
    close(fd);
    return buffer;
}

static void layer_configure(void *data, struct zwlr_layer_surface_v1 *layer,
                            uint32_t serial, uint32_t width, uint32_t height) {
    struct button *button = data;
    zwlr_layer_surface_v1_ack_configure(layer, serial);
    wl_surface_attach(button->surface, button->buffer, 0, 0);
    wl_surface_damage(button->surface, 0, 0, WIDTH, HEIGHT);
    wl_surface_commit(button->surface);
}

static void layer_closed(void *data, struct zwlr_layer_surface_v1 *layer) {
    struct button *button = data;
    button->closed = true;
}

static const struct zwlr_layer_surface_v1_listener layer_listener = {
    .configure = layer_configure,
    .closed = layer_closed,
};

int main(void) {
    /* The Niri IPC subprocess should not block the Wayland event loop. */
    struct sigaction action = { .sa_handler = SIG_IGN, .sa_flags = SA_NOCLDWAIT };
    if (sigemptyset(&action.sa_mask) < 0 || sigaction(SIGCHLD, &action, NULL) < 0) {
        perror("touch-overview: sigaction");
        return 1;
    }

    struct button button = {0};
    struct wl_display *display = wl_display_connect(NULL);
    if (!display) {
        perror("touch-overview: cannot connect to Wayland");
        return 1;
    }
    int status = 1;
    struct wl_registry *registry = wl_display_get_registry(display);
    wl_registry_add_listener(registry, &registry_listener, &button);
    if (wl_display_roundtrip(display) < 0 || !button.compositor || !button.shm ||
        !button.shell || !button.seat) {
        fputs("touch-overview: required Wayland interfaces are unavailable\n", stderr);
        goto done;
    }
    button.buffer = make_icon(button.shm);
    if (!button.buffer) {
        perror("touch-overview: cannot allocate icon buffer");
        goto done;
    }

    button.surface = wl_compositor_create_surface(button.compositor);
    struct zwlr_layer_surface_v1 *layer = zwlr_layer_shell_v1_get_layer_surface(
        button.shell, button.surface, NULL, ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY,
        "t515-touch-overview");
    zwlr_layer_surface_v1_set_size(layer, WIDTH, HEIGHT);
    zwlr_layer_surface_v1_set_anchor(layer, ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP |
                                           ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT);
    zwlr_layer_surface_v1_set_margin(layer, 8, 8, 0, 0);
    zwlr_layer_surface_v1_add_listener(layer, &layer_listener, &button);
    wl_surface_commit(button.surface);

    while (!button.closed && wl_display_dispatch(display) >= 0) {}
    status = 0;
done:
    wl_display_disconnect(display);
    return status;
}
