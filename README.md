# 🖥️ debian-awesome-setup

Automatisation complète, modulaire et résiliente pour transformer une installation minimale **Debian (12 Bookworm / 13 Trixie Netinst)** en un environnement de bureau léger basé sur **AwesomeWM**.

---

## ✨ Fonctionnalités principales

* **Installation interactive (`whiptail`) ou silencieuse (`--auto`)** : Choix des modules, du navigateur Web, de la police Nerd Font et du facteur d'échelle DPI avant le lancement.
* **Résilience & Repli automatique (*Fallback*)** : Vérification des liens HTTP avant téléchargement ; si un dépôt externe (Google Chrome, Brave) est inaccessible, le script propose de basculer sur les paquets natifs Debian (`chromium`, `firefox-esr`) sans interrompre l'installation.
* **Détection automatique d'hyperviseur (`systemd-detect-virt`)** : Installe automatiquement `open-vm-tools-desktop` (VMware), `virtualbox-guest-x11` (VirtualBox) ou `spice-vdagent` (KVM/Proxmox), et désactive la mise en veille écran X11 (`xset s off -dpms`) en machine virtuelle.
* **Bascule réseau sécurisée vers `NetworkManager`** : Sauvegarde `/etc/network/interfaces`, active `nm-applet` dans la barre système et préserve la connectivité.
* **Environnement visuel sombre harmonisé** :
  * **AwesomeWM** sans barres de titre superflues, bordures actives, espacement (`useless_gap`) de `4px`, moniteur **CPU/RAM** en temps réel et **calendrier interactif** au clic sur l'horloge.
  * **Alacritty**, **Rofi** moderne avec icônes, **Thunar** en mode sombre (`Adwaita-dark` + `Papirus-Dark`), **Picom** (compositor léger), **Flameshot** (captures d'écran), **Parcellite** (presse-papiers) et **i3lock**.
* **Panneau de post-configuration (`awesome-tune`)** : Outil TUI accessible à tout moment pour changer de DPI, télécharger et appliquer 8 **Nerd Fonts** depuis GitHub, changer de fond d'écran ou mettre à jour le dépôt.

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
chmod +x install.sh
./install.sh
```

### Méthode 3 : Déploiement 100 % automatique sans interaction

```bash
sudo ./install.sh --auto
```

---

## ⌨️ Raccourcis clavier essentiels

| Raccourci | Action |
| :--- | :--- |
| **`Win + Entrée`** | Ouvrir le terminal (**Alacritty**) |
| **`Win + R`** | Ouvrir le lanceur d'applications (**Rofi**) |
| **`Win + E`** | Ouvrir l'explorateur de fichiers (**Thunar**) |
| **`Win + B`** | Ouvrir le navigateur Web par défaut |
| **`Win + X`** | Menu d'alimentation (**Verrouiller / Déconnexion / Redémarrer / Éteindre**) |
| **`Win + Shift + L`** | Verrouiller immédiatement l'écran (`i3lock`) |
| **`Impr. Écran`** | Capture d'écran interactive (**Flameshot**) |
| **`Win + F1`** | Afficher l'aide-mémoire des raccourcis personnalisés |
| **`Win + S`** | Afficher tous les raccourcis natifs AwesomeWM |
| **`Win + 1..9`** | Changer de bureau virtuel (1 à 9) |
| **`Win + Shift + 1..9`** | Déplacer la fenêtre active vers le bureau 1 à 9 |
| **`Win + Shift + C`** | Fermer la fenêtre active |
| **`Win + F`** | Basculer en mode plein écran |
| **`Win + Espace`** | Changer la disposition (*Tiling*, *Floating*, *Max*) |
| **`Win + H` / `Win + L`** | Réduire / Agrandir la colonne principale |
| **`Win + T`** | Afficher / Masquer la barre de titre d'une fenêtre |
| **`Win + Ctrl + R`** | Recharger la configuration AwesomeWM |

---

## 🛠️ Post-configuration (`awesome-tune`)

Lancez **`awesome-tune`** dans un terminal (ou via **`Win + R`** → *Réglages AwesomeWM*) pour modifier à chaud :
* **Polices Nerd Fonts** (téléchargement automatique depuis GitHub Releases et application globale).
* **Mise à l'échelle DPI** (`96`, `115`, `135`, `160`).
* **Fonds d'écran** depuis `~/Images/`.
* **Ergonomie** : espacement entre fenêtres (`0px`, `4px`, `10px`), barres de titre, transparence Alacritty, thème clair/sombre GTK et disposition clavier (`fr`, `ch`, `us`).
* **Maintenance** : sauvegarde de `~/.config/awesome`, restauration d'origine et mise à jour `git pull`.
