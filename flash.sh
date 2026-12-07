#!/usr/bin/env bash
# Flash a LineageOS build of the OMIX X2034 from fastboot.
#
# Usage:
#   ./flash.sh [a|b]
#
# The phone must already be in fastboot mode and the bootloader unlocked.
# super.img is shared between both slots; this script writes only the
# selected slot's boot chain and then marks that slot active.
set -euo pipefail

SLOT="${1:-a}"
case "$SLOT" in
  a|b) ;;
  *) echo "usage: $0 [a|b]" >&2; exit 2 ;;
esac

ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUT="${OUT:-$ROOT/out/target/product/X2034}"

IMAGES=(boot init_boot vendor_boot dtbo vbmeta vbmeta_system vbmeta_vendor)
for img in "${IMAGES[@]}" super; do
  if [[ ! -f "$OUT/$img.img" ]]; then
    echo "missing $OUT/$img.img" >&2
    echo "build with: mka bacon -j4 && m superimage -j4" >&2
    exit 1
  fi
done

echo "Flashing LineageOS to slot $SLOT from $OUT"
fastboot set_active "$SLOT"

for img in "${IMAGES[@]}"; do
  echo "==> $img"
  fastboot flash "${img}_${SLOT}" "$OUT/$img.img"
done

echo "==> super (shared by both slots)"
fastboot flash super "$OUT/super.img"

fastboot set_active "$SLOT"

if [[ "${WIPE:-0}" == "1" ]]; then
  echo "==> wiping userdata/metadata (WIPE=1)"
  fastboot -w
fi

if [[ "${REBOOT:-1}" == "1" ]]; then
  fastboot reboot
fi
