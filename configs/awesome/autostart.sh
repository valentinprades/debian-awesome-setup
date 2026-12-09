#!/usr/bin/env bash
# Script d'autostart d'AwesomeWM (pilotable depuis awesome-tune)

ENABLE_PICOM=true
ENABLE_NM_APPLET=true
ENABLE_VOLUMEICON=true
ENABLE_CLIPBOARD=true

xrdb -merge ~/.Xresources
[ -x ~/.fehbg ] && ~/.fehbg
numlockx on

if [ "$ENABLE_PICOM" = true ]; then
    pgrep -x picom >/dev/null || picom -b --config ~/.config/picom/picom.conf
fi

if [ "$ENABLE_NM_APPLET" = true ]; then
    pgrep -x nm-applet >/dev/null || nm-applet &
fi

if [ "$ENABLE_VOLUMEICON" = true ]; then
    pgrep -x volumeicon >/dev/null || volumeicon &
fi

# Agent PolicyKit (compatibilité Debian 12 & Debian 13 Trixie)
if command -v lxpolkit >/dev/null 2>&1; then
    pgrep -x lxpolkit >/dev/null || lxpolkit &
elif command -v lxqt-policykit >/dev/null 2>&1; then
    pgrep -f lxqt-policykit >/dev/null || lxqt-policykit &
elif [ -x /usr/lib/mate-polkit/polkit-mate-authentication-agent-1 ]; then
    pgrep -f polkit-mate >/dev/null || /usr/lib/mate-polkit/polkit-mate-authentication-agent-1 &
fi

# Gestionnaire de presse-papiers (compatibilité Debian 12 & Debian 13 Trixie)
if [ "$ENABLE_CLIPBOARD" = true ]; then
    if command -v parcellite >/dev/null 2>&1; then
        pgrep -x parcellite >/dev/null || parcellite &
    elif command -v xfce4-clipman >/dev/null 2>&1; then
        pgrep -x xfce4-clipman >/dev/null || xfce4-clipman &
    elif command -v copyq >/dev/null 2>&1; then
        pgrep -x copyq >/dev/null || copyq &
    fi
fi

# Agents invités VM
command -v vmware-user-suid-wrapper >/dev/null 2>&1 && vmware-user-suid-wrapper &
command -v VBoxClient-all >/dev/null 2>&1 && VBoxClient-all &
command -v spice-vdagent >/dev/null 2>&1 && spice-vdagent &

# Désactiver la mise en veille écran X11 en machine virtuelle
if [ "$(systemd-detect-virt 2>/dev/null || echo none)" != "none" ]; then
    xset s off -dpms
fi
