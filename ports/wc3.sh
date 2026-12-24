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

# Prefer ALSA directly on handhelds to avoid PulseAudio runtime symlink errors.
if [ -z "${SDL_AUDIODRIVER:-}" ]; then
    export SDL_AUDIODRIVER="alsa"
fi

# Complete R36H GO-Super Gamepad mapping (adds missing back/start/lstick/rstick
# so Select+Start quits cleanly and L3 toggles free cursor mode).
if [ -z "${SDL_GAMECONTROLLERCONFIG:-}" ]; then
    export SDL_GAMECONTROLLERCONFIG="1900bb3e4b4800000011000000010000,GO-Super Gamepad,a:b0,b:b1,x:b2,y:b3,leftshoulder:b4,rightshoulder:b5,lefttrigger:b6,righttrigger:b7,dpup:b8,dpdown:b9,dpleft:b10,dpright:b11,back:b12,start:b13,leftstick:b14,rightstick:b15,leftx:a0,lefty:a1,rightx:a2,righty:a3,platform:Linux,"
fi

{
    echo "=== OpenWarcraft3 R36H Launch: $(date -Iseconds) ==="
    echo "PORT_DIR=${PORT_DIR}"
    echo "SDL_VIDEODRIVER=${SDL_VIDEODRIVER:-auto}"
    echo "SDL_AUDIODRIVER=${SDL_AUDIODRIVER:-auto}"
    echo "ARGS=$*"
} > "${LOG_FILE}"

# Forward any extra arguments, otherwise open the main menu with free cursor enabled.
if [ "$#" -gt 0 ]; then
    exec "${BIN}" -data "${GAMEDATA_DIR}" +set cl_gamepad_free_cursor 1 +set cl_gamepad_menu_cursor_speed 380 "$@" >> "${LOG_FILE}" 2>&1
else
    exec "${BIN}" -data "${GAMEDATA_DIR}" +set cl_gamepad_free_cursor 1 +set cl_gamepad_menu_cursor_speed 380 +menu_main >> "${LOG_FILE}" 2>&1
fi
