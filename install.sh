#!/usr/bin/env bash
# install.sh — Install Razer Blade Realtek speaker fix as a systemd service
#               that re-applies HDA verbs at boot and on audio-device hotplug.
#
# Repo layout this expects (all in the same directory as install.sh):
#   install.sh
#   laptop-speaker-fix.sh
#   hda-verbs.txt
#   99-razer-speaker-fix.rules
#
# Usage:  sudo bash install.sh           (install)
#         sudo bash install.sh --uninstall

set -euo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info() { echo -e "${GREEN}[+]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[x]${NC} $*" >&2; exit 1; }

INSTALL_DIR=/usr/local/share/razer-blade-audio-fix
SERVICE_PATH=/etc/systemd/system/razer-speaker-fix.service
UDEV_RULE_PATH=/etc/udev/rules.d/99-razer-speaker-fix.rules
SERVICE_NAME=razer-speaker-fix.service

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# ── Root check ──────────────────────────────────────────────────────────────
[[ $EUID -eq 0 ]] || err "Run with sudo: sudo bash $0"

# ── Uninstall path ──────────────────────────────────────────────────────────
if [[ "${1:-}" == "--uninstall" ]]; then
    info "Uninstalling..."
    systemctl disable --now "$SERVICE_NAME" 2>/dev/null || true
    rm -f "$SERVICE_PATH" "$UDEV_RULE_PATH"
    rm -rf "$INSTALL_DIR"
    systemctl daemon-reload
    udevadm control --reload-rules
    info "Uninstalled."
    exit 0
fi

# ── Validate source files exist ─────────────────────────────────────────────
for f in laptop-speaker-fix.sh hda-verbs.txt 99-razer-speaker-fix.rules; do
    [[ -f "$SCRIPT_DIR/$f" ]] || err "Missing $f next to install.sh"
done

# ── Install hda-verb (alsa-tools) if missing ────────────────────────────────
if ! command -v hda-verb >/dev/null 2>&1; then
    info "hda-verb not found — installing alsa-tools..."
    if command -v apt-get >/dev/null 2>&1; then
        apt-get update && apt-get install -y alsa-tools
    elif command -v dnf >/dev/null 2>&1; then
        dnf install -y alsa-tools
    elif command -v pacman >/dev/null 2>&1; then
        pacman -S --noconfirm alsa-tools
    else
        err "Could not detect package manager. Install 'alsa-tools' manually."
    fi
fi

# ── Copy scripts into /usr/local/share ──────────────────────────────────────
info "Installing files to $INSTALL_DIR"
install -d "$INSTALL_DIR"
install -m 755 "$SCRIPT_DIR/laptop-speaker-fix.sh" "$INSTALL_DIR/"
install -m 644 "$SCRIPT_DIR/hda-verbs.txt"         "$INSTALL_DIR/"

# ── Write systemd service (path-substituted) ────────────────────────────────
info "Writing $SERVICE_PATH"
cat > "$SERVICE_PATH" <<EOF
[Unit]
Description=Razer Blade Realtek speaker HDA verbs
After=sound.target systemd-udev-settle.service
Wants=sound.target

[Service]
Type=oneshot
WorkingDirectory=$INSTALL_DIR
ExecStart=/bin/bash $INSTALL_DIR/laptop-speaker-fix.sh
RemainAfterExit=no
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF
chmod 644 "$SERVICE_PATH"

# ── Install udev rule ───────────────────────────────────────────────────────
info "Writing $UDEV_RULE_PATH"
install -m 644 "$SCRIPT_DIR/99-razer-speaker-fix.rules" "$UDEV_RULE_PATH"

# ── Reload + enable ─────────────────────────────────────────────────────────
info "Reloading systemd and udev"
systemctl daemon-reload
systemctl enable "$SERVICE_NAME"
udevadm control --reload-rules

# ── Run it once now so user gets sound without rebooting ────────────────────
info "Running the fix now..."
if systemctl start "$SERVICE_NAME"; then
    info "Service started OK."
else
    warn "Service start returned non-zero — check: journalctl -u $SERVICE_NAME"
fi

echo ""
info "Done. The fix will re-run at boot and whenever a sound card is added."
echo "    Status:   systemctl status $SERVICE_NAME"
echo "    Logs:     journalctl -u $SERVICE_NAME -b"
echo "    Uninstall: sudo bash $0 --uninstall"
