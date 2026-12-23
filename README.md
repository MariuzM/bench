# C vs C++ vs Jai vs JavaScript vs Odin vs Rust benchmarks

A small head-to-head benchmark suite comparing **C**, **C++**, **Jai**, **JavaScript** (Node.js), **Odin** and **Rust**
on runtime speed, peak memory, binary size, compile time and source size. The same twenty-four workloads are
implemented in each language; a build script compiles the five native suites (and launches the JavaScript suite under
Node), runs every benchmark under `/usr/bin/time`, and prints a side-by-side table.

The Jai side is built with **`jaic` 0.47.0** from [Jacket](https://github.com/matteopolak/jacket), an independent Jai
toolchain. Its optimized builds use an LLVM backend — so it lands right alongside the other LLVM-backed native languages.

## Layout

| File        | What it is                                                                       |
| ----------- | -------------------------------------------------------------------------------- |
| `main.c`    | All twenty-four benchmarks; runs one, chosen by a command-line argument.         |
| `main.cpp`  | The same twenty-four benchmarks in C++.                                          |
| `main.jai`  | The same twenty-four benchmarks in Jai.                                          |
| `main.js`   | The same twenty-four benchmarks in JavaScript (run with Node.js).                |
| `main.odin` | The same twenty-four benchmarks in Odin.                                         |
| `main.rs`   | The same twenty-four benchmarks in Rust.                                         |
| `bench.sh`  | Builds/launches all six language builds, times each benchmark, prints the table. |

Each program runs exactly one benchmark per process (`./prog fib`, `./prog sieve`, …) so peak memory is measured in
isolation.

## The benchmarks

| Name         | What it stresses                                                                                                                                                                                          |
| ------------ | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `collatz`    | Unpredictable branches + integer divide/modulo (Collatz steps for 1..3M).                                                                                                                                 |
| `fib`        | Recursion / function-call overhead (`fib(30..42)`).                                                                                                                                                       |
| `mandelbrot` | Floating-point math, tight scalar loop (1200×1200, 1000 iters).                                                                                                                                           |
| `matmul`     | Integer compute + cache behaviour (512×512 multiply).                                                                                                                                                     |
| `sieve`      | Memory-bound streaming over a 50M-byte array.                                                                                                                                                             |
| `sort`       | Quicksort of 3,000,000 integers (compute + memory).                                                                                                                                                       |
| `raster`     | Software 3D renderer: spins a Gouraud-shaded sphere into a 640×480 z-buffered framebuffer for 240 frames (float transform + triangle rasterization).                                                      |
| `ptrchase`   | Memory **latency**: chases a single random pointer cycle through a 64 MB array (dependent loads the prefetcher can't hide). Complements `sieve`'s streaming bandwidth.                                    |
| `hash`       | Integer ALU: 32-bit FNV-1a hashing of a byte buffer (xor + wrapping multiply, no SIMD to exploit).                                                                                                        |
| `bst`        | Heap allocation + pointer chasing: builds a 1M-node binary search tree (one allocation per node) then runs 1M lookups.                                                                                    |
| `rle`        | Branchy byte processing: run-length-encodes a buffer of random runs.                                                                                                                                      |
| `base64`     | Bit manipulation + table lookup: base64-encodes a byte buffer (gather through a 64-entry table).                                                                                                          |
| `dispatch`   | Indirect-branch prediction: applies a stream of ops to an accumulator through a function-pointer table (one indirect call per element).                                                                   |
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

Every benchmark prints a `checksum` line. All six languages must produce the **same** checksum — that's how the script
proves everyone did identical work before comparing their timings. JavaScript uses `BigInt` for the `sort` benchmark's
64-bit wrapping arithmetic so it stays bit-identical with the native builds. C and C++ are built with
`-ffp-contract=off` so the `mandelbrot` float math doesn't fuse into FMA (which would diverge from the other backends).
The newer benchmarks (`ptrchase`, `hash`, `bst`, `rle`, `base64`, `dispatch`, `stream`, `nqueens`, `life`, `hashmap`,
`sha256`, `transpose`, `editdist`, `lz`, `crc32`, `inputlat`) use only 32-bit wrapping integer arithmetic (an LCG built from
multiply + add), so JavaScript stays bit-identical with `Math.imul`/`>>>0` instead of `BigInt`. `nbody` is
floating-point but uses only `+ - * /` and a hand-rolled Newton-iteration `sqrt` (no `libm`), so its doubles round
identically across all six backends, the same trick `raster` uses.

The `raster` benchmark is a real (if tiny) software 3D renderer with no external dependencies — it transforms and
projects a UV-sphere mesh, rasterizes triangles with a z-buffer, and Gouraud-shades them into an in-memory framebuffer,
then folds the framebuffer into the per-frame checksum. To stay bit-identical across all six languages it uses **only**
`+ - * /` and comparisons: it ships its own polynomial `sin`/`cos` (each language's `libm`/`Math.sin` differs in the
last bits) and avoids `sqrt` entirely (the unit-sphere vertex _is_ its own normal). Because the build script already
times each benchmark, **frames-per-second is simply `240 / wall_time`**, reported in its own table below.

## Running

```sh
./bench.sh
```

Useful overrides:

```sh
RUNS=10 ./bench.sh                 # more repeats (best wall-time is kept)
CC=/path/to/cc CXX=/path/to/c++ JAI=/path/to/jai ODIN=/path/to/odin RUSTC=/path/to/rustc NODE=/path/to/node ./bench.sh
```

Output reports, per benchmark, the best-of-N wall time and peak resident memory for each language and who won, plus
binary size, compile time and source lines of code.

### Heatmap

`heatmap.sh` turns the table output into a color-coded `heatmap.html` (no dependencies — opens in any browser). Each row
is normalized on its own and shaded green (the row's best) → yellow → red (≥4× the best), so wins and blow-ups are
obvious at a glance:

```sh
./bench.sh > results.txt && ./heatmap.sh results.txt   # from a saved run
./bench.sh | ./heatmap.sh                              # straight from a pipe
```

It writes `./heatmap.html` (override with `HEATMAP_OUT=foo.html`) covering the time, rasterizer-FPS, peak-memory and
binary/compile/SLOC tables.

## Results

Best of 3 runs on the [test system](#test-system) below (lower is better). All twenty-four workloads are measured, and
every one verified bit-identical checksums across all six languages before timing.

### Wall-clock time (seconds)

| benchmark    |    c |  cpp |  jai |   js | odin | rust | fastest             |
| ------------ | ---: | ---: | ---: | ---: | ---: | ---: | ------------------- |
| `collatz`    | 0.42 | 0.42 | 0.43 | 7.29 | 0.42 | 0.42 | c/cpp/odin/rust     |
| `fib`        | 2.06 | 2.06 | 2.10 | 6.74 | 2.11 | 2.13 | c/cpp               |
| `mandelbrot` | 0.46 | 0.45 | 0.46 | 0.60 | 0.47 | 0.45 | cpp/rust            |
| `matmul`     | 0.04 | 0.04 | 0.04 | 0.28 | 0.05 | 0.04 | c/cpp/jai/rust      |
| `sieve`      | 0.10 | 0.10 | 0.15 | 0.29 | 0.10 | 0.10 | c/cpp/odin/rust     |
| `sort`       | 0.21 | 0.21 | 0.22 | 0.60 | 0.21 | 0.20 | rust                |
| `raster`     | 0.27 | 0.27 | 0.27 | 0.60 | 0.22 | 0.22 | odin/rust           |
| `ptrchase`   | 0.35 | 0.37 | 0.36 | 0.55 | 0.37 | 0.41 | c                   |
| `hash`       | 0.19 | 0.19 | 0.19 | 0.30 | 0.19 | 0.19 | c/cpp/jai/odin/rust |
| `bst`        | 0.46 | 0.56 | 0.97 | 0.95 | 0.70 | 0.60 | c                   |
| `rle`        | 0.14 | 0.15 | 0.15 | 0.38 | 0.18 | 0.15 | c                   |
| `base64`     | 0.18 | 0.18 | 0.18 | 0.31 | 0.18 | 0.18 | c/cpp/jai/odin/rust |
| `dispatch`   | 0.32 | 0.33 | 0.33 | 2.28 | 0.33 | 0.33 | c                   |
| `nbody`      | 0.31 | 0.31 | 0.30 | 0.46 | 0.30 | 0.30 | jai/odin/rust       |
| `stream`     | 0.16 | 0.16 | 0.16 | 0.77 | 0.16 | 0.15 | rust                |
| `nqueens`    | 0.15 | 0.15 | 0.15 | 0.37 | 0.15 | 0.15 | c/cpp/jai/odin/rust |
| `life`       | 0.59 | 0.59 | 0.62 | 1.77 | 0.94 | 0.81 | c/cpp               |
| `hashmap`    | 0.26 | 0.26 | 0.27 | 0.97 | 0.26 | 0.27 | c/cpp/odin          |
| `sha256`     | 0.29 | 0.31 | 0.38 | 0.56 | 0.34 | 0.30 | c                   |
| `transpose`  | 0.67 | 0.69 | 0.68 | 0.75 | 0.68 | 0.73 | c                   |
| `editdist`   | 0.40 | 0.40 | 0.40 | 1.42 | 0.40 | 0.40 | c/cpp/jai/odin/rust |
| `lz`         | 1.02 | 1.00 | 0.99 | 2.72 | 1.35 | 1.05 | jai                 |
| `crc32`      | 0.34 | 0.34 | 0.34 | 0.47 | 0.34 | 0.34 | c/cpp/jai/odin/rust |
| `inputlat`   | 0.87 | 0.87 | 0.86 | 1.43 | 0.90 | 0.86 | jai/rust            |

### Rendering throughput (frames per second)

The `raster` benchmark renders 240 frames, so FPS = `240 / wall_time` (higher is better).

| metric       |     c |   cpp |   jai |    js |   odin |   rust | fastest   |
| ------------ | ----: | ----: | ----: | ----: | -----: | -----: | --------- |
| `raster` fps | 888.9 | 888.9 | 888.9 | 400.0 | 1090.9 | 1090.9 | odin/rust |

### Peak memory (MB)

| benchmark    |     c |   cpp |   jai |    js |  odin |  rust | leanest |
| ------------ | ----: | ----: | ----: | ----: | ----: | ----: | ------- |
| `collatz`    |   1.7 |   1.7 |   1.8 |  43.2 |   1.8 |   1.9 | c       |
| `fib`        |   1.7 |   1.7 |   1.7 |  42.7 |   1.8 |   1.9 | c       |
| `mandelbrot` |   1.7 |   1.7 |   1.8 |  44.4 |   1.8 |   1.9 | c       |
| `matmul`     |   7.7 |   7.7 |   7.8 |  46.5 |   7.9 |   7.9 | c       |
| `sieve`      |  49.4 |  49.4 |  49.4 |  91.4 |  49.5 |  49.6 | c       |
| `sort`       |  24.6 |  24.6 |  24.7 |  69.2 |  24.7 |  24.8 | c       |
| `raster`     |   4.4 |   4.4 |   4.5 |  58.0 |   4.5 |   4.6 | c       |
| `ptrchase`   | 123.8 | 123.8 | 123.9 | 166.7 | 123.9 | 124.0 | c       |
| `hash`       |  32.2 |  32.2 |  32.3 |  75.5 |  32.3 |  32.4 | c       |
| `bst`        |  32.4 |  32.4 |  63.1 | 117.1 |  47.8 |  32.6 | c       |
| `rle`        |  48.8 | 116.2 | 116.2 |  94.0 |  49.0 |  49.0 | c       |
| `base64`     |  24.6 |  24.6 |  24.6 |  72.7 |  24.7 |  24.8 | c       |
| `dispatch`   |  20.8 |  20.8 |  20.9 |  66.0 |  20.9 |  21.0 | c       |
| `nbody`      |   1.8 |   1.8 |   1.9 |  48.0 |   2.0 |   2.0 | c       |
| `stream`     | 184.9 | 184.9 | 184.9 | 229.2 | 185.0 | 185.1 | c       |
| `nqueens`    |   1.7 |   1.7 |   1.8 |  42.9 |   1.8 |   1.9 | c       |
| `life`       |   3.7 |   3.7 |   3.8 |  48.3 |   3.9 |   3.9 | c       |
| `hashmap`    | 129.7 | 129.7 | 129.8 | 174.5 | 129.9 | 129.9 | c       |
| `sha256`     |   5.5 |   5.5 |   5.6 |  52.1 |   5.7 |   5.7 | c       |
| `transpose`  | 129.7 | 129.7 | 129.8 | 174.3 | 129.9 | 129.9 | c       |
| `editdist`   |   1.9 |   1.9 |   2.0 |  44.1 |   2.0 |   2.1 | c       |
| `lz`         |   5.5 |   5.5 |   5.6 |  49.8 |   5.7 |   5.7 | c       |
| `crc32`      |  17.0 |  17.0 |  17.0 |  61.6 |  17.1 |  17.2 | c       |
| `inputlat`   |   1.8 |   1.8 |   2.2 |  55.6 |   2.0 |   2.0 | c       |

### Binary size & compile time

| metric       | c       | cpp     | jai     | js (Node) | odin    | rust    |
| ------------ | ------- | ------- | ------- | --------- | ------- | ------- |
| binary size  | 0.05 MB | 0.05 MB | 0.18 MB | n/a       | 0.23 MB | 0.49 MB |
| compile time | 0.23 s  | 0.74 s  | 0.70 s  | n/a       | 2.29 s  | 1.46 s  |
| code SLOC    | 945     | 915     | 1101    | 1123      | 1137    | 1210    |

`code SLOC` counts non-blank, non-comment source lines (all six suites implement the identical twenty-four benchmarks,
so this is a fair conciseness comparison). Lower is more concise.

JavaScript is JIT-compiled by Node at run time, so it has no ahead-of-time binary or compile step.

**Takeaways:**

- **The native languages are effectively tied** on the LLVM-backed workloads. C, C++, Jai, Odin and Rust all funnel
  through an LLVM backend, so `collatz`, `mandelbrot`, `matmul`, `sort`, `hash`, `rle`, `base64`, `nbody` and `crc32`
  land within noise of each other. Jai built with Jacket's `jaic` is a peer of the other native backends rather than an
  outlier — it matches C to within 0.02 s on `matmul`, `stream`, `editdist` and `raster`.
- **Jai's weak spots** are `bst` (0.97 s vs 0.46 for C), `sieve` (0.15 s vs 0.10) and `sha256` (0.38 s vs 0.29). It edges
  everyone on `lz` (0.99 s vs 1.00–1.35), and on `life` (the 1024×1024 Game-of-Life stencil) it sits just behind C/C++
  (0.62 s vs 0.59), ahead of Rust (0.81) and Odin (0.94). On the recursive `fib` the native field is within ~3%
  (2.06–2.13 s), with Node ~3× back at 6.74 s.
- **`editdist` is a five-way native tie** at 0.40 s, with Node at 1.42 s.
- **`raster` is the most demanding workload** — a full software 3D pipeline (transform, project, rasterize, z-test,
  shade) per frame. Odin and Rust lead at **~1091 FPS**, with C, C++ and Jai level at ~889. All are well ahead of Node
  (~400 FPS — respectable for a JIT, but peaking at ~58 MB vs ~4.5 MB native).
- **`ptrchase` and `transpose` flatten the native field** — one is pure memory _latency_ (a dependent-load pointer
  cycle through 64 MB), the other cache/TLB thrash, so everyone converges (~0.35–0.41 s and ~0.67–0.73 s): they're all
  just waiting on the same DRAM, with no codegen advantage to exploit. `transpose` is Node's best relative showing
  (0.75 s, ~1.1×). Memory-bound timings, `ptrchase` and `bst` especially, also vary the most from run to run, so small
  gaps there are noise.
- **`hash`, `base64` and `crc32` are integer-ALU / bit-twiddling tests**: the native backends, Jai included, all tie
  (~0.18–0.19 s and 0.34 s), and Node is within ~1.4–1.7× of native. About 0.1 s of every Node timing is process
  start-up, which accounts for most of that gap.
- **`inputlat` flattens the native field like `ptrchase` does** (0.86–0.90 s): the event pipeline is bound by
  unpredictable branches and serially dependent state updates (hit-test scans, bubbling, the timer heap), not codegen,
  so no backend finds anything to vectorize. Node lands closer than usual at 1.43 s (~1.7×) — an integer state machine
  over typed arrays is V8-friendly territory.
- **`bst` leans on each language's heap allocator** (one allocation per node). C leads at **0.46 s**, then C++ 0.56, Rust
  0.60 (all ~32 MB) and Odin 0.70 (~48 MB). **Jai is slowest at 0.97 s** and uses ~63 MB, about twice C on both counts,
  with Node next to it at 0.95 s (~117 MB). A good reminder that "the allocator" is part of a language's performance
  story.
- **`dispatch` is a trap for the JIT.** Calling four different functions through one pointer table makes the call site
  megamorphic, and **Node can't inline it — 2.28 s, ~7× native**. The native backends predict the indirect call and tie
  at ~0.32–0.33 s.
- **C is consistently the leanest on peak memory** — it has essentially no runtime, so it sits level with or a fraction
  of a MB below everything else on almost every workload. The hungriest workloads are `stream` (~185 MB — three
  64 MB arrays) and `hashmap`/`transpose` (~130 MB); Node adds its ~40 MB runtime on top of every one. C and C++ also
  ship the **smallest binaries** (~0.05 MB, single-file `-O3` with no static libc bloat); Jai is ~0.18 MB, between the
  C family and Odin (0.23 MB)/Rust (0.49 MB). (On `rle`, C++ and Jai use ~2× the memory because
  `std::vector`/`NewArray` zero-initialize the worst-case output buffer, making it resident, while C/Odin/Rust leave
  the untouched tail non-resident.)
- **C compiles fastest here** (single-file `cc -O3`, ~0.2 s); Jai and C++ are ~0.7 s, Rust ~1.5 s, and Odin is the
  slowest at ~2.3 s. Compile time is a single measurement, not a best-of-N.
- **C++ is the most concise** at 915 SLOC, just ahead of C (945), with Jai (1101), JavaScript (1123) and Odin (1137)
  behind; **Rust is the most verbose** (1210, formatted with `rustfmt` at `max_width = 120`). The gap is mostly
  bookkeeping: Rust spells out `let mut` and `.wrapping_*()` where the C family, Odin and Jai lean on terser implicit
  conversions, wrapping arithmetic, and brace-less single-statement bodies.
- **JavaScript (Node V8) is more competitive than expected** on the hot numeric and integer loops — `matmul`, `sieve`,
  `mandelbrot`, `hash`, `base64`, `nbody`, `crc32` and `transpose` land within a few× (or a few %) of native — but pays
  heavily on branchy/recursive work (`collatz`, `fib`), on **megamorphic dispatch** (`dispatch`, ~7×), on `hashmap`
  (0.97 s vs 0.26, ~4×) and on memory (a ~43 MB+ runtime floor regardless of workload).

Numbers are machine-specific — re-run `./bench.sh` for your own hardware. The Jai numbers reflect **Jacket's `jaic`
0.47.0**, not the official Jai compiler (see notes below).

## Reproducibility notes

- **C** is built with `cc -O3 -march=native -ffp-contract=off` (single file).
- **C++** is built with `c++ -O3 -march=native -ffp-contract=off -std=c++17`.
- **Jai** is built with `jaic -optimized` (LLVM O2). `bench.sh` calls `jai … -release`; on the test system `jai` is a
  small wrapper that runs `jaic` and turns `-release` into `-optimized`.
- **JavaScript** runs on **Node.js** (no build step; V8 JIT-compiles at startup).
- **Odin** is built with `-o:speed`.
- **Rust** is built with `rustc -O` (single file, no Cargo).
- Time is the **best** of `RUNS` runs (least affected by OS noise); memory is the **peak** resident set size reported by
  `/usr/bin/time -l`.
- All six produce identical checksums, so the comparison reflects code generation and runtime, not different algorithms.
- The `raster` benchmark renders a fixed **240 frames**; its FPS row is just `240 / best wall time`. It is
  self-contained (own polynomial `sin`/`cos`, no `sqrt`, only `+ - * /`) so every language renders bit-identical frames.
- Most newer benchmarks (`ptrchase`, `hash`, `bst`, `rle`, `base64`, `dispatch`, `stream`, `nqueens`, `life`, `hashmap`,
  `sha256`, `transpose`, `editdist`, `lz`, `crc32`) use only **32-bit wrapping** integer arithmetic, so JavaScript stays
  bit-identical with `Math.imul`/`>>>0` (no `BigInt`). `bst` allocates one node per insert to exercise each language's
  heap allocator, and `dispatch` calls through a function-pointer table to exercise indirect-branch prediction. `nbody`
  is the lone floating-point addition here; like `raster` it ships its own polynomial-free Newton `sqrt` and touches
  only `+ - * /`, so all six backends agree to the bit.

## Test system

The numbers in this repo were produced on:

|            |                                                            |
| ---------- | ---------------------------------------------------------- |
| Machine    | Apple MacBook Pro (MacBookPro18,2)                         |
| CPU        | Apple M1 Max (10 cores), arm64                             |
| Memory     | 64 GB                                                      |
| OS         | macOS 27.2.1 (build 26B131)                                |
| C / C++    | Apple Clang 21.0.0 (`-O3 -march=native -ffp-contract=off`) |
| Jai        | Jacket `jaic` 0.47.0 (`-optimized`)                        |
| JavaScript | Node.js v26.10.0 (V8)                                      |
| Odin       | dev-2026-10:84bc3fc21 (`-o:speed`)                         |
| Rust       | 1.99.0 (`rustc -O`)                                        |

Absolute timings are machine-specific; re-run `./bench.sh` to get numbers for your own hardware.

## A note on the Jai compiler

The Jai toolchain here is **`jaic` 0.47.0** from [Jacket](https://github.com/matteopolak/jacket), an independent Jai
toolchain, not Jonathan Blow's official compiler. Optimized builds use its LLVM backend, so it generates code on par with
the other native languages. The suite needed one change to compile with it: the first polynomial term in `r_sin` is now
declared `float64` explicitly, because `jaic` infers `float32` for it.

> **History:** the first versions of this repo built the Jai suite with
> [OpenJai](https://github.com/withlang-dev/open-jai), which needed several workarounds and was much slower. The next
> ones used the **official Jai compiler, beta 0.2.009**. On the current test system that release no longer links: its
> bundled linker cannot read the newer macOS SDK (`unknown architecture arm64e.x1-macos`).

A few details of the shared algorithm remain, and they keep the **checksums bit-identical across all six languages** —
they are not Jai-specific:

- **`sort`** uses an LCG (multiply + add only) rather than an xorshift, and masks each key's high bit
  (`& 0x7FFFFFFF_FFFFFFFF`) so the keys stay below 2^63. Every language does the same, which keeps the generated stream
  and the comparison order identical everywhere.
- **`bst`** masks its keys to below 2^31 (`& 0x7FFFFFFF`) for the same reason.
- The six **32-bit** benchmarks (`ptrchase`, `hash`, `bst`, `rle`, `base64`, `dispatch`) do their wrapping arithmetic in
  `u64` and mask with `& 0xFFFFFFFF`, matching the other languages' `u32` wraparound (and JavaScript's
  `Math.imul`/`>>>0`).

These are choices in the **cross-language benchmark design**, not properties of the Jai compiler.
