#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
GNOME_UUID="soundblaster-g6-output@netherg.io"
APP_ID="io.github.netherguy4.G6Output"
BIN_DIR="${HOME}/.local/bin"
DATA_HOME="${XDG_DATA_HOME:-${HOME}/.local/share}"
SUPPORT_DIR="${DATA_HOME}/g6-output"
GNOME_DIR="${DATA_HOME}/gnome-shell/extensions/${GNOME_UUID}"
KDE_DIR="${DATA_HOME}/plasma/plasmoids/${APP_ID}"
COSMIC_ENTRY="${DATA_HOME}/applications/${APP_ID}.desktop"
COSMIC_ICON="${DATA_HOME}/icons/hicolor/scalable/apps/${APP_ID}.svg"
RULE_SOURCE="${ROOT_DIR}/packaging/70-soundblaster-g6-output.rules"
RULE_DEST="${UDEV_RULES_DIR:-/etc/udev/rules.d}/70-soundblaster-g6-output.rules"

usage() {
    cat <<'EOF_USAGE'
Usage: ./install.sh [--widget gnome|kde|cosmic|none]...

Installs the g6-output command, the udev rule and a panel widget.
Without --widget, the widget is chosen from XDG_CURRENT_DESKTOP.
Widgets that are already installed are updated as well.

  --widget NAME   install this widget; repeat the option for several desktops
  --widget none   install no new widget
  -h, --help      show this help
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
        fail "sudo is required to install the udev rule"
    fi
}

find_binary() {
    if [[ -x "${ROOT_DIR}/bin/g6-output" ]]; then
        printf '%s\n' "${ROOT_DIR}/bin/g6-output"
        return
    fi

    if [[ -x "${ROOT_DIR}/target/release/g6-output" ]]; then
        printf '%s\n' "${ROOT_DIR}/target/release/g6-output"
        return
    fi

    if command -v cargo >/dev/null 2>&1; then
        log "Building the Rust binary..." >&2
        # This function returns its result on stdout, so keep the build's own
        # output off it entirely.
        (cd "${ROOT_DIR}" && cargo build --locked --release >&2)
        printf '%s\n' "${ROOT_DIR}/target/release/g6-output"
        return
    fi

    log "No prebuilt binary found and Cargo is not installed" >&2
    log "Download the release tarball or install Rust to build from source" >&2
    exit 1
}

find_cosmic_binary() {
    local candidate
    for candidate in "${ROOT_DIR}/cosmic/bin/g6-output-cosmic" \
        "${ROOT_DIR}/cosmic/target/release/g6-output-cosmic"; do
        if [[ -x "${candidate}" ]]; then
            printf '%s\n' "${candidate}"
            return
        fi
    done
    return 1
}

detect_widget() {
    local desktop
    local -a desktops
    IFS=: read -r -a desktops <<<"${XDG_CURRENT_DESKTOP:-}"
    for desktop in "${desktops[@]}"; do
        case "${desktop,,}" in
            gnome | kde | cosmic)
                printf '%s\n' "${desktop,,}"
                return
                ;;
        esac
    done
}

is_installed() {
    case "$1" in
        gnome) [[ -d "${GNOME_DIR}" ]] ;;
        kde) [[ -d "${KDE_DIR}" ]] ;;
        cosmic) [[ -e "${COSMIC_ENTRY}" ]] ;;
    esac
}

# Installs under a temporary name and renames, so replacing a running binary
# does not fail with ETXTBSY.
install_binary() {
    local name
    name="$(basename -- "$2")"
    install -d -m 0755 "${BIN_DIR}"
    install -m 0755 "$1" "${BIN_DIR}/.${name}.new"
    mv -f "${BIN_DIR}/.${name}.new" "$2"
}

replace_dir() {
    rm -rf "$2"
    install -d -m 0755 "$2"
    cp -a "$1/." "$2/"
}

install_rule() {
    if cmp -s "${RULE_SOURCE}" "${RULE_DEST}"; then
        return
    fi
    log "Installing udev rule"
    run_as_root install -D -m 0644 "${RULE_SOURCE}" "${RULE_DEST}"
    run_as_root udevadm control --reload-rules
    run_as_root udevadm trigger --subsystem-match=hidraw || true
    RULE_CHANGED=1
}

install_gnome() {
    replace_dir "${ROOT_DIR}/extension" "${GNOME_DIR}"
    if command -v gnome-extensions >/dev/null 2>&1 &&
        gnome-extensions enable "${GNOME_UUID}" 2>/dev/null; then
        NEXT_STEPS+=("GNOME: log out and back in to load the new version.")
    else
        NEXT_STEPS+=("GNOME: log out and back in, then run: gnome-extensions enable ${GNOME_UUID}")
    fi
}

install_kde() {
    local action=--install
    if is_installed kde; then
        action=--upgrade
        NEXT_STEPS+=("KDE: log out and back in, or run: systemctl --user restart plasma-plasmashell")
    else
        NEXT_STEPS+=("KDE: right-click the panel, open Add Widgets and add G6 Output.")
    fi

    if ! command -v kpackagetool6 >/dev/null 2>&1 ||
        ! kpackagetool6 --type Plasma/Applet "${action}" "${ROOT_DIR}/plasma" >/dev/null 2>&1; then
        replace_dir "${ROOT_DIR}/plasma" "${KDE_DIR}"
    fi
}

install_cosmic() {
    install_binary "${COSMIC_BINARY}" "${BIN_DIR}/g6-output-cosmic"
    install -D -m 0644 "${ROOT_DIR}/cosmic/${APP_ID}.svg" "${COSMIC_ICON}"
    install -d -m 0755 "$(dirname -- "${COSMIC_ENTRY}")"
    {
        grep -v '^Exec=' "${ROOT_DIR}/cosmic/${APP_ID}.desktop"
        printf 'Exec=%s\n' "${BIN_DIR}/g6-output-cosmic"
    } >"${COSMIC_ENTRY}"
    NEXT_STEPS+=("COSMIC: add Sound Blaster G6 Output in the panel settings; after an update, log out and back in.")
}

REQUESTED=()
EXPLICIT=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --widget)
            [[ $# -ge 2 ]] || fail "--widget needs a value: gnome, kde, cosmic or none"
            WIDGET="$2"
            shift 2
            ;;
        --widget=*)
            WIDGET="${1#*=}"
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
    EXPLICIT=1
    case "${WIDGET}" in
        gnome | kde | cosmic) REQUESTED+=("${WIDGET}") ;;
        none) ;;
        *) fail "Unknown widget '${WIDGET}'; expected gnome, kde, cosmic or none" ;;
    esac
done

if [[ ${EXPLICIT} -eq 0 ]]; then
    DETECTED="$(detect_widget)"
    if [[ -n "${DETECTED}" ]]; then
        REQUESTED+=("${DETECTED}")
    else
        log "No supported desktop detected; installing the command only"
        log "Choose a widget with: ./install.sh --widget gnome|kde|cosmic"
    fi
fi

COSMIC_BINARY="$(find_cosmic_binary || true)"
WIDGETS=()
for WIDGET in gnome kde cosmic; do
    if [[ " ${REQUESTED[*]} " == *" ${WIDGET} "* ]]; then
        if [[ "${WIDGET}" == cosmic && -z "${COSMIC_BINARY}" ]]; then
            fail "The COSMIC applet is not built; run: (cd cosmic && cargo build --locked --release)"
        fi
    elif ! is_installed "${WIDGET}"; then
        continue
    elif [[ "${WIDGET}" == cosmic && -z "${COSMIC_BINARY}" ]]; then
        log "WARNING: the COSMIC applet is not built, so the installed one is not updated"
        continue
    fi
    WIDGETS+=("${WIDGET}")
done

BINARY_SOURCE="$(find_binary)"
NEXT_STEPS=()
RULE_CHANGED=0

# The udev rule goes first because it is the only step needing root: if the
# user declines the password prompt, nothing has been installed yet. Doing it
# last would leave a CLI and a widget in place that fail on every switch.
install_rule

log "Installing CLI to ${BIN_DIR}/g6-output"
install_binary "${BINARY_SOURCE}" "${BIN_DIR}/g6-output"
install -D -m 0755 "${ROOT_DIR}/uninstall.sh" "${SUPPORT_DIR}/uninstall.sh"

for WIDGET in "${WIDGETS[@]}"; do
    log "Installing widget: ${WIDGET}"
    "install_${WIDGET}"
done

case ":${PATH}:" in
    *":${BIN_DIR}:"*) ;;
    *) log "WARNING: ${BIN_DIR} is not on your PATH; call the binary by full path" ;;
esac

printf '\nInstalled successfully.\n\n'
if [[ ${RULE_CHANGED} -eq 1 ]]; then
    printf -- '- Unplug and reconnect the Sound BlasterX G6.\n'
fi
if [[ ${#NEXT_STEPS[@]} -gt 0 ]]; then
    printf -- '- %s\n' "${NEXT_STEPS[@]}"
fi
cat <<EOF_MESSAGE
- Check device access: g6-output doctor

Remove one widget:  ${SUPPORT_DIR}/uninstall.sh --widget NAME
Remove everything:  ${SUPPORT_DIR}/uninstall.sh
EOF_MESSAGE
