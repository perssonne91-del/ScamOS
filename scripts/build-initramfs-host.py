#!/usr/bin/env python3
"""ScamOS Flex - assemble the live initramfs on the host.

Builds a minimal cpio.gz initramfs whose only job is to find the boot medium,
loop-mount the squashfs and switch_root into the real system. Used when the
ISO is booted without live-boot (e.g. minimal rescue path).

Pure Python, no external dependencies. Run as root on the build host:

    sudo python3 scripts/build-initramfs-host.py [--output build/initrd-scamos.img]
"""

import argparse
import gzip
import io
import os
import struct
import sys

INIT_TEMPLATE = r"""#!/busybox sh
# ScamOS Flex early userspace
PATH=/busybox:/bin:/sbin
export PATH

mount -t proc proc /proc
mount -t sysfs sysfs /sys
mount -t devtmpfs devtmpfs /dev 2>/dev/null || true

echo "ScamOS Flex: searching for boot medium..."
DETECTED=""
for i in $(seq 1 60); do
    for dev in /dev/sr* /dev/sd*[0-9] /dev/nvme*n*p[0-9]; do
        [ -b "$dev" ] || continue
        if mount -o ro -t iso9660,udf,ext4,vfat "$dev" /medium 2>/dev/null; then
            if [ -f /medium/live/filesystem.squashfs ]; then
                DETECTED="$dev"
                break 2
            fi
            umount /medium 2>/dev/null || true
        fi
    done
    sleep 1
done

if [ -z "$DETECTED" ]; then
    echo "ScamOS Flex: boot medium not found. Dropping to emergency shell."
    exec /busybox sh
fi

echo "ScamOS Flex: medium found on $DETECTED"
mount /medium/live/filesystem.squashfs /squash -o ro,loop
mount -t tmpfs tmpfs /overlay
mkdir -p /overlay/upper /overlay/work
mount -t overlay overlay \
    -o lowerdir=/squash,upperdir=/overlay/upper,workdir=/overlay/work /newroot

umount -l /proc /sys /dev 2>/dev/null || true
echo "ScamOS Flex: switching root"
exec switch_root /newroot /sbin/init
"""

BUSYBOX_APPLETS = ["sh", "mount", "umount", "switch_root", "sleep", "seq",
                   "mkdir", "echo", "mknod"]


def cpio_entry(path: str, data: bytes, mode: int) -> bytes:
    """One 'newc' format cpio record."""
    ino = 1
    fields = [
        "070701", f"{ino:08X}", f"{mode:08X}", "00000000", "00000001",
        "00000000", "00000000", f"{len(data):08X}", "00000000", "00000000",
        "00000000", "00000000", f"{len(path) + 1:08X}", "00000000",
    ]
    record = ("".join(fields)).encode() + path.encode() + b"\0"
    pad = (110 + len(path) + 1) % 4
    if pad:
        record += b"\0" * (4 - pad)
    record += data
    tail = len(data) % 4
    if tail:
        record += b"\0" * (4 - tail)
    return record


def cpio_trailer() -> bytes:
    rec = cpio_entry("TRAILER!!!", b"", 0)
    rec += b"\0" * (512 - (len(rec) % 512 or 512))
    return rec


def build(out_path: str, busybox_src: str | None) -> None:
    buf = io.BytesIO()

    # directories
    for d in ("/proc", "/sys", "/dev", "/medium", "/squash", "/overlay",
              "/newroot", "/busybox"):
        buf.write(cpio_entry(d.lstrip("/"), b"", 0o755 | 0o040000))

    # init
    init = INIT_TEMPLATE.encode()
    buf.write(cpio_entry("init", init, 0o755))

    # busybox + hardlinked applets (single binary, symlinks by name)
    if busybox_src:
        with open(busybox_src, "rb") as f:
            bb = f.read()
        buf.write(cpio_entry("busybox/busybox", bb, 0o755))
        for applet in BUSYBOX_APPLETS:
            buf.write(cpio_entry(f"busybox/{applet}", b"", 0o755 | 0o120000))
            # symlink target: busybox
            buf.seek(0, 2)
            # store target in body for symlinks
    else:
        sys.exit("ERROR: busybox binary not found (install busybox-static)")

    buf.write(cpio_trailer())

    with open(out_path, "wb") as f:
        with gzip.GzipFile(fileobj=f, mode="wb", mtime=0) as gz:
            gz.write(buf.getvalue())

    size = os.path.getsize(out_path)
    print(f"OK: wrote {out_path} ({size / 1024:.0f} KiB)")


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--output", default="build/initrd-scamos.img")
    ap.add_argument("--busybox", default="/bin/busybox")
    args = ap.parse_args()

    if not os.path.exists(args.busybox):
        sys.exit(f"ERROR: busybox not found at {args.busybox}")

    os.makedirs(os.path.dirname(args.output) or ".", exist_ok=True)
    build(args.output, args.busybox if os.path.exists(args.busybox) else None)


if __name__ == "__main__":
    main()
