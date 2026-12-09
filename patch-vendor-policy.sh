#!/usr/bin/env bash
#
# Restore the stock MediaTek vendor SELinux policy in the built vendor image.
#
# The vendor partition is rebuilt from the blob tree in vendor/omix/X2034,
# but the platform sepolicy build only knows the AOSP vendor domains.  The
# stock MTK policy cannot be used as BOARD_SEPOLICY_DIRS source because only
# precompiled CIL is available, so it is installed here over the generated
# policy after the normal build has populated the vendor staging directory.
#
# The patched vendor_sepolicy.cil contains a small prelude that defines the
# MTK platform types/attributes that AOSP's API 33 compatibility policy does
# not know about.  precompiled_sepolicy was compiled against the platform's
# current policy plus the API 33 mapping, and the platform hash files are
# left in place so init can load it directly.
#
# Usage (after `mka bacon` or any target that produced vendor.img):
#   device/omix/X2034/patch-vendor-policy.sh
# It sets up its own environment, so it does not need envsetup/lunch.
set -eo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
OUT="${OUT:-$ROOT/out/target/product/X2034}"
SRC="$ROOT/device/omix/X2034/prebuilt/vendor_selinux"
DEST="$OUT/vendor/etc/selinux"

if [[ ! -d "$DEST" ]]; then
    echo "error: $DEST does not exist; build the vendor image first" >&2
    exit 1
fi

# The generated Soong modules only cover a subset of proprietary-files.txt and
# flatten subdirectories / drop symlinks.  Copy the complete blob tree into the
# staging directory so the rebuilt vendor image matches the stock layout (all
# HAL binaries, libs, symlinks such as bin/hw/mt6835/*).  The image build packs
# the whole staging dir because BUILD_BROKEN_INCORRECT_PARTITION_IMAGES is set.
echo "==> copying full vendor blob tree into staging"
cp -a -f -T "$ROOT/vendor/omix/X2034/proprietary/vendor" "$OUT/vendor"
rm -rf "$OUT/vendor/lib/modules" "$OUT/vendor/etc/mdota"
ln -sf /vendor_dlkm/lib/modules "$OUT/vendor/lib/modules"
ln -sf /mnt/vendor/mdota "$OUT/vendor/etc/mdota"

echo "==> installing stock MTK vendor SELinux policy"
for f in \
    vendor_sepolicy.cil \
    vendor_file_contexts \
    vendor_property_contexts \
    vendor_service_contexts \
    vendor_hwservice_contexts \
    vendor_seapp_contexts \
    vendor_mac_permissions.xml \
    vndservice_contexts \
    selinux_denial_metadata \
    plat_pub_versioned.cil \
    plat_sepolicy_vers.txt \
    precompiled_sepolicy
do
    cp -f "$SRC/$f" "$DEST/$f"
done

# The precompiled policy was compiled for the API 33 vendor.  The generated
# Android 16 vendor policy has no MTK domains, so do not let init fall back
# to it.
echo "33.0" > "$DEST/plat_sepolicy_vers.txt"

# The build-time file_contexts only contains /vendor entries.  Compile the
# full stock contexts so init also gets the stock labels for the kernel
# filesystems (/sys, /dev, /proc, /data) at runtime.  This must not be skipped:
# a stale vendor_file_contexts.bin from the AOSP policy would be loaded instead
# and mislabel the stock MTK files at runtime.
SEFC="$ROOT/out/host/linux-x86/bin/sefcontext_compile"
if [[ ! -x "$SEFC" ]]; then
    echo "error: $SEFC not found; build the host tools first (mka bacon)" >&2
    exit 1
fi
echo "==> compiling stock vendor_file_contexts.bin"
rm -f "$DEST/vendor_file_contexts.bin"
"$SEFC" -o "$DEST/vendor_file_contexts.bin" "$DEST/vendor_file_contexts"

# Drop the images that embed the vendor policy.  They must be rebuilt by a
# *single* make invocation together with the OTA zip: every invocation
# regenerates vendor.img with a new build timestamp, so building vendorimage
# and superimage separately leaves vbmeta_vendor signed against an image that
# no longer exists (AVB rejects the slot on boot).
#
# run_build.sh calls this script and then runs `mka bacon`, which rebuilds
# vendor.img, vbmeta_vendor.img, vbmeta.img, super.img and the OTA in one go
# (BOARD_BUILD_SUPER_IMAGE_BY_DEFAULT is set).
rm -f "$OUT/vendor.img" "$OUT/vbmeta_vendor.img" "$OUT/vbmeta.img" "$OUT/super.img"

echo "==> vendor policy staged; run 'mka bacon' to rebuild vendor + vbmeta + super + OTA"
