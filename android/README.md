# Sous-système Android (Waydroid)

ScamOS Flex prévoit un sous-système Android via **Waydroid** (conteneur LXC
Wayland). Non inclus dans l'ISO live : s'installe sur le disque cible.

Installation cible (sur le système installé) :

    sudo apt install waydroid
    sudo waydroid init -s GAPPS
    scamos-launcher   # puis "Android"
