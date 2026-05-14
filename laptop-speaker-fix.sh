#!/usr/bin/env bash
# speaker-fix.sh — Auto-detect Realtek ALC codec hwC device and apply HDA verbs
# Usage: bash speaker-fix.sh
# Requires: hda-verb (sudo apt install alsa-tools)

set -uo pipefail

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info() { echo -e "${GREEN}[+]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[x]${NC} $*"; exit 1; }

# ── Locate the script's own directory so verbs file is found relative to it ──
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VERBS_FILE="$SCRIPT_DIR/hda-verbs.txt"

if [[ ! -f "$VERBS_FILE" ]]; then
    err "hda-verbs.txt not found next to this script at: $VERBS_FILE"
fi

# ── Check hda-verb is installed ──────────────────────────────────────────────
if ! command -v hda-verb &>/dev/null; then
    err "hda-verb not found. Install it with: sudo apt install alsa-tools"
fi

echo "========================================"
echo "  Razer Blade Speaker Fix"
echo "  $(date)"
echo "========================================"
echo ""

# ── Auto-detect the Realtek codec hwC device ────────────────────────────────
# Codec info lives in /proc/asound/cardX/codec#0
# hwC device is /dev/snd/hwCXD0 where X matches the card number
info "Scanning /proc/asound/card*/codec#0 for Realtek ALC codec..."

HW_DEV=""
for codec_file in /proc/asound/card*/codec#0; do
    [[ -f "$codec_file" ]] || continue
    if grep -qi "realtek\|ALC" "$codec_file" 2>/dev/null; then
        # Extract card number from path e.g. /proc/asound/card3/codec#0 -> 3
        card_num=$(echo "$codec_file" | grep -o 'card[0-9]*' | grep -o '[0-9]*')
        dev="/dev/snd/hwC${card_num}D0"
        if [[ -e "$dev" ]]; then
            chip=$(grep -i "^Codec:" "$codec_file" 2>/dev/null | head -1 | awk '{print $2,$3}')
            info "Found Realtek codec: $dev  ($chip)"
            HW_DEV="$dev"
            break
        fi
    fi
done

if [[ -z "$HW_DEV" ]]; then
    echo ""
    warn "Could not auto-detect Realtek codec. Available cards:"
    for codec_file in /proc/asound/card*/codec#0; do
        [[ -f "$codec_file" ]] || continue
        chip=$(grep -i "^Codec:" "$codec_file" 2>/dev/null | head -1 || echo "unknown")
        echo "  $codec_file  —  $chip"
    done
    err "Could not find Realtek device. Check output above."
fi

echo ""
info "Applying $(wc -l < "$VERBS_FILE") HDA verbs to $HW_DEV ..."

# ── Re-run the verbs file with the detected device ───────────────────────────
# Replace hardcoded /dev/snd/hwC1D0 with the detected device on-the-fly
ERRORS=0
while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    # Swap in the correct device path
    fixed_line="${line/\/dev\/snd\/hwC*D0/$HW_DEV}"
    # shellcheck disable=SC2086
    if ! $fixed_line 2>/dev/null; then
        (( ERRORS++ )) || true
    fi
done < "$VERBS_FILE"

echo ""
if [[ "$ERRORS" -eq 0 ]]; then
    info "All verbs applied successfully."
else
    warn "$ERRORS verb(s) returned errors (often harmless — codec ignores unsupported commands)."
fi

# ── Poke ALSA to re-read mixer state ────────────────────────────────────────
info "Refreshing ALSA mixer..."
amixer -c 3 sset Speaker 100% unmute 2>/dev/null && info "  Speaker -> 100% unmuted" || true
amixer -c 3 sset Master  100% unmute 2>/dev/null && info "  Master  -> 100% unmuted" || true

echo ""
echo "========================================"
info "Done. Test with: speaker-test -c 2 -t wav"
echo "========================================"
