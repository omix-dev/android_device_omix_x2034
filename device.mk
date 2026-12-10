#
# OMIX X2034 device makefile
#
$(call inherit-product, vendor/omix/X2034/X2034-vendor.mk)

# System properties required by the MT6835 vendor stack
PRODUCT_SYSTEM_PROPERTIES += \
    ro.hardware.egl=meow \
    ro.hardware.vulkan=mali \
    ro.hardware.gralloc=common \
    ro.hardware.hwcomposer=mtk_common \
    ro.hardware.gatekeeper=trustonic

# Include the stock VNDK 33 snapshot for the Android 13 vendor
PRODUCT_EXTRA_VNDK_VERSIONS := 33

# The stock firmware uses dynamic partitions and a 9 GiB super partition.
PRODUCT_USE_DYNAMIC_PARTITIONS := true

# vendor_boot is built from source.  Recovery resources are merged into its
# vendor ramdisk (BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT), so no separate
# recovery partition/image is produced.
PRODUCT_BUILD_VENDOR_BOOT_IMAGE := true
PRODUCT_BUILD_DEBUG_VENDOR_BOOT_IMAGE := false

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
