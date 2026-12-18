#!/usr/bin/env bash
# HyprDuo login screen installer. Run with sudo from your own account:
#   sudo ./install.sh --try      install + start a test login screen on VT3 (your current login screen stays)
#   sudo ./install.sh --enable   make it your login screen (disables GDM; takes effect at next boot)
#   sudo ./install.sh --sync     refresh wallpaper, avatar and colours only
#   sudo ./install.sh --revert   go back to GDM
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)
SHARE=/usr/share/hyprduo-greeter
ASSETS=/var/lib/hyprduo-greeter
GREETD=/etc/greetd/config.toml

[ "$(id -u)" = 0 ] || { echo "Run with sudo." >&2; exit 1; }
U=${SUDO_USER:?run via sudo from your own account}
H=$(getent passwd "$U" | cut -d: -f6)

sync_assets() {
    install -d -m 755 "$ASSETS"
    local wall
    wall=$(cat "$H/.local/state/caelestia/wallpaper/path.txt" 2>/dev/null || true)
    if [ -f "$wall" ]; then
        # Downscale: the greeter blurs it anyway, and a smaller file loads faster at boot.
        if command -v magick >/dev/null; then magick "$wall" -resize '2880x1800^' -quality 90 "$ASSETS/wallpaper.jpg" && mv "$ASSETS/wallpaper.jpg" "$ASSETS/wallpaper"
        else cp "$wall" "$ASSETS/wallpaper"; fi
    fi
    if [ -f "$H/.face" ]; then
        if command -v magick >/dev/null; then magick "$H/.face" -resize '512x512^' -gravity north -extent 512x512 "png:$ASSETS/face"
        else cp "$H/.face" "$ASSETS/face"; fi
    fi
    [ -f "$H/.local/state/caelestia/scheme.json" ] && cp "$H/.local/state/caelestia/scheme.json" "$ASSETS/colours.json"
    cp "$HERE/../shell/assets/google-sans-flex/"GoogleSansFlex-VariableFont_*.ttf "$ASSETS/GoogleSansFlex.ttf"
    local name
    name=$(getent passwd "$U" | cut -d: -f5 | cut -d, -f1)
    printf '{"user":"%s","name":"%s","session":"Hyprland"}\n' "$U" "${name:-$U}" > "$ASSETS/user.json"
    chmod -R a+rX "$ASSETS"
    chmod 644 "$ASSETS"/*
    echo "Synced wallpaper, avatar and colours to $ASSETS"
}

install_files() {
    pacman -S --needed --noconfirm greetd
    install -d -m 755 "$SHARE"
    install -m 644 "$HERE/shell.qml" "$HERE/hyprland.lua" "$SHARE/"
    # Cursor theme lives in the home folder, which the greeter user cannot read.
    if [ -d "$H/.icons/Sweet-cursors" ] && [ ! -d /usr/share/icons/Sweet-cursors ]; then
        cp -r "$H/.icons/Sweet-cursors" /usr/share/icons/
    fi
    sync_assets
}

write_config() {   # $1 = vt
    install -d /etc/greetd
    [ -f "$GREETD" ] && [ ! -f "$GREETD.orig" ] && cp "$GREETD" "$GREETD.orig"
    cat > "$1" <<EOF
[terminal]
vt = $2

[default_session]
command = "env XDG_CACHE_HOME=/tmp/hyprduo-greeter XDG_STATE_HOME=/tmp/hyprduo-greeter XDG_DATA_HOME=/tmp/hyprduo-greeter start-hyprland -- --config $SHARE/hyprland.lua"
user = "greeter"
EOF
}

case "${1:-}" in
    --sync)
        sync_assets ;;
    --try)
        install_files
        write_config /run/hyprduo-greetd-try.toml 3
        # Run it as a system service, like the real greetd.service: started from a terminal it would sit
        # inside your login session, and logind then refuses the greeter its own seat session.
        systemctl stop hyprduo-greeter-try.service 2>/dev/null || true
        systemd-run --unit=hyprduo-greeter-try --collect greetd --config /run/hyprduo-greetd-try.toml
        echo "Test login screen started on VT3 (it switches there now). Back to your session: Ctrl+Alt+F2."
        echo "Logging in there starts a second session. Stop the test: sudo systemctl stop hyprduo-greeter-try"
        echo "Its log: journalctl -u hyprduo-greeter-try" ;;
    --enable)
        install_files
        write_config "$GREETD" 1
        systemctl disable gdm.service
        systemctl enable greetd.service
        echo "HyprDuo login screen enabled. It takes over at the next reboot."
        echo "If it ever fails: Ctrl+Alt+F3, log in, then: sudo $0 --revert" ;;
    --revert)
        systemctl disable greetd.service || true
        systemctl enable gdm.service
        echo "GDM is your login screen again from the next reboot." ;;
    *)
        sed -n '2,7p' "$0" | sed 's/^# \{0,1\}//'; exit 1 ;;
esac
