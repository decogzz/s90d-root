#!/usr/bin/env python3
"""Root once, print uptime + /run/systemd/system listing only."""
import os
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def tool_path() -> Path:
    name = "samsung-tv-root.exe" if os.name == "nt" else "samsung-tv-root"
    beside = Path(sys.executable).with_name(name)
    if beside.is_file():
        return beside
    return Path(name)


def main() -> int:
    host = os.environ["TV_IP"].strip()
    sdb = os.environ["SDB"].strip()
    payload = os.environ["SAMSUNG_TV_ROOT_COMMON_PAYLOAD_DIRECTORY"].strip()
    cmds = [
        "cat /proc/uptime; uname -a; date; echo '--- /run/systemd/system ---'; ls -la --full-time /run/systemd/system/ | head -40; echo '--- mount runtime ---'; stat -c '%n %y' /run/systemd/system 2>/dev/null; ls -l /run/systemd/system/adagent-service.service 2>&1; echo '--- fw version ---'; cat /etc/model_info 2>/dev/null; cat /etc/os-release 2>/dev/null | head -3",
    ]
    argv = [
        str(tool_path()), "--sdb", sdb, "archive-root", "root", host,
        "--command-timeout", "150",
        "--payload-directory", payload,
    ]
    for c in cmds:
        argv.extend(["--command", c])
    return subprocess.call(argv)


if __name__ == "__main__":
    sys.exit(main())