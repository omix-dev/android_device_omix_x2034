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
# not know about.  precompiled_sepolicy is compiled here from the platform's
# current policy artifacts, the API 33 mapping/compat CIL, the stock MTK
# vendor CIL and the device addendum enforcing_fixes.cil.  The platform hash
# files are left in place so init can load it directly.
#
# Usage (after `mka bacon` or any target that produced vendor.img):
#   device/omix/X2034/patch-vendor-policy.sh
# It sets up its own environment, so it does not need envsetup/lunch.
set -eo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
OUT="${OUT:-$ROOT/out/target/product/X2034}"
SRC="$ROOT/vendor/omix/X2034/vendor_boot/vendor_selinux"
DEST="$OUT/vendor/etc/selinux"

if [[ ! -d "$DEST" ]]; then
    echo "error: $DEST does not exist; build the vendor image first" >&2
    exit 1
fi

# The complete stock blob tree (including files that proprietary-files.txt
# filtered out and the bin/hw/mt6835 subdirectories/symlinks) is already staged
# by the x2034_vendor_lib_modules_symlink module in
# vendor/omix/X2034/Android.mk during the build.  Do not copy it again here:
# a second `cp` would overwrite the generated /vendor/build.prop and the
# patched policy staged below.
# The stock context files (vendor_file_contexts, vendor_property_contexts,
# vendor_service_contexts, vendor_hwservice_contexts, vendor_seapp_contexts,
# vendor_mac_permissions.xml, vndservice_contexts, selinux_denial_metadata,
# plat_sepolicy_vers.txt) and the stock CIL/policy were already staged from
# vendor/omix/X2034/proprietary/vendor/etc/selinux.  Only the Android 16
# compatibility artifacts need to overwrite them here.
echo "==> installing stock MTK vendor SELinux policy CIL"
for f in \
    vendor_sepolicy.cil \
    plat_pub_versioned.cil
do
    cp -f "$SRC/$f" "$DEST/$f"
done

# The precompiled policy is compiled for the API 33 vendor against the
# platform policy currently staged in out/.  The generated Android 16 vendor
# policy has no MTK domains, so do not let init fall back to it.
echo "33.0" > "$DEST/plat_sepolicy_vers.txt"

SECILC="$ROOT/out/host/linux-x86/bin/secilc"
SOONG="$ROOT/out/soong/.intermediates/system/sepolicy"
GENFS="$SOONG/compat/plat_sepolicy_genfs_202504.cil/android_arm64_armv8-2a/plat_sepolicy_genfs_202504.cil"
PLAT="$SOONG/plat_sepolicy.cil/android_common/plat_sepolicy.cil"
SYS_EXT="$SOONG/system_ext_sepolicy.cil/android_common/X2034/system_ext_sepolicy.cil"
PRODUCT="$SOONG/product_sepolicy.cil/android_common/X2034/product_sepolicy.cil"
ODM="$SOONG/odm_sepolicy.cil/android_common/X2034/odm_sepolicy.cil"
PLAT_MAP="$SOONG/plat_mapping_file/android_common/202504.cil"
SYS_EXT_MAP="$SOONG/system_ext_mapping_file/android_common/X2034/202504.cil"
PROD_MAP="$SOONG/product_mapping_file/android_common/X2034/202504.cil"
MAP33="$OUT/system/etc/selinux/mapping/33.0.cil"
COMPAT33="$SOONG/compat/33.0.compat.cil/android_common/gen/33.0.compat.cil"
ADDENDUM="$ROOT/vendor/omix/X2034/vendor_boot/vendor_selinux/enforcing_fixes.cil"

if [[ ! -x "$SECILC" ]]; then
    echo "error: $SECILC not found; build the host tools first" >&2
    exit 1
fi
for f in "$GENFS" "$PLAT" "$SYS_EXT" "$PRODUCT" "$ODM" \
         "$PLAT_MAP" "$SYS_EXT_MAP" "$PROD_MAP" "$MAP33" "$COMPAT33" "$ADDENDUM"; do
    if [[ ! -f "$f" ]]; then
        echo "error: policy input missing: $f" >&2
        exit 1
    fi
done

echo "==> compiling precompiled_sepolicy (API 33 vendor + platform + enforcing fixes)"
rm -f "$DEST/precompiled_sepolicy"
"$SECILC" -m -M true -G -c 33 -N \
    "$GENFS" "$PLAT" "$SYS_EXT" "$PRODUCT" \
    "$DEST/plat_pub_versioned.cil" "$DEST/vendor_sepolicy.cil" "$ODM" \
    "$PLAT_MAP" "$SYS_EXT_MAP" "$PROD_MAP" \
    "$MAP33" "$COMPAT33" "$ADDENDUM" \
    -o "$DEST/precompiled_sepolicy" -f /dev/null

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
