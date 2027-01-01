#!/usr/bin/env bash
set -euo pipefail

GNOME_UUID="soundblaster-g6-output@netherg.io"
APP_ID="io.github.netherguy4.G6Output"
BIN_DIR="${HOME}/.local/bin"
DATA_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}"
SUPPORT_DIR="${DATA_HOME}/g6-output"
GNOME_DIR="${DATA_HOME}/gnome-shell/extensions/${GNOME_UUID}"
KDE_DIR="${DATA_HOME}/plasma/plasmoids/${APP_ID}"
COSMIC_ENTRY="${DATA_HOME}/applications/${APP_ID}.desktop"
COSMIC_ICON="${DATA_HOME}/icons/hicolor/scalable/apps/${APP_ID}.svg"
STATE_DIR="${XDG_STATE_HOME:-${HOME}/.local/state}/g6-output"
RULE_DEST="${UDEV_RULES_DIR:-/etc/udev/rules.d}/70-soundblaster-g6-output.rules"

usage() {
    cat <<'EOF_USAGE'
Usage: uninstall.sh [--widget gnome|kde|cosmic]...

Without options, removes the widgets, the g6-output command, its state and the
udev rule. With --widget, removes only that widget.
EOF_USAGE
}

log() {
    printf '[g6-output] %s\n' "$*"
}

fail() {
    log "$*" >&2
    exit 1
}

run_as_root() {
    if [[ ${EUID} -eq 0 ]]; then
        "$@"
    elif command -v sudo >/dev/null 2>&1; then
        sudo "$@"
    else
        fail "sudo is required to remove the udev rule"
    fi
}

remove_gnome() {
    [[ -d "${GNOME_DIR}" ]] || return 0
    log "Removing widget: gnome"
    if command -v gnome-extensions >/dev/null 2>&1; then
        gnome-extensions disable "${GNOME_UUID}" 2>/dev/null || true
    fi
    rm -rf "${GNOME_DIR}"
}

remove_kde() {
    [[ -d "${KDE_DIR}" ]] || return 0
    log "Removing widget: kde"
    if command -v kpackagetool6 >/dev/null 2>&1; then
        kpackagetool6 --type Plasma/Applet --remove "${APP_ID}" >/dev/null 2>&1 || true
    fi
    rm -rf "${KDE_DIR}"
}

remove_cosmic() {
    [[ -e "${COSMIC_ENTRY}" || -e "${BIN_DIR}/g6-output-cosmic" ]] || return 0
    log "Removing widget: cosmic"
    rm -f "${COSMIC_ENTRY}" "${COSMIC_ICON}" \
        "${BIN_DIR}/g6-output-cosmic" "${BIN_DIR}/.g6-output-cosmic.new"
}

WIDGETS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --widget)
            [[ $# -ge 2 ]] || fail "--widget needs a value: gnome, kde or cosmic"
            WIDGETS+=("$2")
            shift 2
            ;;
        --widget=*)
            WIDGETS+=("${1#*=}")
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            usage >&2
            fail "Unknown option: $1"
            ;;
    esac
done

if [[ ${#WIDGETS[@]} -gt 0 ]]; then
    for WIDGET in "${WIDGETS[@]}"; do
        case "${WIDGET}" in
            gnome | kde | cosmic) ;;
            *) fail "Unknown widget '${WIDGET}'; expected gnome, kde or cosmic" ;;
        esac
    done
    for WIDGET in "${WIDGETS[@]}"; do
        "remove_${WIDGET}"
    done
    log "The g6-output command and the udev rule are still installed"
    exit 0
fi

remove_gnome
remove_kde
remove_cosmic

log "Removing CLI and state"
rm -f "${BIN_DIR}/g6-output"
# Leftover from an install.sh interrupted between install and rename.
rm -f "${BIN_DIR}/.g6-output.new"
rm -rf "${STATE_DIR}"

if [[ -e "${RULE_DEST}" ]]; then
    log "Removing udev rule"
    run_as_root rm -f "${RULE_DEST}"
    run_as_root udevadm control --reload-rules
    run_as_root udevadm trigger --subsystem-match=hidraw || true
fi

rm -rf "${SUPPORT_DIR}"

cat <<'EOF_MESSAGE'

Removed successfully.
Log out and back in if the panel icon remains visible.
EOF_MESSAGE
