#define _GNU_SOURCE
#include <errno.h>
#include <math.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

static uint32_t be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) |
           ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static uint16_t be16(const uint8_t *p) {
    return (uint16_t)(((uint16_t)p[0] << 8) | (uint16_t)p[1]);
}

typedef struct {
    uint16_t *r;
    uint16_t *g;
    uint16_t *b;
    size_t n;
} Vcgt;

static int load_vcgt(const char *path, Vcgt *out) {
    FILE *f = fopen(path, "rb");
    if (!f) {
        fprintf(stderr, "vcgt_apply: failed to open %s: %s\n", path, strerror(errno));
        return -1;
    }
    if (fseek(f, 0, SEEK_END) != 0) {
        fclose(f);
        return -1;
    }
    long sz = ftell(f);
    if (sz < 132 || fseek(f, 0, SEEK_SET) != 0) {
        fclose(f);
        return -1;
    }
    uint8_t *data = malloc((size_t)sz);
    if (!data) {
        fclose(f);
        return -1;
    }
    if (fread(data, 1, (size_t)sz, f) != (size_t)sz) {
        free(data);
        fclose(f);
        return -1;
    }
    fclose(f);

    if (memcmp(data + 36, "acsp", 4) != 0) {
        fprintf(stderr, "vcgt_apply: not a valid ICC profile: %s\n", path);
        free(data);
        return -1;
    }

    uint32_t tag_count = be32(data + 128);
    uint32_t vcgt_off = 0, vcgt_size = 0;
    for (uint32_t i = 0; i < tag_count; i++) {
        size_t base = 132 + (size_t)i * 12;
        if (base + 12 > (size_t)sz) break;
        if (memcmp(data + base, "vcgt", 4) == 0) {
            vcgt_off = be32(data + base + 4);
            vcgt_size = be32(data + base + 8);
            break;
        }
    }
    if (vcgt_off == 0 || vcgt_off + 18 > (size_t)sz || vcgt_size < 18) {
        fprintf(stderr, "vcgt_apply: no vcgt tag found in %s\n", path);
        free(data);
        return -1;
    }
    uint32_t gtype = be32(data + vcgt_off + 8);
    if (gtype != 0) {
        fprintf(stderr, "vcgt_apply: unsupported vcgt type %u\n", gtype);
        free(data);
        return -1;
    }
    uint16_t ch = be16(data + vcgt_off + 12);
    uint16_t entries = be16(data + vcgt_off + 14);
    uint16_t esize = be16(data + vcgt_off + 16);
    if (ch != 3 || entries < 2 || (esize != 1 && esize != 2)) {
        fprintf(stderr, "vcgt_apply: unsupported vcgt format (ch=%u n=%u size=%u)\n",
                ch, entries, esize);
        free(data);
        return -1;
    }
    size_t needed = (size_t)vcgt_off + 18 + (size_t)3 * entries * esize;
    if (needed > (size_t)sz) {
        fprintf(stderr, "vcgt_apply: truncated vcgt tag\n");
        free(data);
        return -1;
    }

    out->r = calloc(entries, sizeof(uint16_t));
    out->g = calloc(entries, sizeof(uint16_t));
    out->b = calloc(entries, sizeof(uint16_t));
    out->n = entries;
    if (!out->r || !out->g || !out->b) {
        free(out->r);
        free(out->g);
        free(out->b);
        free(data);
        return -1;
    }

    const uint8_t *p = data + vcgt_off + 18;
    size_t step = (size_t)entries * esize;
    for (uint16_t i = 0; i < entries; i++) {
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

static double g_contrast = 1.0;
static double g_gamma = 1.0;

static uint16_t sample_ch(const uint16_t *src, size_t src_n, uint32_t idx, uint32_t dst_n) {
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
    if (g_gamma != 1.0 || g_contrast != 1.0) {
        double v = val / 65535.0;
        if (g_gamma != 1.0 && v > 0.0) {
            v = pow(v, 1.0 / g_gamma);
        }
        if (g_contrast != 1.0) {
            v = (v - 0.5) * g_contrast + 0.5;
        }
        if (v < 0.0) v = 0.0;
        if (v > 1.0) v = 1.0;
        val = v * 65535.0;
    }
    if (val < 0.0) val = 0.0;
    if (val > 65535.0) val = 65535.0;
    return (uint16_t)(val + 0.5);
}

static int wl_send_msg(int sock, uint32_t obj_id, uint16_t opcode,
                       const void *payload, uint16_t payload_len, int fd) {
    uint8_t msg[512];
    uint16_t total = (uint16_t)(8 + payload_len);
    if (total > sizeof(msg)) return -1;
    uint32_t hdr[2] = { obj_id, ((uint32_t)total << 16) | opcode };
    memcpy(msg, hdr, 8);
    if (payload_len > 0 && payload) memcpy(msg + 8, payload, payload_len);

    if (fd >= 0) {
        struct iovec iov = { .iov_base = msg, .iov_len = total };
        union {
            char buf[CMSG_SPACE(sizeof(int))];
            struct cmsghdr align;
        } ctrl;
        memset(&ctrl, 0, sizeof(ctrl));
        struct msghdr mh = {
            .msg_iov = &iov,
            .msg_iovlen = 1,
            .msg_control = ctrl.buf,
            .msg_controllen = sizeof(ctrl.buf),
        };
        struct cmsghdr *cm = CMSG_FIRSTHDR(&mh);
        cm->cmsg_level = SOL_SOCKET;
        cm->cmsg_type = SCM_RIGHTS;
        cm->cmsg_len = CMSG_LEN(sizeof(int));
        memcpy(CMSG_DATA(cm), &fd, sizeof(int));
        return (sendmsg(sock, &mh, 0) < 0) ? -1 : 0;
    }
    return (send(sock, msg, total, 0) < 0) ? -1 : 0;
}

static uint16_t wl_put_str(uint8_t *dst, const char *s) {
    uint32_t len = (uint32_t)strlen(s) + 1;
    uint32_t pad = (4 - (len % 4)) % 4;
    memcpy(dst, &len, 4);
    memcpy(dst + 4, s, len);
    if (pad) memset(dst + 4 + len, 0, pad);
    return (uint16_t)(4 + len + pad);
}

static int sock_fd = -1;
static void handle_sig(int sig) {
    (void)sig;
    if (sock_fd >= 0) close(sock_fd);
    _exit(0);
}

typedef struct {
    uint32_t name;
    uint32_t ver;
} WlGlobal;

static int apply_gamma(int sock, uint32_t gc_id, const Vcgt *vcgt, uint32_t size) {
    if (size < 2) return 0;
    size_t bytes = (size_t)3 * size * sizeof(uint16_t);
    uint16_t *table = malloc(bytes);
    if (!table) return -1;
    for (uint32_t i = 0; i < size; i++) {
        table[i] = sample_ch(vcgt->r, vcgt->n, i, size);
        table[size + i] = sample_ch(vcgt->g, vcgt->n, i, size);
        table[2 * size + i] = sample_ch(vcgt->b, vcgt->n, i, size);
    }
    int fd = memfd_create("vcgt-lut", 0);
    if (fd < 0) {
        free(table);
        return -1;
    }
    size_t written = 0;
    while (written < bytes) {
        ssize_t w = write(fd, (const uint8_t *)table + written, bytes - written);
        if (w <= 0) {
            close(fd);
            free(table);
            return -1;
        }
        written += (size_t)w;
    }
    free(table);
    lseek(fd, 0, SEEK_SET);
    int rc = wl_send_msg(sock, gc_id, 0, NULL, 0, fd);
    close(fd);
    return rc;
}

int main(int argc, char **argv) {
    const char *profile_path = NULL;
    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--contrast") == 0 && i + 1 < argc) {
            g_contrast = strtod(argv[++i], NULL);
            if (g_contrast <= 0.0) {
                fprintf(stderr, "vcgt_apply: --contrast must be > 0\n");
                return 1;
            }
        } else if (strcmp(argv[i], "--gamma") == 0 && i + 1 < argc) {
            g_gamma = strtod(argv[++i], NULL);
            if (g_gamma <= 0.0) {
                fprintf(stderr, "vcgt_apply: --gamma must be > 0\n");
                return 1;
            }
        } else if (!profile_path) {
            profile_path = argv[i];
        } else {
            fprintf(stderr, "Usage: %s <profile.icm> [--contrast <float>] [--gamma <float>]\n", argv[0]);
            return 1;
        }
    }
    if (!profile_path) {
        fprintf(stderr, "Usage: %s <profile.icm> [--contrast <float>] [--gamma <float>]\n", argv[0]);
        return 1;
    }
    Vcgt vcgt = {0};
    if (load_vcgt(profile_path, &vcgt) != 0) return 1;

    const char *xdg = getenv("XDG_RUNTIME_DIR");
    const char *disp = getenv("WAYLAND_DISPLAY");
    if (!xdg || !disp) {
        fprintf(stderr, "vcgt_apply: XDG_RUNTIME_DIR or WAYLAND_DISPLAY not set\n");
        return 1;
    }

    struct sockaddr_un addr;
    memset(&addr, 0, sizeof(addr));
    addr.sun_family = AF_UNIX;
    if (snprintf(addr.sun_path, sizeof(addr.sun_path), "%s/%s", xdg, disp) >= (int)sizeof(addr.sun_path)) {
        fprintf(stderr, "vcgt_apply: socket path too long\n");
        return 1;
    }

    sock_fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (sock_fd < 0 || connect(sock_fd, (struct sockaddr *)&addr, sizeof(addr)) != 0) {
        fprintf(stderr, "vcgt_apply: failed to connect to Wayland socket: %s\n", strerror(errno));
        return 1;
    }

    signal(SIGTERM, handle_sig);
    signal(SIGINT, handle_sig);

    uint32_t next_id = 2;
    uint32_t registry_id = next_id++;
    uint32_t sync_id = next_id++;
    wl_send_msg(sock_fd, 1, 1, &registry_id, 4, -1); /* get_registry */
    wl_send_msg(sock_fd, 1, 0, &sync_id, 4, -1);     /* sync */

    WlGlobal outputs[32];
    size_t n_outputs = 0;
    WlGlobal gamma_mgr = {0, 0};
    uint32_t gamma_objs[32];
    size_t n_gamma = 0;

    uint8_t buf[16384];
    size_t buf_len = 0;

    for (;;) {
        ssize_t n = recv(sock_fd, buf + buf_len, sizeof(buf) - buf_len, 0);
        if (n <= 0) break;
        buf_len += (size_t)n;

        size_t off = 0;
        while (buf_len - off >= 8) {
            uint32_t obj_id, size_op;
            memcpy(&obj_id, buf + off, 4);
            memcpy(&size_op, buf + off + 4, 4);
            uint16_t msg_size = (uint16_t)(size_op >> 16);
            uint16_t opcode = (uint16_t)(size_op & 0xFFFF);
            if (msg_size < 8 || buf_len - off < msg_size) break;
            const uint8_t *body = buf + off + 8;

            if (obj_id == 1 && opcode == 0) {
                uint32_t target, code, slen;
                memcpy(&target, body, 4);
                memcpy(&code, body + 4, 4);
                memcpy(&slen, body + 8, 4);
                fprintf(stderr, "vcgt_apply: Wayland error obj=%u code=%u msg=%.*s\n",
                        target, code, (int)(slen > 0 ? slen - 1 : 0), (const char *)(body + 12));
                return 1;
            } else if (obj_id == registry_id && opcode == 0) {
                uint32_t name, slen, ver;
                memcpy(&name, body, 4);
                memcpy(&slen, body + 4, 4);
                const char *iface = (const char *)(body + 8);
                uint32_t pad = (4 - (slen % 4)) % 4;
                memcpy(&ver, body + 8 + slen + pad, 4);
                if (strcmp(iface, "wl_output") == 0 && n_outputs < 32) {
                    outputs[n_outputs].name = name;
                    outputs[n_outputs].ver = ver < 4 ? ver : 4;
                    n_outputs++;
                } else if (strcmp(iface, "zwlr_gamma_control_manager_v1") == 0) {
                    gamma_mgr.name = name;
                    gamma_mgr.ver = 1;
                }
            } else if (obj_id == sync_id && opcode == 0) {
                if (gamma_mgr.name == 0) {
                    fprintf(stderr, "vcgt_apply: zwlr_gamma_control_manager_v1 not supported\n");
                    return 1;
                }
                uint8_t p[256];
                uint32_t mgr_id = next_id++;
                uint16_t len = 0;
                memcpy(p + len, &gamma_mgr.name, 4); len += 4;
                len += wl_put_str(p + len, "zwlr_gamma_control_manager_v1");
                memcpy(p + len, &gamma_mgr.ver, 4); len += 4;
                memcpy(p + len, &mgr_id, 4); len += 4;
                wl_send_msg(sock_fd, registry_id, 0, p, len, -1);

                for (size_t i = 0; i < n_outputs; i++) {
                    uint32_t out_id = next_id++;
                    len = 0;
                    memcpy(p + len, &outputs[i].name, 4); len += 4;
                    len += wl_put_str(p + len, "wl_output");
                    memcpy(p + len, &outputs[i].ver, 4); len += 4;
                    memcpy(p + len, &out_id, 4); len += 4;
                    wl_send_msg(sock_fd, registry_id, 0, p, len, -1);

                    uint32_t gc_id = next_id++;
                    uint32_t args[2] = { gc_id, out_id };
                    wl_send_msg(sock_fd, mgr_id, 0, args, 8, -1);
                    if (n_gamma < 32) gamma_objs[n_gamma++] = gc_id;
                }
            } else {
                for (size_t i = 0; i < n_gamma; i++) {
                    if (obj_id == gamma_objs[i]) {
                        if (opcode == 0) { /* gamma_size */
                            uint32_t gsize;
                            memcpy(&gsize, body, 4);
                            if (apply_gamma(sock_fd, obj_id, &vcgt, gsize) != 0) {
                                fprintf(stderr, "vcgt_apply: failed to apply gamma table\n");
                            }
                        } else if (opcode == 1) { /* failed */
                            fprintf(stderr, "vcgt_apply: gamma_control failed on obj %u\n", obj_id);
                        }
                        break;
                    }
                }
            }
            off += msg_size;
        }

        if (off > 0) {
            memmove(buf, buf + off, buf_len - off);
            buf_len -= off;
        }
    }

    free(vcgt.r);
    free(vcgt.g);
    free(vcgt.b);
    close(sock_fd);
    return 0;
}
