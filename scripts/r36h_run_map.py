#!/usr/bin/env python3
"""Helper script: stop playfe -> run openwarcraft3 map on R36H -> always restart playfe."""
import os
import pty
import select
import sys
import time


def run_ssh(host, user, pw, cmd, timeout=180):
    pid, fd = pty.fork()
    if pid == 0:
        os.execvp(
            "ssh",
            [
                "ssh",
                "-o", "ConnectTimeout=4",
                "-o", "StrictHostKeyChecking=no",
                "-o", "UserKnownHostsFile=/dev/null",
                f"{user}@{host}",
                cmd,
            ],
        )
    buf = b""
    sent_pw = False
    end = time.time() + timeout
    while time.time() < end:
        r, _, _ = select.select([fd], [], [], 0.5)
        if r:
            try:
                data = os.read(fd, 4096)
                if not data:
                    break
                buf += data
                if not sent_pw and b"password:" in buf.lower():
                    os.write(fd, (pw + "\n").encode())
                    sent_pw = True
            except OSError:
                break
    os.close(fd)
    os.waitpid(pid, 0)
    return buf.decode(errors="replace")


def main():
    map_path = sys.argv[1] if len(sys.argv) > 1 else "Maps/Campaign/Prologue01.w3m"
    extra = " ".join(sys.argv[2:])
    host = os.environ.get("R36H_HOST", "playos.local")
    # Runs foreground inside SSH with trap EXIT so playfe ALWAYS restarts when the game exits.
    cmd = f"""
trap 'echo ark | sudo -S systemctl start playfe.service >/dev/null 2>&1; echo PLAYFE=$(systemctl is-active playfe.service)' EXIT INT TERM
killall -KILL openwarcraft3 2>/dev/null || true
echo ark | sudo -S systemctl stop playfe.service
sleep 1
env R36H_UI_LOG=1 /roms/ports/wc3.sh +map "{map_path}" {extra}
"""
    print(f"[r36h_run_map] host={host} map={map_path}")
    out = run_ssh(host, "ark", "ark", cmd, timeout=3600)
    print(out)


if __name__ == "__main__":
    main()
