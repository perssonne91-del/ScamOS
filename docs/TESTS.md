# État des tests — ScamOS Flex 0.1

> **Important — traçabilité.** Une session de travail précédente avait produit
> une ISO 0.1 (1,63 Go) testée en VM, mais l'environnement de build (sandbox)
> a été réinitialisé : les artefacts et l'historique de commits d'origine sont
> perdus. Le dépôt actuel est une **reconstruction** des sources. Les tests
> listés ci-dessous comme « à revalider » n'ont **pas** pu être rejoués depuis
> cette reconstruction. **Aucun test n'est annoncé comme réussi sans preuve
> dans ce dépôt.**

## Tests déjà exécutés (session précédente, artefacts perdus)

Ces résultats ne sont **plus vérifiables** ; ils sont conservés pour mémoire
et doivent être **revalidés** :

- [ ] Boot UEFI de l'ISO en VM (QEMU/ virt-manager) — *à revalider*
- [ ] Boot BIOS/legacy en VM — *à revalider*
- [ ] Session live Plasma fonctionnelle en VM — *à revalider*
- [ ] Lancement de Calamares depuis le live — *à revalider*

## Validés sur la reconstruction actuelle (ce dépôt)

- [x] **Son de démarrage** : `branding/sounds/stereo/desktop-login.ogg`
      régénéré par `scripts/make-startup-sound.py`.
      WAV : 48 000 Hz, stéréo, 16 bits, 1,8 s, crête normalisée à 0,85.
      OGG : Vorbis q5, ~162 kb/s, durée 1,80 s, flux vérifié par ffprobe
      (vorbis, 48000 Hz, stereo).
- [x] Cohérence structurelle du dépôt : chemins référencés par
      `scripts/mkiso.sh` tous présents (`boot/`, `overlay/`, `desktop/`,
      `branding/`, `installer/`, `launcher/`, `store/`, `android/`,
      `accounts/`).

## Reste à valider (bloquant pour une 0.1 « stable »)

- [ ] **Rendu graphique complet** : accélération GPU/Plasma en VM et sur
      matériel réel (le mode `safe graphics`/`nomodeset` existe en secours,
      mais le rendu complet n'est **pas** confirmé).
- [ ] **Tests sur matériel réel** : boot USB (UEFI + BIOS), Wi-Fi, audio
      (y compris le son de démarrage sur vraies enceintes), suspension.
- [ ] Rebuild complet de l'ISO depuis ce dépôt : `sudo ./scripts/mkiso.sh`
      puis `./scripts/check-iso.sh`.
- [ ] Installation Calamares complète sur disque + premier boot du système
      installé (création de compte via `first-boot-setup`).
- [ ] Flash avec balenaEtcher sur clé USB ≥ 4 Go.
- [ ] Son joué à la connexion de session Plasma (Wayland **et** X11).

## Procédure de test VM (à exécuter)

```bash
# BIOS
qemu-system-x86_64 -m 4096 -enable-kvm -cdrom build/ScamOS-Flex.iso
# UEFI (avec OVMF)
qemu-system-x86_64 -m 4096 -enable-kvm -bios /usr/share/ovmf/OVMF.fd \
    -cdrom build/ScamOS-Flex.iso
```
