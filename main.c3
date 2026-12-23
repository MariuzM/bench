module bench;
import std::io;

fn ulong fib(ulong n) {
    if (n < 2) return n;
    return fib(n - 1) + fib(n - 2);
}

fn void bench_fib() {
    ulong total = 0;
    for (ulong n = 30; n <= 42; n++) {
        total += fib(n);
    }
    io::printfn("checksum %d", total);
}

fn void bench_mandelbrot() {
    const ulong W = 1200;
    const ulong H = 1200;
    const ulong MAX_IT = 1000;
    ulong sum = 0;
    for (ulong py = 0; py < H; py++) {
        double y0 = ((double)py / (double)H) * 4.0 - 2.0;
        for (ulong px = 0; px < W; px++) {
            double x0 = ((double)px / (double)W) * 4.0 - 2.5;
            double x = 0.0;
            double y = 0.0;
            ulong it = 0;
            while (x * x + y * y <= 4.0 && it < MAX_IT) {
                double xt = x * x - y * y + x0;
                y = 2.0 * x * y + y0;
                x = xt;
                it += 1;
            }
            sum += it;
        }
    }
    io::printfn("checksum %d", sum);
}

fn void bench_matmul() {
    const ulong N = 1024;
    int* a = mem::alloc_array(int, N * N);
    int* b = mem::alloc_array(int, N * N);
    int* c = mem::alloc_array(int, N * N);

    for (ulong i = 0; i < N; i++) {
        for (ulong j = 0; j < N; j++) {
            a[i * N + j] = (int)((i * j) % 7) - 3;
            b[i * N + j] = (int)((i + j) % 5) - 2;
            c[i * N + j] = 0;
        }
    }

    for (ulong i = 0; i < N; i++) {
        for (ulong k = 0; k < N; k++) {
            int aik = a[i * N + k];
            for (ulong j = 0; j < N; j++) {
                c[i * N + j] += aik * b[k * N + j];
            }
        }
    }

    long sum = 0;
    for (ulong i = 0; i < N * N; i++) sum += c[i];
    io::printfn("checksum %d", sum);

    free(a);
    free(b);
    free(c);
}

fn void bench_sieve() {
    const ulong N = 50000000;
    char* sieve = mem::alloc_array(char, N);
    mem::set(sieve, 1, N);
    sieve[0] = sieve[1] = 0;

    for (ulong i = 2; i * i < N; i++) {
        if (sieve[i] == 1) {
            for (ulong j = i * i; j < N; j += i) sieve[j] = 0;
        }
    }

    ulong count = 0;
    for (ulong i = 0; i < N; i++) count += sieve[i];
    io::printfn("checksum %d", count);

    free(sieve);
}

fn void quicksort(ulong* arr, long lo, long hi) {
    if (lo >= hi) return;
    ulong pivot = arr[(lo + hi) / 2];
    long i = lo;
    long j = hi;
    while (i <= j) {
        while (arr[i] < pivot) i += 1;
        while (arr[j] > pivot) j -= 1;
        if (i <= j) {
            ulong tmp = arr[i];
            arr[i] = arr[j];
            arr[j] = tmp;
            i += 1;
            j -= 1;
        }
    }
    quicksort(arr, lo, j);
    quicksort(arr, i, hi);
}

fn void bench_sort() {
    const ulong N = 3000000;
    ulong* arr = mem::alloc_array(ulong, N);

    ulong state = 88172645463325252UL;
    for (ulong i = 0; i < N; i++) {
        state = state * 6364136223846793005UL + 1442695040888963407UL;
        arr[i] = state & 0x7FFFFFFFFFFFFFFFUL;
    }

    quicksort(arr, 0, (long)N - 1);

    ulong cs = 0;
    for (ulong i = 0; i < N; i++) {
        cs = cs * 1000003UL + arr[i];
    }
    io::printfn("checksum %d", cs);

    free(arr);
}

const int RASTER_W = 640;
const int RASTER_H = 480;
const int RASTER_RINGS = 24;
const int RASTER_SECTORS = 24;
const int RASTER_FRAMES = 240;
const int RASTER_NV = ((RASTER_RINGS + 1) * (RASTER_SECTORS + 1));

fn double r_floor(double y) {
    double f = (double)(long)y;
    return f > y ? f - 1.0 : f;
}

fn double r_sin(double x) {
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

fn double r_cos(double x) {
    const double HALF_PI = 1.5707963267948966;
    return r_sin(x + HALF_PI);
}

fn double edge(double ax, double ay, double bx, double by, double cx, double cy) {
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax);
}

fn void bench_raster() {
    const double FOCAL = 500.0;
    const double CAM_DIST = 3.0;

    static double[RASTER_NV] bx;
    static double[RASTER_NV] by;
    static double[RASTER_NV] bz;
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

    static double[RASTER_NV] sx;
    static double[RASTER_NV] sy;
    static double[RASTER_NV] sd;
    static double[RASTER_NV] si;

    char* color = mem::alloc_array(char, RASTER_W * RASTER_H);
    double* zbuf = mem::alloc_array(double, RASTER_W * RASTER_H);

    ulong checksum = 0;

    for (int f = 0; f < RASTER_FRAMES; f++) {
        double ang = (double)f * 0.0125;
        double cy = r_cos(ang);
        double syr = r_sin(ang);
        double ax = ang * 0.5;
        double cx = r_cos(ax);
        double sxr = r_sin(ax);

        for (int v = 0; v < nv; v++) {
            double px0 = bx[v];
            double py0 = by[v];
            double pz0 = bz[v];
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
            sd[v] = zc;
            si[v] = inten;
        }

        for (int i = 0; i < RASTER_W * RASTER_H; i++) { color[i] = 0; zbuf[i] = 1.0e30; }

        for (int ri = 0; ri < RASTER_RINGS; ri++) {
            for (int sj = 0; sj < RASTER_SECTORS; sj++) {
                int a = ri * (RASTER_SECTORS + 1) + sj;
                int b = a + (RASTER_SECTORS + 1);
                int[3][2] tris = {{a, b, a + 1}, {a + 1, b, b + 1}};
                for (int t = 0; t < 2; t++) {
                    int i0 = tris[t][0];
                    int i1 = tris[t][1];
                    int i2 = tris[t][2];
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
                    int x0 = (int)mnx;
                    int x1 = (int)mxx;
                    int y0 = (int)mny;
                    int y1 = (int)mxy;
                    for (int py = y0; py <= y1; py++) {
                        double pcy = (double)py + 0.5;
                        for (int px = x0; px <= x1; px++) {
                            double pcx = (double)px + 0.5;
                            double w0 = edge(sx[i1], sy[i1], sx[i2], sy[i2], pcx, pcy);
                            double w1 = edge(sx[i2], sy[i2], sx[i0], sy[i0], pcx, pcy);
                            double w2 = edge(sx[i0], sy[i0], sx[i1], sy[i1], pcx, pcy);
                            if (w0 >= 0.0 && w1 >= 0.0 && w2 >= 0.0) {
                                double l0 = w0 / area;
                                double l1 = w1 / area;
                                double l2 = w2 / area;
                                double depth = l0 * sd[i0] + l1 * sd[i1] + l2 * sd[i2];
                                int idx = py * RASTER_W + px;
                                if (depth < zbuf[idx]) {
                                    zbuf[idx] = depth;
                                    double inten = l0 * si[i0] + l1 * si[i1] + l2 * si[i2];
                                    if (inten < 0.0) inten = 0.0;
                                    if (inten > 1.0) inten = 1.0;
                                    color[idx] = (char)(inten * 255.0);
                                }
                            }
                        }
                    }
                }
            }
        }

        ulong frame_sum = 0;
        for (int i = 0; i < RASTER_W * RASTER_H; i++) frame_sum += color[i];
        checksum = checksum * 1000003 + frame_sum;
    }

    io::printfn("checksum %d", checksum);

    free(color);
    free(zbuf);
}

fn void bench_ptrchase() {
    const ulong N = 16000000;
    const ulong HOPS = 4000000;
    uint* order = mem::alloc_array(uint, N);
    uint* next = mem::alloc_array(uint, N);
    for (ulong i = 0; i < N; i++) order[i] = (uint)i;
    uint x = 1;
    for (ulong i = N - 1; i >= 1; i--) {
        x = x * 1664525u + 1013904223u;
        ulong j = (x & 0x7FFFFFFFu) % (i + 1);
        uint t = order[i];
        order[i] = order[j];
        order[j] = t;
    }
    for (ulong k = 0; k < N; k++) next[order[k]] = order[(k + 1) % N];
    uint sum = 0;
    uint p = 0;
    for (ulong h = 0; h < HOPS; h++) {
        p = next[p];
        sum += p;
    }
    io::printfn("checksum %d", sum);
    free(order);
    free(next);
}

fn void bench_hash() {
    const ulong N = 32000000;
    const int R = 4;
    char* buf = mem::alloc_array(char, N);
    uint x = 12345;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (char)(x & 0xFFu);
    }
    uint h = 2166136261u;
    for (int r = 0; r < R; r++) {
        for (ulong i = 0; i < N; i++) {
            h ^= buf[i];
            h *= 16777619u;
        }
    }
    io::printfn("checksum %d", h);
    free(buf);
}

struct BstNode {
    uint key;
    BstNode* left;
    BstNode* right;
}

fn void bench_bst() {
    const ulong M = 1000000;
    const ulong Q = 1000000;
    BstNode* root = null;
    uint x = 22222;
    for (ulong n = 0; n < M; n++) {
        x = x * 1664525u + 1013904223u;
        uint key = x & 0x7FFFFFFFu;
        BstNode* nn = mem::alloc(BstNode);
        *nn = {key, null, null};
        if (root == null) { root = nn; continue; }
        BstNode* cur = root;
        for (;;) {
            if (key < cur.key) {
                if (cur.left == null) { cur.left = nn; break; }
                cur = cur.left;
            } else {
                if (cur.right == null) { cur.right = nn; break; }
                cur = cur.right;
            }
        }
    }
    uint y = 99991;
    uint cs = 0;
    for (ulong q = 0; q < Q; q++) {
        y = y * 1664525u + 1013904223u;
        uint key = y & 0x7FFFFFFFu;
        uint steps = 0;
        BstNode* cur = root;
        while (cur != null) {
            steps += 1;
            if (key == cur.key) break;
            cur = key < cur.key ? cur.left : cur.right;
        }
        cs = cs * 1000003u + steps;
    }
    io::printfn("checksum %d", cs);
}

fn void bench_rle() {
    const ulong N = 40000000;
    const int R = 4;
    char* buf = mem::alloc_array(char, N);
    char* out = mem::alloc_array(char, 2 * N);
    uint x = 33333;
    ulong i = 0;
    while (i < N) {
        x = x * 1664525u + 1013904223u;
        char v = (char)(x & 0xFFu);
        uint rl = ((x & 0x7FFFFFFFu) % 16u) + 1u;
        for (uint c = 0; c < rl && i < N; c++) buf[i++] = v;
    }
    uint h = 2166136261u;
    for (int r = 0; r < R; r++) {
        ulong o = 0;
        ulong p = 0;
        while (p < N) {
            char v = buf[p];
            ulong run = 1;
            while (p + run < N && buf[p + run] == v && run < 255) run++;
            out[o++] = (char)run;
            out[o++] = v;
            p += run;
        }
        for (ulong k = 0; k < o; k++) {
            h ^= out[k];
            h *= 16777619u;
        }
        h ^= (char)(o % 256);
        h *= 16777619u;
        h ^= (char)((o / 256) % 256);
        h *= 16777619u;
        h ^= (char)((o / 65536) % 256);
        h *= 16777619u;
        h ^= (char)((o / 16777216) % 256);
        h *= 16777619u;
    }
    io::printfn("checksum %d", h);
    free(buf);
    free(out);
}

const char[*] B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

fn void bench_base64() {
    const ulong N = 24000000;
    const int R = 4;
    char* buf = mem::alloc_array(char, N);
    uint x = 44444;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (char)(x & 0xFFu);
    }
    uint h = 2166136261u;
    for (int r = 0; r < R; r++) {
        for (ulong i = 0; i + 2 < N; i += 3) {
            uint b0 = buf[i];
            uint b1 = buf[i + 1];
            uint b2 = buf[i + 2];
            uint i0 = b0 / 4;
            uint i1 = (b0 & 3) * 16 + b1 / 16;
            uint i2 = (b1 & 15) * 4 + b2 / 64;
            uint i3 = b2 & 63;
            h ^= (char)B64[i0];
            h *= 16777619u;
            h ^= (char)B64[i1];
            h *= 16777619u;
            h ^= (char)B64[i2];
            h *= 16777619u;
            h ^= (char)B64[i3];
            h *= 16777619u;
        }
    }
    io::printfn("checksum %d", h);
    free(buf);
}

alias OpFn = fn uint(uint, uint);

fn uint op_add(uint a, uint b) { return a + b; }
fn uint op_xor(uint a, uint b) { return a ^ b; }
fn uint op_mul(uint a, uint b) { return a * (b | 1u); }
fn uint op_sub(uint a, uint b) { return a - b; }

fn void bench_dispatch() {
    const ulong N = 4000000;
    const int R = 32;
    char* code = mem::alloc_array(char, N);
    uint* operand = mem::alloc_array(uint, N);
    uint x = 55555;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        code[i] = (char)((x & 0x7FFFFFFFu) % 4u);
        operand[i] = x;
    }
    OpFn[4] ops = { &op_add, &op_xor, &op_mul, &op_sub };
    OpFn[4] fns;
    for (uint k = 0; k < 4; k++) fns[(k + x) % 4u] = ops[k];
    uint acc = 2166136261u;
    for (int r = 0; r < R; r++) {
        for (ulong i = 0; i < N; i++) {
            acc = fns[code[i]](acc, operand[i]);
        }
    }
    io::printfn("checksum %d", acc);
    free(code);
    free(operand);
}

fn void bench_collatz() {
    const ulong N = 3000000;
    ulong total = 0;
    for (ulong i = 1; i <= N; i++) {
        ulong n = i;
        ulong steps = 0;
        while (n != 1) {
            n = n % 2 == 0 ? n / 2 : 3 * n + 1;
            steps += 1;
        }
        total += steps;
    }
    io::printfn("checksum %d", total);
}

fn void bench_nbody() {
    const int N = 2048;
    const int STEPS = 8;
    const double DT = 0.01;
    const double EPS = 0.05;
    double* px = mem::alloc_array(double, N);
    double* py = mem::alloc_array(double, N);
    double* pz = mem::alloc_array(double, N);
    double* vx = mem::alloc_array(double, N);
    double* vy = mem::alloc_array(double, N);
    double* vz = mem::alloc_array(double, N);
    double* m = mem::alloc_array(double, N);
    uint s = 7777;
    for (int i = 0; i < N; i++) {
        s = s * 1664525u + 1013904223u; px[i] = ((double)(s & 0xFFFFu) / 65536.0) * 2.0 - 1.0;
        s = s * 1664525u + 1013904223u; py[i] = ((double)(s & 0xFFFFu) / 65536.0) * 2.0 - 1.0;
        s = s * 1664525u + 1013904223u; pz[i] = ((double)(s & 0xFFFFu) / 65536.0) * 2.0 - 1.0;
        s = s * 1664525u + 1013904223u; m[i] = (double)(s & 0xFFFFu) / 65536.0 + 0.1;
        vx[i] = 0.0; vy[i] = 0.0; vz[i] = 0.0;
    }
    for (int step = 0; step < STEPS; step++) {
        for (int i = 0; i < N; i++) {
            double ax = 0.0;
            double ay = 0.0;
            double az = 0.0;
            double xi = px[i];
            double yi = py[i];
            double zi = pz[i];
            for (int j = 0; j < N; j++) {
                if (j == i) continue;
                double dx = px[j] - xi;
                double dy = py[j] - yi;
                double dz = pz[j] - zi;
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
    uint cs = 0;
    for (int i = 0; i < N; i++) {
        cs = cs * 1000003u + (uint)(long)(px[i] * 1024.0);
        cs = cs * 1000003u + (uint)(long)(py[i] * 1024.0);
        cs = cs * 1000003u + (uint)(long)(pz[i] * 1024.0);
    }
    io::printfn("checksum %d", cs);
    free(px); free(py); free(pz); free(vx); free(vy); free(vz); free(m);
}

fn void bench_stream() {
    const ulong N = 16000000;
    const int R = 40;
    const uint K = 3u;
    uint* a = mem::alloc_array(uint, N);
    uint* b = mem::alloc_array(uint, N);
    uint* c = mem::alloc_array(uint, N);
    uint x = 11111;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u; b[i] = x;
        x = x * 1664525u + 1013904223u; c[i] = x;
        a[i] = 0;
    }
    for (int r = 0; r < R; r++) {
        for (ulong i = 0; i < N; i++) a[i] = b[i] + K * c[i];
    }
    uint cs = 0;
    for (ulong i = 0; i < N; i++) cs = cs * 1000003u + a[i];
    io::printfn("checksum %d", cs);
    free(a); free(b); free(c);
}

fn ulong nq_solve(uint cols, uint d1, uint d2, uint full) {
    if (cols == full) return 1;
    ulong count = 0;
    uint avail = (~(cols | d1 | d2)) & full;
    while (avail != 0) {
        uint bit = avail & (0u - avail);
        avail -= bit;
        count += nq_solve(cols | bit, ((d1 | bit) * 2u) & full, (d2 | bit) / 2u, full);
    }
    return count;
}

fn void bench_nqueens() {
    const int NQ = 14;
    uint full = (1u << NQ) - 1u;
    ulong total = nq_solve(0, 0, 0, full);
    io::printfn("checksum %d", total);
}

fn void bench_life() {
    const int W = 1024;
    const int H = 1024;
    const int T = 300;
    char* cur = mem::alloc_array(char, W * H);
    char* nxt = mem::alloc_array(char, W * H);
    uint x = 22221;
    for (int i = 0; i < W * H; i++) {
        x = x * 1664525u + 1013904223u;
        cur[i] = (char)((x / 65536u) & 1u);
    }
    for (int gen = 0; gen < T; gen++) {
        for (int y = 0; y < H; y++) {
            int ym = y == 0 ? H - 1 : y - 1;
            int yp = y == H - 1 ? 0 : y + 1;
            char* up = cur + ym * W;
            char* mid = cur + y * W;
            char* down = cur + yp * W;
            char* row = nxt + y * W;
            for (int xx = 0; xx < W; xx++) {
                int xm = xx == 0 ? W - 1 : xx - 1;
                int xp = xx == W - 1 ? 0 : xx + 1;
                int n = up[xm] + up[xx] + up[xp]
                      + mid[xm] + mid[xp]
                      + down[xm] + down[xx] + down[xp];
                char alive = mid[xx];
                row[xx] = (n == 3 || (alive && n == 2)) ? 1 : 0;
            }
        }
        char* tmp = cur; cur = nxt; nxt = tmp;
    }
    uint cs = 0;
    for (int i = 0; i < W * H; i++) cs = cs * 1000003u + cur[i];
    io::printfn("checksum %d", cs);
    free(cur); free(nxt);
}

fn void bench_hashmap() {
    const ulong M = 8000000;
    const ulong Q = 16000000;
    const uint SIZE = 1u << 24;
    const uint MASK = SIZE - 1u;
    uint* keys = mem::new_array(uint, SIZE);
    uint* vals = mem::new_array(uint, SIZE);
    uint x = 33331;
    for (ulong n = 0; n < M; n++) {
        x = x * 1664525u + 1013904223u;
        uint key = (x & 0x7FFFFFFFu) | 1u;
        uint idx = key & MASK;
        for (;;) {
            if (keys[idx] == 0) { keys[idx] = key; vals[idx] = x; break; }
            if (keys[idx] == key) { vals[idx] += x; break; }
            idx = (idx + 1u) & MASK;
        }
    }
    uint y = 99989;
    uint acc = 0;
    for (ulong q = 0; q < Q; q++) {
        y = y * 1664525u + 1013904223u;
        uint key = (y & 0x7FFFFFFFu) | 1u;
        uint idx = key & MASK;
        uint steps = 0;
        for (;;) {
            steps += 1;
            if (keys[idx] == 0) break;
            if (keys[idx] == key) { acc += vals[idx]; break; }
            idx = (idx + 1u) & MASK;
        }
        acc = acc * 1000003u + steps;
    }
    io::printfn("checksum %d", acc);
    free(keys); free(vals);
}

const uint[64] SHA_K = {
    0x428a2f98u,0x71374491u,0xb5c0fbcfu,0xe9b5dba5u,0x3956c25bu,0x59f111f1u,0x923f82a4u,0xab1c5ed5u,
    0xd807aa98u,0x12835b01u,0x243185beu,0x550c7dc3u,0x72be5d74u,0x80deb1feu,0x9bdc06a7u,0xc19bf174u,
    0xe49b69c1u,0xefbe4786u,0x0fc19dc6u,0x240ca1ccu,0x2de92c6fu,0x4a7484aau,0x5cb0a9dcu,0x76f988dau,
    0x983e5152u,0xa831c66du,0xb00327c8u,0xbf597fc7u,0xc6e00bf3u,0xd5a79147u,0x06ca6351u,0x14292967u,
    0x27b70a85u,0x2e1b2138u,0x4d2c6dfcu,0x53380d13u,0x650a7354u,0x766a0abbu,0x81c2c92eu,0x92722c85u,
    0xa2bfe8a1u,0xa81a664bu,0xc24b8b70u,0xc76c51a3u,0xd192e819u,0xd6990624u,0xf40e3585u,0x106aa070u,
    0x19a4c116u,0x1e376c08u,0x2748774cu,0x34b0bcb5u,0x391c0cb3u,0x4ed8aa4au,0x5b9cca4fu,0x682e6ff3u,
    0x748f82eeu,0x78a5636fu,0x84c87814u,0x8cc70208u,0x90befffau,0xa4506cebu,0xbef9a3f7u,0xc67178f2u };

fn uint rotr32(uint x, int n) { return (x >> n) | (x << (32 - n)); }

fn void bench_sha256() {
    const ulong N = 4000000;
    const int R = 16;
    char* buf = mem::alloc_array(char, N);
    uint x = 44441;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (char)((x / 256u) & 0xFFu);
    }
    uint cs = 0;
    for (int r = 0; r < R; r++) {
        uint h0 = 0x6a09e667u;
        uint h1 = 0xbb67ae85u;
        uint h2 = 0x3c6ef372u;
        uint h3 = 0xa54ff53au;
        uint h4 = 0x510e527fu;
        uint h5 = 0x9b05688cu;
        uint h6 = 0x1f83d9abu;
        uint h7 = 0x5be0cd19u;
        ulong nblocks = N / 64;
        uint[64] w;
        for (ulong blk = 0; blk < nblocks; blk++) {
            ulong base = blk * 64;
            for (int t = 0; t < 16; t++) {
                ulong o = base + (ulong)t * 4;
                w[t] = ((uint)buf[o] << 24) | ((uint)buf[o + 1] << 16) | ((uint)buf[o + 2] << 8) | (uint)buf[o + 3];
            }
            for (int t = 16; t < 64; t++) {
                uint s0 = rotr32(w[t - 15], 7) ^ rotr32(w[t - 15], 18) ^ (w[t - 15] >> 3);
                uint s1 = rotr32(w[t - 2], 17) ^ rotr32(w[t - 2], 19) ^ (w[t - 2] >> 10);
                w[t] = w[t - 16] + s0 + w[t - 7] + s1;
            }
            uint a = h0;
            uint b = h1;
            uint c = h2;
            uint d = h3;
            uint e = h4;
            uint f = h5;
            uint g = h6;
            uint hh = h7;
            for (int t = 0; t < 64; t++) {
                uint e1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
                uint ch = (e & f) ^ ((~e) & g);
                uint t1 = hh + e1 + ch + SHA_K[t] + w[t];
                uint e0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
                uint maj = (a & b) ^ (a & c) ^ (b & c);
                uint t2 = e0 + maj;
                hh = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
            }
            h0 += a; h1 += b; h2 += c; h3 += d; h4 += e; h5 += f; h6 += g; h7 += hh;
        }
        cs = cs * 1000003u + (h0 ^ h1 ^ h2 ^ h3 ^ h4 ^ h5 ^ h6 ^ h7);
    }
    io::printfn("checksum %d", cs);
    free(buf);
}

fn void bench_transpose() {
    const ulong N = 4096;
    const int R = 6;
    uint* src = mem::alloc_array(uint, N * N);
    uint* dst = mem::alloc_array(uint, N * N);
    uint x = 55551;
    for (ulong i = 0; i < N * N; i++) {
        x = x * 1664525u + 1013904223u; src[i] = x;
    }
    for (int r = 0; r < R; r++) {
        for (ulong i = 0; i < N; i++) {
            for (ulong j = 0; j < N; j++) dst[j * N + i] = src[i * N + j];
        }
        uint* tmp = src; src = dst; dst = tmp;
    }
    uint cs = 0;
    for (ulong i = 0; i < N * N; i++) cs = cs * 1000003u + src[i];
    io::printfn("checksum %d", cs);
    free(src); free(dst);
}

fn int edit_min3(int a, int b, int c) {
    int m = a < b ? a : b;
    return m < c ? m : c;
}

fn void bench_editdist() {
    const int LA = 16000;
    const int LB = 16000;
    char* a = mem::alloc_array(char, LA);
    char* b = mem::alloc_array(char, LB);
    uint x = 66661;
    for (int i = 0; i < LA; i++) { x = x * 1664525u + 1013904223u; a[i] = (char)((x / 65536u) % 4u); }
    for (int i = 0; i < LB; i++) { x = x * 1664525u + 1013904223u; b[i] = (char)((x / 65536u) % 4u); }
    int* prev = mem::alloc_array(int, LB + 1);
    int* cur = mem::alloc_array(int, LB + 1);
    for (int j = 0; j <= LB; j++) prev[j] = j;
    for (int i = 1; i <= LA; i++) {
        cur[0] = i;
        for (int j = 1; j <= LB; j++) {
            int cost = a[i - 1] == b[j - 1] ? 0 : 1;
            cur[j] = edit_min3(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + cost);
        }
        int* tmp = prev; prev = cur; cur = tmp;
    }
    io::printfn("checksum %d", (uint)prev[LB]);
    free(a); free(b); free(prev); free(cur);
}

fn void bench_lz() {
    const ulong N = 4000000;
    const ulong WIN = 512;
    const ulong MAXLEN = 64;
    char* buf = mem::alloc_array(char, N);
    uint x = 77771;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (char)((x / 65536u) % 8u);
    }
    uint h = 2166136261u;
    ulong p = 0;
    while (p < N) {
        ulong lo = p > WIN ? p - WIN : 0;
        ulong bestlen = 0;
        ulong bestoff = 0;
        for (ulong sidx = lo; sidx < p; sidx++) {
            ulong len = 0;
            while (p + len < N && len < MAXLEN && buf[sidx + len] == buf[p + len]) len++;
            if (len > bestlen) { bestlen = len; bestoff = p - sidx; }
        }
        if (bestlen >= 3) {
            h ^= (char)(bestoff & 0xFFu); h *= 16777619u;
            h ^= (char)((bestoff / 256u) & 0xFFu); h *= 16777619u;
            h ^= (char)(bestlen & 0xFFu); h *= 16777619u;
            p += bestlen;
        } else {
            h ^= buf[p]; h *= 16777619u;
            p += 1;
        }
    }
    io::printfn("checksum %d", h);
    free(buf);
}

fn void bench_crc32() {
    const ulong N = 16000000;
    const int R = 8;
    uint[256] table;
    for (uint i = 0; i < 256; i++) {
        uint c = i;
        for (int k = 0; k < 8; k++) c = (c & 1u) ? (0xEDB88320u ^ (c >> 1)) : (c >> 1);
        table[i] = c;
    }
    char* buf = mem::alloc_array(char, N);
    uint x = 88881;
    for (ulong i = 0; i < N; i++) {
        x = x * 1664525u + 1013904223u;
        buf[i] = (char)((x / 65536u) & 0xFFu);
    }
    uint cs = 0;
    for (int r = 0; r < R; r++) {
        uint crc = 0xFFFFFFFFu;
        for (ulong i = 0; i < N; i++) crc = table[(crc ^ buf[i]) & 0xFFu] ^ (crc >> 8);
        crc ^= 0xFFFFFFFFu;
        cs = cs * 1000003u + crc;
    }
    io::printfn("checksum %d", cs);
    free(buf);
}

fn uint il_push(uint* hd, uint* hc, uint* hg, uint hn,
                        uint d, uint c, uint g) {
    uint i = hn;
    hd[i] = d; hc[i] = c; hg[i] = g;
    while (i > 0) {
        uint p = (i - 1) / 2;
        if (hd[p] <= hd[i]) break;
        uint td = hd[p]; hd[p] = hd[i]; hd[i] = td;
        uint tc = hc[p]; hc[p] = hc[i]; hc[i] = tc;
        uint tg = hg[p]; hg[p] = hg[i]; hg[i] = tg;
        i = p;
    }
    return hn + 1;
}

fn uint il_hit(uint mx, uint my, uint* wx, uint* wy,
                       uint* ww, uint* wh,
                       uint* gstart, uint* gitems) {
    uint c = (my / 80u) * 16u + mx / 80u;
    uint k = gstart[c + 1u];
    while (k > gstart[c]) {
        k -= 1;
        uint i = gitems[k];
        if (mx >= wx[i] && mx < wx[i] + ww[i] && my >= wy[i] && my < wy[i] + wh[i]) return i;
    }
    return 1024;
}

fn uint il_bubble(uint hit, uint* wflags, uint* wparent) {
    if (hit >= 1024u) return 0;
    uint acc = 0;
    uint node = hit;
    for (;;) {
        acc = acc * 31u + wflags[node];
        if (node == 0) break;
        node = wparent[node];
    }
    return acc;
}

fn void bench_inputlat() {
    const uint EVENTS = 1000000;
    const int ROUNDS = 20;
    const uint FRAME_US = 4000;
    const uint PROC_US = 25;
    const uint DBL_US = 12000;
    const uint REP_DELAY = 400000;
    const uint REP_IVAL = 100000;
    const uint NW = 1024;
    uint[256] qts;
    uint[256] qtype;
    uint[256] qcode;
    uint[1024] wx;
    uint[1024] wy;
    uint[1024] ww;
    uint[1024] wh;
    uint[1024] wflags;
    uint[1024] wparent;
    uint[161] gstart;
    uint[161] gcur;
    uint[10240] gitems;
    uint[8192] hdue;
    uint[8192] hcode;
    uint[8192] hgen;
    uint[256] gens;
    uint[8] keybits;
    uint cs = 0;
    uint x = 66667;
    for (int round = 0; round < ROUNDS; round++) {
        wparent[0] = 0;
        for (uint i = 0; i < NW; i++) {
            if (i > 0) wparent[i] = (i - 1) / 4;
            x = x * 1664525u + 1013904223u; wx[i] = (x >> 4) % 1216u;
            x = x * 1664525u + 1013904223u; wy[i] = (x >> 4) % 736u;
            x = x * 1664525u + 1013904223u; ww[i] = 16u + (x >> 4) % 112u;
            x = x * 1664525u + 1013904223u; wh[i] = 16u + (x >> 4) % 80u;
            wflags[i] = (x >> 8) & 255u;
        }
        for (uint c = 0; c < 161; c++) gstart[c] = 0;
        for (uint i = 0; i < NW; i++) {
            uint cx0 = wx[i] / 80u;
            uint cy0 = wy[i] / 80u;
            uint cx1 = (wx[i] + ww[i] - 1u) / 80u; if (cx1 > 15u) cx1 = 15u;
            uint cy1 = (wy[i] + wh[i] - 1u) / 80u; if (cy1 > 9u) cy1 = 9u;
            for (uint cy = cy0; cy <= cy1; cy++) {
                for (uint cx = cx0; cx <= cx1; cx++) gstart[cy * 16u + cx + 1u] += 1;
            }
        }
        for (uint c = 0; c < 160; c++) gstart[c + 1] += gstart[c];
        for (uint c = 0; c < 161; c++) gcur[c] = gstart[c];
        for (uint i = 0; i < NW; i++) {
            uint cx0 = wx[i] / 80u;
            uint cy0 = wy[i] / 80u;
            uint cx1 = (wx[i] + ww[i] - 1u) / 80u; if (cx1 > 15u) cx1 = 15u;
            uint cy1 = (wy[i] + wh[i] - 1u) / 80u; if (cy1 > 9u) cy1 = 9u;
            for (uint cy = cy0; cy <= cy1; cy++) {
                for (uint cx = cx0; cx <= cx1; cx++) {
                    gitems[gcur[cy * 16u + cx]] = i;
                    gcur[cy * 16u + cx] += 1;
                }
            }
        }
        for (int i = 0; i < 8; i++) keybits[i] = 0;
        for (int i = 0; i < 256; i++) gens[i] = 0;
        uint hn = 0;
        uint head = 0;
        uint tail = 0;
        uint mods = 0;
        uint mx = 640;
        uint my = 400;
        uint drag = 0;
        uint hover = NW;
        uint last_click = 0;
        uint clicks = 0;
        uint dbls = 0;
        uint hits = 0;
        uint hoverchg = 0;
        uint gen = 0;
        uint frame = 0;
        uint handled = 0;
        x = x * 1664525u + 1013904223u;
        uint ev_ts = 100u + (x >> 7) % 2900u;
        uint ev_tb = x & 7u;
        uint ev_code = (x >> 24) & 255u;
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
                uint due = hdue[0];
                uint rc = hcode[0];
                uint rg = hgen[0];
                hn -= 1;
                hdue[0] = hdue[hn]; hcode[0] = hcode[hn]; hgen[0] = hgen[hn];
                uint si = 0;
                for (;;) {
                    uint l = si * 2 + 1;
                    if (l >= hn) break;
                    uint sm = l;
                    if (l + 1 < hn && hdue[l + 1] < hdue[l]) sm = l + 1;
                    if (hdue[si] <= hdue[sm]) break;
                    uint td = hdue[si]; hdue[si] = hdue[sm]; hdue[sm] = td;
                    uint tc = hcode[si]; hcode[si] = hcode[sm]; hcode[sm] = tc;
                    uint tg = hgen[si]; hgen[si] = hgen[sm]; hgen[sm] = tg;
                    si = sm;
                }
                if (gens[rc] == rg && ((keybits[rc >> 5] >> (rc & 31u)) & 1u) != 0) {
                    handled += PROC_US;
                    uint lat = handled - due;
                    cs = cs * 1000003u + (lat ^ rc);
                    hn = il_push(&hdue, &hcode, &hgen, hn, due + REP_IVAL, rc, rg);
                }
            }
            while (head != tail) {
                uint ts = qts[head & 255u];
                uint tb = qtype[head & 255u];
                uint co = qcode[head & 255u];
                head += 1;
                handled += PROC_US;
                uint lat = handled - ts;
                if (tb < 4) {
                    mx = (mx + (co & 15u)) % 1280u;
                    my = (my + (co >> 4)) % 800u;
                    uint hit = il_hit(mx, my, &wx, &wy, &ww, &wh, &gstart, &gitems);
                    if (hit != hover) { hoverchg += 1; hover = hit; }
                    if (drag != 0) hits += 1;
                    cs = cs * 1000003u + (lat ^ mods);
                    cs = cs * 1000003u + il_bubble(hit, &wflags, &wparent);
                } else if (tb < 6) {
                    keybits[co >> 5] |= 1u << (co & 31u);
                    gens[co] += 1;
                    if (co < 8u) mods |= 1u << co;
                    if (co < 32u) hn = il_push(&hdue, &hcode, &hgen, hn, ts + REP_DELAY, co, gens[co]);
                    cs = cs * 1000003u + (lat ^ mods);
                } else if (tb == 6) {
                    keybits[co >> 5] &= ~(1u << (co & 31u));
                    gens[co] += 1;
                    if (co < 8u) mods &= ~(1u << co);
                    cs = cs * 1000003u + (lat ^ mods);
                } else {
                    if (ts - last_click < DBL_US) { dbls += 1; } else { clicks += 1; }
                    last_click = ts;
                    drag ^= 1u;
                    uint hit = il_hit(mx, my, &wx, &wy, &ww, &wh, &gstart, &gitems);
                    if (hit != NW) hits += 1;
                    cs = cs * 1000003u + (lat ^ mods);
                    cs = cs * 1000003u + il_bubble(hit, &wflags, &wparent);
                }
            }
            if (gen >= EVENTS && head == tail) break;
        }
        uint kb = 0;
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
    io::printfn("checksum %d", cs);
}

alias BenchFn = fn void();

struct Bench {
    String name;
    BenchFn run;
}

const Bench[*] BENCHES = {
    { "fib", &bench_fib }, { "mandelbrot", &bench_mandelbrot }, { "matmul", &bench_matmul },
    { "sieve", &bench_sieve }, { "sort", &bench_sort }, { "collatz", &bench_collatz },
    { "raster", &bench_raster }, { "ptrchase", &bench_ptrchase }, { "hash", &bench_hash },
    { "bst", &bench_bst }, { "rle", &bench_rle }, { "base64", &bench_base64 },
    { "dispatch", &bench_dispatch }, { "nbody", &bench_nbody }, { "stream", &bench_stream },
    { "nqueens", &bench_nqueens }, { "life", &bench_life }, { "hashmap", &bench_hashmap },
    { "sha256", &bench_sha256 }, { "transpose", &bench_transpose }, { "editdist", &bench_editdist },
    { "lz", &bench_lz }, { "crc32", &bench_crc32 }, { "inputlat", &bench_inputlat },
};

fn int main(String[] args) {
    if (args.len < 2) {
        io::printn("usage: main <benchmark>");
        return 0;
    }
    foreach (b : BENCHES) {
        if (b.name == args[1]) {
            b.run();
            return 0;
        }
    }
    io::printfn("unknown benchmark: %s", args[1]);
    return 0;
}
