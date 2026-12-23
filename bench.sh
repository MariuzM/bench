#!/usr/bin/env bash
#
# Builds the C, C++, Jai, Odin, Rust and C3 benchmark suites (and the JavaScript suite,
# run under Node.js), runs each benchmark under /usr/bin/time, and prints a
# side-by-side comparison of wall-clock time, peak memory (RSS), binary size and
# compile time. Each benchmark prints a "checksum" line; the script verifies
# every language agrees on it before trusting the numbers.
#
# JavaScript is interpreted/JIT-compiled by Node at run time, so it has no
# ahead-of-time binary or compile step (shown as "n/a" in those rows).
#
# Env overrides: CC, CXX, JAI, ODIN, RUSTC, C3C (compiler paths), NODE
# (runtime), RUNS (timed repeats). Written for bash 3.2 (macOS default), so it
# uses indirect variable references instead of associative arrays.

set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
# Defaults assume each tool is on your PATH. Override any of them with an env
# var if yours lives elsewhere, e.g. ODIN=/opt/odin/odin ./bench.sh
JAI="${JAI:-jai}"
RUSTC="${RUSTC:-rustc}"
ODIN="${ODIN:-odin}"
CC="${CC:-cc}"
CXX="${CXX:-c++}"
NODE="${NODE:-node}"
C3C="${C3C:-c3c}"
RUNS="${RUNS:-3}"
BENCHMARKS=(collatz fib mandelbrot matmul sieve sort raster ptrchase hash bst rle base64 dispatch nbody stream nqueens life hashmap sha256 transpose editdist lz crc32 inputlat)
LANGS=(c cpp jai js odin rust c3)
# Frames rendered by the `raster` benchmark (must match RASTER_FRAMES in the
# source files); used to derive frames-per-second from the measured wall time.
RASTER_FRAMES=240

BIN="$ROOT/bin"
mkdir -p "$BIN"
TMP="$(mktemp -d)"
# Clean up the temp dir and all build artifacts (bin/, and Jai's ./main,
# .build/ and main.dSYM) on exit.
trap 'rm -rf "$TMP" "$BIN" "$ROOT/.build" "$ROOT/main" "$ROOT/main.dSYM"' EXIT

# --- helpers ---------------------------------------------------------------

# Run "$@" once under /usr/bin/time -l; echo "real_seconds rss_bytes checksum".
time_once() {
  local real rss ck
  /usr/bin/time -l "$@" >"$TMP/o" 2>"$TMP/t"
  real=$(awk '/ real/ {print $1; exit}' "$TMP/t")
  rss=$(awk '/maximum resident set size/ {print $1; exit}' "$TMP/t")
  ck=$(awk '/checksum/ {print $2; exit}' "$TMP/o")
  echo "$real $rss ${ck:-none}"
}

human_mb() { awk -v b="$1" 'BEGIN { printf "%.1f", b / 1048576 }'; }

# Map a language to its single source file.
src_of() {
  case "$1" in
    c) echo "$ROOT/main.c" ;;
    cpp) echo "$ROOT/main.cpp" ;;
    jai) echo "$ROOT/main.jai" ;;
    js) echo "$ROOT/main.js" ;;
    odin) echo "$ROOT/main.odin" ;;
    rust) echo "$ROOT/main.rs" ;;
    c3) echo "$ROOT/main.c3" ;;
  esac
}

# Source lines of code: non-blank lines that aren't pure line comments. All the
# suites use `//` line comments and none use block comments, so this is a fair
# conciseness measure across languages.
sloc_of() {
  grep -vE '^[[:space:]]*(//|#)' "$1" | grep -vcE '^[[:space:]]*$'
}

# Echo the language with the smallest value for benchmark $2, reading from the
# variables named "$1_<lang>_<bench>" (e.g. T_rust_fib).
min_lang() {
  local prefix=$1 bench=$2 best="" bestv="" l vname v
  for l in "${LANGS[@]}"; do
    vname="${prefix}_${l}_${bench}"
    v=${!vname}
    if [ -z "$bestv" ] || awk -v a="$v" -v b="$bestv" 'BEGIN{exit !(a<b)}'; then
      bestv=$v
      best=$l
    fi
  done
  echo "$best"
}

# --- build -----------------------------------------------------------------

echo "Building (C -O3 / C++ -O3 / Jai release / Odin -o:speed / Rust -O3 / C3 -O3; JS = Node)..."

# -ffp-contract=off keeps mandelbrot's float math bit-identical with the other
# LLVM backends, which don't fuse multiply-add by default.
BINOF_c="$BIN/c_bench"
BUILD_c=$(/usr/bin/time -p "$CC" -O3 -march=native -ffp-contract=off "$ROOT/main.c" \
  -o "$BINOF_c" 2>&1 | awk '/real/ {print $2; exit}')

BINOF_cpp="$BIN/cpp_bench"
BUILD_cpp=$(/usr/bin/time -p "$CXX" -O3 -march=native -ffp-contract=off -std=c++17 "$ROOT/main.cpp" \
  -o "$BINOF_cpp" 2>&1 | awk '/real/ {print $2; exit}')

# Jai's default metaprogram emits the executable next to the source as ./main
# (with .build/ intermediates and a main.dSYM bundle) and ignores output-path
# flags, so build there and copy the result into bin/.
( cd "$ROOT" && /usr/bin/time -p "$JAI" main.jai -release -quiet >/dev/null 2>"$TMP/jb"
  awk '/real/ {print $2; exit}' "$TMP/jb" >"$TMP/jbt" )
BUILD_jai=$(cat "$TMP/jbt")
BINOF_jai="$BIN/jai_bench"
cp "$ROOT/main" "$BINOF_jai"

BINOF_rust="$BIN/rust_bench"
BUILD_rust=$(/usr/bin/time -p "$RUSTC" -C opt-level=3 -C target-cpu=native -C codegen-units=1 -C panic=abort \
  "$ROOT/main.rs" -o "$BINOF_rust" 2>&1 | awk '/real/ {print $2; exit}')

BINOF_odin="$BIN/odin_bench"
BUILD_odin=$(cd "$TMP" && /usr/bin/time -p "$ODIN" build "$ROOT/main.odin" -file \
  -o:speed -no-bounds-check -disable-assert -microarch:native -out:"$BINOF_odin" 2>&1 | awk '/real/ {print $2; exit}')

BINOF_c3="$BIN/c3_bench"
BUILD_c3=$(cd "$TMP" && /usr/bin/time -p "$C3C" compile -O3 -g0 -o "$BINOF_c3" "$ROOT/main.c3" 2>&1 \
  | awk '/real/ {print $2; exit}')

# JavaScript has no compile step: wrap "node main.js" in a tiny launcher so the
# generic runner can invoke it like any other benchmark binary.
BINOF_js="$BIN/js_bench"
printf '#!/bin/sh\nexec "%s" "%s" "$@"\n' "$NODE" "$ROOT/main.js" >"$BINOF_js"
chmod +x "$BINOF_js"
BUILD_js="n/a"

for l in "${LANGS[@]}"; do
  if [ "$l" = "js" ]; then SIZE_js="n/a"; continue; fi
  bvar="BINOF_$l"
  eval "SIZE_$l=\$(stat -f%z \"\${$bvar}\")"
done

# --- measure ---------------------------------------------------------------

echo "Running each benchmark ${RUNS}x (best wall-time, peak RSS)..."
for b in "${BENCHMARKS[@]}"; do
  printf "  %-12s" "$b"
  ck0=""; ok=1
  for ((r = 0; r < RUNS; r++)); do
    for l in "${LANGS[@]}"; do
      bvar="BINOF_$l"; tvar="T_${l}_${b}"; mvar="M_${l}_${b}"
      read -r t m c <<<"$(time_once "${!bvar}" "$b")"
      if [ "$r" = 0 ] || awk -v a="$t" -v b="${!tvar}" 'BEGIN{exit !(a<b)}'; then eval "$tvar=$t"; fi
      if [ "$r" = 0 ] || [ "$m" -gt "${!mvar}" ]; then eval "$mvar=$m"; fi
      [ -z "$ck0" ] && ck0=$c
      if [ "$c" != "$ck0" ] || [ "$c" = none ]; then ok=0; fi
    done
  done
  if [ "$ok" = 1 ]; then printf " checksum ok (%s)\n" "$ck0"
  else printf " CHECKSUM MISMATCH\n"; fi
done

# --- report ----------------------------------------------------------------

echo
echo "================================== TIME (s) =================================="
printf "%-12s" "benchmark"
for l in "${LANGS[@]}"; do printf " | %8s" "$l"; done
printf " | %s\n" "fastest"
echo "------------------------------------------------------------------------------"
for b in "${BENCHMARKS[@]}"; do
  printf "%-12s" "$b"
  for l in "${LANGS[@]}"; do vname="T_${l}_${b}"; printf " | %8s" "${!vname}"; done
  printf " | %s\n" "$(min_lang T "$b")"
done

echo
echo "================================ RASTER FPS =================================="
echo "Software 3D rasterizer: $RASTER_FRAMES frames / best wall time (higher better)."
printf "%-12s" "frames/s"
for l in "${LANGS[@]}"; do
  vname="T_${l}_raster"; t=${!vname}
  printf " | %8s" "$(awk -v f="$RASTER_FRAMES" -v t="$t" 'BEGIN { if (t > 0) printf "%.1f", f / t; else printf "n/a" }')"
done
printf " | %s\n" "$(min_lang T raster)"
echo "(fastest wall-time on raster = highest FPS: $(min_lang T raster))"

echo
echo "================================= PEAK (MB) =================================="
printf "%-12s" "benchmark"
for l in "${LANGS[@]}"; do printf " | %8s" "$l"; done
printf " | %s\n" "leanest"
echo "------------------------------------------------------------------------------"
for b in "${BENCHMARKS[@]}"; do
  printf "%-12s" "$b"
  for l in "${LANGS[@]}"; do vname="M_${l}_${b}"; printf " | %8s" "$(human_mb "${!vname}")"; done
  printf " | %s\n" "$(min_lang M "$b")"
done

echo
echo "============================ BINARY SIZE / COMPILE ==========================="
printf "%-12s" "binary MB"
for l in "${LANGS[@]}"; do
  vname="SIZE_$l"; v=${!vname}
  if [ "$v" = "n/a" ]; then printf " | %8s" "n/a"; else printf " | %8s" "$(awk -v b="$v" 'BEGIN { printf "%.2f", b / 1048576 }')"; fi
done
printf "\n"
printf "%-12s" "compile s"
for l in "${LANGS[@]}"; do vname="BUILD_$l"; printf " | %8s" "${!vname}"; done
printf "\n"
printf "%-12s" "code SLOC"
for l in "${LANGS[@]}"; do printf " | %8s" "$(sloc_of "$(src_of "$l")")"; done
printf "\n"
echo "=============================================================================="
echo "time = best of $RUNS runs (lower better); peak MB = max resident set size."
echo "code SLOC = non-blank, non-comment source lines (lower = more concise)."
