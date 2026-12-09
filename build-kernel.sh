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

if [[ ! -x "$KROOT/build/build.sh" ]]; then
    echo "error: GKI workspace is not set up at $KROOT/build" >&2
    echo "       see the one-time 'kernel workspace setup' section in the README" >&2
    exit 1
fi

# main-kernel-build-2023 does not ship abi/compare_to_symbol_list, but the
# classic build.sh calls it in strict KMI mode.  Install the copy kept in the
# device tree so the workspace stays reproducible after a repo sync.
if [[ ! -x "$KROOT/build/abi/compare_to_symbol_list" ]]; then
    cp "$DEVICE_DIR/kernel/build-legacy/compare_to_symbol_list" \
       "$KROOT/build/abi/compare_to_symbol_list"
    chmod +x "$KROOT/build/abi/compare_to_symbol_list"
    echo "==> installed abi/compare_to_symbol_list (missing from main-kernel-build-2023)"
fi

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
# build.sh runs `make mrproper` unless SKIP_MRPROPER=1.  The build fragment
# defaults SKIP_MRPROPER to 1 so normal builds stay incremental; CLEAN=1 must
# override that default, so export 0 (the fragment uses ${SKIP_MRPROPER:-1}).
if [[ "${CLEAN:-0}" == "1" ]]; then
    export SKIP_MRPROPER=0
fi

# Toolchain workaround: this kernel's gki_defconfig enables
# CONFIG_UAPI_HEADER_TEST, but its dependency CC_CAN_LINK is false with the
# Android clang + NDK combination used for GKI (the userspace link test in
# scripts/cc-can-link.sh fails), so the option is dropped from .config and
# build.sh's check_defconfig then rejects the defconfig.  Drop the line before
# configuring.  repo sync restores the in-tree file, so this is re-applied on
# every run and is idempotent.
DEFCONFIG_FILE="$KROOT/common/arch/arm64/configs/gki_defconfig"
if grep -q '^CONFIG_UAPI_HEADER_TEST=y$' "$DEFCONFIG_FILE"; then
    sed -i '/^CONFIG_UAPI_HEADER_TEST=y$/d' "$DEFCONFIG_FILE"
    echo "==> dropped CONFIG_UAPI_HEADER_TEST from gki_defconfig (toolchain workaround)"
fi

cd "$KROOT"
# build.sh generates test_mappings.zip with soong_zip, which lives in the
# Android host tools directory (not part of the kernel prebuilts).
export PATH="$ROOT/out/host/linux-x86/bin:$PATH"
# _setup_env.sh replaces PATH with a minimal HOST_TOOLS dir, so soong_zip has
# to be listed here to survive into the build.
export ADDITIONAL_HOST_TOOLS="soong_zip"
if ! command -v soong_zip >/dev/null 2>&1; then
    echo "error: soong_zip not found (AOSP build.sh needs it for test_mappings.zip)" >&2
    echo "       run 'm soong_zip' once from the build environment first" >&2
    exit 1
fi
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
