#!/system/bin/sh
# Write a boot-stage marker into a scratch area of the `misc` partition (well
# past the bootloader BCB in the first 32 KB).  Recovery reads it back with:
#   dd if=/dev/block/by-name/misc bs=1 skip=262144 count=256 | strings
# This survives any hang / watchdog reset, unlike pstore or /metadata.
printf '%s\n' "$1" | dd of=/dev/block/by-name/misc bs=1 seek=262144 conv=notrunc 2>/dev/null
sync
