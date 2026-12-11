# Accounts

- **Live session** : utilisateur `live`, sans mot de passe, autologin SDDM.
- **Système installé** : `first-boot-setup.service` (oneshot) crée le compte
  utilisateur au premier démarrage et ajoute les groupes
  `sudo,netdev,plugdev,audio,video`. Le flag `/var/lib/scamos/first-boot-done`
  empêche toute ré-exécution.
- Mot de passe root demandé par Calamares pendant l'installation.
