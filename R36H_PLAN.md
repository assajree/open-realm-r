# R36H_PLAN.md — `open-realm-r` R36H Port Roadmap

Active roadmap for bringing proven R36H features from `sims1`, `nfsu2`, and `tools` into **`openwarcraft3`** on branch `r36h-port`.

---

## Completed Baseline
- [x] Fork `corepunch/open-realm` → `assajree/open-realm-r` (`upstream` `no_push`, branch `r36h-port`)
- [x] Docker ARM64 GLES3 cross-build (`docker/Dockerfile.aarch64`, `docker/build-aarch64.sh`)
- [x] Verified first live boot on R36H (`Mali-G31`, `GLES 3.2 v1.r13p0`, `640×480@60`, `Prologue01.w3m`)
- [x] Complete `GO-Super Gamepad` SDL2 mapping (`back:b12`, `start:b13`, `leftstick:b14`, `rightstick:b15`)
- [x] Free Cursor Mode (`cl_gamepad_free_cursor`: Left Stick = mouse, Right Stick = camera pan, `L3` = toggle)
- [x] Consolidated platform & TUI standards ([`AGENTS_R36H.md`](./AGENTS_R36H.md), [`R36H_KNOWLEDGE.md`](./R36H_KNOWLEDGE.md))

---

## Planned Features (from `sims1` / `nfsu2` / `tools`)

### 1. FPS & RAM Profiling Logger *(In Progress)*
- Add lightweight opt-in FPS + `VmRSS` logger (`R36H_FPS_LOG=1` or `cl_fps_log 1`) in `client/cl_main.c` logging every 2 seconds to `stderr` / `run.log` with zero overhead when disabled.
- Follow-up: optional on-screen FPS overlay for live gameplay benchmarking (Campaign & DotA).

### 2. `WC3_Config.sh` TUI Config Tool *(In Progress)*
- Follow [`R36H_KNOWLEDGE.md`](./R36H_KNOWLEDGE.md) §5 (native Linux `dialog` on `/dev/tty1` + `gptokeyb`, zero `fb0_mirror`, dynamic A/B mapping, Multi-Config loop, pure ASCII English, Unix LF).
- Settings managed in `/roms/ports/openwarcraft3/r36h.cfg` (read by `ports/wc3.sh`):
  - Control Mode (`Free Cursor` vs `RTS Camera`)
  - Cursor Speed (`280` / `380` / `480` / `600`)
  - Camera Scroll Speed (`800` / `1400` / `2000`)
  - Selection Limit (`12` classic / `24` modern)
  - FPS/RAM Logger (`0` / `1`)
  - Audio Driver (`alsa` / `auto`)
  - Maintenance (view/clear `run.log`, reset `r36h.cfg`)

### 3. `playfe` Cover Art (`512×512`)
- Add `ports/images/wc3-thumb.png` and `ports/images/WC3_Config-thumb.png` (`512×512` PNG) matching `playfe` stem rules.

### 4. On-Screen Keyboard (OSK)
- Add an `R3`-togglable OSK overlay (patterned after `sims1`) for entering player names, save names, chat, and Quake console commands on R36H.

### 5. Thai Localization Fonts (`NotoLoopedThai`) *(Assets Staged)*
- Stage `NotoLoopedThai-Regular.ttf` and `NotoLoopedThai-Bold.ttf` under `ports/fonts/` for future Thai text rendering / custom Thai maps.
