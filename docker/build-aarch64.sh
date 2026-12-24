#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
IMAGE_TAG="${IMAGE_TAG:-open-realm-r36h-aarch64-build:latest}"
BUILD_MODE="${BUILD:-release}"
CLEAN_FIRST="${CLEAN:-0}"

if ! docker image inspect "${IMAGE_TAG}" >/dev/null 2>&1; then
    echo "[docker] Building ${IMAGE_TAG}..."
    docker build -f "${SCRIPT_DIR}/Dockerfile.aarch64" -t "${IMAGE_TAG}" "${SCRIPT_DIR}"
fi

docker run --rm \
    -u "$(id -u):$(id -g)" \
    -v "${REPO_ROOT}:/work" \
    -w /work \
    "${IMAGE_TAG}" bash -c "
        set -euo pipefail
        if [ '${CLEAN_FIRST}' = '1' ]; then
            make clean
        fi
        # Ensure Makefile sees host-independent Linux flags and arm64 sysroot paths.
        export CPATH='/usr/include/aarch64-linux-gnu:/usr/include:/usr/include/SDL2'
        make -j\"\$(nproc)\" \
            -o renderer/conchars_sysfont.h \
            CC='aarch64-linux-gnu-gcc -mcpu=cortex-a35 -mtune=cortex-a35 -DBZ_EXPERIMENTAL_SERVER_WORKER=1' \
            BUILD=${BUILD_MODE} \
            GL_BACKEND=gles3 \
            MSAA=0 \
            FFMPEG=0 \
            openwarcraft3
    "

echo "[ok] Built openwarcraft3 (aarch64, GLES3, MSAA=0, FFMPEG=0) in ${REPO_ROOT}/build/"
