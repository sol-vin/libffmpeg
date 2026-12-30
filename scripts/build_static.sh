#!/usr/bin/env bash
# ==============================================================================
# sol-vin/libffmpeg — Static LGPLv2.1 FFmpeg 7.1.1 + C Bridge Archive Builder
# ==============================================================================
# Builds trimmed, PIC, static-only FFmpeg 7.1.1 (libavformat, libavcodec,
# libswscale, libswresample, libavutil) + c_src/ffmpeg_crystal_bridge.c into a
# single self-contained static archive:
#   - windows-x86_64      -> rsrc/windows-x86_64/ffmpeg_crystal.lib
#   - linux-x86_64        -> rsrc/linux-x86_64/libffmpeg_crystal.a
#   - macos               -> rsrc/macos/libffmpeg_crystal.a
#   - wasm32-emscripten   -> rsrc/wasm32-emscripten/libffmpeg_crystal.a
# ==============================================================================
set -euo pipefail

TARGET="${1:-native}"
FFMPEG_VERSION="7.1.1"
FFMPEG_URL="https://ffmpeg.org/releases/ffmpeg-${FFMPEG_VERSION}.tar.xz"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
CACHE_ROOT="${LIBFFMPEG_CACHE:-${CITRINE_FFMPEG_CACHE:-${REPO_ROOT}/c_src/build/ffmpeg-cache}}"
JOBS="${LIBFFMPEG_JOBS:-${CITRINE_JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 8)}}"

mkdir -p "${CACHE_ROOT}"

resolve_em_tool() {
  local tool="$1"
  case "$(uname -s)" in
    MINGW*|MSYS*|CYGWIN*)
      command -v "${tool}.bat" 2>/dev/null || command -v "${tool}"
      ;;
    *)
      command -v "${tool}" 2>/dev/null || command -v "${tool}.bat"
      ;;
  esac
}
if [ "${TARGET}" = "native" ]; then
  case "$(uname -s)" in
    Linux*)  TARGET="linux-x86_64" ;;
    Darwin*) TARGET="macos" ;;
    MINGW*|MSYS*|CYGWIN*) TARGET="windows-x86_64" ;;
    *) echo "Unsupported native host: $(uname -s)" >&2; exit 1 ;;
  esac
fi

BUILD_DIR="${CACHE_ROOT}/build-${TARGET}"
PREFIX_DIR="${CACHE_ROOT}/prefix-${TARGET}"
OUT_DIR="${REPO_ROOT}/rsrc/${TARGET}"
mkdir -p "${BUILD_DIR}" "${PREFIX_DIR}" "${OUT_DIR}"

if [ ! -f "${PREFIX_DIR}/lib/libavformat.a" ] && [ ! -f "${PREFIX_DIR}/lib/avformat.lib" ]; then
  TARBALL="${CACHE_ROOT}/ffmpeg-${FFMPEG_VERSION}.tar.xz"
  SRC_DIR="${CACHE_ROOT}/ffmpeg-${FFMPEG_VERSION}"

  if [ ! -f "${SRC_DIR}/configure" ]; then
    if [ ! -f "${TARBALL}" ]; then
      echo "[libffmpeg] Downloading FFmpeg ${FFMPEG_VERSION}..."
      curl -fsSL -o "${TARBALL}.tmp" "${FFMPEG_URL}"
      mv "${TARBALL}.tmp" "${TARBALL}"
    fi
    echo "[libffmpeg] Extracting FFmpeg ${FFMPEG_VERSION}..."
    tar -xf "${TARBALL}" -C "${CACHE_ROOT}"
  fi

  COMMON_FLAGS=(
    --prefix="${PREFIX_DIR}"
    --disable-gpl
    --disable-nonfree
    --enable-static
    --disable-shared
    --disable-programs
    --disable-doc
    --disable-htmlpages
    --disable-manpages
    --disable-podpages
    --disable-txtpages
    --disable-avdevice
    --disable-avfilter
    --disable-postproc
    --disable-network
    --disable-autodetect
    --disable-debug
    --enable-zlib
    --enable-avutil
    --enable-avcodec
    --enable-avformat
    --enable-swresample
    --enable-swscale
    --disable-everything
    --enable-protocol=file,pipe,data
    --enable-demuxer=mov,matroska,avi,mpegps,mpegts,mpegvideo,ogg,flac,mp3,wav,aac,aiff,caf,image2,gif,apng,webp_pipe,png_pipe,bmp_pipe,jpeg_pipe,tiff_pipe,srt,ass,webvtt,rawvideo,pcm_s16le,pcm_s16be,pcm_f32le,pcm_u8
    --enable-muxer=mpeg1system,mpeg2dvd,mpeg2svcd,mpeg2vob,mpegvideo,rawvideo,wav,pcm_s16le,image2
    --enable-decoder=h264,hevc,vp8,vp9,av1,mpeg1video,mpeg2video,mpeg4,mjpeg,png,apng,bmp,targa,webp,gif,tiff,ppm,pgm,pam,rawvideo,mp3,mp3float,vorbis,opus,flac,aac,alac,pcm_s16le,pcm_s16be,pcm_s24le,pcm_s32le,pcm_f32le,pcm_f64le,pcm_u8,adpcm_ima_wav,adpcm_ms,adpcm_psx,subrip,srt,ass,ssa,webvtt,mov_text
    --enable-encoder=mpeg2video,mp2,pcm_s16le,png,bmp,mjpeg,rawvideo
    --enable-parser=h264,hevc,vp8,vp9,av1,mpegvideo,mpeg4video,mpegaudio,aac,flac,opus,vorbis,png,bmp,mjpeg,webp
    --enable-bsf=h264_mp4toannexb,hevc_mp4toannexb,aac_adtstoasc,vp9_superframe
  )

  echo "[libffmpeg] Configuring FFmpeg ${FFMPEG_VERSION} for ${TARGET}..."
  pushd "${BUILD_DIR}" >/dev/null

  case "${TARGET}" in
    wasm32-emscripten)
      EMCC_BIN="$(resolve_em_tool emcc)"
      EMCXX_BIN="$(resolve_em_tool em++)"
      EMAR_BIN="$(resolve_em_tool emar)"
      EMRANLIB_BIN="$(resolve_em_tool emranlib)"
      EMNM_BIN="$(resolve_em_tool emnm)"
      "${SRC_DIR}/configure" \
        "${COMMON_FLAGS[@]}" \
        --enable-cross-compile \
        --target-os=none \
        --arch=wasm32 \
        --cc="${EMCC_BIN}" \
        --cxx="${EMCXX_BIN}" \
        --ar="${EMAR_BIN}" \
        --ranlib="${EMRANLIB_BIN}" \
        --nm="${EMNM_BIN}" \
        --disable-asm \
        --disable-x86asm \
        --disable-inline-asm \
        --disable-pthreads \
        --disable-w32threads \
        --disable-os2threads \
        --enable-pic \
        --extra-cflags="-O3 -fPIC -sUSE_ZLIB=1 -Wno-deprecated-declarations" \
        --extra-ldflags="-sUSE_ZLIB=1"
      make -j"${JOBS}"
      make install
      ;;

    windows-x86_64)
      EXTRA_INC="${LIBFFMPEG_WIN_ZLIB_INC:-${CITRINE_WIN_ZLIB_INC:-}}"
      EXTRA_LIB="${LIBFFMPEG_WIN_ZLIB_LIB:-${CITRINE_WIN_ZLIB_LIB:-}}"
      "${SRC_DIR}/configure" \
        "${COMMON_FLAGS[@]}" \
        --toolchain=msvc \
        --arch=x86_64 \
        --target-os=win64 \
        --disable-asm \
        --disable-x86asm \
        --disable-inline-asm \
        --enable-w32threads \
        --extra-cflags="-MD -O2 ${EXTRA_INC}" \
        --extra-ldflags="${EXTRA_LIB}"
      make -j"${JOBS}"
      make install
      ;;

    linux-x86_64|macos)
      "${SRC_DIR}/configure" \
        "${COMMON_FLAGS[@]}" \
        --disable-x86asm \
        --enable-pthreads \
        --enable-pic \
        --extra-cflags="-O3 -fPIC"
      make -j"${JOBS}"
      make install
      ;;

    *)
      echo "Unknown target: ${TARGET}" >&2
      exit 1
      ;;
  esac

  popd >/dev/null
else
  echo "[libffmpeg] Reusing cached FFmpeg static prefix at ${PREFIX_DIR}"
fi

echo "[libffmpeg] Compiling ffmpeg_crystal_bridge.c and packaging combined static archive for ${TARGET}..."
BRIDGE_SRC="${REPO_ROOT}/c_src/ffmpeg_crystal_bridge.c"
BRIDGE_HDR_DIR="${REPO_ROOT}/c_src"

case "${TARGET}" in
  wasm32-emscripten)
    EMCC_BIN="$(resolve_em_tool emcc)"
    EMAR_BIN="$(resolve_em_tool emar)"
    EMRANLIB_BIN="$(resolve_em_tool emranlib)"
    norm_ar_path() {
      if command -v cygpath >/dev/null 2>&1; then
        cygpath -m "$1"
      else
        echo "$1"
      fi
    }
    BRIDGE_OBJ="$(norm_ar_path "${BUILD_DIR}/ffmpeg_crystal_bridge.o")"
    COMBINED_A="$(norm_ar_path "${OUT_DIR}/libffmpeg_crystal.a")"
    P_LIB="$(norm_ar_path "${PREFIX_DIR}/lib")"
    "${EMCC_BIN}" -O3 -fPIC -sUSE_ZLIB=1 \
      -I"$(norm_ar_path "${BRIDGE_HDR_DIR}")" -I"$(norm_ar_path "${PREFIX_DIR}/include")" \
      -c "$(norm_ar_path "${BRIDGE_SRC}")" -o "${BRIDGE_OBJ}"

    rm -f "${OUT_DIR}/libffmpeg_crystal.a"
    MRI_FILE="${BUILD_DIR}/combine_wasm.mri"
    cat > "${MRI_FILE}" <<EOF
CREATE ${COMBINED_A}
ADDMOD ${BRIDGE_OBJ}
ADDLIB ${P_LIB}/libavformat.a
ADDLIB ${P_LIB}/libavcodec.a
ADDLIB ${P_LIB}/libswscale.a
ADDLIB ${P_LIB}/libswresample.a
ADDLIB ${P_LIB}/libavutil.a
SAVE
END
EOF
    "${EMAR_BIN}" -M < "${MRI_FILE}"
    "${EMRANLIB_BIN}" "${COMBINED_A}"
    ls -lh "${OUT_DIR}/libffmpeg_crystal.a"
    ;;

  windows-x86_64)
    BRIDGE_OBJ="${BUILD_DIR}/ffmpeg_crystal_bridge.obj"
    WIN_BRIDGE_SRC="$(cygpath -w "${BRIDGE_SRC}")"
    WIN_BRIDGE_OBJ="$(cygpath -w "${BRIDGE_OBJ}")"
    WIN_HDR_DIR="$(cygpath -w "${BRIDGE_HDR_DIR}")"
    WIN_INC_DIR="$(cygpath -w "${PREFIX_DIR}/include")"
    cl.exe -nologo -MD -O2 -I"${WIN_HDR_DIR}" -I"${WIN_INC_DIR}" -c "${WIN_BRIDGE_SRC}" -Fo"${WIN_BRIDGE_OBJ}"

    AVF="$(ls "${PREFIX_DIR}/lib/"*avformat* | head -n 1)"
    AVC="$(ls "${PREFIX_DIR}/lib/"*avcodec* | head -n 1)"
    SWS="$(ls "${PREFIX_DIR}/lib/"*swscale* | head -n 1)"
    SWR="$(ls "${PREFIX_DIR}/lib/"*swresample* | head -n 1)"
    AVU="$(ls "${PREFIX_DIR}/lib/"*avutil* | head -n 1)"

    WIN_OUT_LIB="$(cygpath -w "${OUT_DIR}/ffmpeg_crystal.lib")"
    lib.exe -nologo -OUT:"${WIN_OUT_LIB}" \
      "${WIN_BRIDGE_OBJ}" \
      "$(cygpath -w "${AVF}")" \
      "$(cygpath -w "${AVC}")" \
      "$(cygpath -w "${SWS}")" \
      "$(cygpath -w "${SWR}")" \
      "$(cygpath -w "${AVU}")"
    ls -lh "${OUT_DIR}/ffmpeg_crystal.lib"
    ;;

  linux-x86_64)
    BRIDGE_OBJ="${BUILD_DIR}/ffmpeg_crystal_bridge.o"
    cc -O3 -fPIC -I"${BRIDGE_HDR_DIR}" -I"${PREFIX_DIR}/include" -c "${BRIDGE_SRC}" -o "${BRIDGE_OBJ}"
    COMBINED_A="${OUT_DIR}/libffmpeg_crystal.a"
    rm -f "${COMBINED_A}"
    MRI_FILE="${BUILD_DIR}/combine_linux.mri"
    cat > "${MRI_FILE}" <<EOF
CREATE ${COMBINED_A}
ADDMOD ${BRIDGE_OBJ}
ADDLIB ${PREFIX_DIR}/lib/libavformat.a
ADDLIB ${PREFIX_DIR}/lib/libavcodec.a
ADDLIB ${PREFIX_DIR}/lib/libswscale.a
ADDLIB ${PREFIX_DIR}/lib/libswresample.a
ADDLIB ${PREFIX_DIR}/lib/libavutil.a
SAVE
END
EOF
    ar -M < "${MRI_FILE}"
    ranlib "${COMBINED_A}"
    ls -lh "${COMBINED_A}"
    ;;

  macos)
    BRIDGE_OBJ="${BUILD_DIR}/ffmpeg_crystal_bridge.o"
    clang -O3 -fPIC -I"${BRIDGE_HDR_DIR}" -I"${PREFIX_DIR}/include" -c "${BRIDGE_SRC}" -o "${BRIDGE_OBJ}"
    COMBINED_A="${OUT_DIR}/libffmpeg_crystal.a"
    rm -f "${COMBINED_A}"
    libtool -static -o "${COMBINED_A}" \
      "${BRIDGE_OBJ}" \
      "${PREFIX_DIR}/lib/libavformat.a" \
      "${PREFIX_DIR}/lib/libavcodec.a" \
      "${PREFIX_DIR}/lib/libswscale.a" \
      "${PREFIX_DIR}/lib/libswresample.a" \
      "${PREFIX_DIR}/lib/libavutil.a"
    ls -lh "${COMBINED_A}"
    ;;
esac

echo "[libffmpeg] Done building static archive for ${TARGET}!"
