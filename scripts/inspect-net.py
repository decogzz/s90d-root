#!/usr/bin/env python3
"""Root once, dump the TV's configured cloud/update/telemetry endpoints.
Read-only inspection: no TV-side changes."""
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
        "echo '=== fota/update config ==='; "
        "grep -rEoh 'https?://[a-zA-Z0-9.-]+' /etc/fota* /opt/etc/fota* /usr/etc/fota* /etc/default/fota* 2>/dev/null | sort -u; "
        "grep -rEoh 'https?://[a-zA-Z0-9.-]+' /opt/usr/apps/*/bin/*.conf /etc/*.conf 2>/dev/null | sort -u | head -60",
        "echo '=== push/mqtt/smartthings servers in unit files ==='; "
        "grep -rEho 'https?://[a-zA-Z0-9.-]+' /etc/systemd/system/ /usr/lib/systemd/system/ 2>/dev/null | sort -u | head -80",
        "echo '=== current connections ==='; "
        "netstat -tnp 2>/dev/null | grep ESTABLISHED | head -40",
        "echo '=== resolv ==='; cat /etc/resolv.conf 2>/dev/null; cat /etc/hosts 2>/dev/null",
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