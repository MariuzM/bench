# C vs C++ vs Jai vs JavaScript vs Odin vs Rust benchmarks

A small head-to-head benchmark suite comparing **C**, **C++**, **Jai**, **JavaScript** (Node.js), **Odin** and **Rust**
on runtime speed, peak memory, binary size, compile time and source size. The same twenty-four workloads are
implemented in each language; a build script compiles the five native suites (and launches the JavaScript suite under
Node), runs every benchmark under `/usr/bin/time`, and prints a side-by-side table.

The Jai side is built with the **official Jai compiler** (Jonathan Blow's closed-beta toolchain, beta 0.2.009), which
uses an LLVM backend — so it lands right alongside the other LLVM-backed native languages.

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
| `collatz`    | 0.42 | 0.42 | 0.42 | 6.44 | 0.42 | 0.42 | c/cpp/jai/odin/rust |
| `fib`        | 2.04 | 2.04 | 2.66 | 6.66 | 2.10 | 2.10 | c/cpp               |
| `mandelbrot` | 0.45 | 0.46 | 0.46 | 0.49 | 0.46 | 0.45 | c/rust              |
| `matmul`     | 0.04 | 0.04 | 0.05 | 0.21 | 0.05 | 0.04 | c/cpp/rust          |
| `sieve`      | 0.10 | 0.10 | 0.14 | 0.20 | 0.10 | 0.10 | c/cpp/odin/rust     |
| `sort`       | 0.20 | 0.20 | 0.22 | 0.49 | 0.20 | 0.20 | c/cpp/odin/rust     |
| `raster`     | 0.26 | 0.26 | 0.38 | 0.50 | 0.23 | 0.22 | rust                |
| `ptrchase`   | 0.35 | 0.35 | 0.36 | 0.48 | 0.37 | 0.36 | c/cpp               |
| `hash`       | 0.19 | 0.19 | 0.19 | 0.22 | 0.19 | 0.19 | c/cpp/jai/odin/rust |
| `bst`        | 0.60 | 0.48 | 0.49 | 0.82 | 0.71 | 0.52 | cpp                 |
| `rle`        | 0.15 | 0.15 | 0.15 | 0.31 | 0.18 | 0.15 | c/cpp/jai/rust      |
| `base64`     | 0.18 | 0.18 | 0.18 | 0.22 | 0.18 | 0.18 | c/cpp/jai/odin/rust |
| `dispatch`   | 0.29 | 0.32 | 0.34 | 2.16 | 0.32 | 0.32 | c                   |
| `nbody`      | 0.30 | 0.30 | 0.30 | 0.37 | 0.30 | 0.30 | c/cpp/jai/odin/rust |
| `stream`     | 0.16 | 0.15 | 0.43 | 0.70 | 0.15 | 0.15 | cpp/odin/rust       |
| `nqueens`    | 0.15 | 0.15 | 0.16 | 0.30 | 0.15 | 0.15 | c/cpp/odin/rust     |
| `life`       | 0.67 | 0.67 | 0.44 | 1.68 | 0.93 | 0.81 | jai                 |
| `hashmap`    | 0.27 | 0.26 | 0.27 | 0.86 | 0.26 | 0.26 | cpp/odin/rust       |
| `sha256`     | 0.29 | 0.29 | 0.36 | 0.81 | 0.33 | 0.29 | c/cpp/rust          |
| `transpose`  | 0.68 | 0.72 | 0.72 | 0.78 | 0.78 | 0.70 | c                   |
| `editdist`   | 0.40 | 0.40 | 0.85 | 1.33 | 0.40 | 0.81 | c/cpp/odin          |
| `lz`         | 1.00 | 1.02 | 0.99 | 2.63 | 1.34 | 1.02 | jai                 |
| `crc32`      | 0.33 | 0.33 | 0.33 | 0.37 | 0.33 | 0.33 | c/cpp/jai/odin/rust |
| `inputlat`   | 0.83 | 0.83 | 0.86 | 1.27 | 0.86 | 0.84 | c/cpp               |

### Rendering throughput (frames per second)

The `raster` benchmark renders 240 frames, so FPS = `240 / wall_time` (higher is better).

| metric       |     c |   cpp |   jai |    js |   odin |   rust | fastest |
| ------------ | ----: | ----: | ----: | ----: | -----: | -----: | ------- |
| `raster` fps | 923.1 | 923.1 | 631.6 | 480.0 | 1043.5 | 1090.9 | rust    |

### Peak memory (MB)

| benchmark    |     c |   cpp |   jai |    js |  odin |  rust | leanest |
| ------------ | ----: | ----: | ----: | ----: | ----: | ----: | ------- |
| `collatz`    |   1.2 |   1.2 |   1.2 |  48.7 |   1.2 |   1.4 | c       |
| `fib`        |   1.2 |   1.2 |   1.2 |  47.6 |   1.2 |   1.4 | c       |
| `mandelbrot` |   1.2 |   1.2 |   1.2 |  47.9 |   1.2 |   1.4 | c       |
| `matmul`     |   7.2 |   7.2 |   7.2 |  51.9 |   7.4 |   7.4 | c       |
| `sieve`      |  48.9 |  48.9 |  48.9 |  96.0 |  49.0 |  49.1 | c       |
| `sort`       |  24.1 |  24.1 |  24.1 |  75.4 |  24.2 |  24.3 | c       |
| `raster`     |   3.9 |   3.9 |   3.9 |  66.5 |   4.0 |   4.1 | c       |
| `ptrchase`   | 123.3 | 123.3 | 123.3 | 173.6 | 123.4 | 123.5 | c       |
| `hash`       |  31.8 |  31.8 |  31.8 |  81.5 |  31.8 |  32.0 | c       |
| `bst`        |  31.8 |  31.8 |  31.8 | 132.3 |  47.2 |  32.0 | jai     |
| `rle`        |  48.4 | 115.7 | 115.7 |  99.3 |  48.4 |  48.6 | c       |
| `base64`     |  24.1 |  24.1 |  24.1 |  79.1 |  24.2 |  24.3 | c       |
| `dispatch`   |  20.3 |  20.4 |  20.4 |  71.3 |  20.4 |  20.5 | c       |
| `nbody`      |   1.3 |   1.3 |   1.3 |  54.4 |   1.4 |   1.5 | c       |
| `stream`     | 184.4 | 184.4 | 184.4 | 234.2 | 184.4 | 184.6 | c       |
| `nqueens`    |   1.2 |   1.2 |   1.2 |  46.9 |   1.3 |   1.4 | c       |
| `life`       |   3.2 |   3.2 |   3.2 |  54.5 |   3.3 |   3.4 | c       |
| `hashmap`    | 129.2 | 129.2 | 129.2 | 179.4 | 129.3 | 129.4 | c       |
| `sha256`     |   5.1 |   5.1 |   5.1 |  61.7 |   5.1 |   5.3 | c       |
| `transpose`  | 129.2 | 129.2 | 129.2 | 179.2 | 129.3 | 129.4 | c       |
| `editdist`   |   1.4 |   1.4 |   1.5 |  49.7 |   1.5 |   1.6 | c       |
| `lz`         |   5.1 |   5.1 |   5.1 |  54.2 |   5.1 |   5.3 | c       |
| `crc32`      |  16.5 |  16.5 |  16.5 |  65.4 |  16.5 |  16.7 | c       |
| `inputlat`   |   1.3 |   1.3 |   1.6 |  71.0 |   1.5 |   1.5 | c       |

### Binary size & compile time

| metric       | c       | cpp     | jai     | js (Node) | odin    | rust    |
| ------------ | ------- | ------- | ------- | --------- | ------- | ------- |
| binary size  | 0.05 MB | 0.05 MB | 0.16 MB | n/a       | 0.23 MB | 0.48 MB |
| compile time | 0.38 s  | 0.52 s  | 0.83 s  | n/a       | 1.41 s  | 0.55 s  |
| code SLOC    | 945     | 915     | 1101    | 1123      | 1137    | 1210    |

`code SLOC` counts non-blank, non-comment source lines (all six suites implement the identical twenty-four benchmarks,
so this is a fair conciseness comparison). Lower is more concise.

JavaScript is JIT-compiled by Node at run time, so it has no ahead-of-time binary or compile step.

**Takeaways:**

- **The native languages are effectively tied** on the LLVM-backed workloads. C, C++, Jai, Odin and Rust all funnel
  through an LLVM backend, so `collatz`, `mandelbrot`, `matmul`, `sort`, `hash`, `rle`, `base64`, `nbody` and `crc32`
  land within noise of each other. With the official Jai compiler, Jai is a peer of the other native backends rather
  than an outlier — its tight integer loops (`matmul`, `sieve`) auto-vectorize just like the rest.
- **Jai wins some workloads outright.** On `life` (the 1024×1024 Game-of-Life stencil) Jai finishes in **0.44 s vs 0.67
  s for C/C++** (Odin 0.93, Rust 0.81), and it edges everyone on `lz` (0.99 s vs 1.00–1.34). Its weak spots are
  `stream` (0.43 s vs 0.15 for the rest — the write-bandwidth triad doesn't get the same vectorized store loop),
  `editdist` (0.85 s vs 0.40 for C/C++/Odin), `sha256` (0.36 vs 0.29) and the recursive `fib` (2.66 s vs ~2.04, ~30%
  back), with Odin and Rust tying near 2.10 s and Node ~3× back at 6.66 s.
- **Rust has its own DP blind spot**: `editdist` runs 0.81 s vs 0.40 for C, C++ and Odin — the lone workload where Rust
  is 2× off the C pace; everywhere else it's on the front row (and it takes `raster` outright).
- **`raster` is the most demanding workload** — a full software 3D pipeline (transform, project, rasterize, z-test,
  shade) per frame. Rust leads at **~1091 FPS**, Odin ~1043, with C/C++ ~923 and Jai ~632. Jai's float-heavy inner
  loops are a touch behind the fastest LLVM backends but well ahead of Node (~480 FPS — respectable for a JIT, but
  carrying a ~66 MB memory floor vs ~4 MB native).
- **`ptrchase` and `transpose` flatten the native field** — one is pure memory _latency_ (a dependent-load pointer
  cycle through 64 MB), the other cache/TLB thrash, so everyone converges (~0.35–0.37 s and ~0.68–0.78 s): they're all
  just waiting on the same DRAM, with no codegen advantage to exploit. These are Node's best relative showings too
  (0.48 s and 0.78 s — typed arrays and a tight loop).
- **`hash`, `base64` and `crc32` are integer-ALU / bit-twiddling tests**: the native backends, Jai included, all tie
  (~0.18–0.19 s and 0.33 s), and Node is within ~1.2× of native — V8 is genuinely good at 32-bit integer work via
  `Math.imul`.
- **`inputlat` flattens the native field like `ptrchase` does** (0.83–0.86 s): the event pipeline is bound by
  unpredictable branches and serially dependent state updates (hit-test scans, bubbling, the timer heap), not codegen,
  so no backend finds anything to vectorize. Node lands closer than usual at 1.27 s (~1.5×) — an integer state machine
  over typed arrays is V8-friendly territory.
- **`bst` leans on each language's heap allocator** (one allocation per node). C++ leads at **0.48 s** with Jai right
  behind (0.49), then Rust 0.52, C 0.60, Odin 0.71 (all in the ~32 MB band, except Odin at ~47 MB), and **Node is
  slowest at 0.82 s** (GC + object headers, ~132 MB). A good reminder that "the allocator" is part of a language's
  performance story.
- **`dispatch` is a trap for the JIT.** Calling four different functions through one pointer table makes the call site
  megamorphic, and **Node can't inline it — 2.16 s, ~7× native** (worse, relatively, than any other benchmark). The
  native backends predict the indirect call and tie at ~0.29–0.34 s.
- **C is consistently the leanest on peak memory** — it has essentially no runtime, so it sits a fraction of a MB below
  everything else on every workload, with Jai right alongside it. The hungriest workloads are `stream` (~184 MB — three
  64 MB arrays) and `hashmap`/`transpose` (~129 MB); Node adds its ~50 MB runtime on top of every one. C and C++ also
  ship the **smallest binaries** (~0.05 MB, single-file `-O3` with no static libc bloat); Jai is ~0.16 MB, between the
  C family and Odin (0.23 MB)/Rust (0.48 MB). (On `rle`, C++ and Jai use ~2× the memory because
  `std::vector`/`NewArray` zero-initialize the worst-case output buffer, making it resident, while C/Odin/Rust leave
  the untouched tail non-resident.)
- **C compiles fastest here** (single-file `cc -O3`, ~0.4 s); C++ and Rust are ~0.5 s, Jai ~0.8 s, and Odin is the
  slowest at ~1.4 s. (The official Jai compiler is a world away from the ~9.7 s the OpenJai build used to take.)
- **C++ is the most concise** at 729 SLOC, just ahead of C (759), with Jai (852), JavaScript (887) and Odin (907)
  behind; **Rust is the most verbose** (933, formatted with `rustfmt` at `max_width = 120`). The gap is mostly
  bookkeeping: Rust spells out `let mut` and `.wrapping_*()` where the C family, Odin and Jai lean on terser implicit
  conversions, wrapping arithmetic, and brace-less single-statement bodies.
- **JavaScript (Node V8) is more competitive than expected** on the hot numeric and integer loops — `matmul`, `sieve`,
  `mandelbrot`, `hash`, `base64`, `nbody`, `crc32` and `transpose` land within a few× (or a few %) of native — but pays
  heavily on branchy/recursive work (`collatz`, `fib`), on **megamorphic dispatch** (`dispatch`, ~7×), on `hashmap`
  (0.86 s vs 0.26, ~3×) and on memory (a ~47 MB+ runtime floor regardless of workload).

Numbers are machine-specific — re-run `./bench.sh` for your own hardware. The Jai numbers reflect the **official Jai
compiler, beta 0.2.009** (see notes below).

## Reproducibility notes

- **C** is built with `cc -O3 -march=native -ffp-contract=off` (single file).
- **C++** is built with `c++ -O3 -march=native -ffp-contract=off -std=c++17`.
- **Jai** is built with `-release`.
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
| OS         | macOS 15.7.7 (build 24G720)                                |
| C / C++    | Apple Clang 17.0.0 (`-O3 -march=native -ffp-contract=off`) |
| Jai        | Jai beta 0.2.009 (`-release`)                              |
| JavaScript | Node.js v24.18.0 (V8)                                      |
| Odin       | dev-2026-08-nightly:512e33e (`-o:speed`)                   |
| Rust       | 1.97.1 (`rustc -O`)                                        |

Absolute timings are machine-specific; re-run `./bench.sh` to get numbers for your own hardware.

## A note on the Jai compiler

The Jai toolchain here is the **official Jai compiler** (Jonathan Blow's closed-beta toolchain, **beta 0.2.009**), built
with `-release`. It uses an LLVM backend, so it generates code on par with the other native languages and needs no
special handling — the suite compiles and runs identically to the C, Odin and Rust builds.

> **History:** earlier versions of this repo built the Jai suite with
> [OpenJai](https://github.com/withlang-dev/open-jai), an MIT-licensed clean-room Jai-compatible compiler. That build
> needed several workarounds (a `fib` warm-up call, float64 _variables_ instead of named constants, and a ~15.6 GB-peak
> `bst` from its simple `New` allocator) and was much slower (e.g. ~94× on `matmul`, ~24 FPS on `raster`). Those
> workarounds have been **removed** now that the official compiler is used.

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
