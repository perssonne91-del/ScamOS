# Son de démarrage « FAHHHH » — ScamOS Flex

## Origine

Le son est **entièrement synthétisé** par ce projet (`scripts/make-startup-sound.py`,
numpy). Il n'utilise **aucun extrait** de son TikTok ou autre contenu protégé :
c'est un basse sub qui descend (~80 Hz → ~30 Hz) avec whoosh de bruit filtré,
saturation tanh légère et réverbération courte (~150 ms), durée **1,8 s**.

## Fichiers

| Fichier | Format | Rôle |
|---|---|---|
| `branding/sounds/stereo/desktop-login.wav` | WAV 48 kHz stéréo 16 bits | master de référence |
| `branding/sounds/stereo/desktop-login.ogg` | Ogg Vorbis q5 (~36 Ko) | diffusé dans l'ISO |
| `branding/sounds/index.theme` | freedesktop sound theme `ScamOS` | résolution du thème |

## Intégration dans le système

1. **Thème sonore freedesktop** : installé dans
   `/usr/share/sounds/ScamOS/` (via `scripts/mkiso.sh`), déclaré par
   `index.theme` ; sélectionné système-wide par
   `overlay/etc/xdg/kdeglobals` → `[Sounds] Theme=ScamOS, Enable=true`.
2. **Événement `desktop-login`** : le fichier `stereo/desktop-login.ogg` suit
   la convention freedesktop du son de connexion de session.
3. **Lecture effective** : `desktop/autostart/scamos-login-sound.desktop`
   (XDG autostart, `OnlyShowIn=KDE`) lance
   `paplay --volume=0.6 /usr/share/sounds/ScamOS/stereo/desktop-login.ogg`
   à l'ouverture de session Plasma (Wayland et X11).
   Volume plafonné à 60 % — raisonnable au premier démarrage.

## Reproduire / régénérer

```bash
python3 scripts/make-startup-sound.py
```

Dépendances : `numpy` + un ffmpeg (paquet système `ffmpeg`, ou
`pip install imageio-ffmpeg`). Sorties déterministes (graines fixes).
