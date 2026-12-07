# OMIX X2034 (MT6835) — LineageOS 23 device tree

## Device
| Item | Value |
|---|---|
| Brand / model | OMIX X2034 |
| SoC | MediaTek MT6835 (Dimensity 6300 class) |
| CPU | 2× Cortex-A76 + 6× Cortex-A55, arm64 |
| GPU | Mali-G57 |
| Stock vendor | Android 13, `alps-mp-t0.mp1-V14.94`, VNDK 33 |
| Stock system | Android 15 (`AP3A.240905.015.A2`) |
| Kernel | 5.15.167-android13-8-g14769faff6b2 (MTK kernel from `boot-debug.img`) |
| Partitioning | A/B, dynamic `super` (9,663,676,416 bytes), group `main` |

## What was wrong (and why it did not boot)

1. **`boot.img` / `init_boot.img` were built with the legacy v0 header.**
   `BOARD_BOOT_HEADER_VERSION := 4` alone does not pass `--header_version`
   to `mkbootimg`. The build produced a v0 boot image while the MT6835
   bootloader expects the stock v4 format. Fixed with
   `BOARD_MKBOOTIMG_ARGS` and `BOARD_MKBOOTIMG_INIT_ARGS`.

2. **The kernel did not match the vendor modules.**
   The stock package contains two kernels:
   - `boot.img` → AOSP GKI kernel `5.15.167-...-gb1f32b310a30`
   - `boot-debug.img` → MTK kernel `5.15.167-...-g14769faff6b2`

   The modules in `vendor_boot.img` and `vendor_dlkm.img` have
   `vermagic=5.15.167-android13-8-g14769faff6b2` and are signed by MTK.
   They cannot load on the GKI kernel in `boot.img`. The device tree now
   uses the matched MTK kernel from `boot-debug.img`.

3. **The vendor partition was rebuilt from extracted blobs.**
   That replaces MediaTek's `vendor_sepolicy.cil`, precompiled policy and
   `vendor_file_contexts` with generic AOSP ones. All MTK domains/types
   (`mtk_hal_usb`, `init_insmod_sh_exec`, …) disappear, so vendor HALs and
   module loading fail. The stock `vendor`, `vendor_dlkm`, `odm_dlkm` and
   `system_dlkm` images are now shipped prebuilt, preserving their SELinux
   labels, build.prop, symlinks and AVB descriptors. This is also the same
   vendor stack the previous LineageOS GSI ran on.

4. The previous flashes only wrote `boot`; `init_boot`, `vendor_boot`,
   `dtbo`, the three vbmeta images and `super` must be flashed together.
   Use the `flash.sh` helper in this directory.

## Tree layout
```
device/omix/X2034/
├── AndroidProducts.mk
├── BoardConfig.mk
├── device.mk
├── lineage_X2034.mk
├── flash.sh
├── extract-files.sh
└── prebuilt/
    ├── kernel             # MTK 5.15.167 kernel from stock boot-debug.img
    ├── Image              # decompressed ARM64 Image (reference)
    ├── boot.img           # stock boot-debug.img (reference, matching kernel)
    ├── init_boot.img      # stock init_boot.img (reference)
    ├── dtbo.img           # stock dtbo_a
    ├── vendor_boot.img    # stock vendor_boot_a (vendor ramdisk + DTB + modules)
    ├── vendor.img         # stock vendor_a (EROFS + AVB)
    ├── vendor_dlkm.img    # stock vendor_dlkm_a
    ├── odm_dlkm.img       # stock odm_dlkm_a
    ├── system_dlkm.img    # stock system_dlkm_a
    └── SHA256SUMS
```

The `vendor/omix/X2034/proprietary` blob tree is kept for reference but is
**not** used by the build anymore.

## Build
```bash
. build/envsetup.sh
lunch lineage_X2034-userdebug
mka bacon -j4
m superimage -j4
```

`bacon` produces the A/B OTA zip. `superimage` produces the sparse
`out/target/product/X2034/super.img` for fastboot.

## Flash
From the source root, with the phone in fastboot:

```bash
OUT=out/target/product/X2034
fastboot set_active a
fastboot flash boot_a          $OUT/boot.img
fastboot flash init_boot_a     $OUT/init_boot.img
fastboot flash vendor_boot_a   $OUT/vendor_boot.img
fastboot flash dtbo_a          $OUT/dtbo.img
fastboot flash vbmeta_a        $OUT/vbmeta.img
fastboot flash vbmeta_system_a $OUT/vbmeta_system.img
fastboot flash vbmeta_vendor_a $OUT/vbmeta_vendor.img
fastboot flash super           $OUT/super.img
fastboot reboot
```

Or use `device/omix/X2034/flash.sh a`.

A data wipe is strongly recommended when moving between stock and Lineage:
`fastboot -w` before rebooting (or `fastboot erase userdata metadata`).
The `super.img` contains only slot `_a`; slot `_b` stays empty. Keep the
stock package available so you can restore `super` and the stock boot
chain if needed.

## Important notes
- **Do not flash the stock `boot.img`**: it contains the GKI kernel whose
  vermagic does not match the MTK vendor modules. The matching kernel is
  in `boot-debug.img`; this tree uses it.
- **`vendor_boot.img` is prebuilt.** Its vendor ramdisk contains the MTK
  modules and the device DTB table.
- **Vendor is EROFS** and is shipped unchanged from stock, so its AVB
  hashtree/FEC and SELinux labels remain valid.
- **AVB uses AOSP test keys** (`external/avb/test/data/testkey_rsa2048.pem`).
  The stock firmware is signed with the same test key; an unlocked
  bootloader is still required.
- **No recovery partition exists.** `TARGET_NO_RECOVERY := true`; use
  fastboot/OTA flows.
- **First boot may take a few minutes** after a full `super` flash.

## Refreshing blobs
`extract-files.sh` re-pulls `/vendor`, `/vendor_dlkm` and `/odm_dlkm` with
root. It uses `stty raw -echo` because Magisk's `su` runs over a pty and
would otherwise turn `LF` into `CRLF` and corrupt binaries.
