#!/bin/bash
# OpenWarcraft3 (open-realm-r) launcher for R36H / playOS / ArkOS
set -u

PORT_DIR="/roms/ports/openwarcraft3"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -d "${SCRIPT_DIR}/openwarcraft3" ]; then
    PORT_DIR="${SCRIPT_DIR}/openwarcraft3"
fi

GAMEDATA_DIR="${PORT_DIR}/gamedata"
LOG_FILE="${PORT_DIR}/run.log"
BIN="${PORT_DIR}/bin/openwarcraft3"

if [ ! -x "${BIN}" ]; then
    echo "[ERROR] Missing executable: ${BIN}" | tee "${LOG_FILE}"
    sleep 3
    exit 1
fi

if [ ! -f "${GAMEDATA_DIR}/war3.mpq" ] && [ ! -f "${GAMEDATA_DIR}/War3.mpq" ]; then
    echo "[ERROR] Missing Warcraft III MPQ files in: ${GAMEDATA_DIR}" | tee "${LOG_FILE}"
    echo "Copy War3.mpq / War3x.mpq / War3xlocal.mpq / War3Patch.mpq and Maps/ into gamedata/." | tee -a "${LOG_FILE}"
    sleep 5
    exit 1
fi

cd "${PORT_DIR}" || exit 1

export HOME="${PORT_DIR}/home"
mkdir -p "${HOME}"

# Use KMSDRM when no X11/Wayland session is active (e.g. playfe / ArkOS console).
if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ] && [ -z "${SDL_VIDEODRIVER:-}" ]; then
    export SDL_VIDEODRIVER="kmsdrm"
fi

{
    echo "=== OpenWarcraft3 R36H Launch: $(date -Iseconds) ==="
    echo "PORT_DIR=${PORT_DIR}"
    echo "SDL_VIDEODRIVER=${SDL_VIDEODRIVER:-auto}"
    echo "ARGS=$*"
} > "${LOG_FILE}"

# Forward any extra arguments, otherwise open the main menu.
if [ "$#" -gt 0 ]; then
    exec "${BIN}" -data "${GAMEDATA_DIR}" "$@" >> "${LOG_FILE}" 2>&1
else
    exec "${BIN}" -data "${GAMEDATA_DIR}" +menu_main >> "${LOG_FILE}" 2>&1
fi
