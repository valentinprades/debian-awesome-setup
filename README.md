# 🖥️ debian-awesome-setup (v2.1)

Automatisation complète, modulaire et résiliente pour transformer une installation minimale **Debian (12 Bookworm / 13 Trixie Netinst)** en un environnement de bureau léger, sombre et prêt à l'emploi basé sur **AwesomeWM**.

---

## ✨ Fonctionnalités principales

* **Installation interactive avec tableau de bord temps réel** : Suivi visuel natif (`0 %` → `100 %`) de chaque étape et des paquets APT en cours d'installation, sans blocage de terminal.
* **Modes d'exécution multiples** :
  * **One-Liner** depuis une Debian Netinst vierge.
  * **Exécution locale** après `git clone`.
  * **Mode silencieux (`--auto`)** pour le provisionnement automatisé sans interaction.
  * **Mode simulation (`--dry-run`)** pour tester les menus et la détection matérielle sans modifier le système.
  * **Mode mise à jour (`--update`)** pour déployer uniquement les derniers scripts et configurations.
* **Résilience & Compatibilité Debian 12 / 13 (Trixie)** :
  * Repli automatique (*fallback*) sur les dépôts natifs Debian (`chromium`, `firefox-esr`) si le téléchargement de Google Chrome ou Brave échoue.
  * Détection automatique des paquets selon la version de Debian (`lxpolkit` / `lxqt-policykit`, `parcellite` / `xfce4-clipman`, `fastfetch` / `neofetch`).
  * Délégation complète des interfaces réseau à **NetworkManager** et nettoyage du cache APT (`apt-get clean`) en fin d'installation.
* **Détection matérielle intelligente** :
  * Hyperviseur (`systemd-detect-virt`) : installe `open-vm-tools-desktop` (VMware), `virtualbox-guest-x11` (VirtualBox) ou `spice-vdagent` (KVM/Proxmox) et désactive la mise en veille X11 (`xset s off -dpms`).
  * PC portable (`/sys/class/power_supply/BAT*`) : affiche automatiquement un widget **Batterie** dans la barre supérieure et installe `brightnessctl` pour les touches de luminosité.
* **Cohérence visuelle totale (LightDM → AwesomeWM → Terminal)** :
  * Écran de connexion **LightDM** habillé aux couleurs sombres et fond spatial du bureau.
  * **AwesomeWM** sobre sans barres de titre, bordures actives, espacement `4px`, moniteur **CPU/RAM** en temps réel (100 % POSIX `/bin/sh`), **calendrier interactif**, **Scratchpad** terminal (`Win + ²`) et verrouillage assorti au thème (`awesome-lock`).
  * **Alacritty** avec prompt **Starship**, **Rofi** moderne avec icônes, **Thunar** sombre (`Adwaita-dark` + `Papirus-Dark`), **Picom**, **Flameshot** et **i3lock**.
* **Panneau de contrôle complet (`awesome-tune` v2.1)** :
  * **Sélecteur de thèmes** (*SpaceSlate*, *Catppuccin Mocha*, *Nord*, *Dracula*, *Tokyo Night*, *Gruvbox Dark*) appliqué simultanément à AwesomeWM, Alacritty, Rofi et `i3lock`.
  * **Gestionnaire de 8 Nerd Fonts** (téléchargement à la volée depuis GitHub Releases).
  * **Mise à l'échelle DPI**, **fonds d'écran**, **assignation automatique des bureaux**, **gestionnaire d'autostart** et **export/import de profil**.

---

## 📁 Arborescence du projet

```text
debian-awesome-setup/
├── install.sh                       # Installeur résilient (One-liner, Local, --auto, --dry-run, --update)
├── README.md                        # Documentation principale
├── GUIDE_UTILISATION.md             # Guide détaillé de déploiement et d'usage quotidien
├── bin/
│   ├── awesome-tune                 # Panneau de post-configuration TUI v2.1
│   ├── awesome-lock                 # Verrouillage i3lock dynamique assorti au thème actif
│   ├── awesome-powermenu            # Menu d'alimentation Rofi (Win + X)
│   ├── awesome-display              # Sélecteur multi-moniteur xrandr + Rofi (Win + P)
│   └── awesome-cheatsheet           # Aide-mémoire des raccourcis clavier (Win + F1)
└── configs/
    ├── awesome/
    │   ├── rc.lua                   # Configuration AwesomeWM (Scratchpad, règles, widgets POSIX)
    │   ├── theme.lua                # Thème sombre dynamique et notifications
    │   └── autostart.sh             # Services lancés au démarrage (pilotable via awesome-tune)
    ├── alacritty/
    │   └── alacritty.toml           # Configuration terminal sombre
    ├── rofi/
    │   └── config.rasi              # Thème Rofi moderne avec icônes
    ├── picom/
    │   └── picom.conf               # Compositor optimisé VM & Desktop
    ├── starship/
    │   └── starship.toml            # Configuration du prompt shell Starship
    └── wallpapers/
        └── space-default.png        # Fond d'écran spatial haute définition embarqué
```

---

## 🚀 Installation rapide

### Méthode 1 : One-Liner direct (sur une Debian Netinst vierge)

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/valentinprades/debian-awesome-setup/main/install.sh)"
```

### Méthode 2 : Exécution locale après `git clone`

```bash
sudo apt update && sudo apt install -y git
git clone https://github.com/valentinprades/debian-awesome-setup.git
cd debian-awesome-setup
chmod +x install.sh bin/*
./install.sh
```

### Options en ligne de commande

```bash
sudo ./install.sh --auto      # Déploiement silencieux avec les réglages recommandés
sudo ./install.sh --dry-run   # Simulation complète sans modifier le système
sudo ./install.sh --update    # Met à jour uniquement les scripts bin/ et configs/
```

---

## ⌨️ Raccourcis clavier essentiels

| Raccourci | Action |
| :--- | :--- |
| **`Win + Entrée`** | Ouvrir un terminal (**Alacritty**) |
| **`Win + ²`** | Afficher / Masquer le terminal flottant rapide (**Scratchpad**) |
| **`Win + R`** | Ouvrir le lanceur d'applications (**Rofi**) |
| **`Win + E`** | Ouvrir l'explorateur de fichiers (**Thunar**) |
| **`Win + B`** | Ouvrir le navigateur Web par défaut |
| **`Win + P`** | Ouvrir le sélecteur d'écrans (**Multi-moniteur**) |
| **`Win + X`** | Menu d'alimentation (**Verrouiller / Déconnexion / Redémarrer / Éteindre**) |
| **`Win + Shift + L`** | Verrouiller immédiatement l'écran (`awesome-lock`) |
| **`Impr. Écran`** | Capture d'écran interactive (**Flameshot**) |
| **`Win + F1`** | Afficher l'aide-mémoire des raccourcis personnalisés |
| **`Win + S`** | Afficher tous les raccourcis natifs AwesomeWM |
| **`Win + 1..9`** | Changer de bureau virtuel (1 à 9) |
| **`Win + Shift + 1..9`** | Déplacer la fenêtre active vers le bureau 1 à 9 |
| **`Win + Ctrl + J / K`** | Basculer le focus entre plusieurs écrans |
| **`Win + Shift + C`** | Fermer la fenêtre active |
| **`Win + F`** | Basculer en mode plein écran |
| **`Win + Espace`** | Changer la disposition (*Tiling*, *Floating*, *Max*) |
| **`Win + H` / `Win + L`** | Réduire / Agrandir la colonne principale |
| **`Win + T`** | Afficher / Masquer la barre de titre d'une fenêtre |
| **`Win + Ctrl + R`** | Recharger la configuration AwesomeWM |
