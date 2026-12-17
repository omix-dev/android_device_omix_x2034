#
# Device configuration for OMIX X2034 (MT6835, GKI 5.15)
#
DEVICE_PATH := device/omix/X2034

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-2a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := cortex-a76
TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv8-2a
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := generic
TARGET_2ND_CPU_VARIANT_RUNTIME := cortex-a55
TARGET_SUPPORTS_64_BIT_APPS := true

# Bootloader / platform
# Bluetooth GD's HIDL backend arms a 500 ms fatal alarm before
# IBluetoothHci::getService(). With libhidlbase built without
# ENFORCE_VINTF_MANIFEST, getService() unconditionally sleeps 1 s, so the alarm
# fires and aborts com.android.bluetooth. AOSP's alarm callback only treats the
# board name "cutf" as non-fatal; keep ro.product.board=cutf so getService()
# can return the stock MTK HIDL HAL. ro.hardware/ro.board.platform stay mt6835.
TARGET_BOOTLOADER_BOARD_NAME := cutf
TARGET_NO_BOOTLOADER := true
TARGET_BOARD_PLATFORM := mt6835
TARGET_BOARD_PLATFORM_GPU := mali-g57

# Kernel (GKI2, built from AOSP android13-5.15-2024-11_r4)
# INTERNAL_KERNEL_CMDLINE (used for vendor_boot's --vendor_cmdline) is derived
# from BOARD_KERNEL_CMDLINE, so the stock MTK bootopt string must live here.
# With boot header v4 the boot.img cmdline is ignored by the bootloader; the
# kernel only sees vendor_boot's vendor_cmdline.  SELinux enforces by default
# when androidboot.selinux=permissive is absent; the stock MTK Android 13
# vendor policy is compiled with the enforcing-fixes addendum
# (vendor/omix/X2034/vendor_boot/vendor_selinux/enforcing_fixes.cil via
# patch-vendor-policy.sh) so both Android and recovery run enforcing.
#
# printk.devkmsg=on keeps /dev/kmsg writable from userspace.  It is part of the
# vendor_boot image that is known to boot on this device (see
# x2034snap/20261214-bootlogo/NOTES.md) and is needed for the early-boot kernel
# log capture used while debugging; without it the image also differs from
# the proven one, which the flash gate (AGENT_RULES.md madde 2) rejects.
BOARD_KERNEL_CMDLINE := bootopt=64S3,32N2,64N2 module_blacklist=mtk_fpsgo,fpsgo printk.devkmsg=on
BOARD_VENDOR_KERNEL_CMDLINE := $(BOARD_KERNEL_CMDLINE)
BOARD_KERNEL_BASE := 0x40000000
BOARD_KERNEL_PAGESIZE := 4096
BOARD_RAMDISK_OFFSET := 0x26f00000
BOARD_TAGS_OFFSET := 0x07c80000
BOARD_DTB_OFFSET := 0x07c80000
BOARD_BOOT_HEADER_VERSION := 4
BOARD_INIT_BOOT_HEADER_VERSION := 4
# BOARD_BOOT_HEADER_VERSION alone does not make mkbootimg emit a v4 header.
# Without these two lines boot.img/init_boot.img are silently built as the
# legacy v0 format, which the MT6835 bootloader rejects.
# The vendor_boot load addresses are not derived automatically from
# BOARD_*_OFFSET in this AOSP revision, so pass them explicitly.  Stock:
# kernel 0x40000000, ramdisk 0x66f00000, tags/dtb 0x47c80000.
BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOT_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --kernel_offset 0x00000000 \
    --ramdisk_offset $(BOARD_RAMDISK_OFFSET) \
    --tags_offset $(BOARD_TAGS_OFFSET) \
    --dtb_offset $(BOARD_DTB_OFFSET)
# (the bootopt string lives in BOARD_KERNEL_CMDLINE above so it reaches
#  vendor_boot's vendor_cmdline, which the v4 bootloader honours.)
BOARD_MKBOOTIMG_INIT_ARGS += --header_version $(BOARD_INIT_BOOT_HEADER_VERSION)
BOARD_KERNEL_IMAGE_NAME := Image.lz4
# The kernel is NOT a checked-in blob.  device/omix/X2034/build-kernel.sh
# builds the GKI 2.0 kernel from kernel/gki-5.15 (android13-5.15-2024-11_r4)
# with AOSP's build/build.sh and run_build.sh calls it before the ROM build.
#
# Lineage's kernel.mk cannot drive that GKI build (KMI symbol-list trimming,
# LTO and the build.config files are handled by build.sh, not by a plain
# `make gki_defconfig`), so the ROM build consumes the Image.lz4 that
# build-kernel.sh produced.  kernel.mk otherwise classes every
# TARGET_PREBUILT_KERNEL as an unsupported "prebuilt kernel" and prints the
# deprecation block.  Pointing TARGET_PREBUILT_KERNEL_HEADERS at the UAPI
# header tarball from the same kernel build is the documented way to declare
# this intentional: the headers (and therefore the ABI the modules were
# checked against) match the image exactly.
GKI_KERNEL_ROOT := $(abspath kernel/gki-root)
GKI_KERNEL_OUT := $(GKI_KERNEL_ROOT)/out/common
TARGET_PREBUILT_KERNEL := $(GKI_KERNEL_OUT)/arch/arm64/boot/Image.lz4
TARGET_PREBUILT_KERNEL_HEADERS := $(GKI_KERNEL_ROOT)/dist/kernel-uapi-headers.tar.gz
ifeq ($(wildcard $(TARGET_PREBUILT_KERNEL)),)
$(warning GKI kernel missing: $(TARGET_PREBUILT_KERNEL) -- run device/omix/X2034/build-kernel.sh before building boot.img)
endif
# Only needed if a module asks for device_kernel_headers; the same build.sh run
# produces it, so warn (rather than fail the whole product) when it is absent.
ifeq ($(wildcard $(TARGET_PREBUILT_KERNEL_HEADERS)),)
$(warning GKI kernel UAPI headers missing: $(TARGET_PREBUILT_KERNEL_HEADERS) -- run device/omix/X2034/build-kernel.sh if a module needs device_kernel_headers)
endif
BOARD_USES_GENERIC_KERNEL_IMAGE := true
BOARD_PREBUILT_DTBOIMAGE := vendor/omix/X2034/vendor_boot/dtbo.img
# vendor_boot is built from source.  The MTK vendor ramdisk payload (kernel
# modules, first-stage fstab/fsck tools and MTK recovery helpers) lives in
# vendor/omix/X2034/vendor_boot/vendor_ramdisk and is installed by device.mk,
# while the device DTB is taken from the stock vendor_boot in the same vendor
# tree.  Recovery resources are merged into the same vendor ramdisk (there is
# no recovery partition).
BOARD_INCLUDE_DTB_IN_BOOTIMG := true
BOARD_PREBUILT_DTBIMAGE_DIR := vendor/omix/X2034/vendor_boot/dtb
BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT := true
# Stock ramdisks (init_boot + vendor_boot) use legacy LZ4; match that.
BOARD_RAMDISK_USE_LZ4 := true

# Vendor is built from the blob tree in vendor/omix/X2034.  The stock MTK
# file_contexts are part of the build so the files in vendor.img get the
# right labels; stock_types.te defines the MTK types they reference and
# attaches the attributes sepolicy_test requires (sysfs_type,
# data_file_type/core_data_file_type, vendor_file_type, dev_type, ...).
# The compiled stock MTK policy itself (domains/rules) is installed into the
# staging tree by patch-vendor-policy.sh after the normal build.
BOARD_SEPOLICY_DIRS += $(DEVICE_PATH)/sepolicy

# Recovery: this device has no recovery partition.  Recovery resources are
# built into vendor_boot via BOARD_MOVE_RECOVERY_RESOURCES_TO_VENDOR_BOOT, so
# TARGET_NO_RECOVERY must NOT be set (it would disable the recovery build).
BOARD_USES_RECOVERY_AS_BOOT :=
# The stock recovery fstab is byte-identical to the first-stage fstab; use the
# single copy in the vendor_boot payload.
TARGET_RECOVERY_FSTAB := vendor/omix/X2034/vendor_boot/vendor_ramdisk/first_stage_ramdisk/fstab.mt6835
# MTK recovery helper (stock vendor_boot /system/bin/mtk_plpath_utils) is kept
# with the rest of the vendor_boot payload in the vendor tree.
TARGET_RECOVERY_DEVICE_DIRS := vendor/omix/X2034/vendor_boot

# The stock vendor ramdisk base already ships the MTK property/context files
# and the recovery sepolicy.  Drop the recovery-root copies of the same paths
# before merging, otherwise the final cpio contains duplicate entries (which
# unpack differently between cpio implementations and can silently replace the
# property file used by normal boot).
RECOVERY_DUPLICATE_FILES := \
    prop.default sepolicy init.recovery.mt6835.rc \
    plat_file_contexts plat_property_contexts plat_service_contexts \
    product_file_contexts product_property_contexts product_service_contexts \
    system_ext_file_contexts system_ext_property_contexts system_ext_service_contexts \
    vendor_file_contexts vendor_property_contexts vendor_service_contexts \
    odm_file_contexts odm_property_contexts
# Recursive assignment: TARGET_RECOVERY_ROOT_OUT is not yet defined while
# BoardConfig.mk is parsed, it must expand inside the recovery recipe.
BOARD_RECOVERY_IMAGE_PREPARE = @$(foreach f,$(RECOVERY_DUPLICATE_FILES),rm -f $(TARGET_RECOVERY_ROOT_OUT)/$(f);)

# Partitions (stock sizes, sector-exact where a prebuilt image is used)
BOARD_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_INIT_BOOT_IMAGE_PARTITION_SIZE := 8388608
BOARD_VENDOR_BOOTIMAGE_PARTITION_SIZE := 67108864
BOARD_DTBOIMG_PARTITION_SIZE := 8388608
BOARD_VBMETAIMAGE_PARTITION_SIZE := 8388608
BOARD_METADATAIMAGE_PARTITION_SIZE := 67108864

# Dynamic partitions
BOARD_SUPER_PARTITION_SIZE := 9663676416
BOARD_SUPER_PARTITION_GROUPS := main
BOARD_MAIN_SIZE := 9661579264
BOARD_MAIN_PARTITION_LIST := system system_ext product vendor vendor_dlkm odm_dlkm system_dlkm
BOARD_USES_METADATA_PARTITION := true
# super.img is flashed directly, so mka bacon / droidcore must build it
# from the final partition images instead of leaving a stale super.img behind.
BOARD_BUILD_SUPER_IMAGE_BY_DEFAULT := true

# system/product/system_ext are built here; keep enough headroom for AVB
# hashtree/FEC so the image does not overflow when the source changes.
BOARD_SYSTEMIMAGE_PARTITION_SIZE := 3221225472
BOARD_PRODUCTIMAGE_PARTITION_SIZE := 2147483648
BOARD_SYSTEM_EXTIMAGE_PARTITION_SIZE := 805306368
# The vendor images are rebuilt from vendor/omix/X2034.
BOARD_VENDORIMAGE_PARTITION_SIZE := 1610612736
BOARD_VENDOR_DLKMIMAGE_PARTITION_SIZE := 16777216
BOARD_ODM_DLKMIMAGE_PARTITION_SIZE := 1048576
BOARD_SYSTEM_DLKMIMAGE_PARTITION_SIZE := 1048576
BOARD_USES_VENDOR_DLKMIMAGE := true
BOARD_USES_ODM_DLKMIMAGE := true
BOARD_USES_SYSTEM_DLKMIMAGE := true

# Filesystems: stock (and the GSI that boots on this device) uses erofs on all
# read-only dynamic partitions.  The vendor fstab lists erofs first and the
# bootloader/first-stage init expect erofs here, so match the stock layout.
BOARD_SYSTEMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_PRODUCTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_EXTIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_VENDOR_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_ODM_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_SYSTEM_DLKMIMAGE_FILE_SYSTEM_TYPE := erofs
BOARD_EROFS_COMPRESSOR := lz4

# Logical partition mount points (separate dynamic partitions)
TARGET_COPY_OUT_VENDOR := vendor
TARGET_COPY_OUT_PRODUCT := product
TARGET_COPY_OUT_SYSTEM_EXT := system_ext
TARGET_COPY_OUT_VENDOR_DLKM := vendor_dlkm
TARGET_COPY_OUT_ODM_DLKM := odm_dlkm
TARGET_COPY_OUT_SYSTEM_DLKM := system_dlkm

# A/B
AB_OTA_UPDATER := true
AB_OTA_PARTITIONS += \
    boot \
    init_boot \
    vendor_boot \
    dtbo \
    vbmeta \
    vbmeta_system \
    vbmeta_vendor \
    system \
    system_ext \
    product \
    vendor \
    vendor_dlkm \
    odm_dlkm \
    system_dlkm

# AVB (stock uses SHA256_RSA2048; replace test keys for production)
# Pack the complete vendor staging directory (the blob tree is copied there
# by patch-vendor-policy.sh); the generated file list only covers Soong modules.
BUILD_BROKEN_INCORRECT_PARTITION_IMAGES := true

BOARD_AVB_ENABLE := true
# Custom ROM on an unlocked bootloader: no device-key AVB signing, so disable
# dm-verity (the bootloader ignores verification when unlocked).  Without this
# init refuses to mount the dynamic partitions and the device hangs at the logo.
BOARD_AVB_MAKE_VBMETA_IMAGE_ARGS += --set_hashtree_disabled_flag
# Set the same flag on the chained vbmeta images too.  libavb only needs it on
# the top-level image, but the MTK bootloader inspects each vbmeta it loads, so
# keep the whole chain consistent.
BOARD_AVB_MAKE_VBMETA_SYSTEM_IMAGE_ARGS += --set_hashtree_disabled_flag
BOARD_AVB_MAKE_VBMETA_VENDOR_IMAGE_ARGS += --set_hashtree_disabled_flag
BOARD_AVB_ALGORITHM := SHA256_RSA2048
BOARD_AVB_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_ROLLBACK_INDEX := 3

# Rollback index locations (unique per AVB partition)
BOARD_AVB_BOOT_ROLLBACK_INDEX_LOCATION := 1
BOARD_AVB_INIT_BOOT_ROLLBACK_INDEX_LOCATION := 2
BOARD_AVB_VENDOR_BOOT_ROLLBACK_INDEX_LOCATION := 3
BOARD_AVB_DTBO_ROLLBACK_INDEX_LOCATION := 4
BOARD_AVB_SYSTEM_ROLLBACK_INDEX_LOCATION := 5
BOARD_AVB_SYSTEM_EXT_ROLLBACK_INDEX_LOCATION := 6
BOARD_AVB_PRODUCT_ROLLBACK_INDEX_LOCATION := 7
BOARD_AVB_VENDOR_ROLLBACK_INDEX_LOCATION := 8
BOARD_AVB_VENDOR_DLKM_ROLLBACK_INDEX_LOCATION := 9
BOARD_AVB_ODM_DLKM_ROLLBACK_INDEX_LOCATION := 10
BOARD_AVB_SYSTEM_DLKM_ROLLBACK_INDEX_LOCATION := 11
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX_LOCATION := 12
BOARD_AVB_VBMETA_VENDOR_ROLLBACK_INDEX_LOCATION := 13

BOARD_AVB_BOOT_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_BOOT_ALGORITHM := SHA256_RSA2048
BOARD_AVB_BOOT_ROLLBACK_INDEX := 3

BOARD_AVB_VBMETA_SYSTEM := system system_ext product
BOARD_AVB_VBMETA_SYSTEM_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VBMETA_SYSTEM_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VBMETA_SYSTEM_ROLLBACK_INDEX := 2

BOARD_AVB_VBMETA_VENDOR := vendor vendor_dlkm odm_dlkm
BOARD_AVB_VBMETA_VENDOR_KEY_PATH := external/avb/test/data/testkey_rsa2048.pem
BOARD_AVB_VBMETA_VENDOR_ALGORITHM := SHA256_RSA2048
BOARD_AVB_VBMETA_VENDOR_ROLLBACK_INDEX := 4

# Treble / VNDK
BOARD_VNDK_VERSION := current

# Misc
TARGET_USES_MKE2FS := true
# /odm has no separate partition; expose /vendor/odm at /odm.
BOARD_ROOT_EXTRA_SYMLINKS := /odm:/vendor/odm

# Stock MTK VINTF metadata is shipped from the vendor partition.  The device
# compatibility matrix must be declared here: the platform otherwise installs
# system/libhidl/vintfdata/device_compatibility_matrix.default.xml, which does
# not declare the framework HALs the MTK vendor image requires.
DEVICE_MATRIX_FILE := vendor/omix/X2034/proprietary/vendor/etc/vintf/compatibility_matrix.xml
BUILD_BROKEN_VINTF_PRODUCT_COPY_FILES := true

# Stock app-embedded JNI blobs are copied with their APKs
BUILD_BROKEN_ELF_PREBUILT_PRODUCT_COPY_FILES := true
