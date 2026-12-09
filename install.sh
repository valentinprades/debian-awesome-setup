#!/usr/bin/env bash
# ==============================================================================
# Script d'installation automatisé et résilient d'AwesomeWM v2.1 sur Debian 12/13
# Modes : interactif (Whiptail), one-liner, --auto, --dry-run, --update
# Progression : tableau de bord ANSI/ASCII natif (zéro risque de SIGPIPE/freeze)
# ==============================================================================

set -u

REPO_URL="https://github.com/valentinprades/debian-awesome-setup.git"
LOG_FILE="/var/log/awesome-install.log"
AUTO_MODE=false
DRY_RUN=false
UPDATE_ONLY=false

for arg in "$@"; do
    case "$arg" in
        --auto)    AUTO_MODE=true ;;
        --dry-run) DRY_RUN=true ;;
        --update)  UPDATE_ONLY=true ;;
    esac
done

# 1. Vérification des droits root / sudo (compatible exécution locale ET one-liner bash -c)
if [ "$EUID" -ne 0 ]; then
    if ! command -v sudo >/dev/null 2>&1; then
        echo "[ERREUR] Ce script doit être exécuté en tant que root (su -) ou avec sudo installé."
        exit 1
    fi
    if [ -f "$0" ]; then
        echo "[INFO] Élévation des privilèges via sudo..."
        exec sudo bash "$0" "$@"
    else
        echo "[INFO] Mode one-liner détecté : téléchargement et exécution via sudo..."
        TMP_BOOT="/tmp/awesome-bootstrap-$$.sh"
        if curl -fsSL "https://raw.githubusercontent.com/valentinprades/debian-awesome-setup/main/install.sh" -o "$TMP_BOOT"; then
            chmod +x "$TMP_BOOT"
            sudo bash "$TMP_BOOT" "$@"
            EXIT_CODE=$?
            rm -f "$TMP_BOOT"
            exit $EXIT_CODE
        else
            echo "[ERREUR] Impossible de télécharger install.sh depuis GitHub."
            exit 1
        fi
    fi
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

log "=== Démarrage v2.1 (AUTO=$AUTO_MODE, DRY_RUN=$DRY_RUN, UPDATE=$UPDATE_ONLY) pour $TARGET_USER ==="

# 2. Vérification de la connexion Internet et installation de whiptail / git / curl
if ! ping -c 1 -W 3 deb.debian.org >/dev/null 2>&1 && ! curl -fsSLI https://deb.debian.org >/dev/null 2>&1; then
    echo "[ERREUR] Aucune connexion Internet détectée. Vérifiez la carte réseau de la machine."
    exit 1
fi

if [ "$DRY_RUN" == false ]; then
    export DEBIAN_FRONTEND=noninteractive
    echo "[INFO] Mise à jour des dépôts et vérification des prérequis (whiptail, curl, git)..."
    apt-get update -qq >>"$LOG_FILE" 2>&1
    apt-get install -y -qq whiptail curl git ca-certificates >>"$LOG_FILE" 2>&1
fi

# 3. Détection du mode d'exécution (Local vs One-liner)
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ ! -f "$SCRIPT_DIR/configs/awesome/rc.lua" ]; then
    log "Exécution hors dépôt local : clonage dans /tmp/debian-awesome-setup..."
    rm -rf /tmp/debian-awesome-setup
    if ! git clone --depth 1 "$REPO_URL" /tmp/debian-awesome-setup >>"$LOG_FILE" 2>&1; then
        echo "[ERREUR] Impossible de cloner le dépôt $REPO_URL"
        exit 1
    fi
    SCRIPT_DIR="/tmp/debian-awesome-setup"
fi

# Mode --update : met à jour uniquement les scripts bin/ et configs/ existants
if [ "$UPDATE_ONLY" == true ]; then
    echo ">>> Mise à jour des binaires et configurations pour $TARGET_USER..."
    mkdir -p "$TARGET_HOME/.local/bin" "$TARGET_HOME/.local/share/debian-awesome-setup"
    cp -rf "$SCRIPT_DIR/"* "$TARGET_HOME/.local/share/debian-awesome-setup/"
    cp -f "$SCRIPT_DIR/bin/"* "$TARGET_HOME/.local/bin/"
    chmod +x "$TARGET_HOME/.local/bin/"*
    if whiptail --title "Mise à jour des configurations" --yesno "Voulez-vous aussi remplacer ~/.config/awesome par les nouveaux fichiers (rc.lua, theme.lua, autostart.sh) ?\n(Une sauvegarde automatique sera créée)." 10 68 </dev/tty; then
        cp -r "$TARGET_HOME/.config/awesome" "$TARGET_HOME/.config/awesome.backup-$(date +%Y%m%d-%H%M%S)" 2>/dev/null || true
        mkdir -p "$TARGET_HOME/.config/awesome"
        cp -f "$SCRIPT_DIR/configs/awesome/"* "$TARGET_HOME/.config/awesome/"
        chmod +x "$TARGET_HOME/.config/awesome/autostart.sh"
    fi
    chown -R "$TARGET_USER:$TARGET_USER" "$TARGET_HOME"
    echo ">>> Mise à jour terminée ! Rechargez AwesomeWM avec Win + Ctrl + R."
    exit 0
fi

# ==============================================================================
# Tableau de bord de progression natif ANSI/ASCII (100% immune aux blocages TTY)
# ==============================================================================
CURRENT_PCT=0
CURRENT_STEP="Initialisation..."
UI_INITIALIZED=false

draw_progress() {
    CURRENT_PCT="$1"
    CURRENT_STEP="$2"
    local detail="${3:-}"
    log ">>> [${CURRENT_PCT}%] ${CURRENT_STEP} ${detail}"

    if [ "$AUTO_MODE" == true ] || [ "$DRY_RUN" == true ]; then
        echo ">>> [${CURRENT_PCT}%] ${CURRENT_STEP} ${detail}"
        return
    fi

    if [ "$UI_INITIALIZED" == false ]; then
        clear
        UI_INITIALIZED=true
    fi

    # Construction de la barre visuelle [████████░░░░░░░░]
    local width=44
    local filled=$(( CURRENT_PCT * width / 100 ))
    local empty=$(( width - filled ))
    local bar_fill=""
    local bar_empty=""
    for ((i=0; i<filled; i++)); do bar_fill="${bar_fill}#"; done
    for ((i=0; i<empty; i++)); do bar_empty="${bar_empty}-"; done

    # Repositionnement en haut de l'écran sans scintillement
    printf "\033[H"
    printf "\033[1;34m================================================================================\033[0m\n"
    printf "\033[1;37m  INSTALLATION D'AWESOMEWM v2.1 SUR DEBIAN (Utilisateur : %s)\033[0m\n" "$TARGET_USER"
    printf "\033[1;34m================================================================================\033[0m\n\n"
    printf "  Progression : [\033[1;32m%s\033[0;37m%s\033[0m] \033[1;33m%3d%%\033[0m\n\n" "$bar_fill" "$bar_empty" "$CURRENT_PCT"
    printf "  Étape       : \033[1;36m%-62s\033[0m\n" "${CURRENT_STEP:0:62}"
    printf "  Activité    : \033[0;37m%-62s\033[0m\n\n" "${detail:0:62}"
    printf "\033[0;90m  Journal détaillé en direct : %s\033[0m\n" "$LOG_FILE"
    printf "\033[1;34m--------------------------------------------------------------------------------\033[0m\n"
}

safe_apt_install() {
    local desc="$1"
    shift
    local pkgs=("$@")
    [ "$DRY_RUN" == true ] && { log "[DRY-RUN] apt-get install -y ${pkgs[*]}"; return 0; }
    log "Installation APT ($desc) : ${pkgs[*]}"

    while true; do
        draw_progress "$CURRENT_PCT" "$CURRENT_STEP" "$desc..."
        apt-get install -y "${pkgs[@]}" >>"$LOG_FILE" 2>&1 &
        local apt_pid=$!

        while kill -0 "$apt_pid" 2>/dev/null; do
            local last_line
            last_line=$(grep -E '^(Réception de|Dépaquetage de|Paramétrage de|Traitement des)' "$LOG_FILE" 2>/dev/null | tail -n 1)
            [ -n "$last_line" ] && draw_progress "$CURRENT_PCT" "$CURRENT_STEP" "$last_line"
            sleep 0.6
        done

        if wait "$apt_pid"; then
            return 0
        else
            log "[ATTENTION] Échec APT pour : ${pkgs[*]}"
            [ "$AUTO_MODE" == true ] && return 1
            UI_INITIALIZED=false
            if whiptail --title "Erreur d'installation" \
                --yesno "L'installation de '$desc' (${pkgs[*]}) a échoué.\nVoulez-vous RÉESSAYER ? (Non = Ignorer et continuer)" 10 65 </dev/tty; then
                draw_progress "$CURRENT_PCT" "$CURRENT_STEP" "Mise à jour des dépôts APT..."
                apt-get update >>"$LOG_FILE" 2>&1
            else
                log "Étape ignorée par l'utilisateur : $desc"
                return 1
            fi
        fi
    done
}

install_first_available() {
    local desc="$1"
    shift
    [ "$DRY_RUN" == true ] && { log "[DRY-RUN] install_first_available ($desc) : $*"; return 0; }
    for pkg in "$@"; do
        if apt-cache show "$pkg" >/dev/null 2>&1; then
            log "Sélection du paquet disponible pour $desc : $pkg"
            draw_progress "$CURRENT_PCT" "$CURRENT_STEP" "$desc ($pkg)"
            apt-get install -y "$pkg" >>"$LOG_FILE" 2>&1 && return 0
        fi
    done
    log "[ATTENTION] Aucun paquet disponible trouvé pour $desc parmi : $*"
    return 1
}

# 4. Détection matérielle (Hyperviseur + Batterie portable)
VIRT_TYPE=$(systemd-detect-virt 2>/dev/null || echo "none")
VM_DEFAULT="OFF"
VM_LABEL="Outils invité machine virtuelle (Aucun hyperviseur détecté)"
case "$VIRT_TYPE" in
    vmware)   VM_DEFAULT="ON"; VM_LABEL="Outils VMware (open-vm-tools-desktop - VMware détecté)" ;;
    oracle)   VM_DEFAULT="ON"; VM_LABEL="Outils VirtualBox (virtualbox-guest-x11 - VirtualBox détecté)" ;;
    kvm|qemu) VM_DEFAULT="ON"; VM_LABEL="Outils KVM / Proxmox (spice-vdagent - KVM détecté)" ;;
esac

HAS_BATTERY=false
ls /sys/class/power_supply/BAT* >/dev/null 2>&1 && HAS_BATTERY=true

# 5. Sélection des options (Whiptail ou Valeurs par défaut si --auto)
if [ "$AUTO_MODE" == true ]; then
    MODULES='"VM_TOOLS" "AUDIO_NET" "DESKTOP_UTILS" "VISUAL_ERGONOMICS" "ADMIN_TOOLS" "GRUB_FAST"'
    BROWSERS='"CHROME"'
    FONT_CHOICE="JetBrainsMono"
    DPI_CHOICE="135"
else
    MODULES=$(whiptail --title "Installation AwesomeWM v2.1 sur Debian (1/4)" \
        --checklist "Sélectionnez les modules à installer (Espace = cocher/décocher) :" 19 78 7 \
        "VM_TOOLS"          "$VM_LABEL" "$VM_DEFAULT" \
        "AUDIO_NET"         "Son (PipeWire + icône) & Réseau (NetworkManager + applet)" ON \
        "DESKTOP_UTILS"     "Thunar, Flameshot, Presse-papiers, PolicyKit, i3lock, ARandR" ON \
        "VISUAL_ERGONOMICS" "Picom, Thème sombre GTK & LightDM, Rofi, Fastfetch, Starship" ON \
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

    SUMMARY="Mode simulation   : $DRY_RUN\nUtilisateur cible : $TARGET_USER\nHyperviseur       : $VIRT_TYPE (Batterie: $HAS_BATTERY)\nModules           : $MODULES\nNavigateurs       : ${BROWSERS:-Aucun}\nPolice            : $FONT_CHOICE\nÉchelle DPI       : $DPI_CHOICE\n\nLancer l'installation maintenant ?"
    whiptail --title "Récapitulatif avant installation" --yesno "$SUMMARY" 17 74 </dev/tty || exit 0
fi

# 6. Configuration système de base (Clavier FR + Sudo)
draw_progress 5 "[1/7] Configuration du clavier français (AZERTY) et des privilèges..."
if [ "$DRY_RUN" == false ]; then
    localectl set-keymap fr >>"$LOG_FILE" 2>&1 || true
    localectl set-x11-keymap fr >>"$LOG_FILE" 2>&1 || true
    safe_apt_install "Sudo et dossiers XDG" sudo xdg-user-dirs
    usermod -aG sudo "$TARGET_USER" >>"$LOG_FILE" 2>&1 || true
    su - "$TARGET_USER" -c "xdg-user-dirs-update" >>"$LOG_FILE" 2>&1 || true
fi

# 7. Installation du socle AwesomeWM + Xorg + LightDM
draw_progress 14 "[2/7] Installation du serveur graphique Xorg..."
safe_apt_install "Serveur graphique Xorg" xorg
draw_progress 24 "[2/7] Installation d'AwesomeWM, LightDM, Alacritty et Rofi..."
safe_apt_install "Environnement AwesomeWM & Outils" \
    awesome awesome-extra lightdm lightdm-gtk-greeter \
    rofi alacritty feh xclip numlockx unzip xz-utils fontconfig

# 8. Outils invité VMware / VirtualBox / KVM + Luminosité si portable
draw_progress 35 "[3/7] Vérification matérielle ($VIRT_TYPE / Batterie: $HAS_BATTERY)..."
if [[ "$MODULES" == *"VM_TOOLS"* ]]; then
    case "$VIRT_TYPE" in
        vmware)   safe_apt_install "Outils VMware" open-vm-tools open-vm-tools-desktop xserver-xorg-video-vmware ;;
        oracle)   safe_apt_install "Outils VirtualBox" virtualbox-guest-x11 ;;
        kvm|qemu) safe_apt_install "Outils KVM/Spice" spice-vdagent xserver-xorg-video-qxl ;;
    esac
fi
if [ "$HAS_BATTERY" == true ]; then
    safe_apt_install "Gestion luminosité portable" brightnessctl
fi

# 9. Modules fonctionnels
draw_progress 46 "[4/7] Installation des modules audio et réseau..."
if [[ "$MODULES" == *"AUDIO_NET"* ]]; then
    safe_apt_install "Audio PipeWire & Applet Volume" pipewire-audio pavucontrol volumeicon-alsa alsa-utils
    safe_apt_install "NetworkManager & Applet Réseau" network-manager network-manager-gnome
fi

draw_progress 55 "[4/7] Installation des utilitaires de bureau..."
if [[ "$MODULES" == *"DESKTOP_UTILS"* ]]; then
    safe_apt_install "Explorateur Thunar, Archives & Écrans" \
        thunar thunar-archive-plugin gvfs gvfs-backends file-roller arandr
    safe_apt_install "Captures d'écran & Verrouillage" \
        flameshot i3lock
    install_first_available "Agent PolicyKit" lxpolkit lxqt-policykit mate-polkit
    install_first_available "Gestionnaire de presse-papiers" parcellite xfce4-clipman copyq
fi

draw_progress 62 "[4/7] Installation de Picom, thèmes sombres et outils CLI..."
if [[ "$MODULES" == *"VISUAL_ERGONOMICS"* ]]; then
    safe_apt_install "Compositor Picom, Thèmes sombres & Polices" \
        picom papirus-icon-theme gnome-themes-extra fonts-jetbrains-mono fonts-font-awesome
    install_first_available "Outil d'information système" fastfetch neofetch
    install_first_available "Prompt Shell moderne (Starship)" starship
fi

if [[ "$MODULES" == *"ADMIN_TOOLS"* ]]; then
    draw_progress 67 "[4/7] Installation de la boîte à outils Admin & Réseau..."
    safe_apt_install "Boîte à outils Admin & Réseau" \
        btop htop net-tools dnsutils nmap tcpdump iperf3 p7zip-full ntfs-3g zathura viewnior
fi

if [[ "$MODULES" == *"APP_STORE"* ]]; then
    draw_progress 70 "[4/7] Installation de GNOME Software & Flatpak..."
    if safe_apt_install "GNOME Software & Flatpak" --no-install-recommends gnome-software gnome-software-plugin-flatpak flatpak; then
        [ "$DRY_RUN" == false ] && flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo >>"$LOG_FILE" 2>&1 || true
    fi
fi

# 10. Installation résiliente des navigateurs Web
draw_progress 74 "[5/7] Installation du ou des navigateurs Web sélectionnés..."

install_chrome_resilient() {
    [ "$DRY_RUN" == true ] && return 0
    local url="https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb"
    local deb="/tmp/google-chrome-stable.deb"
    draw_progress 76 "[5/7] Téléchargement de Google Chrome..."
    if curl -fsSLI "$url" >/dev/null 2>&1 && curl -fsSL "$url" -o "$deb" >>"$LOG_FILE" 2>&1; then
        draw_progress 80 "[5/7] Installation du paquet Google Chrome..."
        if apt-get install -y "$deb" >>"$LOG_FILE" 2>&1; then
            rm -f "$deb"
            return 0
        fi
    fi
    rm -f "$deb"
    if [ "$AUTO_MODE" == false ]; then
        UI_INITIALIZED=false
        if whiptail --title "Lien Google Chrome indisponible" \
            --yesno "L'installation de Google Chrome a échoué.\nInstaller Chromium (dépôt Debian) à la place ?" 10 68 </dev/tty; then
            safe_apt_install "Chromium (Repli)" chromium
        fi
    fi
}

install_brave_resilient() {
    [ "$DRY_RUN" == true ] && return 0
    local key_url="https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg"
    local keyring="/usr/share/keyrings/brave-browser-archive-keyring.gpg"
    draw_progress 76 "[5/7] Ajout du dépôt Brave Browser..."
    if curl -fsSL "$key_url" -o "$keyring" >>"$LOG_FILE" 2>&1; then
        echo "deb [signed-by=${keyring}] https://brave-browser-apt-release.s3.brave.com/ stable main" > /etc/apt/sources.list.d/brave-browser-release.list
        if apt-get update >>"$LOG_FILE" 2>&1 && apt-get install -y brave-browser >>"$LOG_FILE" 2>&1; then
            return 0
        fi
    fi
    rm -f /etc/apt/sources.list.d/brave-browser-release.list "$keyring"
    if [ "$AUTO_MODE" == false ]; then
        UI_INITIALIZED=false
        if whiptail --title "Dépôt Brave indisponible" \
            --yesno "L'installation de Brave Browser a échoué.\nInstaller Firefox ESR (dépôt Debian) à la place ?" 10 68 </dev/tty; then
            safe_apt_install "Firefox ESR (Repli)" firefox-esr
        fi
    fi
}

[[ "$BROWSERS" == *"FIREFOX"* ]]  && safe_apt_install "Firefox ESR" firefox-esr
[[ "$BROWSERS" == *"CHROMIUM"* ]] && safe_apt_install "Chromium" chromium
[[ "$BROWSERS" == *"CHROME"* ]]   && install_chrome_resilient
[[ "$BROWSERS" == *"BRAVE"* ]]    && install_brave_resilient

# 11. Déploiement des dotfiles, polices et habillage LightDM
draw_progress 85 "[6/7] Téléchargement de la police ($FONT_CHOICE)..."

if [ "$DRY_RUN" == false ]; then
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
        find "$FONTS_DEST" -type f ! \( -iname "*.ttf" -o -iname "*.otf" \) -delete 2>/dev/null || true
        rm -f "/tmp/${FONT_ARCHIVE}"
        fc-cache -f "$TARGET_HOME/.local/share/fonts" >>"$LOG_FILE" 2>&1 || true
    else
        FONT_FAMILY="JetBrains Mono"
    fi

    draw_progress 91 "[6/7] Déploiement des configurations et habillage LightDM..."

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
    cp -f "$SCRIPT_DIR/configs/awesome/autostart.sh" "$TARGET_HOME/.config/awesome/autostart.sh"
    chmod +x "$TARGET_HOME/.config/awesome/autostart.sh"
    cp -f "$SCRIPT_DIR/configs/alacritty/alacritty.toml" "$TARGET_HOME/.config/alacritty/alacritty.toml"
    cp -f "$SCRIPT_DIR/configs/rofi/config.rasi" "$TARGET_HOME/.config/rofi/config.rasi"
    cp -f "$SCRIPT_DIR/configs/picom/picom.conf" "$TARGET_HOME/.config/picom/picom.conf"
    cp -f "$SCRIPT_DIR/configs/starship/starship.toml" "$TARGET_HOME/.config/starship.toml"
    cp -f "$SCRIPT_DIR/configs/wallpapers/space-default.png" "$TARGET_HOME/Images/space-default.png"

    # Habillage cohérent de l'écran de connexion LightDM
    mkdir -p /usr/share/backgrounds/debian-awesome
    cp -f "$SCRIPT_DIR/configs/wallpapers/space-default.png" /usr/share/backgrounds/debian-awesome/space-default.png
    if [ -f /etc/lightdm/lightdm-gtk-greeter.conf ]; then
        cp /etc/lightdm/lightdm-gtk-greeter.conf /etc/lightdm/lightdm-gtk-greeter.conf.bak
        cat << 'EOF' > /etc/lightdm/lightdm-gtk-greeter.conf
[greeter]
background=/usr/share/backgrounds/debian-awesome/space-default.png
theme-name=Adwaita-dark
icon-theme-name=Papirus-Dark
font-name=Sans 11
indicators=~host;~spacer;~clock;~spacer;~session;~a11y;~power
EOF
    fi
    if [ -f /etc/lightdm/lightdm.conf ]; then
        sed -i 's|^#greeter-setup-script=.*|greeter-setup-script=/usr/bin/numlockx on|' /etc/lightdm/lightdm.conf
    fi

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
Comment=Thèmes, polices, DPI, fond d'écran et services au démarrage
Exec=alacritty --class awesome-tune -e $TARGET_HOME/.local/bin/awesome-tune
Icon=preferences-desktop-theme
Terminal=false
Type=Application
Categories=Settings;System;
EOF

    if ! grep -q 'HOME/.local/bin' "$TARGET_HOME/.bashrc"; then
        cat << 'EOF' >> "$TARGET_HOME/.bashrc"

# Ajout des scripts locaux, prompt Starship et info système
export PATH="$HOME/.local/bin:$PATH"
if [[ $- == *i* ]]; then
    command -v starship >/dev/null 2>&1 && eval "$(starship init bash)"
    if command -v fastfetch >/dev/null 2>&1; then
        fastfetch
    elif command -v neofetch >/dev/null 2>&1; then
        neofetch
    fi
fi
EOF
    fi

    chown -R "$TARGET_USER:$TARGET_USER" "$TARGET_HOME"
fi

# 12. Optimisation GRUB, bascule NetworkManager complète et nettoyage cache APT
draw_progress 96 "[7/7] Finalisation système (GRUB, NetworkManager & nettoyage)..."

if [ "$DRY_RUN" == false ]; then
    if [[ "$MODULES" == *"GRUB_FAST"* ]] && [ -f /etc/default/grub ]; then
        sed -i 's|^GRUB_TIMEOUT=.*|GRUB_TIMEOUT=2|' /etc/default/grub
        update-grub >>"$LOG_FILE" 2>&1 || true
    fi

    if [[ "$MODULES" == *"AUDIO_NET"* ]] && [ -f /etc/network/interfaces ]; then
        cp /etc/network/interfaces "/etc/network/interfaces.backup-$(date +%Y%m%d-%H%M%S)"
        # Ne conserve que l'interface loopback lo afin que NetworkManager gère toutes les cartes réseau
        cat << 'EOF' > /etc/network/interfaces
# Fichier nettoyé par debian-awesome-setup pour déléguer la gestion à NetworkManager
source /etc/network/interfaces.d/*

auto lo
iface lo inet loopback
EOF
        if [ -f /etc/NetworkManager/NetworkManager.conf ]; then
            sed -i 's|managed=false|managed=true|g' /etc/NetworkManager/NetworkManager.conf
        fi
        systemctl enable NetworkManager >>"$LOG_FILE" 2>&1 || true
    fi

    systemctl enable lightdm >>"$LOG_FILE" 2>&1 || true
    apt-get clean >>"$LOG_FILE" 2>&1 || true
    rm -rf /tmp/debian-awesome-setup
fi

draw_progress 100 "Installation terminée !"
sleep 0.8
log "=== Installation v2.1 terminée avec succès ==="

# 13. Écran final
if [ "$DRY_RUN" == true ]; then
    echo ""
    echo ">>> [DRY-RUN] Simulation terminée. Aucune modification n'a été écrite sur le système."
elif [ "$AUTO_MODE" == false ]; then
    if whiptail --title "Installation terminée !" \
        --yesno "AwesomeWM v2.1 et tous vos réglages sont installés pour '$TARGET_USER'.\n\nJournal complet : $LOG_FILE\n\nVoulez-vous redémarrer la machine maintenant pour démarrer sur votre nouveau bureau ?" 12 72 </dev/tty; then
        reboot
    else
        echo "Redémarrez manuellement avec 'sudo reboot' lorsque vous êtes prêt."
    fi
else
    echo "Installation terminée (--auto). Exécutez 'sudo reboot' pour démarrer l'interface graphique."
fi
