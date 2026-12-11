#!/usr/bin/env bash
# ScamOS Flex - build the bootable hybrid ISO (Debian 13 / KDE Plasma, amd64).
# MUST run as root on a Debian 12+ host (debootstrap, chroot, mksquashfs, xorriso).
#
# Usage: sudo ./scripts/mkiso.sh [--stage <stage>]
# Stages: rootfs | squash | iso | all (default: all)
#
# Outputs:
#   build/ScamOS-Flex.iso
#   build/ScamOS-Flex.iso.sha256

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$HERE"

VERSION="0.1"
ARCH="amd64"
SUITE="trixie"                 # Debian 13
MIRROR="https://deb.debian.org/debian"
ISO_NAME="ScamOS-Flex"
BUILD="$HERE/build"
ROOTFS="$BUILD/rootfs"
STAGING="$BUILD/iso-staging"
PROFILE="scamos"

# Host tooling required (all in Debian repos; none needed inside this sandbox).
for tool in debootstrap mksquashfs xorriso grub-mkimage mformat sgdisk; do
    command -v "$tool" >/dev/null 2>&1 || {
        echo "ERROR: missing host tool: $tool" >&2
        echo "Install: apt install debootstrap squashfs-tools xorriso \\"
        echo "         grub-pc-bin grub-efi-amd64-bin mtools isolinux syslinux-common" >&2
        exit 1
    }
done

[ "$(id -u)" -eq 0 ] || { echo "ERROR: run as root (sudo ./scripts/mkiso.sh)" >&2; exit 1; }

STAGE="${2:-all}"

# ---------------------------------------------------------------------------
# Packages installed in the live rootfs
# ---------------------------------------------------------------------------
PKGS_BASE="linux-image-amd64 live-boot systemd-sysv network-manager sudo"
PKGS_DESKTOP="kde-plasma-desktop sddm sddm-theme-breeze plasma-nm dolphin konsole"
PKGS_EXTRAS="calamares fonts-noto-core fonts-noto-ui-core xdg-user-dirs \
pulseaudio pipewire-audio pavucontrol parted"

log() { printf '\n\033[1;36m[scamos-build]\033[0m %s\n' "$*"; }

mount_runtime() {
    mount -t proc proc "$ROOTFS/proc"
    mount --bind /dev     "$ROOTFS/dev"
    mount --bind /dev/pts "$ROOTFS/dev/pts"
    mount -t sysfs sys    "$ROOTFS/sys"
}
umount_runtime() {
    umount -l "$ROOTFS/proc" "$ROOTFS/dev/pts" "$ROOTFS/dev" "$ROOTFS/sys" 2>/dev/null || true
}

# ---------------------------------------------------------------------------
# Stage: rootfs
# ---------------------------------------------------------------------------
build_rootfs() {
    log "Stage rootfs: debootstrap $SUITE/$ARCH"
    rm -rf "$ROOTFS"
    mkdir -p "$BUILD"
    debootstrap --arch="$ARCH" --variant=minbase "$SUITE" "$ROOTFS" "$MIRROR"

    mount_runtime
    trap umount_runtime EXIT

    cat > "$ROOTFS/etc/apt/sources.list" <<EOF
deb $MIRROR $SUITE main contrib non-free non-free-firmware
deb $MIRROR $SUITE-updates main contrib non-free non-free-firmware
deb http://security.debian.org/debian-security $SUITE-security main contrib non-free non-free-firmware
EOF

    log "Installing base + Plasma desktop"
    chroot "$ROOTFS" env DEBIAN_FRONTEND=noninteractive bash -e <<CHROOT
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get -y install $PKGS_BASE $PKGS_DESKTOP $PKGS_EXTRAS
apt-get -y clean
CHROOT

    log "Applying ScamOS overlay (desktop, branding, sounds, launcher, store)"
    cp -a "$HERE/overlay/." "$ROOTFS/"

    # ScamOS os-release branding
    sed -i "s/PRETTY_NAME=.*/PRETTY_NAME=\"ScamOS Flex $VERSION\"/" "$ROOTFS/etc/os-release" || true
    grep -q '^NAME=' "$ROOTFS/etc/os-release" && \
        sed -i 's/^NAME=.*/NAME="ScamOS Flex"/' "$ROOTFS/etc/os-release"

    # Sound theme + startup sound (freedesktop desktop-login event)
    install -d "$ROOTFS/usr/share/sounds/ScamOS/stereo"
    cp -a "$HERE/branding/sounds/stereo/." "$ROOTFS/usr/share/sounds/ScamOS/stereo/"
    cp -a "$HERE/branding/sounds/index.theme" "$ROOTFS/usr/share/sounds/ScamOS/"

    # System-wide KDE startup sound via freedesktop sound theme
    install -d "$ROOTFS/etc/xdg/autostart"
    cp -a "$HERE/desktop/autostart/." "$ROOTFS/etc/xdg/autostart/" 2>/dev/null || true
    install -d "$ROOTFS/usr/share/plasma/look-and-feel" 2>/dev/null || true
    cp -a "$HERE/desktop/plasma/." "$ROOTFS/usr/share/plasma/" 2>/dev/null || true

    # SDDM theme/config
    cp -a "$HERE/desktop/sddm/." "$ROOTFS/etc/" 2>/dev/null || true

    # Launchers + store on PATH
    install -m 0755 "$HERE/launcher/scamos-launcher"   "$ROOTFS/usr/bin/scamos-launcher"
    install -m 0755 "$HERE/store/scamos-store"         "$ROOTFS/usr/bin/scamos-store"
    install -m 0755 "$HERE/installer/run-installer.sh" "$ROOTFS/usr/bin/scamos-installer"

    # Desktop entries
    install -d "$ROOTFS/usr/share/applications"
    cp -a "$HERE/desktop/applications/." "$ROOTFS/usr/share/applications/" 2>/dev/null || true

    # Wallpapers
    install -d "$ROOTFS/usr/share/wallpapers/scamos"
    cp -a "$HERE/branding/wallpaper/." "$ROOTFS/usr/share/wallpapers/scamos/" 2>/dev/null || true

    log "Live user + first-boot account setup"
    chroot "$ROOTFS" bash -e <<CHROOT
useradd -m -s /bin/bash -c "ScamOS live user" live 2>/dev/null || true
passwd -d live 2>/dev/null || true
CHROOT
    install -m 0755 "$HERE/accounts/first-boot-setup" "$ROOTFS/usr/sbin/first-boot-setup"
    chroot "$ROOTFS" systemctl enable first-boot-setup.service 2>/dev/null || true

    # Android subsystem bootstrap (Waydroid, installed on target disk, not in live)
    install -d "$ROOTFS/opt/scamos/android"
    cp -a "$HERE/android/." "$ROOTFS/opt/scamos/android/"

    # Calamares config
    install -d "$ROOTFS/etc/calamares"
    cp -a "$HERE/installer/calamares/." "$ROOTFS/etc/calamares/"

    log "Cleaning rootfs"
    rm -f  "$ROOTFS/etc/resolv.conf"
    umount_runtime
    trap - EXIT
    chroot "$ROOTFS" dpkg --clear-selections >/dev/null 2>&1 || true
}

# ---------------------------------------------------------------------------
# Stage: squashfs
# ---------------------------------------------------------------------------
build_squashfs() {
    log "Stage squash: extracting kernel/initrd and building filesystem.squashfs"
    mkdir -p "$STAGING/live" "$STAGING/boot/grub" "$STAGING/isolinux"
    cp "$ROOTFS/boot/vmlinuz-"* "$STAGING/live/vmlinuz"
    cp "$ROOTFS/boot/initrd.img-"* "$STAGING/live/initrd.img"
    rm -f "$STAGING/live/filesystem.squashfs"
    mksquashfs "$ROOTFS" "$STAGING/live/filesystem.squashfs" \
        -comp zstd -Xcompression-level 19 -noappend -wildcards \
        -e "dev/*" "proc/*" "sys/*" "run/*"
}

# ---------------------------------------------------------------------------
# Stage: iso (hybrid BIOS + UEFI, xorriso, isohybrid MBR)
# ---------------------------------------------------------------------------
build_iso() {
    log "Stage iso: assembling hybrid BIOS/UEFI image"

    # grub.cfg (BIOS and UEFI share it)
    cp "$HERE/boot/grub/grub.cfg" "$STAGING/boot/grub/grub.cfg"
    cp "$HERE/boot/grub/grub.cfg" "$STAGING/grub.cfg"

    # BIOS El Torito: isolinux
    cp /usr/lib/ISOLINUX/isolinux.bin  "$STAGING/isolinux/"
    cp /usr/lib/syslinux/modules/bios/ldlinux.c32 "$STAGING/isolinux/"
    cp "$HERE/boot/syslinux/isolinux.cfg" "$STAGING/isolinux/isolinux.cfg"

    # UEFI: standalone grub image embedded with the ISO prefix
    grub-mkimage -O x86_64-efi -o "$BUILD/grubx64.efi" -p /boot/grub \
        boot linux echo ls normal search search_fs_uuid search_label \
        test gfxterm gfxmenu all_video configfile part_gpt part_msdos fat iso9660
    install -d "$BUILD/efi-tmp/EFI/boot"
    cp "$BUILD/grubx64.efi" "$BUILD/efi-tmp/EFI/boot/grubx64.efi"
    rm -f "$BUILD/efi.img"
    mformat -C -i "$BUILD/efi.img" -f 2880 ::
    mcopy -s -i "$BUILD/efi.img" "$BUILD/efi-tmp/EFI" ::

    # ISO 9660 hybrid image
    rm -f "$BUILD/$ISO_NAME.iso"
    xorriso -as mkisofs \
        -iso-level 3 \
        -full-iso9660-filenames \
        -volid "$PROFILE-$VERSION-amd64" \
        -appid "ScamOS Flex $VERSION" \
        -isohybrid-mbr /usr/lib/ISOLINUX/isohdpfx.bin \
        -b isolinux/isolinux.bin \
        -c isolinux/boot.cat \
        -no-emul-boot -boot-load-size 4 -boot-info-table \
        -eltorito-alt-boot \
        -e EFI/efi.img \
        -no-emul-boot \
        -isohybrid-gpt-basdat \
        -output "$BUILD/$ISO_NAME.iso" \
        "$STAGING"

    log "Writing SHA-256 checksum"
    ( cd "$BUILD" && sha256sum "$ISO_NAME.iso" > "$ISO_NAME.iso.sha256" )

    log "Done: build/$ISO_NAME.iso ($(du -h "$BUILD/$ISO_NAME.iso" | cut -f1))"
}

case "$STAGE" in
    rootfs)  build_rootfs ;;
    squash)  build_squashfs ;;
    iso)     build_iso ;;
    all)     build_rootfs; build_squashfs; build_iso ;;
    *) echo "Unknown stage: $STAGE" >&2; exit 1 ;;
esac
