# Intentionally no build modules.  Vendor SELinux policy is installed by
# patch-vendor-policy.sh after the image staging tree is populated.
#
# The zygote init scripts are rewritten here instead: see the hook at the
# bottom of this file.

LOCAL_PATH := $(call my-dir)

# ---------------------------------------------------------------------------
# zygote init script override
# ---------------------------------------------------------------------------
# zygote/zygote_secondary must be marked `updatable` so that init defers them
# until the default mount namespace (with /apex/com.android.art) is ready.
# Otherwise init pins them to the bootstrap mount namespace on their very
# first start and app_process dies with:
#
#   CANNOT LINK EXECUTABLE "/system/bin/app_process64":
#     library "libnativeloader.so" not found: needed by main executable
#
# A second module installing /system/etc/init/hw/init.zygote64*.rc cannot be
# used: Soong's installs-<product>.mk contains an unconditional install rule
# for every module exported to make, so a second `cp` rule for the same
# destination is a hard "overriding commands for target" error, and
# `no_full_install` drops the file from the image entirely.
#
# Instead, rewrite the staged copies after the stock modules have installed
# them and before build_image() reads the staging directory.  file_list.txt is
# a prerequisite of the system image and is generated from the staging tree,
# so making it depend on our stamp forces the right ordering:
#
#   stock rc installed -> stamp (cp our rc over it) -> file_list -> system.img
# Evaluated immediately: LOCAL_PATH is redefined by every Android.mk that
# is parsed after this one, and recipe lines are expanded at execution time.
X2034_INIT_DIR := $(LOCAL_PATH)/init
X2034_ZYGOTE_RC_DIR := $(TARGET_OUT)/etc/init/hw
X2034_ZYGOTE_STAMP := $(PRODUCT_OUT)/obj/X2034_zygote_rc.stamp
X2034_ZYGOTE_RCS := \
    $(X2034_ZYGOTE_RC_DIR)/init.zygote64.rc \
    $(X2034_ZYGOTE_RC_DIR)/init.zygote64_32.rc

$(X2034_ZYGOTE_STAMP): $(X2034_ZYGOTE_RCS) \
        $(X2034_INIT_DIR)/init.zygote64.rc \
        $(X2034_INIT_DIR)/init.zygote64_32.rc
	@echo "Patching zygote init scripts (updatable)"
	cp -f $(X2034_INIT_DIR)/init.zygote64.rc $(X2034_ZYGOTE_RC_DIR)/init.zygote64.rc
	cp -f $(X2034_INIT_DIR)/init.zygote64_32.rc $(X2034_ZYGOTE_RC_DIR)/init.zygote64_32.rc
	touch $@

$(PRODUCT_OUT)/obj/PACKAGING/system_intermediates/file_list.txt: $(X2034_ZYGOTE_STAMP)
