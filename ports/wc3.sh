#!/bin/bash
# OpenWarcraft3 (open-realm-r) launcher for R36H / playOS / ArkOS
set -u

PORT_DIR="/roms/ports/openwarcraft3"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -d "${SCRIPT_DIR}/openwarcraft3" ]; then
    PORT_DIR="${SCRIPT_DIR}/openwarcraft3"
fi

GAMEDATA_DIR="${PORT_DIR}/gamedata"
CFG_FILE="${PORT_DIR}/r36h.cfg"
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

# Defaults (overridden by optional r36h.cfg created via WC3_Config.sh).
WC3_GFX_PRESET="default"
WC3_FREE_CURSOR="1"
WC3_CURSOR_SPEED="380"
WC3_SCROLL_SPEED="1400"
WC3_SELECTION_LIMIT="24"
WC3_FPS_LOG="1"
WC3_AUDIO_DRIVER="alsa"

if [ -f "${CFG_FILE}" ]; then
    while IFS='=' read -r k v; do
        k="$(echo "$k" | tr -d ' \t\r')"
        v="$(echo "$v" | tr -d ' \t\r"')"
        case "$k" in
            WC3_GFX_PRESET)      [ -n "$v" ] && WC3_GFX_PRESET="$v" ;;
            WC3_FREE_CURSOR)     [ -n "$v" ] && WC3_FREE_CURSOR="$v" ;;
            WC3_CURSOR_SPEED)    [ -n "$v" ] && WC3_CURSOR_SPEED="$v" ;;
            WC3_SCROLL_SPEED)    [ -n "$v" ] && WC3_SCROLL_SPEED="$v" ;;
            WC3_SELECTION_LIMIT) [ -n "$v" ] && WC3_SELECTION_LIMIT="$v" ;;
            WC3_FPS_LOG)         [ -n "$v" ] && WC3_FPS_LOG="$v" ;;
            WC3_AUDIO_DRIVER)    [ -n "$v" ] && WC3_AUDIO_DRIVER="$v" ;;
        esac
    done < "${CFG_FILE}"
fi

cd "${PORT_DIR}" || exit 1

export HOME="${PORT_DIR}/home"
mkdir -p "${HOME}"

# Use KMSDRM when no X11/Wayland session is active (e.g. playfe / ArkOS console).
if [ -z "${DISPLAY:-}" ] && [ -z "${WAYLAND_DISPLAY:-}" ] && [ -z "${SDL_VIDEODRIVER:-}" ]; then
    export SDL_VIDEODRIVER="kmsdrm"
fi

# Audio backend (alsa avoids PulseAudio runtime symlink errors on playOS).
if [ "${WC3_AUDIO_DRIVER}" != "auto" ] && [ -z "${SDL_AUDIODRIVER:-}" ]; then
    export SDL_AUDIODRIVER="${WC3_AUDIO_DRIVER}"
fi

# Optional FPS + VmRSS profiler logging every 2s to run.log.
export R36H_FPS_LOG="${WC3_FPS_LOG}"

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
    echo "R36H_FPS_LOG=${R36H_FPS_LOG}"
    echo "WC3_FREE_CURSOR=${WC3_FREE_CURSOR} CURSOR_SPEED=${WC3_CURSOR_SPEED} SCROLL_SPEED=${WC3_SCROLL_SPEED} LIMIT=${WC3_SELECTION_LIMIT}"
    echo "ARGS=$*"
} > "${LOG_FILE}"

GFX_ARGS=()
case "${WC3_GFX_PRESET}" in
    default)
        # Keep original open-realm upstream graphics defaults unchanged.
        GFX_ARGS=()
        ;;
    low)
        GFX_ARGS=(
            +set r_unit_shadows 0
            +set r_lights 0
            +set r_particles 0
            +set r_occlusion 0
            +set r_texture_quality 0
            +set r_anim_quality 0
            +set r_model_detail 0
            +set r_vsync 0
            +set r_render_scale 75
        )
        ;;
    med)
        GFX_ARGS=(
            +set r_unit_shadows 0
            +set r_lights 1
            +set r_particles 1
            +set r_occlusion 0
            +set r_texture_quality 1
            +set r_anim_quality 1
            +set r_model_detail 1
            +set r_vsync 0
            +set r_render_scale 100
        )
        ;;
    high)
        GFX_ARGS=(
            +set r_unit_shadows 1
            +set r_lights 2
            +set r_particles 2
            +set r_occlusion 1
            +set r_texture_quality 2
            +set r_anim_quality 2
            +set r_model_detail 2
            +set r_vsync 0
            +set r_render_scale 100
        )
        ;;
esac

COMMON_ARGS=(
    "${GFX_ARGS[@]}"
    +set cl_gamepad_free_cursor "${WC3_FREE_CURSOR}"
    +set cl_gamepad_menu_cursor_speed "${WC3_CURSOR_SPEED}"
    +set cl_camera_scroll_speed "${WC3_SCROLL_SPEED}"
    +set wc3_selection_limit "${WC3_SELECTION_LIMIT}"
    +set scr_showfps 1
)

if [ "$#" -gt 0 ]; then
    exec "${BIN}" -data "${GAMEDATA_DIR}" "${COMMON_ARGS[@]}" "$@" >> "${LOG_FILE}" 2>&1
else
    exec "${BIN}" -data "${GAMEDATA_DIR}" "${COMMON_ARGS[@]}" +menu_main >> "${LOG_FILE}" 2>&1
fi
