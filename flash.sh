#!/usr/bin/env bash
# Flash a LineageOS build of the OMIX X2034 from fastboot.
#
# Usage:
#   ./flash.sh [a]
#
# The phone must already be in fastboot mode and the bootloader unlocked.
# super.img only contains slot _a (slot _b extents are empty), so slot b is
# rejected unless you have changed the super layout.
#
# Env:
#   OUT=<dir>   build output directory (default out/target/product/X2034)
#   WIPE=1      erase userdata + metadata before rebooting (recommended when
#               coming from stock or from a different ROM)
#   REBOOT=0    do not reboot at the end
set -euo pipefail

SLOT="${1:-a}"
case "$SLOT" in
  a) ;;
  b) echo "error: super.img only contains slot _a; refusing to flash slot b" >&2; exit 2 ;;
  *) echo "usage: $0 [a]" >&2; exit 2 ;;
esac

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${OUT:-$ROOT/out/target/product/X2034}"

# vbmeta_system/vbmeta_vendor must always be flashed together with the images
# they describe: a stale chained vbmeta makes the bootloader reject the slot
# (stock vbmeta is signed with the OEM key, ours with the AOSP test key).
IMAGES=(boot init_boot vendor_boot dtbo vbmeta vbmeta_system vbmeta_vendor)
for img in "${IMAGES[@]}" super; do
  if [[ ! -f "$OUT/$img.img" ]]; then
    echo "missing $OUT/$img.img" >&2
    echo "build with: .repo/local_manifests/run_build.sh (or ./run_build.sh if symlinked); super.img is built by mka bacon" >&2
    exit 1
  fi
done

echo "Flashing LineageOS to slot $SLOT from $OUT"
fastboot set_active "$SLOT"

for img in "${IMAGES[@]}"; do
  echo "==> ${img}_${SLOT}"
  fastboot flash "${img}_${SLOT}" "$OUT/$img.img"
done

echo "==> super (shared by both slots)"
fastboot flash super "$OUT/super.img"

fastboot set_active "$SLOT"

if [[ "${WIPE:-0}" == "1" ]]; then
  echo "==> wiping userdata/metadata (WIPE=1)"
  # 'fastboot -w' shells out to a host make_f2fs that only supports Android
  # sparse files, so erase the two partitions directly instead.
  fastboot erase userdata || true
  fastboot erase metadata || true
fi

if [[ "${REBOOT:-1}" == "1" ]]; then
  echo "==> rebooting"
  fastboot reboot
fi
