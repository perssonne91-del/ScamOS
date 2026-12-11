# Reste à faire — ScamOS Flex 0.1

Priorités avant une éventuelle 0.2 :

1. **Rebuild de l'ISO** depuis ce dépôt (`sudo ./scripts/mkiso.sh`) et
   revalidation `scripts/check-iso.sh` — l'ISO de la session précédente a été
   perdue avec la réinitialisation du sandbox ; aucun artefact ISO n'existe
   actuellement dans le dépôt ni dans les releases.
2. **Rendu graphique complet** : valider Plasma avec accélération GPU en VM
   puis sur matériel réel (repli `nomodeset` présent dans GRUB/isolinux).
3. **Matériel réel** : boot USB UEFI + BIOS, Wi-Fi, audio (son de démarrage
   inclus), veille.
4. **Installateur** : installation Calamares de bout en bout + premier boot
   (`first-boot-setup`).
5. Look-and-feel Plasma dédié ScamOS (actuellement Breeze + fond d'écran
   maison) : écran de démarrage, thème SDDM personnalisé.
6. Sous-système Android : intégration Waydroid au menu + store.
