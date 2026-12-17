#
# OMIX X2034 device makefile
#
$(call inherit-product, vendor/omix/X2034/X2034-vendor.mk)

# The MT6835 HAL loader tags (ro.hardware.egl/vulkan/gralloc/hwcomposer/
# gatekeeper) are PRODUCT_VENDOR_PROPERTIES in vendor_properties.mk: init and
# the HAL loaders read them from the vendor partition before system properties
# are available, so they must not also be duplicated here.

# Early/always-on adb for bring-up debugging:
#  - ro.adb.secure=0 disables adb key authentication so adbd is usable as soon
#    as it starts, even with a wiped/empty /data.
#  - persist.sys.usb.config=adb selects the adb USB function from boot.
#
# ro.debuggable is intentionally NOT set here: the build system strips it from
# PRODUCT_SYSTEM_PROPERTIES and generates it itself.  Lineage would force it to
# 0 on userdebug unless WITH_ADB_INSECURE is defined, so that is set in
# lineage_X2034.mk before common_full_phone.mk is inherited (this also supplies
# ro.adb.secure=0 on system_ext).
PRODUCT_SYSTEM_PROPERTIES += \
    ro.adb.secure=0 \
    persist.sys.usb.config=adb

# Vendor security patch level.  The stock Android 13 /vendor/build.prop
# carries 2025-05-05; the build system otherwise emits an empty
# ro.vendor.build.security_patch, which makes the Trustonic KeyMint HAL
# reject its version info in HAL_Configure() ("Failed to read version info").
VENDOR_SECURITY_PATCH := 2025-05-05

# Include the stock VNDK 33 snapshot for the Android 13 vendor
PRODUCT_EXTRA_VNDK_VERSIONS := 33

# The stock firmware uses dynamic partitions and a 9 GiB super partition.
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# vendor_boot is built from source.  Recovery resources are merged into its
# vendor ramdisk (BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT), so no separate
# recovery partition/image is produced.
PRODUCT_BUILD_VENDOR_BOOT_IMAGE := true
# Build vendor_boot-debug.img from this tree (adb_debug.prop + force_debuggable)
# so early adb can be enabled without flashing anything from the stock package.
PRODUCT_BUILD_DEBUG_VENDOR_BOOT_IMAGE := true

# libapexsupport is an LLNDK library built from source
# (system/apex/libs/libapexsupport).  Install the platform variant; the vendor
# "default" namespace resolves it through the generated LLNDK allowlist, which
# is what libbinder.so in /vendor/lib64 needs.
#
# Do NOT install a vendor copy of this library: linkerconfig then aborts with
#   duplicate: libapexsupport.so is provided by default and system in [vendor]
# and /linkerconfig/ld.config.txt is never generated, which breaks dynamic
# linking for every vendor HAL (and for keystore2).
PRODUCT_PACKAGES += \
    libapexsupport

# The stock keymint HAL (android.hardware.security.keymint@2.0-service.trustonic)
# was linked against the V2 AIDL NDK library.  The vendor is built in
# VNDK-lite/snapshot mode, so the vendor linker namespace does NOT see the vndk
# apex copy; it only searches /odm/${LIB}, /vendor/${LIB}, /vendor/${LIB}/hw and
# /vendor/${LIB}/egl.  The extracted blobs ship only V1 in /vendor/lib64 and the
# build's Soong install for this lib goes to /system, so place the matching
# VNDK-33 arm64 copy in /vendor/lib64/hw (a searched path with no Soong target
# collision).  Without it the HAL dies with:
#   CANNOT LINK EXECUTABLE ...: library "android.hardware.security.keymint-V2-ndk.so" not found
PRODUCT_COPY_FILES += \
    prebuilts/vndk/v33/arm64/arch-arm64-armv8-a/shared/vndk-core/android.hardware.security.keymint-V2-ndk.so:$(TARGET_COPY_OUT_VENDOR)/lib64/hw/android.hardware.security.keymint-V2-ndk.so

# The zygote init scripts are patched by device/omix/X2034/Android.mk so that
# zygote/zygote_secondary are `updatable` and starting in the default mount
# namespace (a second installable module at the same /system path is rejected
# by the build system).  See that file and init/init.zygote64*.rc.

# MTK vendor ramdisk payload: kernel modules, first-stage fstab/fsck tools and
# the stock recovery helpers that the firmware expects.  Staged from the stock
# vendor_boot in vendor/omix/X2034/vendor_boot so the resulting image is
# byte-compatible with the vendor stack.
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,vendor/omix/X2034/vendor_boot/vendor_ramdisk,$(TARGET_COPY_OUT_VENDOR_RAMDISK))
# The vendor_* context files are shared with /vendor/etc/selinux; keep a single
# source in the vendor tree instead of duplicating them inside vendor_ramdisk/.
PRODUCT_COPY_FILES += \
    vendor/omix/X2034/proprietary/vendor/etc/selinux/vendor_file_contexts:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor_file_contexts \
    vendor/omix/X2034/proprietary/vendor/etc/selinux/vendor_property_contexts:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor_property_contexts \
    vendor/omix/X2034/proprietary/vendor/etc/selinux/vendor_service_contexts:$(TARGET_COPY_OUT_VENDOR_RAMDISK)/vendor_service_contexts

# Recovery userspace tools.  AOSP only builds these when a product asks for
# them; the stock MTK recovery payload ships all three, and recovery's init.rc
# starts fastbootd / update_engine_sideload on demand.
PRODUCT_PACKAGES += \
    fastbootd \
    update_engine_sideload \
    fsck.f2fs.recovery

# No recovery partition; force A/B OTA package generation for bacon.
PRODUCT_BUILD_GENERIC_OTA_PACKAGE := true

# ---------------------------------------------------------------------------
# /vendor must contain the stock Android 13 blobs only.
#
# The Android 13 vendor is a prebuilt blob set; the platform (system) is
# Android 16 and exposes the required ABI through the com.android.vndk.v33
# apex (see PRODUCT_EXTRA_VNDK_VERSIONS).  The generic AOSP vendor package
# lists (base_vendor.mk / telephony_vendor.mk / handheld_vendor.mk, pulled in
# through base.mk) however also build a few dozen modules that produce files
# with the same names as stock vendor blobs.  Those modules are built against
# the Android 16 "current" VNDK, so they install A16 copies of libbinder,
# libbase, libc++, libcrypto, libz, libril, libeffects, ... into /vendor and
# overwrite the blobs.  The A13 binaries then resolve those A16 libraries,
# which is ABI-incompatible:
#
#   library "libapexsupport.so" not found: needed by /vendor/lib64/libbinder.so
#     (A16 libbinder, absent from the v33 LLNDK allowlist)
#   cannot locate symbol "android::base::Basename" referenced by
#     /apex/com.android.vndk.v33/lib64/libunwindstack.so
#   cannot locate symbol "CBS_init" referenced by
#     /apex/com.android.vndk.v33/lib64/libssl.so
#     (A16 libbase/libcrypto shadow the v33 ones)
#
# Every vendor HAL therefore dies at startup and system_server never finishes
# booting.
#
# The collision is resolved in vendor/omix/X2034/Android.bp: for each colliding
# AOSP module there is a same-named prebuilt module with prefer:true that
# installs the stock blob.  Soong then drops the AOSP source module and with it
# every A16 shared-library dependency it used to install into /vendor.  The
# three vendor_available-only libraries that cannot be expressed this way are
# restored by an ordered post-install copy in vendor/omix/X2034/Android.mk.
#
# A PRODUCT_PACKAGES filter does not work here: inherit-product only records
# @inherit: markers, so a product makefile never sees the inherited list.
#
# The ordered post-install copy lives in the FAKE module below; it must be part
# of the product or the copy/delete steps never run.
PRODUCT_PACKAGES += \
    x2034_vendor_blob_win_system_shared
# ---------------------------------------------------------------------------

# Declare the legacy HIDL fingerprint HAL to BiometricService/AuthService.
# The stock Android 13 vendor ships android.hardware.biometrics.fingerprint@2.1
# ("default"); AOSP only auto-configures biometrics for first_api_level 30, so
# without config_biometric_sensors (ID0:Fingerprint:Strong = 0:2:15, identical
# to the stock FrameworkResOverlay value) FingerprintService registers zero
# sensors.  This source-built device overlay substitutes that single resource
# into framework-res.apk; no vendor prebuilt overlay APK is re-added.
PRODUCT_PACKAGE_OVERLAYS += device/omix/X2034/overlay
