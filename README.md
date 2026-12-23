# C vs C++ vs Jai vs JavaScript vs Odin vs Rust vs C3 benchmarks

A small head-to-head benchmark suite comparing **C**, **C++**, **Jai**, **JavaScript** (Node.js), **Odin**, **Rust** and
**C3** on runtime speed, peak memory, binary size, compile time and source size. The same twenty-four workloads are
implemented in each language; a build script compiles the six native suites (and launches the JavaScript suite under
Node), runs every benchmark under `/usr/bin/time`, and prints a side-by-side table.

The Jai side is built with **`jaic` 0.47.0** from [Jacket](https://github.com/matteopolak/jacket), an independent Jai
toolchain. Its optimized builds use an LLVM backend — so it lands right alongside the other LLVM-backed native languages.

## Layout

| File         | What it is                                                                         |
| ------------ | ---------------------------------------------------------------------------------- |
| `main.c`     | All twenty-four benchmarks; runs one, chosen by a command-line argument.           |
| `main.cpp`   | The same twenty-four benchmarks in C++.                                            |
| `main.jai`   | The same twenty-four benchmarks in Jai.                                            |
| `main.js`    | The same twenty-four benchmarks in JavaScript (run with Node.js).                  |
| `main.odin`  | The same twenty-four benchmarks in Odin.                                           |
| `main.rs`    | The same twenty-four benchmarks in Rust.                                           |
| `main.c3`    | The same twenty-four benchmarks in C3.                                             |
| `bench.sh`   | Builds/launches all seven language builds, times each benchmark, prints the table. |
| `heatmap.sh` | Turns the table into a color-coded `heatmap.html`.                                 |

Each program runs exactly one benchmark per process (`./prog fib`, `./prog sieve`, …) so peak memory is measured in
isolation.

## The benchmarks

| Name         | What it stresses                                                                                                                                                                                          |
| ------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `collatz`    | Unpredictable branches + integer divide/modulo (Collatz steps for 1..3M).                                                                                                                                 |
| `fib`        | Recursion / function-call overhead (`fib(30..42)`).                                                                                                                                                       |
| `mandelbrot` | Floating-point math, tight scalar loop (1200×1200, 1000 iters).                                                                                                                                           |
| `matmul`     | 32-bit integer compute + cache behaviour (1024×1024 multiply).                                                                                                                                            |
| `sieve`      | Memory-bound streaming over a 50M-byte array.                                                                                                                                                             |
| `sort`       | Quicksort of 3,000,000 integers (compute + memory).                                                                                                                                                       |
| `raster`     | Software 3D renderer: spins a Gouraud-shaded sphere into a 640×480 z-buffered framebuffer for 240 frames (float transform + triangle rasterization).                                                      |
| `ptrchase`   | Memory **latency**: chases a single random pointer cycle through a 64 MB array (dependent loads the prefetcher can't hide). Complements `sieve`'s streaming bandwidth.                                    |
| `hash`       | Integer ALU: 32-bit FNV-1a hashing of a byte buffer (xor + wrapping multiply, no SIMD to exploit).                                                                                                        |
| `bst`        | Heap allocation + pointer chasing: builds a 1M-node binary search tree (one allocation per node) then runs 1M lookups.                                                                                    |
| `rle`        | Branchy byte processing: run-length-encodes a buffer of random runs.                                                                                                                                      |
| `base64`     | Bit manipulation + table lookup: base64-encodes a byte buffer (gather through a 64-entry table).                                                                                                          |
| `dispatch`   | Indirect-branch prediction: applies a stream of ops to an accumulator through a function-pointer table (one indirect call per element). The table order is only known at run time, so no compiler can inline the calls. |
| `nbody`      | Floating-point **latency**: all-pairs gravitational n-body whose per-interaction `1/dist^3` runs a dependent 8-iteration Newton sqrt (only `+ - * /`). Complements `mandelbrot`/`raster`'s FP throughput. |
| `stream`     | Memory **write** bandwidth: STREAM triad `a[i] = b[i] + k*c[i]` over three 64 MB arrays. Complements `sieve`'s streaming reads and `ptrchase`'s latency.                                                  |
| `nqueens`    | Backtracking recursion: counts solutions to 14-queens with the classic bitmask solver (deep recursion like `fib` plus unpredictable pruning branches like `collatz`).                                     |
| `life`       | 2D stencil: steps a 1024×1024 toroidal Conway's Game of Life grid 300 generations, summing 8 wrapped neighbours per cell.                                                                                 |
| `hashmap`    | Open-addressing hash map: 8M inserts + 16M lookups with linear probing. Exercises the probe-sequence access pattern, distinct from `bst`'s pointer chasing.                                               |
| `sha256`     | Crypto mixing: full SHA-256 compression over a 4 MB buffer ×16. Heavy 32-bit rotate/shift/xor/add ALU work; a "real" hash next to `hash` (FNV) and `crc32`.                                               |
| `transpose`  | Cache stride / TLB: naive out-of-place transpose of a 4096×4096 matrix, repeated with src/dst swapped (column-strided writes thrash cache). Complements `matmul`.                                         |
| `editdist`   | Dynamic programming: Levenshtein distance between two 16k-symbol strings via the two-row DP (data-dependent min-of-three table fill).                                                                     |
| `lz`         | Branchy match search: greedy LZ77 over a 4 MB buffer with a 512-byte sliding window. A heavier, more memory-bound cousin of `rle`.                                                                        |
| `crc32`      | Table-driven hashing: builds the standard CRC32 table (poly `0xEDB88320`) then CRCs a 16 MB buffer ×8 (table-lookup gather + shift/xor).                                                                  |
| `inputlat`   | Input **latency**: a simulated interactive UI event pipeline. 20M key/mouse events arrive on a ring-buffer queue and drain through a fixed-timestep 250 Hz frame loop with a serial per-event handler cost; each event's latency (handled − arrived) feeds the checksum. Every pointer event hit-tests a 1024-widget tree through a 16×10 spatial grid and bubbles up the parent chain; hover enter/leave, double-click and drag state are tracked, and held keys fire synthetic key-repeat events through a timer min-heap with their own latency accounting. Branchy dispatch over serially dependent state — a compositor/game input loop in miniature. |

Every benchmark prints a `checksum` line. All seven languages must produce the **same** checksum — that's how the script
proves everyone did identical work before comparing their timings. JavaScript uses `BigInt` for the `sort` benchmark's
64-bit wrapping arithmetic so it stays bit-identical with the native builds. C and C++ are built with
`-ffp-contract=off` so the `mandelbrot` float math doesn't fuse into FMA (which would diverge from the other backends).
The newer benchmarks (`ptrchase`, `hash`, `bst`, `rle`, `base64`, `dispatch`, `stream`, `nqueens`, `life`, `hashmap`,
`sha256`, `transpose`, `editdist`, `lz`, `crc32`, `inputlat`) use only 32-bit wrapping integer arithmetic (an LCG built from
multiply + add), so JavaScript stays bit-identical with `Math.imul` and `| 0`/`>>> 0` instead of `BigInt`. `nbody` is
floating-point but uses only `+ - * /` and a hand-rolled Newton-iteration `sqrt` (no `libm`), so its doubles round
identically across all seven backends, the same trick `raster` uses.

The `raster` benchmark is a real (if tiny) software 3D renderer with no external dependencies — it transforms and
projects a UV-sphere mesh, rasterizes triangles with a z-buffer, and Gouraud-shades them into an in-memory framebuffer,
then folds the framebuffer into the per-frame checksum. To stay bit-identical across all seven languages it uses **only**
`+ - * /` and comparisons: it ships its own polynomial `sin`/`cos` (each language's `libm`/`Math.sin` differs in the
last bits) and avoids `sqrt` entirely (the unit-sphere vertex _is_ its own normal). Because the build script already
times each benchmark, **frames-per-second is simply `240 / wall_time`**, reported in its own table below.

### Fairness rules

- **Same algorithm, same shape.** Every language uses the same loops, data layout and integer widths. Only the spelling
  differs.
- **Each language's own release settings.** Every build is optimized, and tuned for the host CPU where the compiler has a
  switch for it.
- **Bounds checks** are off in Odin (`-no-bounds-check`), as they are in C, C++, C3 and Jai release builds. Rust keeps
  its checks, because removing them would need `unsafe` code.
- **Idiomatic number types.** Jai uses real `u32` arithmetic, and JavaScript keeps hot values as signed 32-bit integers
  where that is measurably faster in V8.

## Running

```sh
./bench.sh
```

Useful overrides:

```sh
RUNS=10 ./bench.sh                 # more repeats (best wall-time is kept)
CC=/path/to/cc CXX=/path/to/c++ JAI=/path/to/jai ODIN=/path/to/odin RUSTC=/path/to/rustc C3C=/path/to/c3c NODE=/path/to/node ./bench.sh
```

Output reports, per benchmark, the best-of-N wall time and peak resident memory for each language and who won, plus
binary size, compile time and source lines of code. The languages take turns on every repeat, so a burst of background
load is spread over all of them.

### Heatmap

`heatmap.sh` turns the table output into a color-coded `heatmap.html` (no dependencies — opens in any browser). Each row
is compared with its best compiled language. Compiled languages are shaded green (the best) → yellow → red (≥1.5× the
best, or ≥4× for binary size, compile time and SLOC). JavaScript has its own blue scale (darkest at ≥8×), so its larger
numbers don't hide the differences between the others:

```sh
./bench.sh > results.txt && ./heatmap.sh results.txt   # from a saved run
./bench.sh | ./heatmap.sh                              # straight from a pipe
```

It writes `./heatmap.html` (override with `HEATMAP_OUT=foo.html`) covering the time, rasterizer-FPS, peak-memory and
binary/compile/SLOC tables.

## Results

Best of 5 runs on the [test system](#test-system) below (lower is better). All twenty-four workloads are measured, and
every one verified bit-identical checksums across all seven languages. "all native" means the six compiled languages tie.

### Wall-clock time (seconds)

| benchmark    |    c |  cpp |  jai |   js | odin | rust |   c3 | fastest               |
| ------------ | ---: | ---: | ---: | ---: | ---: | ---: | ---: | --------------------- |
| `collatz`    | 0.43 | 0.43 | 0.42 | 1.89 | 0.42 | 0.43 | 0.43 | jai/odin              |
| `fib`        | 2.04 | 2.05 | 2.11 | 6.79 | 2.11 | 2.04 | 2.10 | c/rust                |
| `mandelbrot` | 0.45 | 0.45 | 0.45 | 0.57 | 0.45 | 0.45 | 0.46 | c/cpp/jai/odin/rust   |
| `matmul`     | 0.08 | 0.08 | 0.08 | 1.47 | 0.11 | 0.08 | 0.08 | c/cpp/jai/rust/c3     |
| `sieve`      | 0.11 | 0.11 | 0.12 | 0.30 | 0.11 | 0.11 | 0.11 | c/cpp/odin/rust/c3    |
| `sort`       | 0.20 | 0.20 | 0.21 | 0.44 | 0.21 | 0.20 | 0.20 | c/cpp/rust/c3         |
| `raster`     | 0.27 | 0.27 | 0.28 | 0.61 | 0.27 | 0.23 | 0.27 | rust                  |
| `ptrchase`   | 0.54 | 0.46 | 0.43 | 0.68 | 0.46 | 0.47 | 0.48 | jai                   |
| `hash`       | 0.19 | 0.19 | 0.19 | 0.31 | 0.19 | 0.19 | 0.19 | all native            |
| `bst`        | 0.48 | 0.50 | 0.81 | 0.92 | 0.65 | 0.45 | 0.48 | rust                  |
| `rle`        | 0.14 | 0.14 | 0.14 | 0.38 | 0.14 | 0.14 | 0.14 | all native            |
| `base64`     | 0.18 | 0.18 | 0.18 | 0.30 | 0.18 | 0.18 | 0.18 | all native            |
| `dispatch`   | 0.32 | 0.32 | 0.32 | 0.99 | 0.32 | 0.32 | 0.32 | all native            |
| `nbody`      | 0.31 | 0.30 | 0.30 | 0.46 | 0.31 | 0.31 | 0.31 | cpp/jai               |
| `stream`     | 0.15 | 0.15 | 0.15 | 0.79 | 0.15 | 0.16 | 0.15 | c/cpp/jai/odin/c3     |
| `nqueens`    | 0.15 | 0.15 | 0.15 | 0.38 | 0.15 | 0.15 | 0.15 | all native            |
| `life`       | 0.57 | 0.57 | 0.61 | 1.44 | 0.57 | 0.64 | 0.57 | c/cpp/odin/c3         |
| `hashmap`    | 0.28 | 0.28 | 0.29 | 0.78 | 0.28 | 0.28 | 0.29 | c/cpp/odin/rust       |
| `sha256`     | 0.29 | 0.30 | 0.29 | 0.47 | 0.29 | 0.30 | 0.31 | c/jai/odin            |
| `transpose`  | 0.69 | 0.67 | 0.68 | 0.75 | 0.67 | 0.68 | 0.68 | cpp/odin              |
| `editdist`   | 0.40 | 0.40 | 0.40 | 1.42 | 0.40 | 0.40 | 0.40 | all native            |
| `lz`         | 1.02 | 1.01 | 0.99 | 2.74 | 0.99 | 1.11 | 1.07 | jai/odin              |
| `crc32`      | 0.34 | 0.34 | 0.34 | 0.46 | 0.34 | 0.34 | 0.34 | all native            |
| `inputlat`   | 0.85 | 0.85 | 0.81 | 1.41 | 0.84 | 0.85 | 0.85 | jai                   |

### Rendering throughput (frames per second)

The `raster` benchmark renders 240 frames, so FPS = `240 / wall_time` (higher is better).

| metric       |     c |   cpp |   jai |    js |  odin |   rust |    c3 | fastest |
| ------------ | ----: | ----: | ----: | ----: | ----: | -----: | ----: | ------- |
| `raster` fps | 888.9 | 888.9 | 857.1 | 393.4 | 888.9 | 1043.5 | 888.9 | rust    |

### Peak memory (MB)

| benchmark    |     c |   cpp |   jai |    js |  odin |  rust |    c3 | leanest  |
| ------------ | ----: | ----: | ----: | ----: | ----: | ----: | ----: | -------- |
| `collatz`    |   1.6 |   1.7 |   1.8 |  43.5 |   1.8 |   1.9 |   1.8 | c        |
| `fib`        |   1.6 |   1.7 |   1.8 |  42.9 |   1.8 |   1.9 |   1.8 | c        |
| `mandelbrot` |   1.6 |   1.7 |   1.8 |  44.9 |   1.8 |   1.9 |   1.8 | c        |
| `matmul`     |  13.7 |  13.7 |  13.8 |  56.3 |  13.9 |  13.9 |  13.8 | c/cpp    |
| `sieve`      |  49.3 |  49.4 |  49.5 |  91.3 |  49.5 |  49.6 |  49.5 | c        |
| `sort`       |  24.5 |  24.6 |  24.7 |  69.2 |  24.7 |  24.8 |  24.7 | c        |
| `raster`     |   4.4 |   4.4 |   4.5 |  57.7 |   4.5 |   4.6 |   4.4 | c/cpp/c3 |
| `ptrchase`   | 123.8 | 123.8 | 123.9 | 166.8 | 123.9 | 124.0 | 123.9 | c/cpp    |
| `hash`       |  32.2 |  32.2 |  32.3 |  75.7 |  32.3 |  32.4 |  32.3 | c/cpp    |
| `bst`        |  32.3 |  32.3 |  63.0 | 117.1 |  47.8 |  32.6 |  32.4 | c/cpp    |
| `rle`        |  48.8 |  48.8 |  48.9 |  94.3 |  49.0 |  49.0 |  48.9 | c/cpp    |
| `base64`     |  24.5 |  24.6 |  24.7 |  72.7 |  24.7 |  24.8 |  24.7 | c        |
| `dispatch`   |  20.8 |  20.8 |  20.9 |  63.8 |  20.9 |  21.0 |  20.9 | c/cpp    |
| `nbody`      |   1.8 |   1.8 |   1.9 |  48.4 |   2.0 |   2.0 |   1.9 | c/cpp    |
| `stream`     | 184.8 | 184.8 | 184.9 | 229.8 | 185.0 | 185.1 | 184.9 | c/cpp    |
| `nqueens`    |   1.6 |   1.7 |   1.8 |  43.3 |   1.8 |   1.9 |   1.8 | c        |
| `life`       |   3.7 |   3.7 |   3.8 |  48.7 |   3.8 |   3.9 |   3.8 | c/cpp    |
| `hashmap`    | 129.7 | 129.7 | 129.8 | 172.8 | 129.9 | 129.9 | 129.8 | c/cpp    |
| `sha256`     |   5.5 |   5.5 |   5.6 |  51.9 |   5.6 |   5.7 |   5.6 | c/cpp    |
| `transpose`  | 129.7 | 129.7 | 129.8 | 174.5 | 129.9 | 129.9 | 129.8 | c/cpp    |
| `editdist`   |   1.8 |   1.9 |   1.9 |  44.6 |   2.0 |   2.1 |   2.0 | c        |
| `lz`         |   5.5 |   5.5 |   5.6 |  50.1 |   5.6 |   5.7 |   5.6 | c/cpp    |
| `crc32`      |  16.9 |  16.9 |  17.0 |  61.4 |  17.1 |  17.1 |  17.0 | c/cpp    |
| `inputlat`   |   1.7 |   1.8 |   2.0 |  56.8 |   2.0 |   2.0 |   1.9 | c        |

### Binary size & compile time

| metric       | c       | cpp     | jai     | js (Node) | odin    | rust    | c3      |
| ------------ | ------- | ------- | ------- | --------- | ------- | ------- | ------- |
| binary size  | 0.05 MB | 0.05 MB | 0.18 MB | n/a       | 0.20 MB | 0.48 MB | 0.16 MB |
| compile time | 0.24 s  | 0.59 s  | 0.74 s  | n/a       | 1.66 s  | 0.45 s  | 1.02 s  |
| code SLOC    | 949     | 919     | 1184    | 1120      | 1141    | 1289    | 1043    |

`code SLOC` counts non-blank, non-comment source lines (all seven suites implement the identical twenty-four benchmarks).
Lower is more concise, but formatting matters: the Jai, Odin and Rust files list the 64 SHA-256 constants one per line.

JavaScript is JIT-compiled by Node at run time, so it has no ahead-of-time binary or compile step.

**Takeaways:**

- **The native languages are effectively tied.** C, C++, Jai, Odin, Rust and C3 all go through an LLVM backend. With
  matching code and release flags, they land within 0.03 s of each other on 17 of the 24 workloads, and seven are exact ties at
  this resolution (`hash`, `rle`, `base64`, `dispatch`, `nqueens`, `editdist` and `crc32`).
- **`raster` is Rust's win** at **~1044 FPS**, against ~857–889 for the other native languages. Node reaches ~393 FPS.
- **`bst` leans on each language's heap allocator** (one allocation per node). Rust (0.45 s), C, C3 and C++ (0.48–0.50 s)
  use ~32 MB. Odin takes 0.65 s and ~48 MB, and **Jai is slowest of the native languages at 0.81 s** and ~63 MB. The
  allocator is part of a language's performance story.
- **`life`** is a tie at 0.57 s for C, C++, Odin and C3, with Jai at 0.61 s and Rust at 0.64 s.
- **`lz`** has a small spread: Jai and Odin lead at 0.99 s, and Rust is last of the native languages at 1.11 s.
- **`matmul`** is a tie at 0.08 s, except Odin at 0.11 s. **Node is ~18× slower** (1.47 s), its worst result.
- **`ptrchase` and `transpose` measure the memory system**, not the compiler. `ptrchase` and `bst` also vary the most from
  run to run, so gaps there are mostly noise. `transpose` is Node's best showing (0.75 s, ~1.1×).
- **`dispatch`** costs every native language the same 0.32 s. Node needs 0.99 s (~3×), because it can't inline a call
  site that sees four different functions.
- **C is the leanest on peak memory**, with the other native languages at most a fraction of a MB behind, apart from Jai
  and Odin on `bst`. Node adds its ~40 MB runtime on top.
- **C and C++ ship the smallest binaries** (~0.05 MB), then C3 (0.16), Jai (0.18), Odin (0.20) and Rust (0.48).
- **C compiles fastest** (0.24 s), then Rust (0.45), C++ (0.59), Jai (0.74), C3 (1.02) and Odin (1.66). Compile time is a
  single measurement, not a best-of-N.
- **JavaScript (Node V8) is within ~3× of native** on most workloads, and pays the most on `matmul`,
  `stream` (~5×), `collatz` (~4.5×), `editdist` (~3.5×) and `fib` (~3.3×). Node's process start-up is included in every
  timing.

Numbers are machine-specific — re-run `./bench.sh` for your own hardware. The Jai numbers reflect **Jacket's `jaic`
0.47.0**, not the official Jai compiler (see notes below).

## Reproducibility notes

- **C** is built with `cc -O3 -march=native -ffp-contract=off` (single file).
- **C++** is built with `c++ -O3 -march=native -ffp-contract=off -std=c++17`.
- **Jai** is built with `jaic -optimized` (LLVM O2). `bench.sh` calls `jai … -release`; on the test system `jai` is a
  small wrapper that runs `jaic` and turns `-release` into `-optimized`.
- **JavaScript** runs on **Node.js** (no build step; V8 JIT-compiles at startup).
- **Odin** is built with `-o:speed -no-bounds-check -disable-assert -microarch:native`.
- **Rust** is built with `rustc -C opt-level=3 -C target-cpu=native -C codegen-units=1 -C panic=abort` (single file, no
  Cargo).
- **C3** is built with `c3c compile -O3 -g0`. It has no native-CPU switch on arm64.
- Time is the **best** of `RUNS` runs (least affected by OS noise); memory is the **peak** resident set size reported by
  `/usr/bin/time -l`.
- All seven produce identical checksums, so the comparison reflects code generation and runtime, not different
  algorithms.
- The `raster` benchmark renders a fixed **240 frames**; its FPS row is just `240 / best wall time`. It is
  self-contained (own polynomial `sin`/`cos`, no `sqrt`, only `+ - * /`) so every language renders bit-identical frames.
- `bst` allocates one node per insert to exercise each language's heap allocator, and `dispatch` calls through a
  function-pointer table to exercise indirect-branch prediction.
- `matmul` and `dispatch` were changed when C3 was added (`matmul` went from 512×512 64-bit to 1024×1024 32-bit, and
  `dispatch` shuffles its table at run time), so their numbers can't be compared with earlier versions of this page.

## Test system

The numbers in this repo were produced on:

|            |                                                                        |
| ---------- | ---------------------------------------------------------------------- |
| Machine    | Apple MacBook Pro (MacBookPro18,2)                                     |
| CPU        | Apple M1 Max (10 cores), arm64                                         |
| Memory     | 64 GB                                                                  |
| OS         | macOS 27.2.1 (build 26B131)                                            |
| C / C++    | Apple Clang 21.0.0 (`-O3 -march=native -ffp-contract=off`)             |
| Jai        | Jacket `jaic` 0.47.0 (`-optimized`)                                    |
| JavaScript | Node.js v26.10.0 (V8)                                                  |
| Odin       | dev-2026-10:84bc3fc21 (`-o:speed -no-bounds-check -microarch:native`)  |
| Rust       | 1.99.0 (`-C opt-level=3 -C target-cpu=native`)                         |
| C3         | 0.8.7 (`-O3`)                                                          |

Absolute timings are machine-specific; re-run `./bench.sh` to get numbers for your own hardware.

## A note on the Jai compiler

The Jai toolchain here is **`jaic` 0.47.0** from [Jacket](https://github.com/matteopolak/jacket), an independent Jai
toolchain, not Jonathan Blow's official compiler. Optimized builds use its LLVM backend, so it generates code on par with
the other native languages. The first polynomial term in `r_sin` is declared `float64` explicitly, because `jaic` infers
`float32` for it.

> **History:** the first versions of this repo built the Jai suite with
> [OpenJai](https://github.com/withlang-dev/open-jai), which needed several workarounds and was much slower. The next
> ones used the **official Jai compiler, beta 0.2.009**. On the current test system that release no longer links: its
> bundled linker cannot read the newer macOS SDK (`unknown architecture arm64e.x1-macos`).

A few details of the shared algorithm keep the **checksums bit-identical across all seven languages** — they are not
Jai-specific:

- **`sort`** uses an LCG (multiply + add only) rather than an xorshift, and masks each key's high bit
  (`& 0x7FFFFFFF_FFFFFFFF`) so the keys stay below 2^63. Every language does the same, which keeps the generated stream
  and the comparison order identical everywhere.
- **`bst`** masks its keys to below 2^31 (`& 0x7FFFFFFF`) for the same reason.

These are choices in the **cross-language benchmark design**, not properties of the Jai compiler.
