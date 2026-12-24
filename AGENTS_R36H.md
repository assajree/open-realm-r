# AGENTS_R36H.md — OpenWarcraft3 (`open-realm-r`) R36H / R36S Operational Guide

This document defines the R36H-specific operational rules and guardrails for the **`r36h-port`** branch of [`assajree/open-realm-r`](https://github.com/assajree/open-realm-r). Upstream rules live in [`AGENTS.md`](./AGENTS.md), and verified hardware/OS/input/build knowledge from `nfsu2`, `sims1`, and live `openwarcraft3` testing lives in [`R36H_KNOWLEDGE.md`](./R36H_KNOWLEDGE.md).

---

## 1. Upstream Git Hygiene
* Remote **`upstream`** points to `corepunch/open-realm` with push disabled (`no_push`).
* Remote **`origin`** points to `assajree/open-realm-r`.
* Keep R36H-specific files isolated from upstream code wherever possible:
  * `AGENTS_R36H.md`, `R36H_KNOWLEDGE.md`
  * `docker/` (`Dockerfile.aarch64`, `build-aarch64.sh`)
  * `ports/` (`wc3.sh` and future R36H gamepad/config assets)
  * `dist/` and `build/` must remain **git-ignored** (never commit compiled binaries or retail MPQs).
* Only make minimal, cleanly scoped edits to upstream files (`AGENTS.md`, `client/cl_input.c`, etc.) when strictly needed for R36H support.

## 2. Original Game Files Protection (Read-Only Rule)
* Host Warcraft III directory: `/mnt/d/Game/Warcraft III` (Patch 1.26a, `war3.mpq`, `War3x.mpq`, `War3xlocal.mpq`, `War3Patch.mpq`, `Maps/`, `Campaigns/`).
* **Never modify, move, or overwrite** files inside `/mnt/d/Game/Warcraft III`.
* On R36H, store user-supplied game data under `/roms/ports/openwarcraft3/gamedata/` (read-only) and redirect runtime `HOME`/saves/logs into `/roms/ports/openwarcraft3/home/` and `run.log`.

## 3. Communication, Console UI & Launcher Standards
1. **User Communication Language (Thai)**: Always communicate, explain steps, and report results to the user in **Thai (ภาษาไทย)**. Technical terms, symbols, paths, commands, source code, comments, and git commit messages remain in English.
2. **Handheld Console Output (English Only, Unix LF)**: Every `.sh` launcher or TUI script under `ports/` must output **100% English** and use **Unix LF (`\n`)** line endings to avoid framebuffer font corruption.
3. **Frontend Restart Ban**: **Never** run `systemctl restart playfe.service` or `systemctl restart emulationstation.service` from inside any menu-launched script (causes a 90s systemd cgroup deadlock). Simply `exit 0`; `playfe` automatically reclaims the display.
4. **No Recursive Auxiliary `.sh` Scripts**: On `playOS`, `playfe` recursively scans `/roms/tools/` (and expects single-entrypoint launchers in `/roms/ports/`). Keep only the essential user-facing `.sh` entrypoint(s) under `ports/`.
5. **Safe `pidof` Check & Atomic Deployment**:
   * Before replacing binaries on R36H, always check running state with **`pidof openwarcraft3`** (never `pgrep -f`, which matches the SSH `bash -c` command itself, and never `pgrep -x` on >15-char names).
   * To avoid Linux **`ETXTBSY` (Text file busy)** when updating binaries/libraries, upload as `<file>.new`, `chmod 755`, then `mv -f <file>.new <file>`.
6. **Orphan `gptokeyb` Prevention**: If a launcher or TUI ever uses `gptokeyb`, unconditionally clean up prior instances (`killall -9 gptokeyb 2>/dev/null || true`) on startup and exit to prevent duplicate uinput devices / double inputs.
7. **TUI Standards**: Use `dialog --menu --default-item` (never `--radiolist`, since gamepad `A`/`Enter` submits pre-checked defaults instead of the highlighted row).
8. **Dynamic Frontend A/B Mapping**: When building menu/TUI tools, resolve OK/Cancel dynamically:
   * Priority 1 (`playfe`): `/home/ark/.config/playfe/playfe.cfg` (`swap_ab=true` → A=OK/B=Back; `false`/unset → B=OK/A=Back).
   * Priority 2 (`ArkOS`/ES): `/home/ark/.emulationstation/es_settings.cfg` (`InvertButtons`) or `/var/cache/Switch_AB`.

## 4. R36H Hardware & Gamepad Invariants
* **Device**: R36H (`HL-R36H-V20`) / R36S — **RK3326** (Quad Cortex-A35 @ 1.3 GHz, `aarch64`), **Mali-G31 MP2** (**GLES 3.2 `v1.r13p0`**, **no Vulkan**), **1 GB DDR3L RAM**, **`640×480`** 4:3 IPS display.
* **OS / Frontend**: `playOS` (Debian 13 Trixie `arm64`, Kernel `4.4.189`), `playfe`, ports at `/roms/ports/`.
* **SSH Access**: `ark@playos.local` (fallback dArkOS: `ark@svvv.local`), port `22`, pass `ark`, escalate via `sudo`. Only ask for manual IP if mDNS fails.
* **Gamepad Hardware (`GO-Super Gamepad`, `Vendor=484b Product=1100`)**:
  * Evdev button indices follow ascending keycode order: **`b0`=B (South/304), `b1`=A (East/305), `b2`=X (North/307), `b3`=Y (West/308)**.
  * **Never invert X/Y** (`BTN_NORTH` 307 precedes `BTN_WEST` 308).
  * Note separate keyboard device: `odroidgo3-keys` (`event3`, `Vendor=0001 Product=0001`).

## 5. Build & Verification Rules
* Always build ARM64 binaries using **`./docker/build-aarch64.sh`** (`open-realm-r36h-aarch64-build:latest`, Ubuntu 22.04 `aarch64` cross-sysroot):
  * Target: `BUILD=release GL_BACKEND=gles3 MSAA=0 FFMPEG=0 openwarcraft3` with `-o renderer/conchars_sysfont.h` (skips running cross-compiled `img2sysfont` on host).
* After every cross-build, verify:
  * `ELF64` / `AArch64` and `RUNPATH: [$ORIGIN/../lib]`
  * `Max GLIBC <= 2.35` (compatible with `playOS` Debian 13 `arm64`)
  * `dist/ports/wc3.sh` uses Unix LF and `chmod 755`.
* On-device smoke verification must inspect `/roms/ports/openwarcraft3/run.log` for:
  * `SDL video driver is "KMSDRM"`
  * `GL_RENDERER: Mali-G31` and `GL_VERSION: OpenGL ES 3.x`
  * Direct texture uploads (`RGBA=direct BGRA=direct`) and shader compilation success.

### SSH-Driven KMSDRM Test Workflow (Distinct from Menu-Launched Scripts)
* **Menu-launched scripts (`ports/*.sh`)**: Still **never** call `systemctl restart/stop playfe.service` (causes 90s systemd cgroup deadlock).
* **External SSH test runs** (e.g., `scripts/r36h_run_map.py`): Never launch a KMSDRM game on top of an active `playfe.service` (causes DRM master, audio, and input contention). Always wrap with `trap` so `playfe.service` restarts automatically on exit:
  ```bash
  trap 'echo ark | sudo -S systemctl start playfe.service >/dev/null 2>&1' EXIT INT TERM
  sudo systemctl stop playfe.service
  sleep 1
  env R36H_UI_LOG=1 /roms/ports/wc3.sh +map "Maps/Campaign/Prologue01.w3m"
  ```

### `GO-Super Gamepad` SDL2 Mapping & `Vol+` Hardware Quirk
* SDL2's built-in mapping for `GO-Super Gamepad` (`1900bb3e4b4800000011000000010000`) on `playOS` **omits `back`, `start`, `leftstick`, and `rightstick`**. Always export `SDL_GAMECONTROLLERCONFIG` with `back:b12,start:b13,leftstick:b14,rightstick:b15` in `ports/wc3.sh`.
* **Verified Quirk:** On this R36H unit, pressing **Volume Up (`Vol+`)** triggers **`b15`** (`rightstick`). Avoid binding critical gameplay actions to `rightstick` without re-verifying raw evdev button codes.

### NTFS Search Hygiene
* Never run unbounded `find` over `/mnt/d/r36h/<project>` (slow NTFS traversal over `target/`/`build/`). Always scope to targeted subdirectories (e.g., `ports/`, `client/`, `games/warcraft-3/`).
