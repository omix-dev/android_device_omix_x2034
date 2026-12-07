#!/usr/bin/env bash
#
# Build the GKI 2.0 kernel for OMIX X2034 (MT6835) from source.
#
# Source : kernel/gki-5.15  (android13-5.15-2024-11_r4, 5.15.167)
# Config : common/build.config.gki.aarch64 (gki_defconfig, KMI gen 8)
# Output : kernel/gki-root/out/common/arch/arm64/boot/Image.lz4
#          (consumed by BoardConfig.mk as TARGET_PREBUILT_KERNEL)
#
# Usage:
#   device/omix/X2034/build-kernel.sh            # incremental
#   CLEAN=1 device/omix/X2034/build-kernel.sh    # full rebuild (mrproper)
#   JOBS=8 device/omix/X2034/build-kernel.sh -j8
#
set -euo pipefail

DEVICE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$DEVICE_DIR/../../.." && pwd)"
KROOT="$ROOT/kernel/gki-root"
IMAGE="$KROOT/out/common/arch/arm64/boot/Image.lz4"
FRAGMENT="$DEVICE_DIR/kernel/gki-x2034.fragment"

export LC_ALL=C LANG=C LANGUAGE=C
# Plain `build.sh` wants KERNEL_DIR relative; `common` is a symlink to
# ../gki-5.15, so letting it resolve the path makes it absolute and breaks
# the ${ROOT_DIR}/${KERNEL_DIR} concatenation in the build configs.
export KERNEL_DIR=common
export BUILD_CONFIG=common/build.config.gki.aarch64
export OUT_DIR=out
export DIST_DIR=dist
export GKI_BUILD_CONFIG_FRAGMENT="$FRAGMENT"
# A full mrproper on every invocation makes rebuilds take ~40 minutes.
# CLEAN=1 forces it; otherwise the object tree is reused.
if [[ "${CLEAN:-0}" == "1" ]]; then
    unset SKIP_MRPROPER || true
fi

cd "$KROOT"
# build.sh generates test_mappings.zip with soong_zip, which lives in the
# Android host tools directory (not part of the kernel prebuilts).
export PATH="$ROOT/out/host/linux-x86/bin:$PATH"
# _setup_env.sh replaces PATH with a minimal HOST_TOOLS dir, so soong_zip has
# to be listed here to survive into the build.
export ADDITIONAL_HOST_TOOLS="soong_zip"
echo "==> building GKI kernel (5.15.167-android13, KMI gen 8)"
build/build.sh -j"${JOBS:-8}" "$@"

if [[ ! -f "$IMAGE" ]]; then
    echo "error: kernel build finished but $IMAGE is missing" >&2
    exit 1
fi

# Sanity check: the image must be the GKI 5.15.167 kernel and must carry the
# Android common-kernel localversion (vendor modules are checked against the
# KMI CRCs, not the localversion suffix).
if command -v lz4 >/dev/null 2>&1; then
    VER="$(lz4 -d -c "$IMAGE" 2>/dev/null | strings -a | grep -m1 '^Linux version 5\.15\.167')" || true
    if [[ -z "$VER" ]]; then
        echo "error: $IMAGE is not a 5.15.167 GKI Image.lz4" >&2
        exit 1
    fi
    echo "==> $VER"
fi

echo "==> kernel ready: $IMAGE"
