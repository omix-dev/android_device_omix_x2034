#!/usr/bin/env bash
# Restore the stock OMIX X2034 firmware over fastboot.
#
# This is the recovery path when a Lineage build does not boot.  It flashes
# only the images that the Lineage build replaces (boot chain, vbmeta chain,
# super).  It deliberately does NOT touch the bootloader/preloader/lk/modem
# partitions, so a bad preloader can never be written by this script.
#
# Usage:
#   STOCK="$HOME/İndirilenler/V.X2034.20250522.A" ./flash-stock.sh [a|b]
#
# Env:
#   STOCK=<dir>   directory containing the extracted stock firmware
#   WIPE=1        also erase userdata (needed when coming back from Lineage)
#   REBOOT=0      do not reboot at the end
set -euo pipefail

SLOT="${1:-a}"
case "$SLOT" in
  a|b) ;;
  *) echo "usage: $0 [a|b]" >&2; exit 2 ;;
esac

STOCK="${STOCK:-$HOME/İndirilenler/V.X2034.20250522.A}"
if [[ ! -d "$STOCK" ]]; then
  echo "stock firmware directory not found: $STOCK" >&2
  echo "set STOCK=/path/to/V.X2034.20250522.A" >&2
  exit 1
fi

echo "Restoring stock firmware from $STOCK to slot $SLOT"
fastboot set_active "$SLOT"

for img in boot vendor_boot init_boot dtbo vbmeta vbmeta_system vbmeta_vendor; do
  echo "==> ${img}_${SLOT}"
  fastboot flash "${img}_${SLOT}" "$STOCK/$img.img"
done

echo "==> super"
fastboot flash super "$STOCK/super.img"

fastboot set_active "$SLOT"

if [[ "${WIPE:-0}" == "1" ]]; then
  echo "==> erasing userdata/metadata"
  fastboot erase userdata || true
  fastboot erase metadata || true
fi

if [[ "${REBOOT:-1}" == "1" ]]; then
  echo "==> rebooting"
  fastboot reboot
fi
