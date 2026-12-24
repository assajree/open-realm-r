# R36H_KNOWLEDGE.md — Consolidated R36H Platform Knowledge (`nfsu2`, `sims1`, `openwarcraft3`)

Consolidated, verified engineering findings carried over from `/mnt/d/r36h/nfsu2`, `/mnt/d/r36h/sims1`, and live `openwarcraft3` testing on **R36H (`playOS`)** so future sessions do not repeat discovery.

---

## 1. Target Hardware & OS Baseline (Verified on `playos.local`)

| Component | Verified Value | Source |
| :--- | :--- | :--- |
| **Model** | R36H (`HL-R36H-V20`) / R36S | `nfsu2`, `sims1` |
| **SoC** | Rockchip RK3326 (Quad-Core ARM Cortex-A35 @ 1.3 GHz, `aarch64`) | `nfsu2`, `sims1` |
| **GPU / Driver** | ARM **Mali-G31 MP2** — **`OpenGL ES 3.2 v1.r13p0-01rel0`**, **GLSL ES 3.20**, **no Vulkan** | `sims1`, `openwarcraft3` `run.log` |
| **RAM** | **1 GB DDR3L** (~700–800 MB usable after OS; keep game RSS `< 450–550 MB`) | `sims1` |
| **Display** | 3.5" IPS, **`640×480`** (exact 4:3, 60 Hz native KMSDRM mode) | `openwarcraft3` `run.log` |
| **OS / Kernel** | **playOS** (Debian 13 Trixie `arm64`, Linux Kernel `4.4.189`) | `nfsu2`, `sims1` |
| **SDL2 on Device** | **`SDL 2.32.10`**, video driver **`"KMSDRM"`** | `openwarcraft3` `run.log` |
| **Frontend** | `playfe` (auto-discovers `/roms/ports/<Stem>.sh` + `images/<Stem>-thumb.png`) | `nfsu2`, `sims1` |
| **SSH / mDNS** | `ark@playos.local` (fallback dArkOS: `ark@svvv.local`), port `22`, pass `ark`, `sudo` | `nfsu2`, `sims1`, verified live |

---

## 2. Gamepad & Input Hardware Findings (`nfsu2` + `sims1` + live `openwarcraft3`)

### 2.1 Observed `/proc/bus/input/devices` on `playos.local`
```text
Vendor=0000 Product=0000  Name="rk8xx_pwrkey"                  Handlers=kbd event0 dmcfreq
Vendor=0000 Product=0000  Name="rockchip,rk817-codec Headphones" Handlers=event1
Vendor=484b Product=1100  Name="GO-Super Gamepad"              Handlers=js0 event2 dmcfreq
Vendor=0001 Product=0001  Name="odroidgo3-keys"                Handlers=kbd event3 dmcfreq
```

### 2.2 `GO-Super Gamepad` Button Index Invariant (`nfsu2`, `sims1`)
Linux kernel evdev assigns indices in ascending keycode order:
* `b0` = **B** (`BTN_SOUTH`, `304`)
* `b1` = **A** (`BTN_EAST`, `305`)
* `b2` = **X** (`BTN_NORTH`, `307`)
* `b3` = **Y** (`BTN_WEST`, `308`)
* `b4` / `b5` = **L1** / **R1**
* `b6` / `b7` = **L2** / **R2**
* `b12` = **Select**
* `b13` = **Start**
* `b14` / `b15` = **L3** / **R3**

> **Important:** `BTN_NORTH (307)` precedes `BTN_WEST (308)` — never swap `X=b3, Y=b2`.

### 2.3 Lessons Learned from `nfsu2` & `sims1`
* **No `gptokeyb` when native SDL2 exists**: Both `nfsu2` and `sims1` talk to `GO-Super Gamepad` directly via SDL2. If `gptokeyb` is ever used for a helper TUI, always `killall -9 gptokeyb` on entry/exit to avoid duplicate uinput keyboards.
* **Dynamic A/B convention**: Check `/home/ark/.config/playfe/playfe.cfg` (`swap_ab`) first, then ArkOS/EmulationStation (`InvertButtons` / `/var/cache/Switch_AB`).
* **Controller UX on `640×480` RTS/Simulation (`sims1`)**:
  * Players expect **Left Stick = smooth mouse cursor** and **Right Stick = camera pan** at all times (both menus AND gameplay), plus **OK = Left Click (hold to drag)**, **Back = Right Click**, and **`Select + Start` = clean exit**.
  * **Why `openwarcraft3` felt stuck on first test**: In upstream `client/cl_input.c`, Left Stick moves the cursor only when `CL_GamepadModal()` is true (menus). During gameplay, `CL_GamepadCenterCursor()` snaps the cursor back to center on button presses, and Left Stick does not drive the mouse pointer.
* **Volume keys quirk observed in `openwarcraft3`**: Pressing Volume Up triggered a character voice/action in-game — likely via `odroidgo3-keys` (`kbd event3`) or SDL button mapping mismatch. Needs live button/key event inspection on `playos.local`.

---

## 3. Deployment & Runtime Lessons (`nfsu2`, `sims1`)

* **SSH from Host PC (Linux Mint)**: `sshpass` is not installed globally on this host; Python `pty` + `ssh` works reliably with zero extra packages.
* **Atomic Binary Replacement (`ETXTBSY`)**: Uploading over a running binary fails with `Text file busy`. Always upload to `<path>.new`, `chmod 755`, then `mv -f <path>.new <path>`.
* **Safe Process Check**: Use `pidof <basename>` (never `pgrep -f`, which matches the SSH shell command itself).
* **Frontend Reload Ban**: Never call `systemctl restart playfe.service` or `emulationstation.service` from menu-launched scripts (90s systemd cgroup deadlock).
* **RAM & Storage Discipline (`sims1`)**:
  * Keep resident RAM well below `550 MB` on 1 GB DDR3L (stream archives lazily, avoid loading entire `.mpq`/`.far` files into RAM).
  * `openwarcraft3` binary + 6 `.so` libs + `share/` is only **`4.7 MB`** total (vs `sims1`'s ~48 MB).
* **Audio Note (`openwarcraft3` on `playOS`)**: `run.log` showed `Failed to symlink /roms/ports/openwarcraft3/home/.config/pulse/...-runtime to /tmp/pulse-...: Operation not permitted` (non-fatal; verify ALSA/PulseAudio output cleanly via `SDL_AUDIODRIVER=alsa` if needed).

---

## 4. `openwarcraft3` Verified Cross-Build & First-Boot Results (2026-12-24)

### 4.1 Warcraft III Source Data (`/mnt/d/Game/Warcraft III`)
* **Version**: *Warcraft III: The Frozen Throne* **Patch 1.26a** (`1,125.03 MiB` total; `13` `.mpq` files = `1,013.72 MiB`).
* **Case sensitivity note**: Base archive is lowercase **`war3.mpq`** (while `War3x.mpq`, `War3xlocal.mpq`, `War3Patch.mpq` are capitalized) — launchers and checks on Linux must handle both cases.
* `openwarcraft3` mounted all 4 core MPQs cleanly: `war3.mpq`, `War3Patch.mpq`, `War3x.mpq`, `War3xlocal.mpq`.

### 4.2 Why `open-realm` Was Chosen Over `retronative/refrozen` for R36H
* **`retronative/refrozen`** (cloned at `/mnt/d/r36h/wc3/refrozen` for reference): Linux alpha uses **`SDL_GPU` on Vulkan** (no GLES backend; R36H has **no Vulkan**), requires LLVM-22 / SDL3 / SPIR-V, and `arm64 Linux` is untested.
* **`corepunch/open-realm`**: Pure C + SDL2 + **GLES3** (`GL_BACKEND=gles3`), already reported ~30 FPS on similar RG40xx H hardware, compiles cleanly with Ubuntu 22.04 `aarch64` cross-sysroot (`Max GLIBC = 2.35`).

### 4.3 Cross-Compile Build Details
* Image: `open-realm-r36h-aarch64-build:latest` (`docker/Dockerfile.aarch64`, Ubuntu 22.04 multiarch `arm64`).
* Command: `./docker/build-aarch64.sh` (`BUILD=release GL_BACKEND=gles3 MSAA=0 FFMPEG=0 -o renderer/conchars_sysfont.h openwarcraft3`).
* Passing **`-o renderer/conchars_sysfont.h`** skips running cross-compiled `build/bin/img2sysfont` on the x86_64 host (the header is already committed in-tree).
* Build time: **`1m 34s`**, zero errors, zero upstream source edits.
* ELF check: `ELF64 AArch64`, `RUNPATH: [$ORIGIN/../lib]`, `Max GLIBC`: `openwarcraft3`=`2.35`, `libshared.so`=`2.33`, `libgame.so`/`librenderer.so`=`2.29`, `libjass.so`/`libmenu.so`/`libsheet.so`=`2.17`.

### 4.4 First Live Boot on R36H (`playos.local`, `Prologue01.w3m`)
* `SDL video driver is "KMSDRM"` (`SDL 2.32.10`), `Video: native desktop mode 640x480@60`.
* `GL_VENDOR: ARM`, `GL_RENDERER: Mali-G31`, `GL_VERSION: OpenGL ES 3.2 v1.r13p0-01rel0`.
* `OpenGL: texture uploads RGBA=direct BGRA=direct (internal=0x80e1)`.
* `Loading shaders succeeded.`, `1 joysticks were found.`
* Successfully navigated main menu → Single Player → `Prologue01.w3m` (`Server initialized.`, `G_ClientBegin`).

---

## 5. R36H TUI Config Tool Standards (`tools/`, `NFSU2_Settings.sh`, `Sims_Config.sh`)

Verified design standard for building a future `WC3_Config.sh` (following `/mnt/d/r36h/tools/AGENTS.md`, `NFSU2_Settings.sh`, and `Sims_Config.sh`):

### 5.1 Architecture & Packaging
* **Engine**: **Native Linux `dialog` on `/dev/tty1` + `gptokeyb`** (`/opt/inttools/gptokeyb`, `/usr/local/bin/gptokeyb`, or `PATH`). **Do NOT use or bundle `fb0_mirror`** (deprecated).
* **Dual-Execution (Console + SSH)**:
  * Detect SSH via `SSH_TTY`, `SSH_CLIENT`, or `SSH_CONNECTION`.
  * On device (`IS_SSH=0`): `DIALOG_IN=/dev/tty1`, `DIALOG_OUT=/dev/tty1`, `export TERM=linux`, setfont `Lat7-TerminusBold20x10.psf.gz` (fallback `Lat7-Terminus16.psf.gz`), hide cursor (`\033c\e[?25l`), restore cursor on `cleanup()`.
  * Over SSH (`IS_SSH=1`): `DIALOG_IN=/dev/stdin`, `DIALOG_OUT=/dev/stdout`.
* **Root Auto-Escalation**:
  ```bash
  if [ "$(id -u)" -ne 0 ]; then
      exec sudo -E "$0" "$@"
  fi
  ```
* **Pure ASCII English + Unix LF (`\n`)**: All `.sh` UI strings must be 100% ASCII English with LF endings to prevent `/dev/tty1` framebuffer font corruption.
* **Stem-Matching & Flat Layout**: Keep port launchers side-by-side in `/roms/ports/` (`wc3.sh`, `WC3_Config.sh`, `images/<Stem>-thumb.png` `512×512`). Never nest auxiliary `.sh` scripts inside subfolders (`playfe` scans `/roms/tools/` recursively).
* **Single Source of Truth**: Locate the port dir dynamically across `$SCRIPT_DIR/openwarcraft3`, `/roms/ports/openwarcraft3`, `/roms2/ports/openwarcraft3`.

### 5.2 Gamepad & `gptokeyb` Safety Invariants
* **Orphan Cleanup**: Always run unconditional `pkill -9 -f "gptokeyb" 2>/dev/null || true` and `killall -9 gptokeyb 2>/dev/null || true` both **before launching** `gptokeyb` and inside `trap cleanup EXIT INT TERM HUP` (prevents duplicate uinput keyboards causing double-stepped menus).
* **Explicit Target Name**: Pass `-1 "$TARGET_NAME"` where `TARGET_NAME` is the script basename (fallback to the fixed `.sh` name if invoked via `bash`/`sh`).
* **Controller DB & `/dev/uinput`**: `chmod 666 /dev/uinput 2>/dev/null || true` and `export SDL_GAMECONTROLLERCONFIG_FILE="/opt/inttools/gamecontrollerdb.txt"`.
* **Dynamic Frontend A/B Mapping**:
  * **Priority 1 (`playfe`)**: `/home/ark/.config/playfe/playfe.cfg` → `swap_ab=true` (`A`=OK, `B`=Back) vs `false`/unset (`B`=OK, `A`=Back).
  * **Priority 2 (`ArkOS`/ES)**: `/var/cache/Switch_AB` or `InvertButtons.*value="true"` in `/home/ark/.emulationstation/es_settings.cfg`.
* **Standard `dialog` Controls**:
  * `D-Pad Up/Down` = select item, `D-Pad Left/Right` = switch bottom button.
  * `A`/`B` (`enter`) = execute selected bottom button; `X`/`Y` (`esc`) = Back (with `--defaultno --yesno` confirm-before-exit when on the Main Menu).
  * **Always use `dialog --menu --default-item "$CUR"`** (never `--radiolist`, because `enter` submits the pre-checked default instead of the highlighted row).
  * **Main Menu buttons**: 2 bottom buttons (`<Select>`, `<Exit>` — do not duplicate an `"Exit"` row in the list).
  * **Sub-menu buttons**: 3 bottom buttons (`--ok-label "Select" --extra-button --extra-label "Back" --cancel-label "Exit"`).
  * **Visual Polish (`DIALOGRC`)**: Set `tag_color = item_color`, `tag_selected_color = item_selected_color`, `tag_key_color = item_color`, `tag_key_selected_color = item_selected_color` in a temp `DIALOGRC` file cleaned up on exit.

### 5.3 Action Completion, Feedback & Exit Lifecycle
* **Slow Operations**: Display `dialog --infobox` (single-step ops) or `dialog --gauge` (multi-step progress, pipe `stdin` without `< "$DIALOG_IN"`) before blocking calls (`sync`, file copies, service commands) so the console never looks frozen.
* **Exit Lifecycle by Tool Type**:
  * **Install / Uninstall / Single-Config**: Show summary (`Press A or Enter to exit.`) and `exit 0`.
  * **Multi-Config (e.g., `WC3_Config.sh`, `NFSU2_Settings.sh`, `Sims_Config.sh`)**: Show `Press A/B or Enter to continue.` and return to the Main Setup Menu; exit manually via `<Exit>` or `X`/`Y` confirm.
  * **Instant-Feedback Toggle**: Apply immediately and refresh the menu without a blocking `msgbox`.
* **Frontend Reload Ban**: Never run `systemctl restart playfe.service` or `emulationstation.service` inside menu-launched scripts. Always `exit 0` cleanly.

### 5.4 Candidate Settings for Future `WC3_Config.sh`
* Control Mode: `Free Cursor` (Left Stick = mouse, Right Stick = pan) vs `RTS Camera` (`cl_gamepad_free_cursor`)
* Cursor Speed (`cl_gamepad_menu_cursor_speed`) & Camera Scroll Speed (`cl_camera_scroll_speed`)
* A/B Button Layout (`cl_gamepad_nintendo`: `auto` / `0` / `1`)
* Selection Limit (`wc3_selection_limit`: `12` classic / `24` modern)
* Audio Driver (`alsa` / `auto`) & Maintenance (reset config, view/clear `run.log`)

---

## 6. Verified `openwarcraft3` Benchmarks & 1.26a Campaign Findings (2026-12-24)

### 6.1 Empirical FPS & RAM on `playos.local` (`640×480@60`, `Mali-G31 GLES 3.2`)
| Mode / Map | FPS | `prep` | `render` | `VmRSS` |
| :--- | :---: | :---: | :---: | :---: |
| Main Menu | `41.6 – 52.4` | — | — | `107 – 116 MiB` |
| Skirmish (normal map) | `21.3 – 23.6` | `0.3 ms` | `40.0 ms` | `~527.5 MiB` |
| Campaign `Human01.w3m` (`default` gfx) | `15.0 – 16.4` | `0.6 – 2.9 ms` | `42.0 – 43.9 ms` | `~438.9 MiB` |
| Campaign `Prologue01.w3m` (baseline) | `5.4` | `3.0 ms` | `78 ms` | `454.9 MiB` |
| Campaign `Prologue01.w3m` (`759e5ec` + `d6f15c0`) | **`8.6 – 9.3`** (`+72%`) | `2.1 ms` | `58 – 60 ms` | `~453 MiB` |

### 6.2 Measured Server Bottlenecks (`Prologue01.w3m`, `5,684` edicts)
* `G_UpdateClientSelections()`: **`22.5 ms → 1.4 ms`** (`16×` faster after single-pass rewrite in `759e5ec`).
* `SV_BuildClientFrame()`: **`25.13 ms → 15.45 ms`** (`num_ents: 1024 → 76`, `avg_bytes: 10,326 → 864 B` after distant static-prop fast-skip & avoiding `entityState_t` copies in `d6f15c0`).
* Remaining hotspots: `G_RunEntities()` (`~29.0 ms`), `SV_WriteFrameToClient()` / `G_WriteClientDatagram()` (`~15.9 ms`).
* `com_server_worker=1` stays `async=0` during cutscenes because `CL_LocalServerWorkerReady()` requires `client_ui_state == CLIENT_UI_GAME`.

### 6.3 Observed Patch 1.26a Campaign Gaps
* Both `Prologue01.w3m` and `Human01.w3m` enter `CLIENT_UI_CINEMATIC` (`ui_state=2`, `uiflags=0xfffffffb`) with a blank cinematic subtitle bar; pressing `Select` (`ESC`) restores HUD (`uiflags=0x4`, `hidden_bit=0`) after `2fb0f00`.
* `Human01.w3m` also exhibited Hero/unit pathfinding collisions (`hero stuck on soldiers`).
* `Prologue01.w3m` camera snaps back when cutscene JASS timers/pans continue after forcing `UI_ShowInterface(true)`.

### 6.4 Tooling Notes
* **`image-generator` reference images**: Copy uploaded images from hidden `.user_uploaded/` into a normal artifact path (e.g., `<artifactDir>/ref_wc3.jpg`) before invoking `image-generator`.
* **Host Python `pty` helper**: `sshpass` is not installed on the Linux Mint host; use `scripts/r36h_run_map.py` (stdlib `pty` + `ssh`). Avoid `\"` inside Python `<3.12` f-string expressions.

