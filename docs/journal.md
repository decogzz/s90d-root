# Journal

## 2026-10-24

- Confirmed TV over SDB (port 26101, Developer Mode on): model `QN77S90DAEXZX`,
  `platform_version 9.0`, sdbd 2.2.31. Raw `shell:` service opens then closes
  immediately — matches the documented restricted-shell behavior; the injected
  one-shot (`SVE-2025-50109`) is the only path.
- Plan confirmed with the user. Guardrail: no persistent TV-side changes.
- Repo created under github.com/decogzz as the work home:
  `github.com/decogzz/s90d-root`, local clone `/root/projects/s90d-root`
  (remote `origin` via SSH alias `github.com-personal`), `main` pushed
  (initial commit `145a69f`). Visibility: Public — user decision, keep as-is
  (HTTPS clone URLs keep working).

### Host setup (step 1)

- [x] Download `samsung-tv-root-0.0.12-windows-x86_64.zip` to `tools/downloads/` (gitignored) — sha256 verified
- [x] `sdb.exe` obtained: standalone `sdb_4.2.36_windows-64.zip` package from
      download.tizen.org (no full Tizen Studio needed), installed to
      `C:\Users\decog\s90d-root\tools\tizen-sdb\`
- [x] `samsung-tv-root.exe --sdb ... doctor` → Ready: yes (payloads common/common31/qn90b/qn90f)
- [x] `sdb connect 192.168.50.36:26101` → `device QN77S90DAEXZX`

### Foothold (step 2, go/no-go) — PASSED

- [x] `archive-root probe 192.168.50.36` → **uid 0, euid 0, gid 0, egid 0,
      cap_eff 0000003fffffffff, smack User, .NET 6.0 runtime**.
      Preflight: `/usr/bin/dotnet cap_setgid,cap_sys_admin=ei`,
      `/usr/sbin/sdbd-tarlauncher cap_setgid,cap_setuid=eip`.
      `system files unchanged: yes`, `staging cleaned: yes` (guardrail held).
      Stock v0.0.12 archive route works on the S90D — no couchroot-style
      adaptation needed.
- Gotchas hit along the way (for future reruns):
  - First probe runs failed because the TV→host callback was blocked until the
    Windows firewall "Allow" rules for `samsung-tv-root.exe` were approved;
    each failed callback leaves a TV-side bash hung on `/dev/tcp` for ~2 min
    (TCP SYN retries), clogging sdbd's appinstall path. Wait ~2 min after any
    callback failure.
  - The shell-injection timing check needs `delta >= 1.5s`; a slow first
    control call (first-call setup) can eat the margin — just rerun.
  - Windows host needs `openssl` on PATH: Git for Windows ships one at
    `C:\Program Files\Git\usr\bin\openssl.exe`; `run-probe.bat` on the Windows
    side prepends it.

### Root (step 3) — proven by probe and by the daemon

- [x] The probe performs the full archive-launcher root acquisition (bind-mount
      sdbd public.pem + passwd view, tarlauncher --to-command as uid 0) and
      cleans up. Evidence captured above.
- [x] Host controller daemon (`model = "archive"`) acquired a live session:
      `uid=0 euid=0 gid=0 egid=0 cap_eff=0000003fffffffff smack=User`
      (pid 25404, 2026-10-24 15:11). `execute s90d id` works over that lease.

### Controller + mods (steps 4-5)

- [x] Service census on the TV (145 running services) — see
      `evidence/2026-10-24-census.md`. Memory baseline: 1816840 kB total,
      ~42 MB free, swap 91% used.
- [x] Debloat applied via volatile `systemctl mask --runtime --now` (lives in
      `/run/systemd/system/`, zero persistent changes, all reversible by TV
      reboot). User-selected groups: ads/telemetry/ACR, auto-update, voice AI.
      24 services were masked. **The list is data-driven now:** the single source is
      `config/debloat.services` (one service per line: `group | unit | what it
      does`); `scripts/debloat.py sync` regenerates `config/daemon.example.toml`,
      `tools/windows/run-mask-apply.bat` and the README table from it, and
      `--win-config` refreshes the live Windows `config.toml`. To change what
      gets disabled, edit the services file and re-run sync.
      Evidence: `evidence/2026-10-24-masks-applied.md`.
- [x] RAM: available 208 MB → 375 MB (~167 MB freed) right after masking.
- [x] Controller daemon: archive-route backend landed on
      `decogzz/samsung-tv-root` branch `archive-daemon` (commits `f5a33e6`,
      `9240e9f`). Runs from source on Windows via `uv` + the v0.0.12 common
      payloads. `post_root_commands` re-applies the 24 `/run` masks on every
      successful acquisition (verified: `adagent-service` `masked-runtime` /
      `inactive`, RAM available ~340 MB). The 6-minute watcher was stopped
      and its Startup entry removed so it does not fight the daemon for SDB.
      Retry delays are 30/60/90/120s — faster retries clog sdbd.
- [x] `remote devices s90d` works on the live lease. Bluetooth remote is
      kernel name `Smart Control` (`/dev/input/event3`). Free My TV app id
      is `FreeMyTVio.FreeMyTV`.
- [x] Home-key remap — DONE and verified end to end (2026-10-24):
      - Twist: the BT remote's keys do NOT arrive on `Smart Control`
        (`event3`) — that node stayed silent through every press. A raw
        `dd` capture across candidate nodes (`event0/1/3/4/5`) showed Home
        arriving on `wt61p807 rc device` (`/dev/input/event1`) as
        `EV_KEY code 63` = `XF86Home` (confirmed against
        `/usr/share/X11/xkb/tizen_key_layout.txt.tv`).
      - Two bugs fixed along the way (`decogzz/samsung-tv-root`
        `archive-daemon` commit `121bb20`): the archive root agent only
        accepts WRITEFILE inside its per-session staging directory, so the
        remote-input token write to the shared model directory killed the
        root connection 20 ms after acquisition (looping retry-wait).
        Fix: `RootAgentConnection.writable_directory` + token writes moved
        there (remote + native events); qn90b/qn90f unaffected.
      - Final config: device `wt61p807 rc device` (filter mode, uinput
        forwarding) + rule
        `{ device = "wt61p807 rc device", key = "XF86Home", action = "app.launch", app = "FreeMyTVio.FreeMyTV" }`.
      - Verified: Home press → `decision: blocked`, action `app.launch`
        `ok: yes` ("successfully launched pid = 13793"), TV fullscreen appid
        flips `com.samsung.tv.csfs` → `FreeMyTVio.FreeMyTV`; all other keys
        (Right/Down/Up/Back) forward natively. Remote behaves normally,
        only Home is remapped.
      - SSDP presence detection is flaky on this LAN; if the daemon sits in
        `idle` after start, `daemon-cmd.bat root acquire s90d` forces it.

## 2026-10-25

- **"Home key back to stock + root gone" — root cause: standby, NOT a cold
  boot.** Kernel uptime 3.7 days (same boot since 2026-10-21 14:56); the
  /run mask symlinks still carried yesterday's timestamps — /run was never
  wiped. What died overnight: the daemon's root lease + remote filter,
  because standby tears down the TV network and the SDB connection with it.
  The daemon's 4 retries (20:02–20:07) all failed while the TV slept
  ("SDB device not listed"), then it gave up for good; SSDP presence was
  too flaky to wake it when the TV came back.
- **Implication (design):** standby is the DAILY case. Masks survive standby;
  only the root lease + Home remap must be reacquired every time the TV
  wakes. Cold boot (rare: unplug / menu restart / long-press power / fw
  update) additionally wipes /run masks. Both are covered by one mechanism:
  reacquire on "SDB port just became reachable" — the port-poll watcher
  (pending decision), since daemon retries assume a briefly-busy TV, not a
  sleeping one, and SSDP is unreliable on this LAN.
- Forced `root acquire` at 08:31 (pid 7389, uid 0, full caps): all 24 masks
  verified `masked-runtime`/inactive|failed, RAM ~328 MB available, remote
  filter active on `wt61p807 rc device`, Home→FreeMyTV rule re-armed.

### Wake watcher (self-healing host stack) — 2026-10-25

- Built `tools/windows/s90d-root-wake-watcher.ps1` + `install-wake-watcher.cmd`
  (+ `stop-wake-watcher.ps1`): a 2-minute loop that heals the whole host
  stack — 1) daemon not answering → restart via `start-daemon.bat`;
  2) TV SDB port closed → wait for wake; 3) port open but daemon not rooted
  → `root acquire` (resets the daemon's dead retry state; acquire_now
  verified in source to clear attempt/retry-index and return immediately
  on a healthy lease). The daemon stays the only SDB client — the watcher
  only polls TCP 26101 and talks to the daemon's local control API.
- Gotchas fixed while testing: cmd.exe quoting mangled daemon-cmd args
  (call the bat directly with `&` instead); UNC cwd from WSL broke the bats
  (`Set-Location C:\Users\decog\s90d-root` at startup); old mask-watcher
  Startup entry removed so only the wake watcher remains.
- Deployed on the Windows host (pid 15136, Startup entry installed).
  Verified steady state: daemon rooted + TV reachable → watcher correctly
  silent across cycles; logs only on action.
- This closes the standby gap: TV wake → port opens → acquire (~40 s) →
  Home→Free My TV re-armed; masks only need re-applying after a true cold
  boot (post_root_commands handles that in the same acquire).

### Discover recommendations — 2026-10-25

- New `recommendations` group in `config/debloat.services`. These are the
  services that fill Smart Hub Discover, including Recommended for you:
  ContentServiceManager, content-tiles-provider, content-grab-service (and
  its path), content-db-provider, csf-content-engine, preview-updater, and
  pisa-service (plus its path and socket, so personalization cannot restart
  itself). 34 services were masked. Same runtime mask as the rest: gone until a
  cold boot, reapplied by the daemon. The Hub shell itself is untouched.
- Applied on the TV the same minute. content-db-provider, csf-content-engine,
  and pisa-service stopped and stayed down. ContentServiceManager,
  content-tiles-provider, and preview-updater are service apps with
  `auto-restart="true"`, so the app manager (`amd`) brings those three
  processes back even though their units are masked. They no longer have the
  content database, content engine, or personalization service behind them.
  Left them that way on purpose: `pkgcmd -D` would disable them across a
  reboot, which breaks the volatile-only guardrail.
- The rows were still on screen because they live in the tile database
  (`.preview.db`, titles "Recommended for You",
  "COM_TV_SID_EDEN_RECOMMENDED_FOR_YOU", "Today's Top Picks for You",
  "Good afternoon") and the app manager had restarted the writers. Froze
  contentservicemanager and content-tiles-provider, deleted those sections,
  and reloaded Discover. `post_root_commands` now does the same freeze and
  delete after each root acquire. Still volatile: a reboot brings the real
  binaries and the rows back until the daemon acquires again.
- The row was still on screen because Discover does not read that tile
  database. It reloads `tvplus_foryou` from
  `home.media` `coba.db` into its own UI database. Deleted that For You
  tree and the recent-section pointer, then reloaded Discover. The
  Discover tab's first row is now only Now Playing. Live's Recommended
  for You rail is the `tvplus` section in that same `coba.db` (the section
  id changes, so the delete is by the `tvplus` parent). Clearing it and
  reloading the hub leaves Live on the guide.
- Games and Daily+ are left-rail categories. The sidebar rebuilds them on
  start while `com.samsung.tv.lifeplus`, `com.samsung.tv.gamehome`, and
  `com.samsung.tv.home.game` are visible. The one-shot covers those three
  with an empty directory and restarts the sidebar, so the rail keeps
  account, Search, Home, Settings, and Privacy Choices. A reboot drops
  the covers.
- Apps tab categories removed: Recommended (including Provided by
  Samsung), Editor's Choice, Health & Fitness, Lifestyle Apps, Gaming,
  Popular this week, What's New, Group Content, and Genre. Downloaded App
  and Settings stay. Deleting them from the Hub database was not enough.
  Opening the Apps tab runs `CompAppsTab`, which refills those rows from
  `/home/owner/share/AppsTab/dataCache/DataCache.dat` and from the store
  server. The first bind was invisible to the Hub: the root shell is a
  different mount namespace, and the Hub kept reading the full cache.
  The trimmed cache is now bind-mounted read-only in the TV's own
  namespace, which is the one the Hub reads. A small
  watcher deletes the rows again if a Hub start still rewrites them.
  The rows on screen were kept by the Smart Hub shell (`csfs`), which
  had already built the Apps tab in memory. The shell was restarted
  after the trimmed Hub cache was in place. Reboot clears the bind and
  the watcher; the next root acquire puts both back.
- App Settings opened nothing because the click launches the Apps store
  on its settings page, and a trimmed copy of the store's
  `local-storage.dat` made that process exit before the page was drawn.
  That bind is off. The store's own file stays. The Hub still reads the
  trimmed Apps-tab cache, so the promo rows stay gone. The settings
  click itself was only showing "Preparing... Please try again later."
  because the Apps component is still a placeholder; the click now takes
  the real launch path. Reboot clears that until the next root acquire.

### More of the leftover services — 2026-10-25

- Masked the leftovers that nothing else requires: AI data store, content
  analysis, KPI metrics, the emergency log transmitter, Samsung Experience
  Service, user presence, Wi-Fi presence (and its path), web-app background
  update (and its path), factory test automation (and its path), and the
  debug menu. 47 services were masked.
- Left two alone. `org.tizen.tv.factory-service` is required by `comss`, and
  the input switcher is ordered after it. `issue_report_agent` is required
  by `devicetracker`. Stopping either one would take the service that
  depends on it down the next time that service starts.

### One repo, one launch — 2026-10-25

- The controller source now lives in `controller/`. `launch.bat` is the
  only start command: it downloads `sdb`, uv, and the v0.0.12 payloads
  on first run, starts the daemon, and acquires root. Those downloads
  stay gitignored.

### Optional daemons — 2026-10-25

- Masked the leftovers that nothing on the picture, sound, input, app, or
  network path requires: connection logs, device tracking and the problem
  report agent that only the tracker requires, panel rotation (and its
  socket), the USB-insert popup, Ambient mode, Game Bar, gamepads (and the
  driver and D-Bus name that start them), recordings, premium VOD, the
  soundbar link, Control4-style discovery, and multi-brand remote mode
  (and its path). 64 services masked.
- Casting and screen sharing stay: AirPlay, Google Cast, Smart View, audio
  share, AllShare, screen sharing, Wi-Fi Direct, the wireless camera, the
  multi-screen framework, the peer viewer, and mDNS.
- `org.tizen.tv.factory-service` still stays. `comss` requires it.

## 2026-11-05

- **"Exploit overridden, no cold restart" — root cause: the TV DID cold
  boot, on 2026-11-04 22:44 CST, ~11 days after the 2026-10-25 session.
  Evidence (live, over archive-root): `/proc/uptime` 67882 s (~18.9 h),
  and `/run/systemd/system/default.target.done` stamped
  `2026-11-04 22:44:00` — that file only appears at a fresh systemd boot.
  The user's Samsung "privacy notice" at about that time fits a
  cloud-pushed restart/policy nudge (Samsung can reboot the set
  server-side); nothing on the TV was "overridden" — `/run` is a tmpfs,
  the reboot wiped the runtime masks, and every masked service came
  back running (verified pre-apply: `adagent-service disabled/active`,
  `scs-agent enabled/active`).
- Note: `swu-auto-upgrade` was masked, so a *local* firmware auto-update
  is unlikely; a remote/cloud restart is the probable trigger. Dev Mode
  and sdbd survived (SDB reachable, root acquire worked first try).
- **Fixed by re-running the one-shot** (`scripts/inspect-tv.py` → same
  mask loop + HOLD + `id` as `launch.bat`): all 64 masks reapplied
  (`masked-runtime`), Discover/Apps DB clears + bind mounts + apps
  watcher re-established, `uid=0`, RAM available back to ~389 MB.
  Guardrail held: `system files unchanged: yes`, `staging cleaned: yes`.
- Ops note: the Windows clone at `C:\Users\decog\s90d-root` had drifted
  (missing `controller/`, `daemon-cmd.bat`); re-synced from WSL before
  running. `tools/` downloads (sdb, uv, payloads) survived.


### One shot, no Home remap — 2026-10-25

- The Home key is not remapped. It opens Smart Hub. The Windows daemon that
  was holding that rule is stopped, and the config no longer has the rule.
- `launch.bat` takes root, applies the debloat list, and exits. It does not
  leave a process running on Windows. A TV cold boot clears the masks;
  run `launch.bat` again after one.

## 2026-11-15

### One folder, run from the WSL share

- **Single clone.** The repo now lives only in WSL
  (`/root/projects/s90d-root`, reached from Windows as
  `\\wsl.localhost\Ubuntu\root\projects\s90d-root`). The Windows copy at
  `C:\Users\decog\s90d-root` was deleted: its `config.toml` was
  byte-identical to this one, its `logs\` and the `inspect-lite` /
  `inspect-net` / `inspect-tv.bat` diagnostics were salvaged into this
  clone first, and it held no unique commits. The Startup folder had no
  s90d entries left.
- **How it runs from the share:** everything `launch.bat` drives is a
  Windows binary (`uv.exe`, `sdb.exe`, the payloads); the share only
  stores them, and the TV→host callback address is auto-detected from the
  route to the TV (`route_callback_host`), so it stays this PC's Windows
  NIC (192.168.50.129) as long as the process runs on Windows. `cmd`
  cannot `cd` into a UNC path, so `launch.bat` now opens with
  `pushd "%~dp0"`, which maps a drive letter (Z: during the test).
  Running from inside WSL stays unsupported (NAT).
- **venv split.** `controller\.venv` in the repo is the WSL/Linux one.
  `launch.bat` (and every other bat that calls `uv.exe`) now sets
  `UV_PROJECT_ENVIRONMENT=%LOCALAPPDATA%\s90d-controller-venv`, so the
  Windows virtualenv is built outside the repo and never clobbers it.
- `scripts/debloat.py sync --win-config` is `--live-config` now: it
  refreshes the live `config.toml` at the repo root, which is the only
  copy. The generated `tools/windows/run-mask-apply.bat` uses
  `%~dp0`-relative paths — the old generated one pointed at a `C:\` path
  that existed on neither machine — and extracts the standalone root tool
  from the release zip on first use (pre-extracted here).
- **Live-validated from the mapped share:** `pushd` + `launch.bat` built
  the `%LOCALAPPDATA%` venv (14 packages), acquired root first try,
  re-applied all 64 masks + the Discover/Apps cleanup, `id` printed
  `uid=0(owner) gid=0(root)`, `system files unchanged: yes`,
  `staging cleaned: yes`. The run also demonstrated the stop-daemon step:
  it killed two orphaned `python.exe` and one `samsung-tv-root.exe` left
  by an earlier interrupted attempt.
- **Daily recipe:** Start → `cmd` → `pushd
  \\wsl.localhost\Ubuntu\root\projects\s90d-root` → `launch.bat`. Never
  from WSL itself, and never by double-click (the window closes before
  the output can be read).
