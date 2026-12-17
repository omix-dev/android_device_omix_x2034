#!/usr/bin/env bash
#
# Regenerate the X2034 recovery /sepolicy in vendor_boot from the stock MTK
# recovery policy binary plus recovery_fixes.cil.
#
# Recovery-only policy: /sepolicy exists only in the vendor_boot vendor
# ramdisk; normal Android boots use /vendor/etc/selinux/precompiled_sepolicy
# (built by patch-vendor-policy.sh).  Recovery is intentionally permissive:
# the addendum marks every stock recovery domain type permissive, while the
# vendor_boot cmdline carries no androidboot.selinux=permissive token so
# Android boots enforcing under the vendor policy.
#
# Usage:
#   device/omix/X2034/patch-recovery-policy.sh
# Optional:
#   device/omix/X2034/patch-recovery-policy.sh --check   # verify, do not write
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../.." && pwd)"
VENDOR_SELINUX="$ROOT/vendor/omix/X2034/vendor_boot/vendor_selinux"
STOCK="$VENDOR_SELINUX/recovery_sepolicy.stock"
ADDENDUM="$VENDOR_SELINUX/recovery_fixes.cil"
DEST="$ROOT/vendor/omix/X2034/vendor_boot/vendor_ramdisk/sepolicy"
CHECKPOLICY="$ROOT/out/host/linux-x86/bin/checkpolicy"
SECILC="$ROOT/out/host/linux-x86/bin/secilc"

CHECK_ONLY=0
if [[ "${1:-}" == "--check" ]]; then
    CHECK_ONLY=1
elif [[ $# -gt 0 ]]; then
    echo "usage: $0 [--check]" >&2
    exit 2
fi

for f in "$STOCK" "$ADDENDUM" "$CHECKPOLICY" "$SECILC"; do
    if [[ ! -f "$f" ]]; then
        echo "error: missing input: $f" >&2
        exit 1
    fi
done

# Stock binary must be the unmodified MTK recovery policy (md5 pinned).
STOCK_MD5="$(md5sum "$STOCK" | cut -d' ' -f1)"
if [[ "$STOCK_MD5" != "4586417c35d96b3eea881cf4394836ad" ]]; then
    echo "error: unexpected recovery_sepolicy.stock md5: $STOCK_MD5" >&2
    exit 1
fi

TMP="$(mktemp -d /tmp/opencode/x2034-recovery-policy.XXXXXX)"
trap 'rm -rf "$TMP"' EXIT

echo "==> decompiling stock recovery sepolicy"
"$CHECKPOLICY" -b -C -M -o "$TMP/base.cil" "$STOCK"
cat "$TMP/base.cil" "$ADDENDUM" > "$TMP/full.cil"

echo "==> compiling recovery sepolicy with addendum"
"$SECILC" -m -M true -c 33 -o "$TMP/sepolicy" "$TMP/full.cil"

if [[ "$CHECK_ONLY" == "1" ]]; then
    if cmp -s "$TMP/sepolicy" "$DEST"; then
        echo "OK: vendor_ramdisk/sepolicy matches regenerated binary ($(md5sum "$DEST" | cut -d' ' -f1))"
        exit 0
    else
        echo "MISMATCH: vendor_ramdisk/sepolicy differs from regenerated binary" >&2
        exit 1
    fi
fi

cp -f "$TMP/sepolicy" "$DEST"
echo "==> wrote $DEST ($(stat -c%s "$DEST") B, md5 $(md5sum "$DEST" | cut -d' ' -f1))"
