#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

RELEASE="${WORK_DIR}/release"
STUBS="${WORK_DIR}/stubs"
CALLS="${WORK_DIR}/calls"
RULE="70-soundblaster-g6-output.rules"
GNOME="gnome-shell/extensions/soundblaster-g6-output@netherg.io/extension.js"
KDE="plasma/plasmoids/io.github.netherguy4.G6Output/contents/ui/main.qml"
COSMIC="applications/io.github.netherguy4.G6Output.desktop"

mkdir -p "${RELEASE}/bin" "${RELEASE}/cosmic/bin" "${STUBS}"
cp -a "${ROOT_DIR}/extension" "${ROOT_DIR}/plasma" "${ROOT_DIR}/packaging" \
    "${ROOT_DIR}/install.sh" "${ROOT_DIR}/uninstall.sh" "${RELEASE}/"
cp "${ROOT_DIR}"/cosmic/io.github.netherguy4.G6Output.* "${RELEASE}/cosmic/"

make_stub() {
    printf '#!/usr/bin/env bash\n%s\n' "$2" >"$1"
    chmod +x "$1"
}

make_stub "${RELEASE}/bin/g6-output" 'echo new'
make_stub "${RELEASE}/cosmic/bin/g6-output-cosmic" 'echo cosmic'
make_stub "${STUBS}/sudo" 'echo "sudo $*" >>"${CALLS}"; exec "$@"'
make_stub "${STUBS}/udevadm" 'echo "udevadm $*" >>"${CALLS}"'
make_stub "${STUBS}/gnome-extensions" 'echo "gnome-extensions $*" >>"${CALLS}"'
make_stub "${STUBS}/kpackagetool6" 'echo "kpackagetool6 $*" >>"${CALLS}"; exit 1'

export CALLS
export PATH="${STUBS}:/usr/bin:/bin"
unset XDG_DATA_HOME XDG_STATE_HOME XDG_CURRENT_DESKTOP

CASE=""
start() {
    CASE="$1"
    export HOME="${WORK_DIR}/home/${CASE}"
    export UDEV_RULES_DIR="${WORK_DIR}/rules/${CASE}"
    DATA="${HOME}/.local/share"
    BIN="${HOME}/.local/bin"
    mkdir -p "${HOME}"
    : >"${CALLS}"
}

die() {
    printf 'FAIL %s: %s\n' "${CASE}" "$*" >&2
    exit 1
}

present() {
    local path
    for path in "$@"; do [[ -e "${path}" ]] || die "missing ${path}"; done
}

absent() {
    local path
    for path in "$@"; do [[ ! -e "${path}" ]] || die "unexpected ${path}"; done
}

called() {
    grep -qF -- "$1" "${CALLS}" || die "not called: $1"
}

run() {
    "$@" >"${WORK_DIR}/output" 2>&1 || {
        cat "${WORK_DIR}/output" >&2
        die "command failed: $*"
    }
}

refuse() {
    if "$@" >"${WORK_DIR}/output" 2>&1; then die "command succeeded: $*"; fi
}

start kde-detected
XDG_CURRENT_DESKTOP=KDE run "${RELEASE}/install.sh"
present "${BIN}/g6-output" "${DATA}/${KDE}" "${DATA}/g6-output/uninstall.sh" "${UDEV_RULES_DIR}/${RULE}"
absent "${DATA}/${GNOME}" "${DATA}/${COSMIC}"
called "--install ${RELEASE}/plasma"

start gnome-detected
XDG_CURRENT_DESKTOP=ubuntu:GNOME run "${RELEASE}/install.sh"
present "${BIN}/g6-output" "${DATA}/${GNOME}"
absent "${DATA}/${KDE}" "${DATA}/${COSMIC}"
called "gnome-extensions enable"

start cosmic-detected
XDG_CURRENT_DESKTOP=COSMIC run "${RELEASE}/install.sh"
present "${BIN}/g6-output" "${BIN}/g6-output-cosmic" "${DATA}/${COSMIC}" \
    "${DATA}/icons/hicolor/scalable/apps/io.github.netherguy4.G6Output.svg"
absent "${DATA}/${GNOME}" "${DATA}/${KDE}"
grep -qxF "Exec=${BIN}/g6-output-cosmic" "${DATA}/${COSMIC}" || die "Exec is not absolute"
[[ "$(grep -c '^Exec=' "${DATA}/${COSMIC}")" == 1 ]] || die "duplicate Exec"

start unknown-desktop
XDG_CURRENT_DESKTOP=sway run "${RELEASE}/install.sh"
present "${BIN}/g6-output"
absent "${DATA}/${GNOME}" "${DATA}/${KDE}" "${DATA}/${COSMIC}"
run "${RELEASE}/install.sh"
absent "${DATA}/${GNOME}" "${DATA}/${KDE}" "${DATA}/${COSMIC}"

start widget-none
XDG_CURRENT_DESKTOP=KDE run "${RELEASE}/install.sh" --widget none
present "${BIN}/g6-output"
absent "${DATA}/${KDE}"

start several-widgets
XDG_CURRENT_DESKTOP=COSMIC run "${RELEASE}/install.sh" --widget kde --widget=gnome
present "${DATA}/${KDE}" "${DATA}/${GNOME}"
absent "${DATA}/${COSMIC}"

run "${DATA}/g6-output/uninstall.sh" --widget gnome
present "${DATA}/${KDE}" "${BIN}/g6-output" "${UDEV_RULES_DIR}/${RULE}"
absent "${DATA}/${GNOME}"

run "${DATA}/g6-output/uninstall.sh"
[[ -z "$(find "${HOME}" "${UDEV_RULES_DIR}" -type f)" ]] || die "files left: $(find "${HOME}" -type f)"

start update
mkdir -p "${BIN}" "$(dirname "${DATA}/${GNOME}")" "$(dirname "${DATA}/${KDE}")" "${UDEV_RULES_DIR}"
echo old | tee "${BIN}/g6-output" "${DATA}/${GNOME}" "${DATA}/${KDE}" >/dev/null
touch "$(dirname "${DATA}/${GNOME}")/stale.js"
cp "${RELEASE}/packaging/${RULE}" "${UDEV_RULES_DIR}/"
run "${RELEASE}/install.sh" --widget none
[[ "$("${BIN}/g6-output")" == new ]] || die "the CLI was not updated"
cmp -s "${RELEASE}/extension/extension.js" "${DATA}/${GNOME}" || die "the GNOME widget was not updated"
cmp -s "${RELEASE}/plasma/contents/ui/main.qml" "${DATA}/${KDE}" || die "the KDE widget was not updated"
absent "${DATA}/${COSMIC}" "$(dirname "${DATA}/${GNOME}")/stale.js"
called "--upgrade ${RELEASE}/plasma"
if grep -qE '^(sudo|udevadm)' "${CALLS}"; then die "an unchanged udev rule asked for root"; fi

start custom-data-home
XDG_DATA_HOME="${HOME}/data" run "${RELEASE}/install.sh" --widget kde
present "${HOME}/data/${KDE}"
XDG_DATA_HOME="${HOME}/data" run "${HOME}/data/g6-output/uninstall.sh"
[[ -z "$(find "${HOME}" -type f)" ]] || die "files left"

start bad-options
refuse "${RELEASE}/install.sh" --widget xfce
refuse "${RELEASE}/install.sh" --widget
refuse "${RELEASE}/install.sh" --all
refuse "${RELEASE}/uninstall.sh" --widget none
[[ -z "$(find "${HOME}" -type f)" ]] || die "a refused command installed files"

start cosmic-not-built
rm -r "${RELEASE}/cosmic/bin"
refuse "${RELEASE}/install.sh" --widget cosmic
[[ -z "$(find "${HOME}" -type f)" ]] || die "a refused command installed files"

printf 'install tests passed\n'
