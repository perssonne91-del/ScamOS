# ScamOS Flex

Distribution Linux **bootable** (live + installable), base **Debian 13 (trixie)**,
bureau **KDE Plasma**, architecture **AMD64**. Version **0.1**.

## Caractéristiques

- ISO hybride **BIOS + UEFI** (El Torito : isolinux pour BIOS, GRUB standalone
  pour UEFI, MBR isohybride → flashable avec **balenaEtcher**, `dd`, Rufus…).
- Session live : utilisateur `live`, autologin SDDM, bureau Plasma complet.
- Installateur **Calamares** (`scamos-installer`), config dans
  `installer/calamares/`.
- Son de démarrage original « FAHHHH » (synthèse maison, voir
  [docs/SOUND.md](docs/SOUND.md)) joué à la connexion de session.
- Launcher minimal (`scamos-launcher`), boutique applicative (`scamos-store`,
  wrapper apt/Discover).
- Sous-système Android prévu via Waydroid (voir [android/](android/README.md)).

## Construction de l'ISO

Sur une machine hôte **Debian 12+**, avec les droits root :

```bash
sudo apt install debootstrap squashfs-tools xorriso \
     grub-pc-bin grub-efi-amd64-bin mtools isolinux syslinux-common
sudo ./scripts/mkiso.sh            # stages: rootfs | squash | iso | all
./scripts/check-iso.sh             # vérification de l'ISO produite
```

Sortie : `build/ScamOS-Flex.iso` + `build/ScamOS-Flex.iso.sha256`.

## Démarrage rapide

1. Flasher l'ISO sur une clé USB (balenaEtcher).
2. Démarrer la clé (UEFI ou BIOS legacy).
3. Session live → « Install ScamOS Flex » pour installer sur disque.

## Documentation

- [docs/BUILD.md](docs/BUILD.md) — construction détaillée.
- [docs/TESTS.md](docs/TESTS.md) — état des tests (lire avant d'utiliser).
- [docs/SOUND.md](docs/SOUND.md) — son de démarrage.
- [docs/TODO.md](docs/TODO.md) — reste à faire.

## Avertissement

Ce projet est au stade **0.1** : la compatibilité matérielle n'est **pas**
testée et le rendu graphique complet reste à valider (voir TESTS.md).
