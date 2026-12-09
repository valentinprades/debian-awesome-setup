# 📘 Guide d'Utilisation & Déploiement — `debian-awesome-setup` (v2.1)

Ce guide explique comment publier `debian-awesome-setup` sur GitHub, installer l'environnement sur une machine Debian 12 ou 13 et utiliser `awesome-tune` au quotidien.

---

## 1. Publier la v2.1 sur GitHub

1. Décompressez `debian-awesome-setup-v2.1.zip`.
2. Vérifiez les permissions et poussez sur votre dépôt :
   ```bash
   cd debian-awesome-setup
   chmod +x install.sh bin/* configs/awesome/autostart.sh
   git add .
   git commit -m "Release v2.1: Rock-solid ANSI progress dashboard, POSIX widgets, awesome-lock"
   git push -u origin main
   ```

---

## 2. Installer sur une machine Debian 12 ou 13 vierge

### Installation en One-Liner (recommandée)
```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/valentinprades/debian-awesome-setup/main/install.sh)"
```

### Autres modes disponibles
* **Mode silencieux (`--auto`) :** `sudo ./install.sh --auto`
* **Mode simulation (`--dry-run`) :** `sudo ./install.sh --dry-run`
* **Mode mise à jour (`--update`) :** `sudo ./install.sh --update`

---

## 3. Utilisation quotidienne & Post-configuration (`awesome-tune`)

Lancez **`awesome-tune`** dans un terminal ou via **`Win + R`** → *Réglages AwesomeWM* :
* **Menu 1 (Thèmes & Palettes)** : Basculez instantanément entre *SpaceSlate*, *Catppuccin Mocha*, *Nord*, *Dracula*, *Tokyo Night* et *Gruvbox Dark* (Alacritty se met à jour en direct sans redémarrage, et `Win + Shift + L` reprend automatiquement la couleur du thème).
* **Menu 2 (Polices Nerd Fonts)** : Télécharge et installe uniquement les fichiers `.ttf`/`.otf` propres depuis GitHub Releases.
* **Menu 6 (Services au démarrage)** : Activez ou désactivez Picom, l'icône réseau, le volume ou le presse-papiers.
* **Menu 7 (Profils & Sauvegarde)** : Exportez votre configuration dans `~/.config/awesome-tune-profile.conf` pour la réimporter sur d'autres machines.
