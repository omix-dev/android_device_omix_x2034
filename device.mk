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

# Early adbd + diagnostics for bring-up debugging.  The service definitions live
# inside the stock vendor init.mt6835.rc because init only reliably parses
# /vendor/etc/init/hw/*.rc on this MTK target.  Only the helper scripts need
# copying into the vendor image.
PRODUCT_COPY_FILES += \
    device/omix/X2034/init/x2034_diag.sh:$(TARGET_COPY_OUT_VENDOR)/bin/x2034_diag.sh \
    device/omix/X2034/init/x2034_diag_bg.sh:$(TARGET_COPY_OUT_VENDOR)/bin/x2034_diag_bg.sh \
    device/omix/X2034/init/x2034_mark.sh:$(TARGET_COPY_OUT_VENDOR)/bin/x2034_mark.sh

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
# vendor_boot so the resulting image is byte-compatible with the vendor stack.
PRODUCT_COPY_FILES += \
    $(call find-copy-subdir-files,*,device/omix/X2034/vendor_ramdisk,$(TARGET_COPY_OUT_VENDOR_RAMDISK))

# Recovery userspace tools.  AOSP only builds these when a product asks for
# them; the stock MTK recovery payload ships all three, and recovery's init.rc
# starts fastbootd / update_engine_sideload on demand.
PRODUCT_PACKAGES += \
    fastbootd \
    update_engine_sideload \
    fsck.f2fs.recovery

# No recovery partition; force A/B OTA package generation for bacon.
PRODUCT_BUILD_GENERIC_OTA_PACKAGE := true
