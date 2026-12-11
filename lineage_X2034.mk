#
# LineageOS product definition for OMIX X2034
#

# Lineage's common.mk sets PRODUCT_NOT_DEBUGGABLE_IN_USERDEBUG by default, which
# makes the build emit ro.debuggable=0 even on userdebug.  That also strips any
# ro.debuggable override from PRODUCT_SYSTEM_PROPERTIES, so the only supported
# way to keep a debuggable userdebug build is WITH_ADB_INSECURE.  It additionally
# sets ro.adb.secure=0 (adb key auth disabled), which is what this bring-up tree
# wants anyway.  This must be defined before common_full_phone.mk is inherited.
WITH_ADB_INSECURE := true

$(call inherit-product, $(SRC_TARGET_DIR)/product/core_64_bit.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/full_base_telephony.mk)
# This device has an init_boot partition and a generic (vendor) ramdisk.
# These add the Android 16 snapuserd/toolbox files to init_boot and enable
# Virtual A/B metadata handling, matching the stock vendor's
# ro.virtual_ab.enabled=true.
$(call inherit-product, $(SRC_TARGET_DIR)/product/generic_ramdisk.mk)
$(call inherit-product, $(SRC_TARGET_DIR)/product/virtual_ab_ota/compression.mk)
$(call inherit-product, vendor/lineage/config/common_full_phone.mk)
$(call inherit-product, device/omix/X2034/device.mk)

PRODUCT_NAME := lineage_X2034
PRODUCT_DEVICE := X2034
PRODUCT_BRAND := OMIX
PRODUCT_MODEL := X2034
PRODUCT_BOARD := pri_board
PRODUCT_MANUFACTURER := OMIX
PRODUCT_SHIPPING_API_LEVEL := 33
