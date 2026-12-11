#!/usr/bin/env bash
# ScamOS Flex - verify a built ISO before distribution.
# Usage: ./scripts/check-iso.sh [path/to/ScamOS-Flex.iso]
#
# Checks: presence/size, El Torito boot entries (BIOS + UEFI), squashfs
# integrity, required boot files, checksum file. Read-only, never mounts
# anything by default (use --mount for a loop-mount content probe, root only).

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ISO="${1:-$HERE/build/ScamOS-Flex.iso}"
FAIL=0

pass() { printf '  \033[32mPASS\033[0m %s\n' "$1"; }
fail() { printf '  \033[31mFAIL\033[0m %s\n' "$1"; FAIL=1; }
info() { printf '  \033[36minfo\033[0m %s\n' "$1"; }

echo "== ScamOS Flex ISO check =="
echo "Target: $ISO"

[ -f "$ISO" ] || { fail "ISO file not found"; exit 1; }

SIZE=$(stat -c '%s' "$ISO")
SIZE_H=$(du -h "$ISO" | cut -f1)
if [ "$SIZE" -gt 33554432 ]; then pass "file exists, size $SIZE_H"; else fail "file suspiciously small ($SIZE_H)"; fi

command -v xorriso >/dev/null 2>&1 || { echo "xorriso is required (apt install xorriso)" >&2; exit 1; }

echo
echo "-- Boot records --"
REPORT=$(xorriso -indev "$ISO" -report_el_torito as_mkisofs 2>/dev/null)
echo "$REPORT" | grep -q -- '-b *isolinux/isolinux.bin' \
    && pass "BIOS El Torito (isolinux) present" \
    || fail "no BIOS El Torito boot entry"
echo "$REPORT" | grep -q -- '-e *EFI/efi.img' \
    && pass "UEFI El Torito (efi.img) present" \
    || fail "no UEFI El Torito boot entry"
echo "$REPORT" | grep -q -- '-isohybrid-mbr\|isohybrid' \
    && pass "isohybrid MBR (USB-bootable) present" \
    || info "isohybrid MBR not detected (USB boot may still work via GPT)"

echo
echo "-- Required files on ISO --"
for f in /boot/grub/grub.cfg /grub.cfg /isolinux/isolinux.cfg \
         /live/vmlinuz /live/initrd.img /live/filesystem.squashfs; do
    if xorriso -indev "$ISO" -find "$f" >/dev/null 2>&1 && \
       [ -n "$(xorriso -indev "$ISO" -find "$f" 2>/dev/null | head -1)" ]; then
        pass "found $f"
    else
        fail "missing $f"
    fi
done

echo
echo "-- Squashfs integrity --"
SQ="$HERE/build/.check-squashfs.img"
if xorriso -indev "$ISO" -osirrox on -extract /live/filesystem.squashfs "$SQ" >/dev/null 2>&1; then
    if command -v unsquashfs >/dev/null 2>&1; then
        if unsquashfs -s "$SQ" >/dev/null 2>&1; then
            pass "filesystem.squashfs header valid ($(du -h "$SQ" | cut -f1))"
        else
            fail "filesystem.squashfs corrupt"
        fi
    else
        info "unsquashfs not installed; skipped deep squashfs check"
    fi
    rm -f "$SQ"
else
    fail "could not extract filesystem.squashfs from ISO"
fi

echo
echo "-- Checksum --"
if [ -f "$ISO.sha256" ]; then
    if (cd "$(dirname "$ISO")" && sha256sum -c "$(basename "$ISO").sha256" >/dev/null 2>&1); then
        pass "$(cat "$ISO.sha256")"
    else
        fail "SHA-256 mismatch against $ISO.sha256"
    fi
else
    fail "missing $ISO.sha256"
fi

echo
if [ "$FAIL" -eq 0 ]; then
    echo "RESULT: all checks passed."
    exit 0
else
    echo "RESULT: FAILURES detected."
    exit 1
fi
