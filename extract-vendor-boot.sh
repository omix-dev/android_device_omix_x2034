#!/usr/bin/env bash
#
# Re-stage the MTK vendor ramdisk payload and the device DTB table from a
# stock vendor_boot.img.
#
# vendor_boot.img is built from source by this device tree (see BoardConfig.mk
# and device.mk).  The payload that must come from the firmware is:
#   - the kernel modules and their load order (lib/modules)
#   - the first-stage fstab (first_stage_ramdisk/fstab.*)
#   - the MTK recovery helpers consumed by init.recovery.mt6835.rc
#   - the device DTB table
# The stock recovery runtime (system/ and res/) is deliberately NOT staged;
# Lineage recovery is merged in by BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT.
#
# Usage:
#   device/omix/X2034/extract-vendor-boot.sh /path/to/stock/vendor_boot.img
#
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
SRC=${1:?usage: $0 /path/to/stock/vendor_boot.img}
TB=${TB:-$(cd "$HERE/../../.." && pwd)/out/host/linux-x86/bin}

for tool in unpack_bootimg lz4; do
    [ -x "$TB/$tool" ] || { echo "missing $TB/$tool (build the tree once first)" >&2; exit 1; }
done

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/u"

"$TB/unpack_bootimg" --boot_img "$SRC" --out "$WORK/u" >/dev/null

# Device DTB table (mkbootimg packs it as the vendor_boot dtb section).
mkdir -p "$HERE/prebuilt/dtb"
cp "$WORK/u/dtb" "$HERE/prebuilt/dtb/mt6835.dtb"

# Unpack the LZ4 vendor ramdisk.
mkdir -p "$WORK/ramdisk"
"$TB/lz4" -dc "$WORK/u/vendor_ramdisk00" | (cd "$WORK/ramdisk" && cpio -idm --quiet)

# Stage every regular file except the stock recovery runtime.
rm -rf "$HERE/vendor_ramdisk"
mkdir -p "$HERE/vendor_ramdisk"
(
    cd "$WORK/ramdisk"
    find . -type f \( -path './system/*' -o -path './res/*' \) -prune -o -type f -print |
    while read -r f; do
        rel=${f#./}
        mkdir -p "$HERE/vendor_ramdisk/$(dirname "$rel")"
        cp -L "$f" "$HERE/vendor_ramdisk/$rel"
    done
)

# The AOSP build generates first_stage_ramdisk/system/* itself; keep only the
# MTK fstabs to avoid duplicate make targets.
rm -rf "$HERE/vendor_ramdisk/first_stage_ramdisk/system"

# Stock recovery fstab and MTK recovery init hook.
cp -L "$WORK/ramdisk/system/etc/recovery.fstab" "$HERE/recovery.fstab"
mkdir -p "$HERE/recovery/root"
cp -L "$WORK/ramdisk/init.recovery.mt6835.rc" "$HERE/recovery/root/init.recovery.mt6835.rc"

# MTK preloader-path helper used by init.recovery.mt6835.rc.
if [ -f "$WORK/ramdisk/system/bin/mtk_plpath_utils" ]; then
    mkdir -p "$HERE/recovery/root/system/bin"
    cp -L "$WORK/ramdisk/system/bin/mtk_plpath_utils" "$HERE/recovery/root/system/bin/mtk_plpath_utils"
    chmod 755 "$HERE/recovery/root/system/bin/mtk_plpath_utils"
else
    echo "warning: stock vendor_boot has no mtk_plpath_utils" >&2
fi

# The recovery-root prop.default is dropped during the merge (duplicate cpio
# entry), so carry the recovery USB ids in the stock vendor prop.default.
cat >> "$HERE/vendor_ramdisk/prop.default" <<'EOF'

# Lineage recovery USB gadget ids.
ro.recovery.usb.vid=18D1
ro.recovery.usb.adb.pid=D001
ro.recovery.usb.fastboot.pid=4EE0

# Platform hardware name (recovery imports /init.recovery.${ro.hardware}.rc
# before /system and /vendor are mounted).
ro.hardware=mt6835

# Recovery-only userdebug/ADB properties.  The stock prop.default comes from a
# -user ROM; recovery needs the debuggable values to start root adbd and to
# show the Mount system / Enable ADB menus.
ro.build.type=userdebug
ro.debuggable=1
ro.adb.secure=0

# The ramdisk holds the Android 16 Lineage recovery binary but no
# /system/build.prop, so keep the version properties in sync with the build
# instead of the Android 13 values from the stock vendor image.
ro.build.version.release=16
ro.build.version.release_or_codename=16
ro.build.version.sdk=36
ro.build.version.security_patch=2026-11-01
ro.lineage.build.version=23.2
ro.lineage.version=23.2-20261208-UNOFFICIAL-X2034
EOF

echo "staged $(find "$HERE/vendor_ramdisk" -type f | wc -l) vendor ramdisk files,"
echo "dtb $(stat -c %s "$HERE/prebuilt/dtb/mt6835.dtb") bytes"
