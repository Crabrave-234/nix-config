#define _GNU_SOURCE
#include <errno.h>
#include <math.h>
#include <poll.h>
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

#include <wayland-client.h>
#include "wlr-layer-shell-unstable-v1-client-protocol.h"

/* Minimal inline zwlr_gamma_control_v1 protocol definitions (zero extra generated files). */
struct zwlr_gamma_control_manager_v1;
struct zwlr_gamma_control_v1;

struct zwlr_gamma_control_v1_listener {
    void (*gamma_size)(void *data, struct zwlr_gamma_control_v1 *gc, uint32_t size);
    void (*failed)(void *data, struct zwlr_gamma_control_v1 *gc);
};

extern const struct wl_interface zwlr_gamma_control_v1_interface;

static const struct wl_interface *gamma_control_types[] = {
    NULL,
    &zwlr_gamma_control_v1_interface,
    &wl_output_interface,
};

static const struct wl_message gamma_mgr_requests[] = {
    { "get_gamma_control", "no", gamma_control_types + 1 },
    { "destroy", "", gamma_control_types + 0 },
};

static const struct wl_interface zwlr_gamma_control_manager_v1_interface = {
    "zwlr_gamma_control_manager_v1", 1,
    2, gamma_mgr_requests,
    0, NULL,
};

static const struct wl_message gamma_ctl_requests[] = {
    { "set_gamma", "h", gamma_control_types + 0 },
    { "destroy", "", gamma_control_types + 0 },
};

static const struct wl_message gamma_ctl_events[] = {
    { "gamma_size", "u", gamma_control_types + 0 },
    { "failed", "", gamma_control_types + 0 },
};

const struct wl_interface zwlr_gamma_control_v1_interface = {
    "zwlr_gamma_control_v1", 1,
    2, gamma_ctl_requests,
    2, gamma_ctl_events,
};

static struct zwlr_gamma_control_v1 *gamma_mgr_get_control(
    struct zwlr_gamma_control_manager_v1 *mgr, struct wl_output *output) {
    return (struct zwlr_gamma_control_v1 *)wl_proxy_marshal_flags(
        (struct wl_proxy *)mgr, 0, &zwlr_gamma_control_v1_interface,
        wl_proxy_get_version((struct wl_proxy *)mgr), 0, NULL, output);
}

static void gamma_mgr_destroy(struct zwlr_gamma_control_manager_v1 *mgr) {
    wl_proxy_marshal_flags((struct wl_proxy *)mgr, 1, NULL,
                           wl_proxy_get_version((struct wl_proxy *)mgr),
                           WL_MARSHAL_FLAG_DESTROY);
}

static void gamma_ctl_set_gamma(struct zwlr_gamma_control_v1 *gc, int32_t fd) {
    wl_proxy_marshal_flags((struct wl_proxy *)gc, 0, NULL,
                           wl_proxy_get_version((struct wl_proxy *)gc), 0, fd);
}

static void gamma_ctl_destroy(struct zwlr_gamma_control_v1 *gc) {
    wl_proxy_marshal_flags((struct wl_proxy *)gc, 1, NULL,
                           wl_proxy_get_version((struct wl_proxy *)gc),
                           WL_MARSHAL_FLAG_DESTROY);
}

typedef struct {
    uint16_t *r;
    uint16_t *g;
    uint16_t *b;
    size_t n;
} Vcgt;

/* Fixed corner curve radius (px). */
enum {
    CORNER_RADIUS = 14,
    CORNER_STRIDE = CORNER_RADIUS * 4,
    CORNER_BYTES  = CORNER_STRIDE * CORNER_RADIUS,
    /* 4 corner buffers + 1 shared transparent buffer (for instant fullscreen hide). */
    TOTAL_SHM_BYTES = CORNER_BYTES * 5,
    MAX_OUTPUTS = 8,
};

enum CornerPos {
    TOP_LEFT = 0,
    TOP_RIGHT = 1,
    BOTTOM_LEFT = 2,
    BOTTOM_RIGHT = 3,
};

typedef struct Output Output;

typedef struct {
    Output *owner;
    struct wl_surface *surface;
    struct zwlr_layer_surface_v1 *layer_surface;
    struct wl_buffer *buffer;
    bool configured;
    bool visible;
} Corner;

struct Output {
    bool active;
    bool is_fullscreen;
    uint32_t id;
    char name[32];
    struct wl_output *output;
    struct zwlr_gamma_control_v1 *gamma_ctl;
    int width;
    int height;
    int scale;
    struct wl_buffer *empty_buf;
    Corner corners[4];
};

typedef struct {
    uint8_t r, g, b, a;
    Vcgt vcgt;
    bool has_vcgt;
    double contrast;
    double gamma;

    struct wl_display *display;
    struct wl_registry *registry;
    struct wl_compositor *compositor;
    struct wl_shm *shm;
    struct zwlr_layer_shell_v1 *layer_shell;
    struct zwlr_gamma_control_manager_v1 *gamma_mgr;
    Output outputs[MAX_OUTPUTS];

    int niri_ev_fd;
    int niri_cmd_fd;
} App;

static volatile sig_atomic_t g_running = 1;

static void handle_sig(int sig) {
    (void)sig;
    g_running = 0;
}

static uint32_t be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static uint16_t be16(const uint8_t *p) {
    return (uint16_t)(((uint16_t)p[0] << 8) | (uint16_t)p[1]);
}

static void free_vcgt(Vcgt *v) {
    free(v->r);
    free(v->g);
    free(v->b);
    memset(v, 0, sizeof(*v));
}

static int load_vcgt(const char *path, Vcgt *out) {
    FILE *f = fopen(path, "rb");
    if (!f) {
        fprintf(stderr, "niri-display-tweaks: failed to open ICC %s: %s\n", path, strerror(errno));
        return -1;
    }
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return -1; }
    long sz = ftell(f);
    if (sz < 132 || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return -1; }

    uint8_t *data = malloc((size_t)sz);
    if (!data) { fclose(f); return -1; }
    if (fread(data, 1, (size_t)sz, f) != (size_t)sz) {
        free(data);
        fclose(f);
        return -1;
    }
    fclose(f);

    if (memcmp(data + 36, "acsp", 4) != 0) {
        fprintf(stderr, "niri-display-tweaks: not a valid ICC profile: %s\n", path);
        free(data);
        return -1;
    }

    uint32_t tag_count = be32(data + 128);
    uint32_t vcgt_off = 0, vcgt_size = 0;
    for (uint32_t i = 0; i < tag_count; ++i) {
        size_t base = 132 + (size_t)i * 12;
        if (base + 12 > (size_t)sz) break;
        if (memcmp(data + base, "vcgt", 4) == 0) {
            vcgt_off = be32(data + base + 4);
            vcgt_size = be32(data + base + 8);
            break;
        }
    }
    if (vcgt_off == 0 || vcgt_off + 18 > (size_t)sz || vcgt_size < 18) {
        fprintf(stderr, "niri-display-tweaks: no vcgt tag found in %s\n", path);
        free(data);
        return -1;
    }
    uint32_t gtype = be32(data + vcgt_off + 8);
    uint16_t ch = be16(data + vcgt_off + 12);
    uint16_t entries = be16(data + vcgt_off + 14);
    uint16_t esize = be16(data + vcgt_off + 16);
    if (gtype != 0 || ch != 3 || entries < 2 || (esize != 1 && esize != 2)) {
        fprintf(stderr, "niri-display-tweaks: unsupported vcgt format\n");
        free(data);
        return -1;
    }
    if ((size_t)vcgt_off + 18 + (size_t)3 * entries * esize > (size_t)sz) {
        fprintf(stderr, "niri-display-tweaks: truncated vcgt tag\n");
        free(data);
        return -1;
    }

    out->r = calloc(entries, sizeof(uint16_t));
    out->g = calloc(entries, sizeof(uint16_t));
    out->b = calloc(entries, sizeof(uint16_t));
    out->n = entries;
    if (!out->r || !out->g || !out->b) {
        free_vcgt(out);
        free(data);
        return -1;
    }

    const uint8_t *p = data + vcgt_off + 18;
    size_t step = (size_t)entries * esize;
    for (uint16_t i = 0; i < entries; ++i) {
        if (esize == 1) {
            out->r[i] = (uint16_t)(p[i] * 257);
            out->g[i] = (uint16_t)(p[step + i] * 257);
            out->b[i] = (uint16_t)(p[2 * step + i] * 257);
        } else {
            out->r[i] = be16(p + i * 2);
            out->g[i] = be16(p + step + i * 2);
            out->b[i] = be16(p + 2 * step + i * 2);
        }
    }
    free(data);
    return 0;
}

static uint16_t sample_ch(const uint16_t *src, size_t src_n, uint32_t idx, uint32_t dst_n,
                          double contrast, double gamma) {
    double val;
    if (dst_n == src_n) {
        val = (double)src[idx];
    } else {
        double pos = (double)idx * (double)(src_n - 1) / (double)(dst_n - 1);
        size_t lo = (size_t)pos;
        size_t hi = (lo + 1 < src_n) ? lo + 1 : src_n - 1;
        double frac = pos - (double)lo;
        val = (double)src[lo] * (1.0 - frac) + (double)src[hi] * frac;
    }
    if (gamma != 1.0 || contrast != 1.0) {
        double v = val / 65535.0;
        if (gamma != 1.0 && v > 0.0) v = pow(v, 1.0 / gamma);
        if (contrast != 1.0) v = (v - 0.5) * contrast + 0.5;
        if (v < 0.0) v = 0.0;
        if (v > 1.0) v = 1.0;
        val = v * 65535.0;
    }
    if (val < 0.0) val = 0.0;
    if (val > 65535.0) val = 65535.0;
    return (uint16_t)(val + 0.5);
}

static void on_gamma_size(void *data, struct zwlr_gamma_control_v1 *gc, uint32_t size) {
    App *app = (App *)data;
    if (!app->has_vcgt || size < 2) return;

    size_t bytes = (size_t)3 * size * sizeof(uint16_t);
    uint16_t *table = malloc(bytes);
    if (!table) return;
    for (uint32_t i = 0; i < size; ++i) {
        table[i] = sample_ch(app->vcgt.r, app->vcgt.n, i, size, app->contrast, app->gamma);
        table[size + i] = sample_ch(app->vcgt.g, app->vcgt.n, i, size, app->contrast, app->gamma);
        table[2 * size + i] = sample_ch(app->vcgt.b, app->vcgt.n, i, size, app->contrast, app->gamma);
    }

    int fd = memfd_create("vcgt-lut", MFD_CLOEXEC);
    if (fd < 0) {
        free(table);
        return;
    }
    size_t written = 0;
    bool ok = true;
    while (written < bytes) {
        ssize_t w = write(fd, (const uint8_t *)table + written, bytes - written);
        if (w <= 0) { ok = false; break; }
        written += (size_t)w;
    }
    free(table);
    if (ok) {
        lseek(fd, 0, SEEK_SET);
        gamma_ctl_set_gamma(gc, fd);
    }
    close(fd);
}

static void on_gamma_failed(void *data, struct zwlr_gamma_control_v1 *gc) {
    (void)data;
    (void)gc;
    fprintf(stderr, "niri-display-tweaks: gamma_control failed\n");
}

static const struct zwlr_gamma_control_v1_listener gamma_ctl_listener = {
    .gamma_size = on_gamma_size,
    .failed = on_gamma_failed,
};

/* Pure integer 4x4 supersampled quarter-circle mask (zero libm, zero Cairo). */
static void render_corner(uint32_t *dst, enum CornerPos pos, uint8_t cr, uint8_t cg, uint8_t cb, uint8_t ca) {
    const int64_t r8 = CORNER_RADIUS * 8;
    const int64_t r8_sq = r8 * r8;
    const int64_t cx = (pos == TOP_LEFT || pos == BOTTOM_LEFT) ? r8 : 0;
    const int64_t cy = (pos == TOP_LEFT || pos == TOP_RIGHT) ? r8 : 0;

    for (int y = 0; y < CORNER_RADIUS; ++y) {
        for (int x = 0; x < CORNER_RADIUS; ++x) {
            int hits = 0;
            for (int sy = 0; sy < 4; ++sy) {
                const int64_t py = y * 8 + sy * 2 + 1;
                const int64_t dy = py - cy;
                const int64_t dy2 = dy * dy;
                for (int sx = 0; sx < 4; ++sx) {
                    const int64_t px = x * 8 + sx * 2 + 1;
                    const int64_t dx = px - cx;
                    if (dx * dx + dy2 >= r8_sq) ++hits;
                }
            }
            if (hits == 0) {
                dst[y * CORNER_RADIUS + x] = 0;
            } else {
                const uint32_t ao = (uint32_t)((ca * hits + 8) / 16);
                const uint32_t ro = (uint32_t)((cr * ao + 127) / 255);
                const uint32_t go = (uint32_t)((cg * ao + 127) / 255);
                const uint32_t bo = (uint32_t)((cb * ao + 127) / 255);
                dst[y * CORNER_RADIUS + x] = (ao << 24) | (ro << 16) | (go << 8) | bo;
            }
        }
    }
}

static void corner_commit(Corner *c, Output *out) {
    if (!c->configured || !c->buffer || !out->empty_buf) return;
    wl_surface_attach(c->surface, c->visible ? c->buffer : out->empty_buf, 0, 0);
    wl_surface_damage_buffer(c->surface, 0, 0, CORNER_RADIUS, CORNER_RADIUS);
    wl_surface_commit(c->surface);
}

static void layer_configure(void *data, struct zwlr_layer_surface_v1 *ls, uint32_t serial, uint32_t w, uint32_t h) {
    (void)w;
    (void)h;
    zwlr_layer_surface_v1_ack_configure(ls, serial);
    Corner *c = (Corner *)data;
    c->configured = true;
    if (c->owner) corner_commit(c, c->owner);
}

static void layer_closed(void *data, struct zwlr_layer_surface_v1 *ls) {
    (void)ls;
    Corner *c = (Corner *)data;
    c->visible = false;
}

static const struct zwlr_layer_surface_v1_listener layer_listener = {
    .configure = layer_configure,
    .closed = layer_closed,
};

static void output_geometry(void *d, struct wl_output *o, int32_t x, int32_t y, int32_t pw, int32_t ph,
                            int32_t sp, const char *make, const char *model, int32_t tr) {
    (void)d; (void)o; (void)x; (void)y; (void)pw; (void)ph;
    (void)sp; (void)make; (void)model; (void)tr;
}

static void output_mode(void *d, struct wl_output *o, uint32_t flags, int32_t w, int32_t h, int32_t ref) {
    (void)o; (void)ref;
    if (flags & WL_OUTPUT_MODE_CURRENT) {
        Output *out = (Output *)d;
        out->width = w;
        out->height = h;
    }
}

static void output_done(void *d, struct wl_output *o) { (void)d; (void)o; }

static void output_scale(void *d, struct wl_output *o, int32_t factor) {
    (void)o;
    Output *out = (Output *)d;
    out->scale = factor > 0 ? factor : 1;
}

static void output_name(void *d, struct wl_output *o, const char *name) {
    (void)o;
    Output *out = (Output *)d;
    snprintf(out->name, sizeof(out->name), "%s", name ? name : "");
}

static void output_description(void *d, struct wl_output *o, const char *desc) {
    (void)d; (void)o; (void)desc;
}

static const struct wl_output_listener output_listener = {
    .geometry = output_geometry,
    .mode = output_mode,
    .done = output_done,
    .scale = output_scale,
    .name = output_name,
    .description = output_description,
};

static void init_output_corners(App *app, Output *out) {
    int shm_fd = memfd_create("niri-display-tweaks", MFD_CLOEXEC);
    if (shm_fd < 0) return;
    if (ftruncate(shm_fd, TOTAL_SHM_BYTES) < 0) {
        close(shm_fd);
        return;
    }

    uint32_t *pixels = (uint32_t *)mmap(NULL, TOTAL_SHM_BYTES, PROT_READ | PROT_WRITE, MAP_SHARED, shm_fd, 0);
    if (pixels == MAP_FAILED) {
        close(shm_fd);
        return;
    }

    /* Render all 4 corners once; slot 4 stays zeroed (transparent). */
    for (int i = 0; i < 4; ++i) {
        render_corner(pixels + i * CORNER_RADIUS * CORNER_RADIUS, (enum CornerPos)i, app->r, app->g, app->b, app->a);
    }

    struct wl_shm_pool *pool = wl_shm_create_pool(app->shm, shm_fd, TOTAL_SHM_BYTES);
    out->empty_buf = wl_shm_pool_create_buffer(pool, CORNER_BYTES * 4, CORNER_RADIUS, CORNER_RADIUS,
                                               CORNER_STRIDE, WL_SHM_FORMAT_ARGB8888);

    static const uint32_t kAnchors[4] = {
        ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP | ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT,
        ZWLR_LAYER_SURFACE_V1_ANCHOR_TOP | ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT,
        ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM | ZWLR_LAYER_SURFACE_V1_ANCHOR_LEFT,
        ZWLR_LAYER_SURFACE_V1_ANCHOR_BOTTOM | ZWLR_LAYER_SURFACE_V1_ANCHOR_RIGHT,
    };

    for (int i = 0; i < 4; ++i) {
        Corner *c = &out->corners[i];
        c->owner = out;
        c->visible = !out->is_fullscreen;
        c->buffer = wl_shm_pool_create_buffer(pool, CORNER_BYTES * i, CORNER_RADIUS, CORNER_RADIUS,
                                              CORNER_STRIDE, WL_SHM_FORMAT_ARGB8888);
        c->surface = wl_compositor_create_surface(app->compositor);

        struct wl_region *empty = wl_compositor_create_region(app->compositor);
        wl_surface_set_input_region(c->surface, empty);
        wl_region_destroy(empty);

        c->layer_surface = zwlr_layer_shell_v1_get_layer_surface(
            app->layer_shell, c->surface, out->output, ZWLR_LAYER_SHELL_V1_LAYER_OVERLAY, "niri-display-tweaks");
        zwlr_layer_surface_v1_set_size(c->layer_surface, CORNER_RADIUS, CORNER_RADIUS);
        zwlr_layer_surface_v1_set_anchor(c->layer_surface, kAnchors[i]);
        zwlr_layer_surface_v1_set_exclusive_zone(c->layer_surface, -1);
        zwlr_layer_surface_v1_set_keyboard_interactivity(c->layer_surface, 0);
        zwlr_layer_surface_v1_add_listener(c->layer_surface, &layer_listener, c);
        wl_surface_commit(c->surface);
    }

    /* Buffers remain valid after pool/mapping/fd release. */
    wl_shm_pool_destroy(pool);
    munmap(pixels, TOTAL_SHM_BYTES);
    close(shm_fd);
}

static void destroy_output(Output *out) {
    if (!out->active) return;
    for (int i = 0; i < 4; ++i) {
        Corner *c = &out->corners[i];
        if (c->buffer) wl_buffer_destroy(c->buffer);
        if (c->layer_surface) zwlr_layer_surface_v1_destroy(c->layer_surface);
        if (c->surface) wl_surface_destroy(c->surface);
    }
    if (out->empty_buf) wl_buffer_destroy(out->empty_buf);
    if (out->gamma_ctl) gamma_ctl_destroy(out->gamma_ctl);
    if (out->output) wl_output_destroy(out->output);
    memset(out, 0, sizeof(*out));
}

static void registry_global(void *data, struct wl_registry *reg, uint32_t name, const char *iface, uint32_t ver) {
    (void)ver;
    App *app = (App *)data;
    if (strcmp(iface, wl_compositor_interface.name) == 0) {
        app->compositor = (struct wl_compositor *)wl_registry_bind(reg, name, &wl_compositor_interface, 4);
    } else if (strcmp(iface, wl_shm_interface.name) == 0) {
        app->shm = (struct wl_shm *)wl_registry_bind(reg, name, &wl_shm_interface, 1);
    } else if (strcmp(iface, zwlr_layer_shell_v1_interface.name) == 0) {
        app->layer_shell = (struct zwlr_layer_shell_v1 *)wl_registry_bind(reg, name, &zwlr_layer_shell_v1_interface, 1);
    } else if (strcmp(iface, zwlr_gamma_control_manager_v1_interface.name) == 0) {
        app->gamma_mgr = (struct zwlr_gamma_control_manager_v1 *)wl_registry_bind(
            reg, name, &zwlr_gamma_control_manager_v1_interface, 1);
    } else if (strcmp(iface, wl_output_interface.name) == 0) {
        for (size_t i = 0; i < MAX_OUTPUTS; ++i) {
            if (!app->outputs[i].active) {
                Output *out = &app->outputs[i];
                memset(out, 0, sizeof(*out));
                out->active = true;
                out->scale = 1;
                out->id = name;
                uint32_t bind_ver = ver < 4 ? ver : 4;
                out->output = (struct wl_output *)wl_registry_bind(reg, name, &wl_output_interface, bind_ver);
                wl_output_add_listener(out->output, &output_listener, out);
                break;
            }
        }
    }
}

static void registry_remove(void *data, struct wl_registry *reg, uint32_t name) {
    (void)reg;
    App *app = (App *)data;
    for (size_t i = 0; i < MAX_OUTPUTS; ++i) {
        if (app->outputs[i].active && app->outputs[i].id == name) {
            destroy_output(&app->outputs[i]);
            break;
        }
    }
}

static const struct wl_registry_listener registry_listener = {
    .global = registry_global,
    .global_remove = registry_remove,
};

static int connect_unix(const char *path, bool nonblock) {
    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC | (nonblock ? SOCK_NONBLOCK : 0), 0);
    if (fd < 0) return -1;
    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    if (strlen(path) >= sizeof(addr.sun_path)) {
        close(fd);
        return -1;
    }
    strcpy(addr.sun_path, path);
    if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static bool niri_request(App *app, const char *req, size_t req_len, char *buf, size_t cap) {
    if (app->niri_cmd_fd < 0) return false;
    if (send(app->niri_cmd_fd, req, req_len, MSG_NOSIGNAL) < 0) {
        close(app->niri_cmd_fd);
        app->niri_cmd_fd = -1;
        return false;
    }
    size_t len = 0;
    for (;;) {
        if (len + 1 < cap) {
            ssize_t n = recv(app->niri_cmd_fd, buf + len, cap - 1 - len, 0);
            if (n <= 0) {
                close(app->niri_cmd_fd);
                app->niri_cmd_fd = -1;
                return false;
            }
            len += (size_t)n;
            buf[len] = '\0';
            if (memchr(buf + len - (size_t)n, '\n', (size_t)n)) return true;
        } else {
            char drain[1024];
            ssize_t n = recv(app->niri_cmd_fd, drain, sizeof(drain), 0);
            if (n <= 0) {
                close(app->niri_cmd_fd);
                app->niri_cmd_fd = -1;
                return false;
            }
            if (memchr(drain, '\n', (size_t)n)) return true;
        }
    }
}

/* Advance past a JSON object starting at *p ('{'); returns end '}' or NULL. */
static char *json_obj_end(char *start) {
    int depth = 0;
    bool in_str = false;
    for (char *p = start; *p; ++p) {
        if (in_str) {
            if (*p == '\\' && p[1]) ++p;
            else if (*p == '"') in_str = false;
        } else if (*p == '"') {
            in_str = true;
        } else if (*p == '{') {
            ++depth;
        } else if (*p == '}') {
            if (--depth == 0) return p;
        }
    }
    return NULL;
}

static bool find_window_size(const char *win_json, unsigned long target_id, int *out_w, int *out_h) {
    const char *arr = strstr(win_json, "\"Windows\":[");
    if (!arr) return false;
    const char *p = strchr(arr, '{');
    while (p) {
        char *end = json_obj_end((char *)p);
        if (!end) break;
        char saved = *end;
        *end = '\0';
        const char *idp = strstr(p, "\"id\":");
        unsigned long id = 0;
        if (idp && sscanf(idp, "\"id\":%lu", &id) == 1 && id == target_id) {
            const char *ws = strstr(p, "\"window_size\":[");
            bool ok = (ws && sscanf(ws, "\"window_size\":[%d,%d]", out_w, out_h) == 2);
            *end = saved;
            return ok;
        }
        *end = saved;
        p = strchr(end + 1, '{');
    }
    return false;
}

static void set_output_fullscreen(Output *out, bool fs) {
    if (out->is_fullscreen == fs) return;
    out->is_fullscreen = fs;
    for (int j = 0; j < 4; ++j) {
        Corner *c = &out->corners[j];
        c->visible = !fs;
        corner_commit(c, out);
    }
}

static void query_niri_fullscreen(App *app) {
    static const char ws_req[] = "\"Workspaces\"\n";
    static const char win_req[] = "\"Windows\"\n";
    char ws_buf[8192];
    char win_buf[16384];
    if (!niri_request(app, ws_req, sizeof(ws_req) - 1, ws_buf, sizeof(ws_buf))) return;
    if (!niri_request(app, win_req, sizeof(win_req) - 1, win_buf, sizeof(win_buf))) return;

    bool out_fs[MAX_OUTPUTS] = {false};
    char *arr = strstr(ws_buf, "\"Workspaces\":[");
    if (arr) {
        char *p = strchr(arr, '{');
        while (p) {
            char *end = json_obj_end(p);
            if (!end) break;
            char saved = *end;
            *end = '\0';

            if (strstr(p, "\"is_active\":true")) {
                char out_name[32] = {0};
                const char *op = strstr(p, "\"output\":\"");
                const char *awp = strstr(p, "\"active_window_id\":");
                unsigned long win_id = 0;
                if (op && awp &&
                    sscanf(op, "\"output\":\"%31[^\"]\"", out_name) == 1 &&
                    sscanf(awp, "\"active_window_id\":%lu", &win_id) == 1) {
                    for (size_t i = 0; i < MAX_OUTPUTS; ++i) {
                        Output *out = &app->outputs[i];
                        if (!out->active || strcmp(out->name, out_name) != 0) continue;
                        int w = 0, h = 0;
                        if (find_window_size(win_buf, win_id, &w, &h)) {
                            int scale = out->scale > 0 ? out->scale : 1;
                            int lw = out->width / scale;
                            int lh = out->height / scale;
                            if (lw > 0 && lh > 0 && w >= lw && h >= lh) {
                                out_fs[i] = true;
                            }
                        }
                        break;
                    }
                }
            }

            *end = saved;
            p = strchr(end + 1, '{');
        }
    }

    bool changed = false;
    for (size_t i = 0; i < MAX_OUTPUTS; ++i) {
        if (!app->outputs[i].active) continue;
        if (app->outputs[i].is_fullscreen != out_fs[i]) {
            set_output_fullscreen(&app->outputs[i], out_fs[i]);
            changed = true;
        }
    }
    if (changed) wl_display_flush(app->display);
}

static void parse_hex_color(const char *s, App *app) {
    if (*s == '#') ++s;
    size_t len = strlen(s);
    char *end = NULL;
    unsigned long val = strtoul(s, &end, 16);
    if (end == s) return;
    if (len == 6) {
        app->r = (uint8_t)((val >> 16) & 0xFF);
        app->g = (uint8_t)((val >> 8) & 0xFF);
        app->b = (uint8_t)(val & 0xFF);
        app->a = 255;
    } else if (len == 8) {
        app->a = (uint8_t)((val >> 24) & 0xFF);
        app->r = (uint8_t)((val >> 16) & 0xFF);
        app->g = (uint8_t)((val >> 8) & 0xFF);
        app->b = (uint8_t)(val & 0xFF);
    }
}

int main(int argc, char **argv) {
    App app;
    memset(&app, 0, sizeof(app));
    app.r = 0;
    app.g = 0;
    app.b = 0;
    app.a = 255;
    app.contrast = 1.0;
    app.gamma = 1.0;
    app.niri_ev_fd = -1;
    app.niri_cmd_fd = -1;

    const char *profile_path = NULL;
    for (int i = 1; i < argc; ++i) {
        if (strcmp(argv[i], "--color") == 0 && i + 1 < argc) {
            parse_hex_color(argv[++i], &app);
        } else if (strcmp(argv[i], "--profile") == 0 && i + 1 < argc) {
            profile_path = argv[++i];
        } else if (strcmp(argv[i], "--contrast") == 0 && i + 1 < argc) {
            app.contrast = strtod(argv[++i], NULL);
            if (app.contrast <= 0.0) {
                fprintf(stderr, "niri-display-tweaks: --contrast must be > 0\n");
                return 1;
            }
        } else if (strcmp(argv[i], "--gamma") == 0 && i + 1 < argc) {
            app.gamma = strtod(argv[++i], NULL);
            if (app.gamma <= 0.0) {
                fprintf(stderr, "niri-display-tweaks: --gamma must be > 0\n");
                return 1;
            }
        } else if (strcmp(argv[i], "--help") == 0 || strcmp(argv[i], "-h") == 0) {
            fputs("Usage: niri-display-tweaks [profile.icm] [--contrast <float>] [--gamma <float>] [--color <hex>]\n", stdout);
            return 0;
        } else if (argv[i][0] != '-' && !profile_path) {
            profile_path = argv[i];
        } else {
            fputs("Usage: niri-display-tweaks [profile.icm] [--contrast <float>] [--gamma <float>] [--color <hex>]\n", stderr);
            return 1;
        }
    }

    if (profile_path) {
        if (load_vcgt(profile_path, &app.vcgt) == 0) {
            app.has_vcgt = true;
        }
    }

    signal(SIGINT, handle_sig);
    signal(SIGTERM, handle_sig);

    app.display = wl_display_connect(NULL);
    if (!app.display) {
        free_vcgt(&app.vcgt);
        return 1;
    }

    app.registry = wl_display_get_registry(app.display);
    wl_registry_add_listener(app.registry, &registry_listener, &app);
    wl_display_roundtrip(app.display);

    if (!app.compositor || !app.shm || !app.layer_shell) {
        free_vcgt(&app.vcgt);
        return 1;
    }

    /* Second roundtrip ensures wl_output mode/scale events arrive before Niri fullscreen checks. */
    wl_display_roundtrip(app.display);

    if (app.has_vcgt && !app.gamma_mgr) {
        fprintf(stderr, "niri-display-tweaks: zwlr_gamma_control_manager_v1 not supported\n");
    }

    for (size_t i = 0; i < MAX_OUTPUTS; ++i) {
        if (!app.outputs[i].active) continue;
        init_output_corners(&app, &app.outputs[i]);
        if (app.has_vcgt && app.gamma_mgr) {
            app.outputs[i].gamma_ctl = gamma_mgr_get_control(app.gamma_mgr, app.outputs[i].output);
            wl_proxy_add_listener((struct wl_proxy *)app.outputs[i].gamma_ctl,
                                  (void (**)(void))&gamma_ctl_listener, &app);
        }
    }
    wl_display_roundtrip(app.display);

    /* Free parsed ICC VCGT curves once applied; gamma_ctl proxies keep LUT active server-side. */
    if (app.has_vcgt) {
        free_vcgt(&app.vcgt);
        app.has_vcgt = false;
    }

    const char *niri_sock = getenv("NIRI_SOCKET");
    if (niri_sock && *niri_sock) {
        app.niri_ev_fd = connect_unix(niri_sock, true);
        app.niri_cmd_fd = connect_unix(niri_sock, false);
        if (app.niri_ev_fd >= 0) {
            static const char ev_req[] = "\"EventStream\"\n";
            (void)send(app.niri_ev_fd, ev_req, sizeof(ev_req) - 1, MSG_NOSIGNAL);
        }
        query_niri_fullscreen(&app);
    }

    int wl_fd = wl_display_get_fd(app.display);
    char ev_buf[2048];
    size_t ev_len = 0;

    while (g_running) {
        while (wl_display_prepare_read(app.display) != 0) {
            if (wl_display_dispatch_pending(app.display) < 0) goto done;
        }
        if (wl_display_flush(app.display) < 0 && errno != EAGAIN) {
            wl_display_cancel_read(app.display);
            break;
        }

        struct pollfd fds[2];
        fds[0].fd = wl_fd;
        fds[0].events = POLLIN;
        fds[0].revents = 0;
        int nfds = 1;
        if (app.niri_ev_fd >= 0) {
            fds[1].fd = app.niri_ev_fd;
            fds[1].events = POLLIN;
            fds[1].revents = 0;
            nfds = 2;
        }

        int ret = poll(fds, nfds, -1);
        if (ret < 0) {
            wl_display_cancel_read(app.display);
            if (errno == EINTR) continue;
            break;
        }

        if (fds[0].revents & POLLIN) {
            if (wl_display_read_events(app.display) < 0 ||
                wl_display_dispatch_pending(app.display) < 0) {
                break;
            }
        } else {
            wl_display_cancel_read(app.display);
            if (fds[0].revents & (POLLHUP | POLLERR | POLLNVAL)) break;
        }

        if (nfds > 1) {
            if (fds[1].revents & POLLIN) {
                ssize_t n = recv(app.niri_ev_fd, ev_buf + ev_len, sizeof(ev_buf) - 1 - ev_len, 0);
                if (n > 0) {
                    ev_len += (size_t)n;
                    ev_buf[ev_len] = '\0';
                    char *start = ev_buf;
                    char *nl;
                    bool check = false;
                    while ((nl = strchr(start, '\n')) != NULL) {
                        *nl = '\0';
                        if (strstr(start, "WindowLayoutsChanged") ||
                            strstr(start, "WindowFocusChanged") ||
                            strstr(start, "WindowOpenedOrChanged") ||
                            strstr(start, "WindowClosed") ||
                            strstr(start, "WorkspaceActivated") ||
                            strstr(start, "OutputsChanged")) {
                            check = true;
                        }
                        start = nl + 1;
                    }
                    if (start != ev_buf) {
                        ev_len -= (size_t)(start - ev_buf);
                        memmove(ev_buf, start, ev_len);
                    } else if (ev_len >= sizeof(ev_buf) - 1) {
                        ev_len = 0;
                    }
                    if (check) query_niri_fullscreen(&app);
                } else if (n == 0 || (n < 0 && errno != EAGAIN && errno != EWOULDBLOCK)) {
                    close(app.niri_ev_fd);
                    app.niri_ev_fd = -1;
                }
            } else if (fds[1].revents & (POLLHUP | POLLERR | POLLNVAL)) {
                close(app.niri_ev_fd);
                app.niri_ev_fd = -1;
            }
        }
    }

done:
    for (size_t i = 0; i < MAX_OUTPUTS; ++i) destroy_output(&app.outputs[i]);
    free_vcgt(&app.vcgt);
    if (app.niri_ev_fd >= 0) close(app.niri_ev_fd);
    if (app.niri_cmd_fd >= 0) close(app.niri_cmd_fd);
    if (app.gamma_mgr) gamma_mgr_destroy(app.gamma_mgr);
    if (app.layer_shell) zwlr_layer_shell_v1_destroy(app.layer_shell);
    if (app.shm) wl_shm_destroy(app.shm);
    if (app.compositor) wl_compositor_destroy(app.compositor);
    if (app.registry) wl_registry_destroy(app.registry);
    wl_display_flush(app.display);
    wl_display_disconnect(app.display);
    return 0;
}
