# Construction — ScamOS Flex 0.1

## Prérequis (hôte Debian 12+)

```bash
sudo apt install debootstrap squashfs-tools xorriso \
     grub-pc-bin grub-efi-amd64-bin mtools isolinux syslinux-common \
     qemu-system-x86 ovmf   # pour les tests VM
```

## Build

```bash
sudo ./scripts/mkiso.sh all       # ou --stage rootfs | squash | iso
./scripts/check-iso.sh            # vérifie El Torito BIOS+UEFI, squashfs, sha256
```

Sorties :

- `build/ScamOS-Flex.iso` — image hybride BIOS + UEFI (flashable balenaEtcher) ;
- `build/ScamOS-Flex.iso.sha256` — empreinte SHA-256.

Ordre du build (`mkiso.sh`) :

1. `rootfs` : debootstrap trixie/amd64 + installation
   `linux-image-amd64, live-boot, kde-plasma-desktop, sddm, calamares…`,
   copie de l'overlay (`overlay/`), branding, thème sonore `ScamOS`,
   launchers, config Calamares, utilisateur live.
2. `squash` : extraction `vmlinuz`/`initrd` + `mksquashfs -comp zstd`.
3. `iso` : GRUB standalone UEFI (`grub-mkimage` → `efi.img` FAT),
   isolinux BIOS, assemblage `xorriso -as mkisofs` avec
   `-isohybrid-mbr` et `-isohybrid-gpt-basdat`.

## Initramfs minimal (optionnel)

```bash
sudo python3 scripts/build-initramfs-host.py --output build/initrd-scamos.img
```

Assemble un initramfs cpio.gz (writer cpio « newc » en Python pur) qui
recherche le médium, monte le squashfs en overlay et bascule sur le vrai
root. Utile hors chemin `live-boot`.

## Son de démarrage

```bash
python3 scripts/make-startup-sound.py   # numpy + ffmpeg
```

Voir [SOUND.md](SOUND.md).

## Tester en VM

```bash
qemu-system-x86_64 -m 4096 -enable-kvm -cdrom build/ScamOS-Flex.iso                 # BIOS
qemu-system-x86_64 -m 4096 -enable-kvm -bios /usr/share/ovmf/OVMF.fd \
    -cdrom build/ScamOS-Flex.iso                                                    # UEFI
```
