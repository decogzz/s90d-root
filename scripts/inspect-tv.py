#!/usr/bin/env python3
"""Acquire volatile root once and print live TV state: uptime, /run mask state.

No persistent changes. For diagnosis only.
"""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

import debloat  # noqa: E402


def main() -> int:
    host = os.environ.get("TV_IP", "").strip()
    sdb = os.environ.get("SDB", "").strip()
    payload = os.environ.get("SAMSUNG_TV_ROOT_COMMON_PAYLOAD_DIRECTORY", "").strip()
    if not all((host, sdb, payload)):
        print("TV_IP / SDB / payload env vars required", file=sys.stderr)
        return 1

    services = debloat.parse()
    cmds = [
        # --- diagnosis, before anything is touched ---
        "echo '--- uptime/kernel ---'; cat /proc/uptime; uname -a; date",
        "echo '--- /run mask dir ---'; ls -la --full-time /run/systemd/system/ | head -80",
        "echo '--- sample mask states ---'; for s in adagent-service.service scs-agent.service pushd.service ContentServiceManager.service swu-auto-upgrade.service; do echo \"$s: $(systemctl is-enabled $s 2>&1)/$(systemctl is-active $s 2>&1)\"; done",
        "echo '--- dev mode / recent svc log timestamps ---'; stat /run/systemd/system | head -3; ls -lt /run/systemd/system/ | head -15",
        # --- reapply everything as usual ---
        debloat.mask_loop(services),
        debloat.HOLD,
        "id; free -m | head -2",
    ]
    exe = str(ROOT / "controller" / ".venv" / "bin" / "samsung-tv-root")
    if not Path(exe).is_file():
        exe = "samsung-tv-root"
    argv = [
        exe, "--sdb", sdb, "archive-root", "root", host,
        "--command-timeout", "150",
        "--payload-directory", payload,
    ]
    for c in cmds:
        argv.extend(["--command", c])
    print(f"Running diagnosis+apply on {host} ({len(services)} masks).")
    return subprocess.call(argv)


if __name__ == "__main__":
    sys.exit(main())