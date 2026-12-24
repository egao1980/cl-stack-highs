#!/usr/bin/env bash
# Build the HiGHS shared library from source into lib/<os>-<arch>/.
# Requires: a C++ compiler, cmake, curl, tar; patchelf on Linux.
# Usage: ./scripts/build-highs.sh
# Env: HIGHS_VERSION (default 1.16.1), DEST_DIR (optional override),
#      TARGET_ARCH (amd64|arm64, default: host; macOS cross-builds either way)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
HIGHS_VERSION="${HIGHS_VERSION:-1.16.1}"
JOBS="$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)"

uname_s="$(uname -s)"
uname_m="$(uname -m)"
case "$uname_s" in
  Linux) os=linux ;;
  Darwin) os=darwin ;;
  *) echo "unsupported OS: $uname_s (Windows: use build-highs.ps1)" >&2; exit 1 ;;
esac
case "$uname_m" in
  x86_64|amd64) arch=amd64 ;;
  aarch64|arm64) arch=arm64 ;;
  *) echo "unsupported arch: $uname_m" >&2; exit 1 ;;
esac
cmake_extra=()
if [[ -n "${TARGET_ARCH:-}" && "$TARGET_ARCH" != "$arch" ]]; then
  [[ "$TARGET_ARCH" == amd64 || "$TARGET_ARCH" == arm64 ]] || { echo "TARGET_ARCH must be amd64 or arm64" >&2; exit 1; }
  [[ "$os" == "darwin" ]] || { echo "TARGET_ARCH=$TARGET_ARCH: cross build only on macOS" >&2; exit 1; }
  arch="$TARGET_ARCH"
  case "$arch" in amd64) cmake_extra+=(-DCMAKE_OSX_ARCHITECTURES=x86_64) ;; arm64) cmake_extra+=(-DCMAKE_OSX_ARCHITECTURES=arm64) ;; esac
fi
if [[ "$os" == "linux" ]]; then
  # The C++ runtime goes into the library: the overlay then needs only glibc.
  cmake_extra+=("-DCMAKE_SHARED_LINKER_FLAGS=-static-libstdc++ -static-libgcc")
fi

OUT="${DEST_DIR:-$ROOT/lib/${os}-${arch}}"
BUILD="$ROOT/build/highs-${HIGHS_VERSION}-${os}-${arch}"
SRC_TGZ="$ROOT/build/highs-${HIGHS_VERSION}.tar.gz"
SRC_URL="https://github.com/ERGO-Code/HiGHS/archive/refs/tags/v${HIGHS_VERSION}.tar.gz"

mkdir -p "$ROOT/build" "$OUT"
if [[ ! -f "$SRC_TGZ" ]]; then
  echo "==> download $SRC_URL"
  curl -fsSL "$SRC_URL" -o "$SRC_TGZ"
fi

rm -rf "$BUILD"
mkdir -p "$BUILD/src"
tar -xzf "$SRC_TGZ" -C "$BUILD/src" --strip-components=1

# BUILD_SHARED_EXTRAS_LIB=OFF links the highs_extras plugin into libhighs: one
# library, nothing loaded by name later.
echo "==> cmake/build HiGHS ${HIGHS_VERSION} -> $OUT"
cmake -S "$BUILD/src" -B "$BUILD/build" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$BUILD/prefix" \
  -DCMAKE_INSTALL_LIBDIR=lib \
  -DBUILD_SHARED_LIBS=ON \
  -DBUILD_SHARED_EXTRAS_LIB=OFF \
  -DBUILD_CXX_EXE=OFF \
  -DBUILD_TESTING=OFF \
  -DBUILD_EXAMPLES=OFF \
  -DZLIB=OFF \
  -DFORTRAN=OFF \
  -DCSHARP=OFF \
  ${cmake_extra[@]+"${cmake_extra[@]}"}
cmake --build "$BUILD/build" -j"$JOBS"
cmake --install "$BUILD/build"

rm -rf "$OUT"
mkdir -p "$OUT"
shopt -s nullglob
libs=(
  "$BUILD/prefix/lib"/libhighs.so*
  "$BUILD/prefix/lib"/libhighs*.dylib
)
if ((${#libs[@]} == 0)); then
  echo "libhighs shared library not found under $BUILD/prefix" >&2
  ls -la "$BUILD/prefix/lib" 2>/dev/null || true
  exit 1
fi
cp -a "${libs[@]}" "$OUT/"

if [[ "$os" == "linux" ]]; then
  if [[ ! -e "$OUT/libhighs.so" ]]; then
    cand="$(ls -1 "$OUT"/libhighs.so.* 2>/dev/null | head -1 || true)"
    [[ -n "$cand" ]] && ln -sfn "$(basename "$cand")" "$OUT/libhighs.so"
  fi
  if command -v patchelf >/dev/null; then
    for f in "$OUT"/libhighs.so*; do
      [[ -f "$f" && ! -L "$f" ]] || continue
      patchelf --set-rpath '$ORIGIN' "$f"
    done
  fi
elif [[ "$os" == "darwin" ]]; then
  if [[ ! -e "$OUT/libhighs.dylib" ]]; then
    cand="$(ls -1 "$OUT"/libhighs.*.dylib 2>/dev/null | head -1 || true)"
    [[ -n "$cand" ]] && ln -sfn "$(basename "$cand")" "$OUT/libhighs.dylib"
  fi
  if command -v install_name_tool >/dev/null; then
    for f in "$OUT"/libhighs*.dylib; do
      [[ -f "$f" && ! -L "$f" ]] || continue
      install_name_tool -id "@loader_path/$(basename "$f")" "$f" 2>/dev/null || true
    done
  fi
fi

echo "==> staged:"
ls -la "$OUT"
echo "OK: HiGHS ${HIGHS_VERSION} -> ${os}/${arch}"
