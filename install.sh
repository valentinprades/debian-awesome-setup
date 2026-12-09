#!/usr/bin/env bash
# ==============================================================================
# Script d'installation automatisé et résilient d'AwesomeWM sur Debian 12/13
# Supporte : exécution locale (git clone), one-liner (bash -c "$(curl ...)"),
#            et mode silencieux (--auto), avec jauge de progression temps réel.
# ==============================================================================

set -u

REPO_URL="https://github.com/valentinprades/debian-awesome-setup.git"
LOG_FILE="/var/log/awesome-install.log"
STATUS_FILE="/tmp/awesome-install-status"
AUTO_MODE=false

for arg in "$@"; do
    case "$arg" in
        --auto) AUTO_MODE=true ;;
    esac
done

# 1. Vérification des droits root / sudo
if [ "$EUID" -ne 0 ]; then
    echo "[INFO] Élévation des privilèges via sudo..."
    exec sudo bash "$0" "$@"
fi

# Détermination de l'utilisateur cible réel
TARGET_USER="${SUDO_USER:-$(logname 2>/dev/null || echo "")}"
if [ -z "$TARGET_USER" ] || [ "$TARGET_USER" == "root" ]; then
    TARGET_USER=$(awk -F: '$3 >= 1000 && $1 != "nobody" {print $1; exit}' /etc/passwd)
fi

if [ -z "$TARGET_USER" ]; then
    echo "[ERREUR] Aucun compte utilisateur standard (UID >= 1000) trouvé."
    exit 1
fi

TARGET_HOME=$(getent passwd "$TARGET_USER" | cut -d: -f6)
: > "$LOG_FILE" && chmod 644 "$LOG_FILE"

log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*" >> "$LOG_FILE"
}

log "=== Démarrage de l'installation pour l'utilisateur : $TARGET_USER ($TARGET_HOME) ==="

# 2. Vérification de la connexion Internet et installation de whiptail / git / curl
if ! ping -c 1 -W 3 deb.debian.org >/dev/null 2>&1 && ! curl -fsSLI https://deb.debian.org >/dev/null 2>&1; then
    echo "[ERREUR] Aucune connexion Internet détectée. Vérifiez la carte réseau de la machine."
    exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update -qq >>"$LOG_FILE" 2>&1
apt-get install -y -qq whiptail curl git ca-certificates >>"$LOG_FILE" 2>&1

# 3. Détection du mode d'exécution (Local vs One-liner)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ ! -d "$SCRIPT_DIR/configs" ]; then
    log "Exécution hors dépôt local détectée : clonage dans /tmp/debian-awesome-setup..."
    rm -rf /tmp/debian-awesome-setup
    if ! git clone --depth 1 "$REPO_URL" /tmp/debian-awesome-setup >>"$LOG_FILE" 2>&1; then
        whiptail --title "Erreur de clonage" --msgbox "Impossible de cloner le dépôt :\n$REPO_URL\nVérifiez l'URL dans install.sh." 10 65 </dev/tty
        exit 1
    fi
    SCRIPT_DIR="/tmp/debian-awesome-setup"
fi

# Gestion de la barre de progression temps réel (whiptail --gauge)
GAUGE_PID=""
CURRENT_PCT=0
CURRENT_STEP="Initialisation..."

set_progress() {
    CURRENT_PCT="$1"
    CURRENT_STEP="$2"
    echo "${CURRENT_PCT}|${CURRENT_STEP}" > "$STATUS_FILE"
    log ">>> [${CURRENT_PCT}%] ${CURRENT_STEP}"
    if [ "$AUTO_MODE" == true ]; then
        echo ">>> [${CURRENT_PCT}%] ${CURRENT_STEP}"
    fi
}

start_gauge() {
    [ "$AUTO_MODE" == true ] && return
    clear
    echo "0|Démarrage de l'installation..." > "$STATUS_FILE"
    (
        while [ -f "$STATUS_FILE" ]; do
            IFS='|' read -r pct step < "$STATUS_FILE" 2>/dev/null || true
            pct="${pct:-0}"
            step="${step:-Installation en cours...}"
            last_detail=$(grep -E '^(Réception de|Dépaquetage de|Paramétrage de|Traitement des)' "$LOG_FILE" 2>/dev/null | tail -n 1 | cut -c 1-68)
            echo "XXX"
            echo "$pct"
            echo "$step"
            if [ -n "$last_detail" ]; then
                echo ""
                echo "Activité : $last_detail"
            fi
            echo "XXX"
            sleep 0.5
        done
    ) | whiptail --title "Installation d'AwesomeWM sur Debian" --gauge "Préparation de l'environnement..." 10 76 0 </dev/tty &
    GAUGE_PID=$!
}

stop_gauge() {
    rm -f "$STATUS_FILE"
    if [ -n "$GAUGE_PID" ] && kill -0 "$GAUGE_PID" 2>/dev/null; then
        kill "$GAUGE_PID" 2>/dev/null || true
        wait "$GAUGE_PID" 2>/dev/null || true
    fi
    GAUGE_PID=""
}

trap stop_gauge EXIT

# Fonction d'installation résiliente d'un paquet APT (avec pause propre de la jauge en cas d'erreur)
safe_apt_install() {
    local desc="$1"
    shift
    local pkgs=("$@")
    log "Installation APT ($desc) : ${pkgs[*]}"
    while true; do
        if apt-get install -y "${pkgs[@]}" >>"$LOG_FILE" 2>&1; then
            return 0
        else
            log "[ATTENTION] Échec APT pour : ${pkgs[*]}"
            if [ "$AUTO_MODE" == true ]; then
                return 1
            fi
            stop_gauge
            if whiptail --title "Erreur d'installation" \
                --yesno "L'installation de '$desc' (${pkgs[*]}) a échoué.\nVoulez-vous RÉESSAYER ? (Non = Ignorer et continuer)" 10 65 </dev/tty; then
                start_gauge
                set_progress "$CURRENT_PCT" "$CURRENT_STEP"
                apt-get update >>"$LOG_FILE" 2>&1
            else
                log "Étape ignorée par l'utilisateur : $desc"
                start_gauge
                set_progress "$CURRENT_PCT" "$CURRENT_STEP"
                return 1
            fi
        fi
    done
}

# Installation d'un paquet optionnel avec alternatives (compatibilité Debian 12 & 13)
install_first_available() {
    local desc="$1"
    shift
    for pkg in "$@"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            log "Sélection du paquet disponible pour $desc : $pkg"
            apt-get install -y "$pkg" >>"$LOG_FILE" 2>&1 && return 0
        fi
    done
    log "[ATTENTION] Aucun paquet disponible trouvé pour $desc parmi : $*"
    return 1
}

# 4. Détection automatique de l'hyperviseur
VIRT_TYPE=$(systemd-detect-virt 2>/dev/null || echo "none")
VM_DEFAULT="OFF"
VM_LABEL="Outils invité machine virtuelle (Aucun hyperviseur détecté)"
case "$VIRT_TYPE" in
    vmware)
        VM_DEFAULT="ON"
        VM_LABEL="Outils VMware (open-vm-tools-desktop - VMware détecté)"
        ;;
    oracle)
        VM_DEFAULT="ON"
        VM_LABEL="Outils VirtualBox (virtualbox-guest-x11 - VirtualBox détecté)"
        ;;
    kvm|qemu)
        VM_DEFAULT="ON"
        VM_LABEL="Outils KVM / Proxmox (spice-vdagent - KVM détecté)"
        ;;
esac

# 5. Sélection des options (Whiptail ou Valeurs par défaut si --auto)
if [ "$AUTO_MODE" == true ]; then
    MODULES='"VM_TOOLS" "AUDIO_NET" "DESKTOP_UTILS" "VISUAL_ERGONOMICS" "ADMIN_TOOLS" "GRUB_FAST"'
    BROWSERS='"CHROME"'
    FONT_CHOICE="JetBrainsMono"
    DPI_CHOICE="135"
else
    MODULES=$(whiptail --title "Installation AwesomeWM sur Debian (1/4)" \
        --checklist "Sélectionnez les modules à installer (Espace = cocher/décocher) :" 19 78 7 \
        "VM_TOOLS"          "$VM_LABEL" "$VM_DEFAULT" \
        "AUDIO_NET"         "Son (PipeWire + icône) & Réseau (NetworkManager + applet)" ON \
        "DESKTOP_UTILS"     "Thunar, Flameshot (captures), Presse-papiers, PolicyKit, i3lock" ON \
        "VISUAL_ERGONOMICS" "Picom (compositor), Thème sombre GTK, Rofi moderne, Fastfetch" ON \
        "ADMIN_TOOLS"       "Boîte à outils Admin (btop, nmap, tcpdump, dnsutils, p7zip, zathura)" ON \
        "APP_STORE"         "Boutique graphique GNOME Software + support Flatpak/Flathub" OFF \
        "GRUB_FAST"         "Accélérer le démarrage (Délai menu GRUB réduit à 2 secondes)" ON \
        3>&1 1>&2 2>&3 </dev/tty) || exit 0

    BROWSERS=$(whiptail --title "Navigateurs Web (2/4)" \
        --checklist "Choisissez un ou plusieurs navigateurs (avec repli auto si lien brisé) :" 15 76 4 \
        "FIREFOX"  "Firefox ESR (Dépôt officiel Debian - très fiable)" OFF \
        "CHROMIUM" "Chromium (Dépôt officiel Debian)" OFF \
        "CHROME"   "Google Chrome (Paquet officiel .deb Google)" ON \
        "BRAVE"    "Brave Browser (Dépôt officiel Brave)" OFF \
        3>&1 1>&2 2>&3 </dev/tty) || exit 0

    FONT_CHOICE=$(whiptail --title "Police Nerd Font principale (3/4)" \
        --radiolist "Choisissez la police pour AwesomeWM, Alacritty et Rofi :" 16 76 4 \
        "JetBrainsMono" "JetBrainsMono Nerd Font (Recommandée : lisibilité optimale en VM)" ON \
        "FiraCode"      "FiraCode Nerd Font (Moderne avec ligatures de code)" OFF \
        "Hack"          "Hack Nerd Font (Ultra-sobre, très nette en 1080p)" OFF \
        "Meslo"         "MesloLGS Nerd Font (Classique terminaux Zsh/Powerlevel10k)" OFF \
        3>&1 1>&2 2>&3 </dev/tty) || exit 0

    DPI_CHOICE=$(whiptail --title "Mise à l'échelle de l'affichage (4/4)" \
        --radiolist "Choisissez le DPI X11 adapté à votre écran :" 15 74 4 \
        "96"  "96 DPI  - Standard 100% (Écran 1080p natif)" OFF \
        "115" "115 DPI - Confort 120% (Légèrement agrandi)" OFF \
        "135" "135 DPI - VM Haute Résolution 140% (Recommandé sur VMware)" ON \
        "160" "160 DPI - Écran 4K / HiDPI 165%" OFF \
        3>&1 1>&2 2>&3 </dev/tty) || exit 0

    SUMMARY="Utilisateur cible : $TARGET_USER\nHyperviseur       : $VIRT_TYPE\nModules           : $MODULES\nNavigateurs       : ${BROWSERS:-Aucun}\nPolice            : $FONT_CHOICE\nÉchelle DPI       : $DPI_CHOICE\n\nLancer l'installation maintenant ?"
    whiptail --title "Récapitulatif avant installation" --yesno "$SUMMARY" 16 74 </dev/tty || exit 0
fi

# Démarrage de la jauge de progression visuelle
start_gauge

# 6. Configuration système de base (Clavier FR + Sudo)
set_progress 5 "[1/7] Configuration du clavier français (AZERTY) et des privilèges..."
localectl set-keymap fr >>"$LOG_FILE" 2>&1 || true
localectl set-x11-keymap fr >>"$LOG_FILE" 2>&1 || true
safe_apt_install "Sudo et dossiers XDG" sudo xdg-user-dirs
usermod -aG sudo "$TARGET_USER" >>"$LOG_FILE" 2>&1 || true
su - "$TARGET_USER" -c "xdg-user-dirs-update" >>"$LOG_FILE" 2>&1 || true

# 7. Installation du socle AwesomeWM + Xorg + LightDM
set_progress 15 "[2/7] Installation de Xorg, AwesomeWM, LightDM, Alacritty et Rofi..."
safe_apt_install "Socle graphique AwesomeWM" \
    xorg awesome awesome-extra lightdm lightdm-gtk-greeter \
    rofi alacritty feh xclip numlockx unzip xz-utils fontconfig

if [ -f /etc/lightdm/lightdm.conf ]; then
    sed -i 's|^#greeter-setup-script=.*|greeter-setup-script=/usr/bin/numlockx on|' /etc/lightdm/lightdm.conf
fi

# 8. Outils invité VMware / VirtualBox / KVM
set_progress 35 "[3/7] Vérification et installation des outils d'intégration VM ($VIRT_TYPE)..."
if [[ "$MODULES" == *"VM_TOOLS"* ]]; then
    case "$VIRT_TYPE" in
        vmware)
            safe_apt_install "Outils VMware" open-vm-tools open-vm-tools-desktop xserver-xorg-video-vmware
            ;;
        oracle)
            safe_apt_install "Outils VirtualBox" virtualbox-guest-x11
            ;;
        kvm|qemu)
            safe_apt_install "Outils KVM/Spice" spice-vdagent xserver-xorg-video-qxl
            ;;
    esac
fi

# 9. Modules fonctionnels (Son, Réseau, Utilitaires, Ergonomie, Admin, AppStore)
set_progress 48 "[4/7] Installation des modules bureau, audio, réseau et outils..."

if [[ "$MODULES" == *"AUDIO_NET"* ]]; then
    safe_apt_install "Audio PipeWire & Applet Volume" pipewire-audio pavucontrol volumeicon-alsa alsa-utils
    safe_apt_install "NetworkManager & Applet Réseau" network-manager network-manager-gnome
fi

if [[ "$MODULES" == *"DESKTOP_UTILS"* ]]; then
    safe_apt_install "Explorateur Thunar & Archives" \
        thunar thunar-archive-plugin gvfs gvfs-backends file-roller
    safe_apt_install "Captures d'écran & Verrouillage" \
        flameshot i3lock
    install_first_available "Agent PolicyKit" lxpolkit lxqt-policykit mate-polkit
    install_first_available "Gestionnaire de presse-papiers" parcellite xfce4-clipman copyq
fi

if [[ "$MODULES" == *"VISUAL_ERGONOMICS"* ]]; then
    safe_apt_install "Compositor Picom, Thèmes sombres & Polices" \
        picom papirus-icon-theme gnome-themes-extra fonts-jetbrains-mono fonts-font-awesome
    install_first_available "Outil d'information système" fastfetch neofetch
fi

if [[ "$MODULES" == *"ADMIN_TOOLS"* ]]; then
    safe_apt_install "Boîte à outils Admin & Réseau" \
        btop htop net-tools dnsutils nmap tcpdump iperf3 p7zip-full ntfs-3g zathura viewnior
fi

if [[ "$MODULES" == *"APP_STORE"* ]]; then
    if safe_apt_install "GNOME Software & Flatpak" --no-install-recommends gnome-software gnome-software-plugin-flatpak flatpak; then
        flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >>"$LOG_FILE" 2>&1 || true
    fi
fi

# 10. Installation résiliente des navigateurs Web avec mécanisme de repli
set_progress 72 "[5/7] Installation du ou des navigateurs Web sélectionnés..."

install_chrome_resilient() {
    local url="https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"
    local deb="/tmp/google-chrome-stable.deb"
    log "Vérification du lien Google Chrome : $url"
    if curl -fsSLI "$url" >/dev/null 2>&1 && curl -fsSL "$url" -o "$deb" >>"$LOG_FILE" 2>&1; then
        if apt-get install -y "$deb" >>"$LOG_FILE" 2>&1; then
            rm -f "$deb"
            return 0
        fi
    fi
    rm -f "$deb"
    log "[ATTENTION] Échec de l'installation de Google Chrome."
    if [ "$AUTO_MODE" == false ]; then
        stop_gauge
        if whiptail --title "Lien Google Chrome indisponible" \
            --yesno "Le téléchargement ou l'installation de Google Chrome a échoué.\nVoulez-vous installer Chromium (dépôt Debian) à la place ?" 10 68 </dev/tty; then
            start_gauge
            set_progress 75 "[5/7] Installation de Chromium (repli)..."
            safe_apt_install "Chromium (Repli)" chromium
        else
            start_gauge
        fi
    fi
}

install_brave_resilient() {
    local key_url="https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg"
    local keyring="/usr/share/keyrings/brave-browser-archive-keyring.gpg"
    log "Vérification du dépôt Brave : $key_url"
    if curl -fsSL "$key_url" -o "$keyring" >>"$LOG_FILE" 2>&1; then
        echo "deb [signed-by=${keyring}] https://brave-browser-apt-release.s3.brave.com/ stable main" > /etc/apt/sources.list.d/brave-browser-release.list
        if apt-get update >>"$LOG_FILE" 2>&1 && apt-get install -y brave-browser >>"$LOG_FILE" 2>&1; then
            return 0
        fi
    fi
    rm -f /etc/apt/sources.list.d/brave-browser-release.list "$keyring"
    log "[ATTENTION] Échec de l'installation de Brave."
    if [ "$AUTO_MODE" == false ]; then
        stop_gauge
        if whiptail --title "Dépôt Brave indisponible" \
            --yesno "L'installation de Brave Browser a échoué.\nVoulez-vous installer Firefox ESR (dépôt Debian) à la place ?" 10 68 </dev/tty; then
            start_gauge
            set_progress 75 "[5/7] Installation de Firefox ESR (repli)..."
            safe_apt_install "Firefox ESR (Repli)" firefox-esr
        else
            start_gauge
        fi
    fi
}

[[ "$BROWSERS" == *"FIREFOX"* ]]  && safe_apt_install "Firefox ESR" firefox-esr
[[ "$BROWSERS" == *"CHROMIUM"* ]] && safe_apt_install "Chromium" chromium
[[ "$BROWSERS" == *"CHROME"* ]]   && install_chrome_resilient
[[ "$BROWSERS" == *"BRAVE"* ]]    && install_brave_resilient

# 11. Installation de la Nerd Font sélectionnée et déploiement des dotfiles
set_progress 85 "[6/7] Déploiement des configurations, police ($FONT_CHOICE) et scripts..."

FONTS_DEST="$TARGET_HOME/.local/share/fonts/$FONT_CHOICE"
mkdir -p "$FONTS_DEST"

case "$FONT_CHOICE" in
    JetBrainsMono) FONT_FAMILY="JetBrainsMono Nerd Font"; FONT_ARCHIVE="JetBrainsMono.tar.xz" ;;
    FiraCode)      FONT_FAMILY="FiraCode Nerd Font";      FONT_ARCHIVE="FiraCode.tar.xz" ;;
    Hack)          FONT_FAMILY="Hack Nerd Font";          FONT_ARCHIVE="Hack.tar.xz" ;;
    Meslo)         FONT_FAMILY="MesloLGS Nerd Font";      FONT_ARCHIVE="Meslo.tar.xz" ;;
    *)             FONT_FAMILY="JetBrainsMono Nerd Font"; FONT_ARCHIVE="JetBrainsMono.tar.xz" ;;
esac

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/${FONT_ARCHIVE}"
if curl -fsSLI "$FONT_URL" >/dev/null 2>&1 && curl -fsSL "$FONT_URL" -o "/tmp/${FONT_ARCHIVE}" >>"$LOG_FILE" 2>&1; then
    tar -xf "/tmp/${FONT_ARCHIVE}" -C "$FONTS_DEST" >>"$LOG_FILE" 2>&1 || true
    rm -f "/tmp/${FONT_ARCHIVE}"
    fc-cache -f "$TARGET_HOME/.local/share/fonts" >>"$LOG_FILE" 2>&1 || true
else
    log "[ATTENTION] Téléchargement Nerd Font échoué, utilisation de fonts-jetbrains-mono Debian."
    FONT_FAMILY="JetBrains Mono"
fi

if [ -d "$TARGET_HOME/.config/awesome" ]; then
    cp -r "$TARGET_HOME/.config/awesome" "$TARGET_HOME/.config/awesome.backup-$(date +%Y%m%d-%H%M%S)"
fi

LOCAL_REPO="$TARGET_HOME/.local/share/debian-awesome-setup"
mkdir -p "$LOCAL_REPO"
cp -rf "$SCRIPT_DIR/"* "$LOCAL_REPO/"

mkdir -p "$TARGET_HOME/.config/awesome" \
         "$TARGET_HOME/.config/alacritty" \
         "$TARGET_HOME/.config/rofi" \
         "$TARGET_HOME/.config/picom" \
         "$TARGET_HOME/.config/gtk-3.0" \
         "$TARGET_HOME/.local/bin" \
         "$TARGET_HOME/.local/share/applications" \
         "$TARGET_HOME/Images"

cp -f "$SCRIPT_DIR/configs/awesome/rc.lua" "$TARGET_HOME/.config/awesome/rc.lua"
cp -f "$SCRIPT_DIR/configs/awesome/theme.lua" "$TARGET_HOME/.config/awesome/theme.lua"
cp -f "$SCRIPT_DIR/configs/alacritty/alacritty.toml" "$TARGET_HOME/.config/alacritty/alacritty.toml"
cp -f "$SCRIPT_DIR/configs/rofi/config.rasi" "$TARGET_HOME/.config/rofi/config.rasi"
cp -f "$SCRIPT_DIR/configs/picom/picom.conf" "$TARGET_HOME/.config/picom/picom.conf"
cp -f "$SCRIPT_DIR/configs/wallpapers/space-default.png" "$TARGET_HOME/Images/space-default.png"

sed -i "s|^theme.font.*|theme.font          = \"${FONT_FAMILY} 10\"|" "$TARGET_HOME/.config/awesome/theme.lua"
sed -i "s|family = \".*\"|family = \"${FONT_FAMILY}\"|g" "$TARGET_HOME/.config/alacritty/alacritty.toml"
sed -i "s|font: \".*\";|font: \"${FONT_FAMILY} 11\";|" "$TARGET_HOME/.config/rofi/config.rasi"

echo "Xft.dpi: $DPI_CHOICE" > "$TARGET_HOME/.Xresources"
printf "#!/bin/sh\nfeh --no-fehbg --bg-fill '%s/Images/space-default.png'\n" "$TARGET_HOME" > "$TARGET_HOME/.fehbg"
chmod +x "$TARGET_HOME/.fehbg"

printf "[Settings]\ngtk-theme-name=Adwaita-dark\ngtk-icon-theme-name=Papirus-Dark\ngtk-application-prefer-dark-theme=1\n" > "$TARGET_HOME/.config/gtk-3.0/settings.ini"

cp -f "$SCRIPT_DIR/bin/"* "$TARGET_HOME/.local/bin/"
chmod +x "$TARGET_HOME/.local/bin/"*

cat << EOF > "$TARGET_HOME/.local/share/applications/awesome-tune.desktop"
[Desktop Entry]
Name=Réglages AwesomeWM (awesome-tune)
Comment=Configurer les polices, le DPI, le fond d'écran et l'apparence
Exec=alacritty --class awesome-tune -e $TARGET_HOME/.local/bin/awesome-tune
Icon=preferences-desktop-theme
Terminal=false
Type=Application
Categories=Settings;System;
EOF

if ! grep -q 'HOME/.local/bin' "$TARGET_HOME/.bashrc"; then
    cat << 'EOF' >> "$TARGET_HOME/.bashrc"

# Ajout des scripts locaux et affichage info système
export PATH="$HOME/.local/bin:$PATH"
if [[ $- == *i* ]]; then
    if command -v fastfetch >/dev/null 2>&1; then
        fastfetch
    elif command -v neofetch >/dev/null 2>&1; then
        neofetch
    fi
fi
EOF
fi

chown -R "$TARGET_USER:$TARGET_USER" "$TARGET_HOME"

# 12. Optimisation GRUB et bascule propre vers NetworkManager
set_progress 95 "[7/7] Finalisation système (GRUB & NetworkManager)..."

if [[ "$MODULES" == *"GRUB_FAST"* ]] && [ -f /etc/default/grub ]; then
    sed -i 's|^GRUB_TIMEOUT=.*|GRUB_TIMEOUT=2|' /etc/default/grub
    update-grub >>"$LOG_FILE" 2>&1 || true
fi

if [[ "$MODULES" == *"AUDIO_NET"* ]] && [ -f /etc/network/interfaces ]; then
    cp /etc/network/interfaces "/etc/network/interfaces.backup-$(date +%Y%m%d-%H%M%S)"
    sed -i '/^allow-hotplug /s/^/#/' /etc/network/interfaces
    sed -i '/^iface ens/s/^/#/' /etc/network/interfaces
    sed -i '/^iface eth/s/^/#/' /etc/network/interfaces
    sed -i '/^iface enp/s/^/#/' /etc/network/interfaces
    if [ -f /etc/NetworkManager/NetworkManager.conf ]; then
        sed -i 's|managed=false|managed=true|g' /etc/NetworkManager/NetworkManager.conf
    fi
    systemctl enable NetworkManager >>"$LOG_FILE" 2>&1 || true
fi

systemctl enable lightdm >>"$LOG_FILE" 2>&1 || true
set_progress 100 "Installation terminée !"
sleep 0.8
stop_gauge
log "=== Installation terminée avec succès ==="

# 13. Écran final et proposition de redémarrage
if [ "$AUTO_MODE" == false ]; then
    if whiptail --title "Installation terminée !" \
        --yesno "AwesomeWM et tous vos réglages sont installés pour '$TARGET_USER'.\n\nJournal complet : $LOG_FILE\n\nVoulez-vous redémarrer la machine maintenant pour démarrer sur votre nouveau bureau ?" 12 72 </dev/tty; then
        reboot
    else
        echo "Redémarrez manuellement avec 'sudo reboot' lorsque vous êtes prêt."
    fi
else
    echo "Installation terminée (--auto). Exécutez 'sudo reboot' pour démarrer l'interface graphique."
fi
