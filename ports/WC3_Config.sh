#!/bin/bash
# ==============================================================================
# Tool: WC3 Config (OpenWarcraft3 Settings Manager TUI for R36H / playOS / ArkOS)
# Archetype: Multi-Config Interactive TUI Tool (Flat Side-by-Side)
# Standard: Native /dev/tty1 Console + gptokeyb (Zero fb0_mirror)
# UI Language: 100% Pure ASCII English (Console Font Invariant)
# ==============================================================================

# 1. Root Privilege Escalation
if [ "$(id -u)" -ne 0 ]; then
    exec sudo -E "$0" "$@"
fi

REAL_SCRIPT="$(realpath "$0" 2>/dev/null || readlink -f "$0" 2>/dev/null || echo "$0")"
SCRIPT_DIR="$(cd "$(dirname "$REAL_SCRIPT")" && pwd)"
SCRIPT_NAME="$(basename "$REAL_SCRIPT")"

# 2. Environment Detection & Gamepad Input Setup (Native /dev/tty1 + gptokeyb)
IS_SSH=0
if [ -n "${SSH_TTY:-}" ] || [ -n "${SSH_CLIENT:-}" ] || [ -n "${SSH_CONNECTION:-}" ]; then
    IS_SSH=1
fi

GPTOKEYB_PID=""
GPTOKEYB_BIN=""
CHOICE_TMP="/tmp/wc3_cfg_choice.$$"
DIALOGRC_TMP="/tmp/wc3_cfg_dialogrc.$$"
GPTK_CONF="/tmp/wc3_cfg_keys.gptk"

cleanup() {
    rm -f "$CHOICE_TMP" "$DIALOGRC_TMP" "$GPTK_CONF" 2>/dev/null || true
    if [ -n "$GPTOKEYB_PID" ]; then
        kill -9 "$GPTOKEYB_PID" 2>/dev/null || true
    fi
    pkill -9 -f "gptokeyb" 2>/dev/null || true
    killall -9 gptokeyb 2>/dev/null || true
    if [ "$IS_SSH" -eq 0 ]; then
        printf "\033c\e[?25h" > /dev/tty1 2>/dev/null || true
    fi
}
trap cleanup EXIT INT TERM HUP

if [ "$IS_SSH" -eq 0 ]; then
    if [ -x "/opt/inttools/gptokeyb" ]; then
        GPTOKEYB_BIN="/opt/inttools/gptokeyb"
    elif [ -x "/usr/local/bin/gptokeyb" ]; then
        GPTOKEYB_BIN="/usr/local/bin/gptokeyb"
    elif command -v gptokeyb >/dev/null 2>&1; then
        GPTOKEYB_BIN="$(command -v gptokeyb)"
    fi

    if [ -n "$GPTOKEYB_BIN" ]; then
        chmod 666 /dev/uinput 2>/dev/null || true
        export SDL_GAMECONTROLLERCONFIG_FILE="/opt/inttools/gamecontrollerdb.txt"
        pkill -9 -f "gptokeyb" 2>/dev/null || true
        killall -9 gptokeyb 2>/dev/null || true
        sleep 0.1

        # Dual-Frontend Dynamic A/B Button Resolution
        OK_BUTTON="b"
        CANCEL_BUTTON="a"
        PLAYFE_CFG="/home/ark/.config/playfe/playfe.cfg"
        if [ -f "$PLAYFE_CFG" ]; then
            SWAP_VAL=$(grep -i '^swap_ab=' "$PLAYFE_CFG" 2>/dev/null | cut -d'=' -f2 | tr -d ' "\r\n' | tr '[:upper:]' '[:lower:]')
            if [ "$SWAP_VAL" = "true" ] || [ "$SWAP_VAL" = "1" ]; then
                OK_BUTTON="a"
                CANCEL_BUTTON="b"
            fi
        elif [ -f "/var/cache/Switch_AB" ] || grep -q '<bool name="InvertButtons" value="true"' /home/ark/.emulationstation/es_settings.cfg 2>/dev/null; then
            OK_BUTTON="b"
            CANCEL_BUTTON="a"
        else
            OK_BUTTON="a"
            CANCEL_BUTTON="b"
        fi

        cat > "$GPTK_CONF" << EOF
guide = esc
back = esc
start = enter
up = up
down = down
left = left
right = right
left_analog_up = up
left_analog_down = down
left_analog_left = left
left_analog_right = right
${OK_BUTTON} = enter
${CANCEL_BUTTON} = esc
x = esc
y = esc
EOF

        TARGET_NAME="$SCRIPT_NAME"
        [ "$TARGET_NAME" = "bash" ] || [ "$TARGET_NAME" = "sh" ] && TARGET_NAME="WC3_Config.sh"
        "$GPTOKEYB_BIN" -1 "$TARGET_NAME" -c "$GPTK_CONF" >/dev/null 2>&1 &
        GPTOKEYB_PID=$!
        sleep 0.2
    fi

    setfont /usr/share/consolefonts/Lat7-TerminusBold20x10.psf.gz -C /dev/tty1 2>/dev/null || \
    setfont /usr/share/consolefonts/Lat7-Terminus16.psf.gz -C /dev/tty1 2>/dev/null || true
    printf "\033c\e[?25l" > /dev/tty1 2>/dev/null || true

    DIALOG_IN="/dev/tty1"
    DIALOG_OUT="/dev/tty1"
    export TERM=linux
else
    DIALOG_IN="/dev/stdin"
    DIALOG_OUT="/dev/stdout"
    [ -z "${TERM:-}" ] || [ "${TERM:-}" = "unknown" ] && export TERM=linux
fi

if ! command -v dialog >/dev/null 2>&1; then
    echo "[!] ERROR: 'dialog' package is not installed." >&2
    [ "$IS_SSH" -eq 0 ] && printf "\n[!] ERROR: 'dialog' package is not installed.\n" > /dev/tty1 2>/dev/null && sleep 4
    exit 1
fi

cat > "$DIALOGRC_TMP" << 'EOF'
tag_color = item_color
tag_selected_color = item_selected_color
tag_key_color = item_color
tag_key_selected_color = item_selected_color
EOF
export DIALOGRC="$DIALOGRC_TMP"

# 3. Locate OpenWarcraft3 Port Directory
WC3_DIR=""
for cand in "$SCRIPT_DIR/openwarcraft3" /roms/ports/openwarcraft3 /roms2/ports/openwarcraft3; do
    if [ -d "$cand" ] && [ -d "$cand/bin" ]; then
        WC3_DIR="$(cd "$cand" && pwd)"
        break
    fi
done

if [ -z "$WC3_DIR" ]; then
    dialog --backtitle "OpenWarcraft3 Config" --title "Port Not Found" \
        --msgbox "\n  [!] Could not locate 'openwarcraft3/' folder.\n\n  Checked:\n    - $SCRIPT_DIR/openwarcraft3\n    - /roms/ports/openwarcraft3\n    - /roms2/ports/openwarcraft3\n\n  Press A/B or Enter to exit." \
        13 58 < "$DIALOG_IN" > "$DIALOG_OUT" 2>/dev/null
    exit 1
fi

CFG_FILE="$WC3_DIR/r36h.cfg"
LOG_FILE="$WC3_DIR/run.log"

# 4. Config State (defaults match wc3.sh)
WC3_FREE_CURSOR="1"
WC3_CURSOR_SPEED="380"
WC3_SCROLL_SPEED="1400"
WC3_SELECTION_LIMIT="24"
WC3_FPS_LOG="0"
WC3_AUDIO_DRIVER="alsa"

load_cfg() {
    [ -f "$CFG_FILE" ] || return 0
    while IFS='=' read -r k v; do
        k="$(echo "$k" | tr -d ' \t\r')"
        v="$(echo "$v" | tr -d ' \t\r"')"
        case "$k" in
            WC3_FREE_CURSOR)     [ -n "$v" ] && WC3_FREE_CURSOR="$v" ;;
            WC3_CURSOR_SPEED)    [ -n "$v" ] && WC3_CURSOR_SPEED="$v" ;;
            WC3_SCROLL_SPEED)    [ -n "$v" ] && WC3_SCROLL_SPEED="$v" ;;
            WC3_SELECTION_LIMIT) [ -n "$v" ] && WC3_SELECTION_LIMIT="$v" ;;
            WC3_FPS_LOG)         [ -n "$v" ] && WC3_FPS_LOG="$v" ;;
            WC3_AUDIO_DRIVER)    [ -n "$v" ] && WC3_AUDIO_DRIVER="$v" ;;
        esac
    done < "$CFG_FILE"
}

save_cfg() {
    cat > "$CFG_FILE" << EOF
# OpenWarcraft3 R36H configuration (auto-loaded by wc3.sh)
WC3_FREE_CURSOR="$WC3_FREE_CURSOR"
WC3_CURSOR_SPEED="$WC3_CURSOR_SPEED"
WC3_SCROLL_SPEED="$WC3_SCROLL_SPEED"
WC3_SELECTION_LIMIT="$WC3_SELECTION_LIMIT"
WC3_FPS_LOG="$WC3_FPS_LOG"
WC3_AUDIO_DRIVER="$WC3_AUDIO_DRIVER"
EOF
    chmod 644 "$CFG_FILE" 2>/dev/null || true
    sync
}

show_saved() {
    local msg="$1"
    dialog --backtitle "OpenWarcraft3 Config" --title "Saved" \
        --msgbox "\n  $msg\n\n  Press A/B or Enter to continue." \
        9 52 < "$DIALOG_IN" > "$DIALOG_OUT" 2>/dev/null
}

confirm_exit() {
    dialog --backtitle "OpenWarcraft3 Config" --title "Exit" --defaultno \
        --yesno "\n  Exit OpenWarcraft3 Config?\n" \
        8 44 < "$DIALOG_IN" > "$DIALOG_OUT" 2>/dev/null
}

sub_choice() {
    local title="$1"
    local default="$2"
    shift 2
    dialog --backtitle "OpenWarcraft3 Config" --title "$title" \
        --default-item "$default" \
        --ok-label "Select" --extra-button --extra-label "Back" --cancel-label "Exit" \
        --menu "Choose value:" 15 54 7 "$@" \
        < "$DIALOG_IN" > "$DIALOG_OUT" 2>"$CHOICE_TMP"
    return $?
}

load_cfg
LAST_ITEM="mode"

while true; do
    MODE_LABEL="Free Cursor (L-Stick=Mouse)"
    [ "$WC3_FREE_CURSOR" = "0" ] && MODE_LABEL="RTS Camera (L-Stick=Pan)"
    FPS_LABEL="OFF"
    [ "$WC3_FPS_LOG" = "1" ] && FPS_LABEL="ON (run.log)"

    dialog --backtitle "OpenWarcraft3 Config (R36H)" --title "Main Menu" \
        --default-item "$LAST_ITEM" \
        --ok-label "Select" --cancel-label "Exit" \
        --menu "Configure OpenWarcraft3 options:" 18 58 8 \
        "mode"   "Control Mode:   $MODE_LABEL" \
        "cursor" "Cursor Speed:   ${WC3_CURSOR_SPEED} px/s" \
        "scroll" "Camera Speed:   ${WC3_SCROLL_SPEED}" \
        "limit"  "Selection Cap:  ${WC3_SELECTION_LIMIT} units" \
        "fps"    "FPS/RAM Log:    $FPS_LABEL" \
        "audio"  "Audio Driver:   $WC3_AUDIO_DRIVER" \
        "log"    "View Last Log   (run.log tail)" \
        "reset"  "Reset Defaults  (r36h.cfg)" \
        < "$DIALOG_IN" > "$DIALOG_OUT" 2>"$CHOICE_TMP"
    RC=$?

    if [ "$RC" -eq 1 ]; then
        exit 0
    elif [ "$RC" -eq 255 ]; then
        confirm_exit && exit 0
        continue
    fi

    SEL="$(cat "$CHOICE_TMP" 2>/dev/null)"
    LAST_ITEM="$SEL"

    case "$SEL" in
        mode)
            sub_choice "Control Mode" "$WC3_FREE_CURSOR" \
                "1" "Free Cursor (L-Stick=Mouse, R-Stick=Pan)" \
                "0" "RTS Camera  (L-Stick=Pan, R-Stick=Zoom)"
            SRC=$?
            if [ "$SRC" -eq 0 ]; then
                WC3_FREE_CURSOR="$(cat "$CHOICE_TMP")"
                save_cfg
                show_saved "Control Mode updated."
            elif [ "$SRC" -eq 1 ]; then
                exit 0
            fi
            ;;
        cursor)
            sub_choice "Cursor Speed" "$WC3_CURSOR_SPEED" \
                "280" "Slow    (280 px/s)" \
                "380" "Default (380 px/s)" \
                "480" "Fast    (480 px/s)" \
                "600" "Turbo   (600 px/s)"
            SRC=$?
            if [ "$SRC" -eq 0 ]; then
                WC3_CURSOR_SPEED="$(cat "$CHOICE_TMP")"
                save_cfg
                show_saved "Cursor Speed set to ${WC3_CURSOR_SPEED} px/s."
            elif [ "$SRC" -eq 1 ]; then
                exit 0
            fi
            ;;
        scroll)
            sub_choice "Camera Scroll Speed" "$WC3_SCROLL_SPEED" \
                "800"  "Slow    (800)" \
                "1400" "Default (1400)" \
                "2000" "Fast    (2000)"
            SRC=$?
            if [ "$SRC" -eq 0 ]; then
                WC3_SCROLL_SPEED="$(cat "$CHOICE_TMP")"
                save_cfg
                show_saved "Camera Speed set to ${WC3_SCROLL_SPEED}."
            elif [ "$SRC" -eq 1 ]; then
                exit 0
            fi
            ;;
        limit)
            sub_choice "Selection Limit" "$WC3_SELECTION_LIMIT" \
                "12" "Classic WC3 (12 units)" \
                "24" "Modern      (24 units)"
            SRC=$?
            if [ "$SRC" -eq 0 ]; then
                WC3_SELECTION_LIMIT="$(cat "$CHOICE_TMP")"
                save_cfg
                show_saved "Selection Cap set to ${WC3_SELECTION_LIMIT} units."
            elif [ "$SRC" -eq 1 ]; then
                exit 0
            fi
            ;;
        fps)
            sub_choice "FPS / RAM Logger" "$WC3_FPS_LOG" \
                "0" "OFF (zero overhead)" \
                "1" "ON  (log FPS + MiB RSS every 2s to run.log)"
            SRC=$?
            if [ "$SRC" -eq 0 ]; then
                WC3_FPS_LOG="$(cat "$CHOICE_TMP")"
                save_cfg
                show_saved "FPS/RAM Logger updated."
            elif [ "$SRC" -eq 1 ]; then
                exit 0
            fi
            ;;
        audio)
            sub_choice "Audio Driver" "$WC3_AUDIO_DRIVER" \
                "alsa" "ALSA (recommended for R36H playOS)" \
                "auto" "SDL Auto (PulseAudio/ALSA)"
            SRC=$?
            if [ "$SRC" -eq 0 ]; then
                WC3_AUDIO_DRIVER="$(cat "$CHOICE_TMP")"
                save_cfg
                show_saved "Audio Driver set to ${WC3_AUDIO_DRIVER}."
            elif [ "$SRC" -eq 1 ]; then
                exit 0
            fi
            ;;
        log)
            if [ -f "$LOG_FILE" ]; then
                TMP_LOG="/tmp/wc3_log_tail.$$"
                tail -n 60 "$LOG_FILE" > "$TMP_LOG" 2>/dev/null || true
                dialog --backtitle "OpenWarcraft3 Config" --title "run.log (last 60 lines)" \
                    --exit-label "Back" --textbox "$TMP_LOG" 18 62 < "$DIALOG_IN" > "$DIALOG_OUT" 2>/dev/null
                rm -f "$TMP_LOG" 2>/dev/null || true
            else
                dialog --backtitle "OpenWarcraft3 Config" --title "run.log" \
                    --msgbox "\n  No run.log found yet.\n\n  Press A/B or Enter to continue." \
                    9 48 < "$DIALOG_IN" > "$DIALOG_OUT" 2>/dev/null
            fi
            ;;
        reset)
            dialog --backtitle "OpenWarcraft3 Config" --title "Reset Defaults" --defaultno \
                --yesno "\n  Reset all settings in r36h.cfg to defaults?\n" \
                8 52 < "$DIALOG_IN" > "$DIALOG_OUT" 2>/dev/null
            if [ $? -eq 0 ]; then
                WC3_FREE_CURSOR="1"
                WC3_CURSOR_SPEED="380"
                WC3_SCROLL_SPEED="1400"
                WC3_SELECTION_LIMIT="24"
                WC3_FPS_LOG="0"
                WC3_AUDIO_DRIVER="alsa"
                save_cfg
                show_saved "Defaults restored."
            fi
            ;;
    esac
done
