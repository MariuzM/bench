// ---------------------------------------------------------------------------
// Benchmark suite. One process runs exactly one benchmark, selected by argv[1],
// so the build script can measure each one's wall-time and peak memory in
// isolation. Every benchmark prints a single "checksum <n>" line; all language
// builds must agree on it, which proves they did the same work.
// ---------------------------------------------------------------------------

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>

static uint64_t fib(uint64_t n) {
    if (n < 2) return n;
    return fib(n - 1) + fib(n - 2);
}

static void bench_fib(void) {
    uint64_t total = 0;
    for (uint64_t n = 30; n <= 42; n++) {
        total += fib(n);
    }
    printf("checksum %llu\n", (unsigned long long)total);
}

static void bench_mandelbrot(void) {
    const size_t W = 1200;
    const size_t H = 1200;
    const uint64_t MAX_IT = 1000;
    uint64_t sum = 0;
    for (size_t py = 0; py < H; py++) {
        double y0 = ((double)py / (double)H) * 4.0 - 2.0;
        for (size_t px = 0; px < W; px++) {
            double x0 = ((double)px / (double)W) * 4.0 - 2.5;
            double x = 0.0, y = 0.0;
            uint64_t it = 0;
            while (x * x + y * y <= 4.0 && it < MAX_IT) {
                double xt = x * x - y * y + x0;
                y = 2.0 * x * y + y0;
                x = xt;
                it += 1;
            }
            sum += it;
        }
    }
    printf("checksum %llu\n", (unsigned long long)sum);
}

static void bench_matmul(void) {
    const size_t N = 1024;
    int32_t *a = malloc(N * N * sizeof(int32_t));
    int32_t *b = malloc(N * N * sizeof(int32_t));
    int32_t *c = malloc(N * N * sizeof(int32_t));

    for (size_t i = 0; i < N; i++) {
        for (size_t j = 0; j < N; j++) {
            a[i * N + j] = (int32_t)((i * j) % 7) - 3;
            b[i * N + j] = (int32_t)((i + j) % 5) - 2;
            c[i * N + j] = 0;
        }
    }

    for (size_t i = 0; i < N; i++) {
        for (size_t k = 0; k < N; k++) {
            int32_t aik = a[i * N + k];
            for (size_t j = 0; j < N; j++) {
                c[i * N + j] += aik * b[k * N + j];
            }
        }
    }

    int64_t sum = 0;
    for (size_t i = 0; i < N * N; i++) sum += c[i];
    printf("checksum %lld\n", (long long)sum);

    free(a);
    free(b);
    free(c);
}

static void bench_sieve(void) {
    const size_t N = 50000000;
    uint8_t *sieve = malloc(N);
    memset(sieve, 1, N);
    sieve[0] = sieve[1] = 0;

    for (size_t i = 2; i * i < N; i++)
        if (sieve[i] == 1)
            for (size_t j = i * i; j < N; j += i) sieve[j] = 0;

    uint64_t count = 0;
    for (size_t i = 0; i < N; i++) count += sieve[i];
    printf("checksum %llu\n", (unsigned long long)count);

    free(sieve);
}

static void quicksort(uint64_t *arr, int64_t lo, int64_t hi) {
    if (lo >= hi) return;
    uint64_t pivot = arr[(lo + hi) / 2];
    int64_t i = lo, j = hi;
    while (i <= j) {
        while (arr[i] < pivot) i += 1;
        while (arr[j] > pivot) j -= 1;
        if (i <= j) {
            uint64_t tmp = arr[i];
            arr[i] = arr[j];
            arr[j] = tmp;
            i += 1;
            j -= 1;
        }
    }
    quicksort(arr, lo, j);
    quicksort(arr, i, hi);
}

static void bench_sort(void) {
    const size_t N = 3000000;
    uint64_t *arr = malloc(N * sizeof(uint64_t));

    uint64_t state = 88172645463325252ULL;
    for (size_t i = 0; i < N; i++) {
        state = state * 6364136223846793005ULL + 1442695040888963407ULL;
        arr[i] = state & 0x7FFFFFFFFFFFFFFFULL;
    }

    quicksort(arr, 0, (int64_t)N - 1);

    uint64_t cs = 0;
    for (size_t i = 0; i < N; i++) {
        cs = cs * 1000003ULL + arr[i];
    }
    printf("checksum %llu\n", (unsigned long long)cs);

    free(arr);
}

// --- software 3D rasterizer -------------------------------------------------
// Renders a spinning, Gouraud-shaded UV sphere into an in-memory framebuffer
// with a z-buffer, for a fixed number of frames. Uses only +,-,*,/ and a
// hand-rolled polynomial sin/cos (libm's differ per language) so every
// language produces a bit-identical checksum. FPS = RASTER_FRAMES / wall_time.

#define RASTER_W 640
#define RASTER_H 480
#define RASTER_RINGS 24
#define RASTER_SECTORS 24
#define RASTER_FRAMES 240
#define RASTER_NV ((RASTER_RINGS + 1) * (RASTER_SECTORS + 1))

static double r_floor(double y) {
    double f = (double)(int64_t)y;
    return f > y ? f - 1.0 : f;
}

static double r_sin(double x) {
    const double TWO_PI = 6.283185307179586;
    double k = r_floor(x / TWO_PI + 0.5);
    x = x - k * TWO_PI;
    double x2 = x * x;
    double p = -1.0 / 1307674368000.0;
    p = 1.0 / 6227020800.0 + x2 * p;
    p = -1.0 / 39916800.0 + x2 * p;
    p = 1.0 / 362880.0 + x2 * p;
    p = -1.0 / 5040.0 + x2 * p;
    p = 1.0 / 120.0 + x2 * p;
    p = -1.0 / 6.0 + x2 * p;
    p = 1.0 + x2 * p;
    return x * p;
}

static double r_cos(double x) {
    const double HALF_PI = 1.5707963267948966;
    return r_sin(x + HALF_PI);
}

static double edge(double ax, double ay, double bx, double by, double cx, double cy) {
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
}

static void bench_raster(void) {
    const double FOCAL = 500.0;
    const double CAM_DIST = 3.0;

    static double bx[RASTER_NV], by[RASTER_NV], bz[RASTER_NV];
    int nv = 0;
    for (int i = 0; i <= RASTER_RINGS; i++) {
        double theta = 3.141592653589793 * ((double)i / (double)RASTER_RINGS);
        double st = r_sin(theta);
        double ct = r_cos(theta);
        for (int j = 0; j <= RASTER_SECTORS; j++) {
            double phi = 6.283185307179586 * ((double)j / (double)RASTER_SECTORS);
            double sp = r_sin(phi);
            double cp = r_cos(phi);
            bx[nv] = st * cp;
            by[nv] = ct;
            bz[nv] = st * sp;
            nv += 1;
        }
    }

    static double sx[RASTER_NV], sy[RASTER_NV], sz[RASTER_NV], si[RASTER_NV];

    unsigned char *color = malloc(RASTER_W * RASTER_H);
    double *zbuf = malloc(RASTER_W * RASTER_H * sizeof(double));

    uint64_t checksum = 0;

    for (int f = 0; f < RASTER_FRAMES; f++) {
        double ang = (double)f * 0.0125;
        double cy = r_cos(ang);
        double syr = r_sin(ang);
        double ax = ang * 0.5;
        double cx = r_cos(ax);
        double sxr = r_sin(ax);

        for (int v = 0; v < nv; v++) {
            double px0 = bx[v], py0 = by[v], pz0 = bz[v];
            double rx = px0 * cy + pz0 * syr;
            double rz = -px0 * syr + pz0 * cy;
            double ry = py0;
            double ry2 = ry * cx - rz * sxr;
            double rz2 = ry * sxr + rz * cx;
            double inten = -rz2;
            if (inten < 0.0) inten = 0.0;
            double zc = rz2 + CAM_DIST;
            double invz = 1.0 / zc;
            sx[v] = rx * invz * FOCAL + (double)RASTER_W * 0.5;
            sy[v] = ry2 * invz * FOCAL + (double)RASTER_H * 0.5;
            sz[v] = zc;
            si[v] = inten;
        }

        for (int i = 0; i < RASTER_W * RASTER_H; i++) { color[i] = 0; zbuf[i] = 1.0e30; }

        for (int ri = 0; ri < RASTER_RINGS; ri++) {
            for (int sj = 0; sj < RASTER_SECTORS; sj++) {
                int a = ri * (RASTER_SECTORS + 1) + sj;
                int b = a + (RASTER_SECTORS + 1);
                int tris[2][3] = {{a, b, a + 1}, {a + 1, b, b + 1}};
                for (int t = 0; t < 2; t++) {
                    int i0 = tris[t][0], i1 = tris[t][1], i2 = tris[t][2];
                    double area = edge(sx[i0], sy[i0], sx[i1], sy[i1], sx[i2], sy[i2]);
                    if (area <= 0.0) continue;
                    double mnx = sx[i0];
                    if (sx[i1] < mnx) mnx = sx[i1];
                    if (sx[i2] < mnx) mnx = sx[i2];
                    double mxx = sx[i0];
                    if (sx[i1] > mxx) mxx = sx[i1];
                    if (sx[i2] > mxx) mxx = sx[i2];
                    double mny = sy[i0];
                    if (sy[i1] < mny) mny = sy[i1];
                    if (sy[i2] < mny) mny = sy[i2];
                    double mxy = sy[i0];
                    if (sy[i1] > mxy) mxy = sy[i1];
                    if (sy[i2] > mxy) mxy = sy[i2];
                    if (mnx < 0.0) mnx = 0.0;
                    if (mxx > (double)(RASTER_W - 1)) mxx = (double)(RASTER_W - 1);
                    if (mny < 0.0) mny = 0.0;
                    if (mxy > (double)(RASTER_H - 1)) mxy = (double)(RASTER_H - 1);
                    int x0 = (int)mnx, x1 = (int)mxx, y0 = (int)mny, y1 = (int)mxy;
                    for (int py = y0; py <= y1; py++) {
                        double pcy = (double)py + 0.5;
                        for (int px = x0; px <= x1; px++) {
                            double pcx = (double)px + 0.5;
                            double w0 = edge(sx[i1], sy[i1], sx[i2], sy[i2], pcx, pcy);
                            double w1 = edge(sx[i2], sy[i2], sx[i0], sy[i0], pcx, pcy);
                            double w2 = edge(sx[i0], sy[i0], sx[i1], sy[i1], pcx, pcy);
                            if (w0 >= 0.0 && w1 >= 0.0 && w2 >= 0.0) {
                                double l0 = w0 / area, l1 = w1 / area, l2 = w2 / area;
                                double depth = l0 * sz[i0] + l1 * sz[i1] + l2 * sz[i2];
                                int idx = py * RASTER_W + px;
                                if (depth < zbuf[idx]) {
                                    zbuf[idx] = depth;
                                    double inten = l0 * si[i0] + l1 * si[i1] + l2 * si[i2];
                                    if (inten < 0.0) inten = 0.0;
                                    if (inten > 1.0) inten = 1.0;
                                    color[idx] = (unsigned char)(inten * 255.0);
                                }
                            }
                        }
                    }
                }
            }
        }

        uint64_t frame_sum = 0;
        for (int i = 0; i < RASTER_W * RASTER_H; i++) frame_sum += color[i];
        checksum = checksum * 1000003 + frame_sum;
    }

    printf("checksum %llu\n", (unsigned long long)checksum);

    free(color);
    free(zbuf);
}

// --- pointer-chasing (random memory latency) --------------------------------

static void bench_ptrchase(void) {
    const size_t N = 16000000;
    const uint64_t HOPS = 4000000;
    uint32_t *order = malloc(N * sizeof(uint32_t));
    uint32_t *next = malloc(N * sizeof(uint32_t));
    for (size_t i = 0; i < N; i++) order[i] = (uint32_t)i;
    uint32_t x = 1;
    for (size_t i = N - 1; i >= 1; i--) {
        x = x * 1664525u + 1013904223u;
        size_t j = (x & 0x7FFFFFFFu) % (i + 1);
        uint32_t t = order[i];
        order[i] = order[j];
        order[j] = t;
    }
    for (size_t k = 0; k < N; k++) next[order[k]] = order[(k + 1) % N];
    uint32_t sum = 0, p = 0;
    for (uint64_t h = 0; h < HOPS; h++) {
        p = next[p];
        sum += p;
    }
    printf("checksum %u\n", sum);
    free(order);
    free(next);
}

// --- FNV-1a hash ------------------------------------------------------------

static void bench_hash(void) {
    const size_t N = 32000000;
    const int R = 4;
    uint8_t *buf = malloc(N);
    uint32_t x = 12345;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (uint8_t)(x & 0xFFu);
    }
    uint32_t h = 2166136261u;
    for (int r = 0; r < R; r++) {
        for (size_t i = 0; i < N; i++) {
            h ^= buf[i];
            h *= 16777619u;
        }
    }
    printf("checksum %u\n", h);
    free(buf);
}

// --- binary search tree -----------------------------------------------------

typedef struct bst_node {
    uint32_t key;
    struct bst_node *left;
    struct bst_node *right;
} bst_node;

static void bench_bst(void) {
    const size_t M = 1000000;
    const size_t Q = 1000000;
    bst_node *root = NULL;
    uint32_t x = 22222;
    for (size_t n = 0; n < M; n++) {
        x = x * 1664525u + 1013904223u;
        uint32_t key = x & 0x7FFFFFFFu;
        bst_node *nn = malloc(sizeof(bst_node));
        *nn = (bst_node){key, NULL, NULL};
        if (root == NULL) { root = nn; continue; }
        bst_node *cur = root;
        for (;;) {
            if (key < cur->key) {
                if (cur->left == NULL) { cur->left = nn; break; }
                cur = cur->left;
            } else {
                if (cur->right == NULL) { cur->right = nn; break; }
                cur = cur->right;
            }
        }
    }
    uint32_t y = 99991;
    uint32_t cs = 0;
    for (size_t q = 0; q < Q; q++) {
        y = y * 1664525u + 1013904223u;
        uint32_t key = y & 0x7FFFFFFFu;
        uint32_t steps = 0;
        bst_node *cur = root;
        while (cur != NULL) {
            steps += 1;
            if (key == cur->key) break;
            cur = key < cur->key ? cur->left : cur->right;
        }
        cs = cs * 1000003u + steps;
    }
    printf("checksum %u\n", cs);
}

// --- run-length encoding ----------------------------------------------------

static void bench_rle(void) {
    const size_t N = 40000000;
    const int R = 4;
    uint8_t *buf = malloc(N);
    uint8_t *out = malloc(2 * N);
    uint32_t x = 33333;
    size_t i = 0;
    while (i < N) {
        x = x * 1664525u + 1013904223u;
        uint8_t v = (uint8_t)(x & 0xFFu);
        uint32_t rl = ((x & 0x7FFFFFFFu) % 16u) + 1u;
        for (uint32_t c = 0; c < rl && i < N; c++) buf[i++] = v;
    }
    uint32_t h = 2166136261u;
    for (int r = 0; r < R; r++) {
        size_t o = 0;
        size_t p = 0;
        while (p < N) {
            uint8_t v = buf[p];
            size_t run = 1;
            while (p + run < N && buf[p + run] == v && run < 255) run++;
            out[o++] = (uint8_t)run;
            out[o++] = v;
            p += run;
        }
        for (size_t k = 0; k < o; k++) {
            h ^= out[k];
            h *= 16777619u;
        }
        h ^= (uint8_t)(o % 256);
        h *= 16777619u;
        h ^= (uint8_t)((o / 256) % 256);
        h *= 16777619u;
        h ^= (uint8_t)((o / 65536) % 256);
        h *= 16777619u;
        h ^= (uint8_t)((o / 16777216) % 256);
        h *= 16777619u;
    }
    printf("checksum %u\n", h);
    free(buf);
    free(out);
}

// --- base64 encoding --------------------------------------------------------

static const char B64[] =
    "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

static void bench_base64(void) {
    const size_t N = 24000000;
    const int R = 4;
    uint8_t *buf = malloc(N);
    uint32_t x = 44444;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (uint8_t)(x & 0xFFu);
    }
    uint32_t h = 2166136261u;
    for (int r = 0; r < R; r++) {
        for (size_t i = 0; i + 2 < N; i += 3) {
            uint32_t b0 = buf[i];
            uint32_t b1 = buf[i + 1];
            uint32_t b2 = buf[i + 2];
            uint32_t i0 = b0 / 4;
            uint32_t i1 = (b0 & 3) * 16 + b1 / 16;
            uint32_t i2 = (b1 & 15) * 4 + b2 / 64;
            uint32_t i3 = b2 & 63;
            h ^= (uint8_t)B64[i0];
            h *= 16777619u;
            h ^= (uint8_t)B64[i1];
            h *= 16777619u;
            h ^= (uint8_t)B64[i2];
            h *= 16777619u;
            h ^= (uint8_t)B64[i3];
            h *= 16777619u;
        }
    }
    printf("checksum %u\n", h);
    free(buf);
}

// --- indirect dispatch ------------------------------------------------------

static uint32_t op_add(uint32_t a, uint32_t b) { return a + b; }
static uint32_t op_xor(uint32_t a, uint32_t b) { return a ^ b; }
static uint32_t op_mul(uint32_t a, uint32_t b) { return a * (b | 1u); }
static uint32_t op_sub(uint32_t a, uint32_t b) { return a - b; }

static void bench_dispatch(void) {
    const size_t N = 4000000;
    const int R = 32;
    uint8_t *code = malloc(N);
    uint32_t *operand = malloc(N * sizeof(uint32_t));
    uint32_t x = 55555;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        code[i] = (uint8_t)((x & 0x7FFFFFFFu) % 4u);
        operand[i] = x;
    }
    uint32_t (*ops[4])(uint32_t, uint32_t) = {op_add, op_xor, op_mul, op_sub};
    uint32_t (*fns[4])(uint32_t, uint32_t);
    for (uint32_t k = 0; k < 4; k++) fns[(k + x) % 4u] = ops[k];
    uint32_t acc = 2166136261u;
    for (int r = 0; r < R; r++) {
        for (size_t i = 0; i < N; i++) {
            acc = fns[code[i]](acc, operand[i]);
        }
    }
    printf("checksum %u\n", acc);
    free(code);
    free(operand);
}

static void bench_collatz(void) {
    const uint64_t N = 3000000;
    uint64_t total = 0;
    for (uint64_t i = 1; i <= N; i++) {
        uint64_t n = i, steps = 0;
        while (n != 1) {
            n = n % 2 == 0 ? n / 2 : 3 * n + 1;
            steps += 1;
        }
        total += steps;
    }
    printf("checksum %llu\n", (unsigned long long)total);
}

// --- n-body (dependent floating-point chains) -------------------------------

static void bench_nbody(void) {
    const int N = 2048;
    const int STEPS = 8;
    const double DT = 0.01;
    const double EPS = 0.05;
    double *px = malloc(N * sizeof(double)), *py = malloc(N * sizeof(double)), *pz = malloc(N * sizeof(double));
    double *vx = malloc(N * sizeof(double)), *vy = malloc(N * sizeof(double)), *vz = malloc(N * sizeof(double));
    double *m = malloc(N * sizeof(double));
    uint32_t s = 7777;
    for (int i = 0; i < N; i++) {
        s = s * 1664525u + 1013904223u; px[i] = ((double)(s & 0xFFFFu) / 65536.0) * 2.0 - 1.0;
        s = s * 1664525u + 1013904223u; py[i] = ((double)(s & 0xFFFFu) / 65536.0) * 2.0 - 1.0;
        s = s * 1664525u + 1013904223u; pz[i] = ((double)(s & 0xFFFFu) / 65536.0) * 2.0 - 1.0;
        s = s * 1664525u + 1013904223u; m[i] = (double)(s & 0xFFFFu) / 65536.0 + 0.1;
        vx[i] = 0.0; vy[i] = 0.0; vz[i] = 0.0;
    }
    for (int step = 0; step < STEPS; step++) {
        for (int i = 0; i < N; i++) {
            double ax = 0.0, ay = 0.0, az = 0.0;
            double xi = px[i], yi = py[i], zi = pz[i];
            for (int j = 0; j < N; j++) {
                if (j == i) continue;
                double dx = px[j] - xi, dy = py[j] - yi, dz = pz[j] - zi;
                double d2 = dx * dx + dy * dy + dz * dz + EPS;
                double g = (d2 + 1.0) * 0.5;
                for (int k = 0; k < 8; k++) g = (g + d2 / g) * 0.5;
                double inv3 = 1.0 / (d2 * g);
                double f = m[j] * inv3;
                ax += dx * f; ay += dy * f; az += dz * f;
            }
            vx[i] += ax * DT; vy[i] += ay * DT; vz[i] += az * DT;
        }
        for (int i = 0; i < N; i++) { px[i] += vx[i] * DT; py[i] += vy[i] * DT; pz[i] += vz[i] * DT; }
    }
    uint32_t cs = 0;
    for (int i = 0; i < N; i++) {
        cs = cs * 1000003u + (uint32_t)(int64_t)(px[i] * 1024.0);
        cs = cs * 1000003u + (uint32_t)(int64_t)(py[i] * 1024.0);
        cs = cs * 1000003u + (uint32_t)(int64_t)(pz[i] * 1024.0);
    }
    printf("checksum %u\n", cs);
    free(px); free(py); free(pz); free(vx); free(vy); free(vz); free(m);
}

// --- STREAM triad (memory write bandwidth) ----------------------------------

static void bench_stream(void) {
    const size_t N = 16000000;
    const int R = 40;
    const uint32_t K = 3u;
    uint32_t *a = malloc(N * sizeof(uint32_t)), *b = malloc(N * sizeof(uint32_t)), *c = malloc(N * sizeof(uint32_t));
    uint32_t x = 11111;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u; b[i] = x;
        x = x * 1664525u + 1013904223u; c[i] = x;
        a[i] = 0;
    }
    for (int r = 0; r < R; r++)
        for (size_t i = 0; i < N; i++) a[i] = b[i] + K * c[i];
    uint32_t cs = 0;
    for (size_t i = 0; i < N; i++) cs = cs * 1000003u + a[i];
    printf("checksum %u\n", cs);
    free(a); free(b); free(c);
}

// --- N-queens (backtracking recursion) --------------------------------------

static uint64_t nq_solve(uint32_t cols, uint32_t d1, uint32_t d2, uint32_t full) {
    if (cols == full) return 1;
    uint64_t count = 0;
    uint32_t avail = (~(cols | d1 | d2)) & full;
    while (avail != 0) {
        uint32_t bit = avail & (0u - avail);
        avail -= bit;
        count += nq_solve(cols | bit, ((d1 | bit) * 2u) & full, (d2 | bit) / 2u, full);
    }
    return count;
}

static void bench_nqueens(void) {
    const int NQ = 14;
    uint32_t full = (1u << NQ) - 1u;
    uint64_t total = nq_solve(0, 0, 0, full);
    printf("checksum %llu\n", (unsigned long long)total);
}

// --- Conway's Game of Life --------------------------------------------------

static void bench_life(void) {
    const int W = 1024, H = 1024, T = 300;
    uint8_t *cur = malloc((size_t)W * H), *nxt = malloc((size_t)W * H);
    uint32_t x = 22221;
    for (int i = 0; i < W * H; i++) {
        x = x * 1664525u + 1013904223u;
        cur[i] = (uint8_t)((x / 65536u) & 1u);
    }
    for (int gen = 0; gen < T; gen++) {
        for (int y = 0; y < H; y++) {
            int ym = y == 0 ? H - 1 : y - 1;
            int yp = y == H - 1 ? 0 : y + 1;
            const uint8_t *up = cur + ym * W, *mid = cur + y * W, *down = cur + yp * W;
            uint8_t *row = nxt + y * W;
            for (int xx = 0; xx < W; xx++) {
                int xm = xx == 0 ? W - 1 : xx - 1;
                int xp = xx == W - 1 ? 0 : xx + 1;
                int n = up[xm] + up[xx] + up[xp]
                      + mid[xm] + mid[xp]
                      + down[xm] + down[xx] + down[xp];
                uint8_t alive = mid[xx];
                row[xx] = (n == 3 || (alive && n == 2)) ? 1 : 0;
            }
        }
        uint8_t *tmp = cur; cur = nxt; nxt = tmp;
    }
    uint32_t cs = 0;
    for (int i = 0; i < W * H; i++) cs = cs * 1000003u + cur[i];
    printf("checksum %u\n", cs);
    free(cur); free(nxt);
}

// --- open-addressing hash map (linear probing) ------------------------------

static void bench_hashmap(void) {
    const size_t M = 8000000, Q = 16000000;
    const uint32_t SIZE = 1u << 24;
    const uint32_t MASK = SIZE - 1u;
    uint32_t *keys = calloc(SIZE, sizeof(uint32_t));
    uint32_t *vals = calloc(SIZE, sizeof(uint32_t));
    uint32_t x = 33331;
    for (size_t n = 0; n < M; n++) {
        x = x * 1664525u + 1013904223u;
        uint32_t key = (x & 0x7FFFFFFFu) | 1u;
        uint32_t idx = key & MASK;
        for (;;) {
            if (keys[idx] == 0) { keys[idx] = key; vals[idx] = x; break; }
            if (keys[idx] == key) { vals[idx] += x; break; }
            idx = (idx + 1u) & MASK;
        }
    }
    uint32_t y = 99989, acc = 0;
    for (size_t q = 0; q < Q; q++) {
        y = y * 1664525u + 1013904223u;
        uint32_t key = (y & 0x7FFFFFFFu) | 1u;
        uint32_t idx = key & MASK;
        uint32_t steps = 0;
        for (;;) {
            steps += 1;
            if (keys[idx] == 0) break;
            if (keys[idx] == key) { acc += vals[idx]; break; }
            idx = (idx + 1u) & MASK;
        }
        acc = acc * 1000003u + steps;
    }
    printf("checksum %u\n", acc);
    free(keys); free(vals);
}

// --- SHA-256 (32-bit crypto mixing) -----------------------------------------

static const uint32_t SHA_K[64] = {
    0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
    0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
    0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
    0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
    0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
    0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
    0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
    0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u };

static uint32_t rotr32(uint32_t x, int n) { return (x >> n) | (x << (32 - n)); }

static void bench_sha256(void) {
    const size_t N = 4000000;
    const int R = 16;
    uint8_t *buf = malloc(N);
    uint32_t x = 44441;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (uint8_t)((x / 256u) & 0xFFu);
    }
    uint32_t cs = 0;
    for (int r = 0; r < R; r++) {
        uint32_t h0 = 0x6a09e667u, h1 = 0xbb67ae85u, h2 = 0x3c6ef372u, h3 = 0xa54ff53au;
        uint32_t h4 = 0x510e527fu, h5 = 0x9b05688cu, h6 = 0x1f83d9abu, h7 = 0x5be0cd19u;
        size_t nblocks = N / 64;
        uint32_t w[64];
        for (size_t blk = 0; blk < nblocks; blk++) {
            size_t base = blk * 64;
            for (int t = 0; t < 16; t++) {
                size_t o = base + (size_t)t * 4;
                w[t] = ((uint32_t)buf[o] << 24) | ((uint32_t)buf[o + 1] << 16) | ((uint32_t)buf[o + 2] << 8) | (uint32_t)buf[o + 3];
            }
            for (int t = 16; t < 64; t++) {
                uint32_t s0 = rotr32(w[t - 15], 7) ^ rotr32(w[t - 15], 18) ^ (w[t - 15] >> 3);
                uint32_t s1 = rotr32(w[t - 2], 17) ^ rotr32(w[t - 2], 19) ^ (w[t - 2] >> 10);
                w[t] = w[t - 16] + s0 + w[t - 7] + s1;
            }
            uint32_t a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, hh = h7;
            for (int t = 0; t < 64; t++) {
                uint32_t S1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
                uint32_t ch = (e & f) ^ ((~e) & g);
                uint32_t t1 = hh + S1 + ch + SHA_K[t] + w[t];
                uint32_t S0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
                uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
                uint32_t t2 = S0 + maj;
                hh = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
            }
            h0 += a; h1 += b; h2 += c; h3 += d; h4 += e; h5 += f; h6 += g; h7 += hh;
        }
        cs = cs * 1000003u + (h0 ^ h1 ^ h2 ^ h3 ^ h4 ^ h5 ^ h6 ^ h7);
    }
    printf("checksum %u\n", cs);
    free(buf);
}

// --- matrix transpose (cache stride / TLB) ----------------------------------

static void bench_transpose(void) {
    const size_t Ndim = 4096;
    const int R = 6;
    uint32_t *src = malloc(Ndim * Ndim * sizeof(uint32_t));
    uint32_t *dst = malloc(Ndim * Ndim * sizeof(uint32_t));
    uint32_t x = 55551;
    for (size_t i = 0; i < Ndim * Ndim; i++) {
        x = x * 1664525u + 1013904223u; src[i] = x;
    }
    for (int r = 0; r < R; r++) {
        for (size_t i = 0; i < Ndim; i++)
            for (size_t j = 0; j < Ndim; j++)
                dst[j * Ndim + i] = src[i * Ndim + j];
        uint32_t *tmp = src; src = dst; dst = tmp;
    }
    uint32_t cs = 0;
    for (size_t i = 0; i < Ndim * Ndim; i++) cs = cs * 1000003u + src[i];
    printf("checksum %u\n", cs);
    free(src); free(dst);
}

// --- edit distance (dynamic programming) ------------------------------------

static int edit_min3(int a, int b, int c) {
    int m = a < b ? a : b;
    return m < c ? m : c;
}

static void bench_editdist(void) {
    const int LA = 16000, LB = 16000;
    uint8_t *A = malloc(LA), *B = malloc(LB);
    uint32_t x = 66661;
    for (int i = 0; i < LA; i++) { x = x * 1664525u + 1013904223u; A[i] = (uint8_t)((x / 65536u) % 4u); }
    for (int i = 0; i < LB; i++) { x = x * 1664525u + 1013904223u; B[i] = (uint8_t)((x / 65536u) % 4u); }
    int *prev = malloc((LB + 1) * sizeof(int));
    int *cur = malloc((LB + 1) * sizeof(int));
    for (int j = 0; j <= LB; j++) prev[j] = j;
    for (int i = 1; i <= LA; i++) {
        cur[0] = i;
        for (int j = 1; j <= LB; j++) {
            int cost = A[i - 1] == B[j - 1] ? 0 : 1;
            cur[j] = edit_min3(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost);
        }
        int *tmp = prev; prev = cur; cur = tmp;
    }
    printf("checksum %u\n", (uint32_t)prev[LB]);
    free(A); free(B); free(prev); free(cur);
}

// --- LZ77 greedy compressor -------------------------------------------------

static void bench_lz(void) {
    const size_t N = 4000000;
    const size_t WIN = 512;
    const size_t MAXLEN = 64;
    uint8_t *buf = malloc(N);
    uint32_t x = 77771;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (uint8_t)((x / 65536u) % 8u);
    }
    uint32_t h = 2166136261u;
    size_t p = 0;
    while (p < N) {
        size_t lo = p > WIN ? p - WIN : 0;
        size_t bestlen = 0, bestoff = 0;
        for (size_t sidx = lo; sidx < p; sidx++) {
            size_t len = 0;
            while (p + len < N && len < MAXLEN && buf[sidx + len] == buf[p + len]) len++;
            if (len > bestlen) { bestlen = len; bestoff = p - sidx; }
        }
        if (bestlen >= 3) {
            h ^= (uint8_t)(bestoff & 0xFFu); h *= 16777619u;
            h ^= (uint8_t)((bestoff / 256u) & 0xFFu); h *= 16777619u;
            h ^= (uint8_t)(bestlen & 0xFFu); h *= 16777619u;
            p += bestlen;
        } else {
            h ^= buf[p]; h *= 16777619u;
            p += 1;
        }
    }
    printf("checksum %u\n", h);
    free(buf);
}

// --- CRC32 (table-driven hashing) -------------------------------------------

static void bench_crc32(void) {
    const size_t N = 16000000;
    const int R = 8;
    uint32_t table[256];
    for (uint32_t i = 0; i < 256; i++) {
        uint32_t c = i;
        for (int k = 0; k < 8; k++) c = (c & 1u) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
        table[i] = c;
    }
    uint8_t *buf = malloc(N);
    uint32_t x = 88881;
    for (size_t i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (uint8_t)((x / 65536u) & 0xFFu);
    }
    uint32_t cs = 0;
    for (int r = 0; r < R; r++) {
        uint32_t crc = 0xFFFFFFFFu;
        for (size_t i = 0; i < N; i++)
            crc = table[(crc ^ buf[i]) & 0xFFu] ^ (crc >> 8);
        crc ^= 0xFFFFFFFFu;
        cs = cs * 1000003u + crc;
    }
    printf("checksum %u\n", cs);
    free(buf);
}

// --- input latency (simulated event pipeline) --------------------------------

static uint32_t il_push(uint32_t *hd, uint32_t *hc, uint32_t *hg, uint32_t hn,
                        uint32_t d, uint32_t c, uint32_t g) {
    uint32_t i = hn;
    hd[i] = d; hc[i] = c; hg[i] = g;
    while (i > 0) {
        uint32_t p = (i - 1) / 2;
        if (hd[p] <= hd[i]) break;
        uint32_t td = hd[p]; hd[p] = hd[i]; hd[i] = td;
        uint32_t tc = hc[p]; hc[p] = hc[i]; hc[i] = tc;
        uint32_t tg = hg[p]; hg[p] = hg[i]; hg[i] = tg;
        i = p;
    }
    return hn + 1;
}

static uint32_t il_hit(uint32_t mx, uint32_t my, const uint32_t *wx, const uint32_t *wy,
                       const uint32_t *ww, const uint32_t *wh,
                       const uint32_t *gstart, const uint32_t *gitems) {
    uint32_t c = (my / 80u) * 16u + mx / 80u;
    uint32_t k = gstart[c + 1u];
    while (k > gstart[c]) {
        k -= 1;
        uint32_t i = gitems[k];
        if (mx >= wx[i] && mx < wx[i] + ww[i] && my >= wy[i] && my < wy[i] + wh[i]) return i;
    }
    return 1024;
}

static uint32_t il_bubble(uint32_t hit, const uint32_t *wflags, const uint32_t *wparent) {
    if (hit >= 1024u) return 0;
    uint32_t acc = 0;
    uint32_t node = hit;
    for (;;) {
        acc = acc * 31u + wflags[node];
        if (node == 0) break;
        node = wparent[node];
    }
    return acc;
}

static void bench_inputlat(void) {
    const uint32_t EVENTS = 1000000;
    const int ROUNDS = 20;
    const uint32_t FRAME_US = 4000;
    const uint32_t PROC_US = 25;
    const uint32_t DBL_US = 12000;
    const uint32_t REP_DELAY = 400000;
    const uint32_t REP_IVAL = 100000;
    const uint32_t NW = 1024;
    uint32_t qts[256], qtype[256], qcode[256];
    uint32_t wx[1024], wy[1024], ww[1024], wh[1024], wflags[1024], wparent[1024];
    uint32_t gstart[161], gcur[161];
    uint32_t gitems[10240];
    uint32_t hdue[8192], hcode[8192], hgen[8192];
    uint32_t gens[256];
    uint32_t keybits[8];
    uint32_t cs = 0;
    uint32_t x = 66667;
    for (int round = 0; round < ROUNDS; round++) {
        wparent[0] = 0;
        for (uint32_t i = 0; i < NW; i++) {
            if (i > 0) wparent[i] = (i - 1) / 4;
            x = x * 1664525u + 1013904223u; wx[i] = (x >> 4) % 1216u;
            x = x * 1664525u + 1013904223u; wy[i] = (x >> 4) % 736u;
            x = x * 1664525u + 1013904223u; ww[i] = 16u + (x >> 4) % 112u;
            x = x * 1664525u + 1013904223u; wh[i] = 16u + (x >> 4) % 80u;
            wflags[i] = (x >> 8) & 255u;
        }
        for (uint32_t c = 0; c < 161; c++) gstart[c] = 0;
        for (uint32_t i = 0; i < NW; i++) {
            uint32_t cx0 = wx[i] / 80u, cy0 = wy[i] / 80u;
            uint32_t cx1 = (wx[i] + ww[i] - 1u) / 80u; if (cx1 > 15u) cx1 = 15u;
            uint32_t cy1 = (wy[i] + wh[i] - 1u) / 80u; if (cy1 > 9u) cy1 = 9u;
            for (uint32_t cy = cy0; cy <= cy1; cy++)
                for (uint32_t cx = cx0; cx <= cx1; cx++)
                    gstart[cy * 16u + cx + 1u] += 1;
        }
        for (uint32_t c = 0; c < 160; c++) gstart[c + 1] += gstart[c];
        for (uint32_t c = 0; c < 161; c++) gcur[c] = gstart[c];
        for (uint32_t i = 0; i < NW; i++) {
            uint32_t cx0 = wx[i] / 80u, cy0 = wy[i] / 80u;
            uint32_t cx1 = (wx[i] + ww[i] - 1u) / 80u; if (cx1 > 15u) cx1 = 15u;
            uint32_t cy1 = (wy[i] + wh[i] - 1u) / 80u; if (cy1 > 9u) cy1 = 9u;
            for (uint32_t cy = cy0; cy <= cy1; cy++)
                for (uint32_t cx = cx0; cx <= cx1; cx++) {
                    gitems[gcur[cy * 16u + cx]] = i;
                    gcur[cy * 16u + cx] += 1;
                }
        }
        for (int i = 0; i < 8; i++) keybits[i] = 0;
        for (int i = 0; i < 256; i++) gens[i] = 0;
        uint32_t hn = 0;
        uint32_t head = 0, tail = 0;
        uint32_t mods = 0, mx = 640, my = 400, drag = 0;
        uint32_t hover = NW;
        uint32_t last_click = 0, clicks = 0, dbls = 0, hits = 0, hoverchg = 0;
        uint32_t gen = 0, frame = 0, handled = 0;
        x = x * 1664525u + 1013904223u;
        uint32_t ev_ts = 100u + (x >> 7) % 2900u;
        uint32_t ev_tb = x & 7u;
        uint32_t ev_code = (x >> 24) & 255u;
        for (;;) {
            frame += FRAME_US;
            while (gen < EVENTS && ev_ts < frame) {
                qts[tail & 255u] = ev_ts;
                qtype[tail & 255u] = ev_tb;
                qcode[tail & 255u] = ev_code;
                tail += 1;
                gen += 1;
                x = x * 1664525u + 1013904223u;
                ev_ts += 100u + (x >> 7) % 2900u;
                ev_tb = x & 7u;
                ev_code = (x >> 24) & 255u;
            }
            if (handled < frame) handled = frame;
            while (hn > 0 && hdue[0] < frame) {
                uint32_t due = hdue[0], rc = hcode[0], rg = hgen[0];
                hn -= 1;
                hdue[0] = hdue[hn]; hcode[0] = hcode[hn]; hgen[0] = hgen[hn];
                uint32_t si = 0;
                for (;;) {
                    uint32_t l = si * 2 + 1;
                    if (l >= hn) break;
                    uint32_t sm = l;
                    if (l + 1 < hn && hdue[l + 1] < hdue[l]) sm = l + 1;
                    if (hdue[si] <= hdue[sm]) break;
                    uint32_t td = hdue[si]; hdue[si] = hdue[sm]; hdue[sm] = td;
                    uint32_t tc = hcode[si]; hcode[si] = hcode[sm]; hcode[sm] = tc;
                    uint32_t tg = hgen[si]; hgen[si] = hgen[sm]; hgen[sm] = tg;
                    si = sm;
                }
                if (gens[rc] == rg && ((keybits[rc >> 5] >> (rc & 31u)) & 1u) != 0) {
                    handled += PROC_US;
                    uint32_t lat = handled - due;
                    cs = cs * 1000003u + (lat ^ rc);
                    hn = il_push(hdue, hcode, hgen, hn, due + REP_IVAL, rc, rg);
                }
            }
            while (head != tail) {
                uint32_t ts = qts[head & 255u];
                uint32_t tb = qtype[head & 255u];
                uint32_t co = qcode[head & 255u];
                head += 1;
                handled += PROC_US;
                uint32_t lat = handled - ts;
                if (tb < 4) {
                    mx = (mx + (co & 15u)) % 1280u;
                    my = (my + (co >> 4)) % 800u;
                    uint32_t hit = il_hit(mx, my, wx, wy, ww, wh, gstart, gitems);
                    if (hit != hover) { hoverchg += 1; hover = hit; }
                    if (drag != 0) hits += 1;
                    cs = cs * 1000003u + (lat ^ mods);
                    cs = cs * 1000003u + il_bubble(hit, wflags, wparent);
                } else if (tb < 6) {
                    keybits[co >> 5] |= 1u << (co & 31u);
                    gens[co] += 1;
                    if (co < 8u) mods |= 1u << co;
                    if (co < 32u) hn = il_push(hdue, hcode, hgen, hn, ts + REP_DELAY, co, gens[co]);
                    cs = cs * 1000003u + (lat ^ mods);
                } else if (tb == 6) {
                    keybits[co >> 5] &= ~(1u << (co & 31u));
                    gens[co] += 1;
                    if (co < 8u) mods &= ~(1u << co);
                    cs = cs * 1000003u + (lat ^ mods);
                } else {
                    if (ts - last_click < DBL_US) dbls += 1; else clicks += 1;
                    last_click = ts;
                    drag ^= 1u;
                    uint32_t hit = il_hit(mx, my, wx, wy, ww, wh, gstart, gitems);
                    if (hit != NW) hits += 1;
                    cs = cs * 1000003u + (lat ^ mods);
                    cs = cs * 1000003u + il_bubble(hit, wflags, wparent);
                }
            }
            if (gen >= EVENTS && head == tail) break;
        }
        uint32_t kb = 0;
        for (int i = 0; i < 8; i++) kb ^= keybits[i];
        cs = cs * 1000003u + mx;
        cs = cs * 1000003u + my;
        cs = cs * 1000003u + clicks;
        cs = cs * 1000003u + dbls;
        cs = cs * 1000003u + hits;
        cs = cs * 1000003u + hoverchg;
        cs = cs * 1000003u + hn;
        cs = cs * 1000003u + kb;
    }
    printf("checksum %u\n", cs);
}

static const struct { const char *name; void (*fn)(void); } BENCHES[] = {
    {"fib", bench_fib}, {"mandelbrot", bench_mandelbrot}, {"matmul", bench_matmul},
    {"sieve", bench_sieve}, {"sort", bench_sort}, {"collatz", bench_collatz},
    {"raster", bench_raster}, {"ptrchase", bench_ptrchase}, {"hash", bench_hash},
    {"bst", bench_bst}, {"rle", bench_rle}, {"base64", bench_base64},
    {"dispatch", bench_dispatch}, {"nbody", bench_nbody}, {"stream", bench_stream},
    {"nqueens", bench_nqueens}, {"life", bench_life}, {"hashmap", bench_hashmap},
    {"sha256", bench_sha256}, {"transpose", bench_transpose}, {"editdist", bench_editdist},
    {"lz", bench_lz}, {"crc32", bench_crc32}, {"inputlat", bench_inputlat},
};

int main(int argc, char **argv) {
    if (argc < 2) {
        printf("usage: main <fib|mandelbrot|matmul|sieve|sort|collatz|raster|ptrchase|hash|bst|rle|base64|dispatch|nbody|stream|nqueens|life|hashmap|sha256|transpose|editdist|lz|crc32|inputlat>\n");
        return 0;
    }
    for (size_t i = 0; i < sizeof(BENCHES) / sizeof(BENCHES[0]); i++)
        if (strcmp(argv[1], BENCHES[i].name) == 0) {
            BENCHES[i].fn();
            return 0;
        }
    printf("unknown benchmark: %s\n", argv[1]);
    return 0;
}
