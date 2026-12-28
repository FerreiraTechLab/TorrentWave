#!/usr/bin/env bash
# Compila o libtorrent para Android 64 bits com páginas de 16 KB.
#
# O binário publicado pelo libtorrent_dart usa 4 KB, que a Play Store recusa.
# Rode uma vez após clonar o projeto; o resultado não vai para o git.
#
# Uso: tool/build_libtorrent_android.sh [arm64-v8a|x86_64]...
# Requer: NDK 28 ou mais novo, CMake 3.20+, ninja, perl, make, git e curl.
set -euo pipefail

BINDING=1.2.1
BINDING_COMMIT=bb438e01868da945688ca61f869c4183d7fe695b
BOOST=1.88.0
BOOST_SHA=3621533e820dcab1e8012afd583c0c73cf0f77694952b81352bf38c1488f9cb4
OPENSSL=3.4.8
OPENSSL_SHA=9de9ce2f29e584044ae07ab93fc601637be01fdc91d109c5a655ec7419e6022b
API=24
JOBS="${JOBS:-$(( ($(nproc) + 1) / 2 ))}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$ROOT/build/native"
SDK="${ANDROID_HOME:-$HOME/Android/Sdk}"
NDK="${ANDROID_NDK_HOME:-$(ls -d "$SDK"/ndk/* | sort -V | tail -1)}"
CMAKE="$(command -v cmake || ls "$SDK"/cmake/*/bin/cmake | sort -V | tail -1)"
BIN="$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin"
OUT="$ROOT/third_party/libtorrent_dart/binaries/android/$BINDING"
[ $# -gt 0 ] || set -- arm64-v8a x86_64

fetch() { # url sha256 destino
  [ -f "$3" ] || { curl -fL --retry 3 -o "$3.tmp" "$1" && mv "$3.tmp" "$3"; }
  echo "$2  $3" | sha256sum -c --quiet
}

mkdir -p "$WORK"
if [ ! -d "$WORK/src" ]; then
  git clone --depth 1 --branch "v$BINDING" --recurse-submodules \
    --shallow-submodules https://github.com/SenZmaKi/libtorrent_dart.git "$WORK/src"
fi
if [ "$(git -C "$WORK/src" rev-parse HEAD)" != "$BINDING_COMMIT" ]; then
  echo "A tag v$BINDING não aponta mais para o commit esperado." >&2
  exit 1
fi
if [ ! -d "$WORK/boost/boost" ]; then
  name="boost_${BOOST//./_}"
  fetch "https://archives.boost.io/release/$BOOST/source/$name.tar.gz" \
    "$BOOST_SHA" "$WORK/$name.tar.gz"
  mkdir -p "$WORK/boost"
  tar -xzf "$WORK/$name.tar.gz" -C "$WORK/boost" --strip-components=1 "$name/boost"
  rm "$WORK/$name.tar.gz"
fi
fetch "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL/openssl-$OPENSSL.tar.gz" \
  "$OPENSSL_SHA" "$WORK/openssl-$OPENSSL.tar.gz"

for abi in "$@"; do
  case "$abi" in
    arm64-v8a) target=android-arm64 ;;
    x86_64) target=android-x86_64 ;;
    *) echo "ABI não suportada: $abi" >&2; exit 64 ;;
  esac

  ssl="$WORK/openssl-$abi"
  if [ ! -f "$ssl/lib/libssl.a" ]; then
    rm -rf "$WORK/openssl-build-$abi"
    mkdir "$WORK/openssl-build-$abi"
    tar -xzf "$WORK/openssl-$OPENSSL.tar.gz" -C "$WORK/openssl-build-$abi" --strip-components=1
    (
      cd "$WORK/openssl-build-$abi"
      export ANDROID_NDK_ROOT="$NDK" PATH="$BIN:$PATH"
      perl Configure "$target" no-shared no-tests no-apps --libdir=lib \
        --prefix="$ssl" -D__ANDROID_API__=$API
      make -j"$JOBS" build_libs
      make install_dev
    ) > "$WORK/openssl-$abi.log" 2>&1 || { tail -30 "$WORK/openssl-$abi.log"; exit 1; }
    rm -rf "$WORK/openssl-build-$abi"
  fi

  "$CMAKE" -S "$WORK/src" -B "$WORK/cmake-$abi" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_TOOLCHAIN_FILE="$NDK/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" -DANDROID_PLATFORM="android-$API" -DANDROID_STL=c++_static \
    -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-z,max-page-size=16384" \
    -DHAVE_CXX_ATOMICS_WITHOUT_LIB=ON -DHAVE_CXX_ATOMICS8_WITHOUT_LIB=ON \
    -DHAVE_CXX_ATOMICS64_WITHOUT_LIB=ON \
    -DLTD_OUTPUT_DIR="$WORK/out" -DLTD_TARGET_ARCHITECTURE="$abi" \
    -DLTD_BINARY_LAYOUT_VERSION="$BINDING" -DLTD_BOOST_HEADERS_ROOT="$WORK/boost" \
    -DOPENSSL_ROOT_DIR="$ssl" -DOPENSSL_INCLUDE_DIR="$ssl/include" \
    -DOPENSSL_SSL_LIBRARY="$ssl/lib/libssl.a" \
    -DOPENSSL_CRYPTO_LIBRARY="$ssl/lib/libcrypto.a"
  "$CMAKE" --build "$WORK/cmake-$abi" --target libtorrent_dart --parallel "$JOBS"

  built="$WORK/out/android/$BINDING/$abi/libtorrent-rasterbar.so"
  if "$BIN/llvm-readelf" -lW "$built" | awk '$1 == "LOAD" && $NF != "0x4000" { bad = 1 } END { exit !bad }'; then
    echo "$abi: o binário não ficou alinhado em 16 KB" >&2
    exit 1
  fi
  mkdir -p "$OUT/$abi"
  "$BIN/llvm-strip" --strip-unneeded -o "$OUT/$abi/libtorrent-rasterbar.so" "$built"
  echo "$abi pronto: $OUT/$abi/libtorrent-rasterbar.so"
done
