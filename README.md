# n2wifi

**A headless Wi-Fi manager: scan, pick, connect, switch, roll back — without ever
touching a screen.**

One single file that drives **Android** (chroot / terminal, no screen, no APK),
**NetworkManager** distros and plain **wpa_supplicant** systems alike. Ships a
**full-screen bilingual menu**, and can be summoned from your computer with one word.

`version 2.4.1` · `Python 3.6+ / stdlib only` · `MIT` · [中文说明](README.zh-CN.md)

---

## What it does for you

| The situation | What n2wifi does |
|---|---|
| A phone with no screen (or a broken one) and only ssh | Type `n2wifi` for the menu: Up/Down picks a network → Enter → password → Enter connects |
| On MIUI, `wpa_cli` just times out | Never touches the `wpa_supplicant` control socket; edits the platform's own `WifiConfigStore.xml` |
| A wrong switch means the box is gone forever | `join` / `switch` arm a detached guard: self-rescue first, roll the config back only as a last resort |
| Too many subcommands to remember | The menu covers everything; the subcommands are still there for scripts |
| You want to click once on your computer | `contrib/` launcher: type `n2wifi` on the PC → ssh into the phone → menu opens |
| Another Linux box means another toolchain | One command set auto-adapts to Android / NetworkManager / wpa_supplicant |

```
$ n2wifi                        # no arguments: interactive menu (same as n2wifi --menu)
  n2wifi 2.4.1 — Wi-Fi 管理
  当前：HomeWiFi_5G    IP：192.168.1.100

  > 查看状态（SSID / 信号 / 频段 / IP）
    已保存的网络
    扫描周边 AP（上下选择并连接）
    切换到已保存的网络（免密码）
    加入新网络（选 SSID 或手动输入）
    删除已保存的网络
    备份 / 回滚
    上次切换守卫结果
    语言：中文 → English
    退出

  ↑/↓ 移动   Enter 确定   Esc 返回   L 中/英
```

(With an English locale the menu itself is in English; `L` or the last entry flips it on the spot.)

On the command line it is just as direct:

```
$ n2wifi scan
2 APs, 2 distinct SSIDs:
  signal    band  chan  security    SSID
  -55 dBm   5G    36    WPA/WPA2    SiteA-5G   [connected,associated]
  -58 dBm   2.4G  6     WPA/WPA2    SiteA      [saved]
```

The same command against a NetworkManager host (no `iw` installed):

```
$ n2wifi scan
31 APs, 28 distinct SSIDs:
  signal    band  chan  security    SSID
  100%      2.4G  6     WPA1 WPA2   HomeNet
  87%       5G    36    WPA1 WPA2   HomeNet_5G   [connected]
```

---

## Why this exists

Headless Android devices — kiosk phones, test farms, TV boxes, anything running a Linux chroot
over ssh — constantly need their Wi-Fi changed, and there is no screen to tap.

The usual tool for this is `wpa_cli`, but on several vendor ROMs (MIUI in particular) the
`wpa_supplicant` control socket **never answers third-party clients**: `PING`, `STATUS` and
`SCAN` all time out, so `wpa_cli` is useless there.

`n2wifi` takes the other road: it edits the platform's own Wi-Fi config store
(`WifiConfigStore.xml`) and then asks the framework to reload it. No screen, no
`wpa_supplicant` control socket, no Xposed, no extra APK.

On a normal Linux box the same commands drive whatever is actually in charge —
`nmcli` when NetworkManager owns the radio, `wpa_cli`/`wpa_supplicant.conf` when it does not.
You get one set of commands (`scan` / `list` / `add` / `join` / `switch` / `del` / `revert`) instead of
remembering three different toolchains.

## Three ways to use it

1. **Interactive menu (easiest)** — type `n2wifi` (or `n2wifi --menu`) in a terminal.
   Up/Down move, Enter selects, Esc goes back (quits at the main menu), `L` flips 中文 / English.
   Only the Wi-Fi password ever gets typed. Works over ssh, in a phone terminal, or from a
   computer through the `contrib/` launcher.
2. **Command line / scripts** — `n2wifi scan`, `n2wifi join "SSID" "pass"`, `n2wifi ip`, …
   Bilingual output (`--lang`), exit codes `0` / `1` / `2`, easy to automate.
3. **One word from your computer** — when the device sits on your LAN or behind a tunnel,
   typing `n2wifi` on the PC opens the device's menu (see "One-word launcher from a computer").

## Backends

| id | platform | config store | `apply` cost |
|---|---|---|---|
| `android` | Android 7+ | `/data/misc/wifi/WifiConfigStore.xml`, or `/data/misc/apexdata/com.android.wifi/…` on 11+ | restarts `system_server`, link blips 30–60 s |
| `nm` | NetworkManager (Debian/Ubuntu/Fedora/Arch desktop & server, postmarketOS) | `nmcli connection` profiles under `/etc/NetworkManager/system-connections/` | re-activates the profile, 1–3 s |
| `wpa` | wpa_supplicant (Raspbian Lite, pmOS, embedded, Android ≤6) | `wpa_supplicant.conf`, or the live control socket | `wpa_cli reconfigure`, usually <1 s |

Detection runs in that order and stops at the first match; `n2wifi backend` prints
what was picked and why. Override with `N2WIFI_BACKEND=android|nm|wpa`.

## Features

- **Full-screen interactive menu** — run with no arguments; Up/Down, Enter, Esc back, `L` for 中文/English
- **The scan list *is* the picker** — every row shows SSID, signal, band, security and `[current]` / `[saved]` / `[open]`;
  select → password page (or nothing) → Enter connects
- **30-second scan cache** — reopening the list does not rescan; «↻ Rescan now (ignore cache)» refreshes on demand
- **Cancellable password page** — choose «Type the password…» or «← Cancel, go back»; password not echoed, Ctrl-C also backs out
- **Non-ASCII SSIDs decoded** — `iw`'s `\xNN` escapes (Chinese SSIDs) are turned back into real text
- `scan` — nearby APs with signal, band, channel and security, `[connected]` / `[saved]` tags
- `list` / `status` / `ip` — what is saved, what is connected, and a script-friendly IP
- `add` / `join` / `switch` / `del` — add a network, add and switch now, switch to an
  already-saved one (no password), or remove one
- `backend` — which backend was detected, which config file it uses, which interface
- **Safe writes** — atomic replace, self-check before commit, automatic timestamped
  backup for every write, and `revert`
- **A bad switch cannot strand you** — `join` / `switch` arm a detached guard first and climb a
  three-step ladder: backend autoconnect → radio power-cycle → rollback
  (`--strict` / `--check` / `--timeout` / `--bounce-wait` tune the decision)
- **Format-proof (Android)** — new entries are cloned from a block the system wrote itself,
  so field changes between Android versions do not silently drop your network
- **Never touches `wpa_supplicant` on Android** — the link keeps running while the config is rewritten
- **Works in stripped-down chroots** — missing `iw` / `ip` fall back to `/proc/1/root/system/bin/…`;
  interface selection prefers `wlan0` and skips `p2p0`
- **No hidden dependencies** — `iw` is used when present, `nmcli` takes over when it is not
- Single file, standard library only, bilingual CLI (`--lang en|zh`; a bare ssh session with no locale defaults to Chinese)
- One-word launchers (`contrib/`) for Windows, Git Bash, Linux, macOS and WSL

## Supported systems

| | |
|---|---|
| **Tested on (Android)** | Xiaomi Mi Note 2 (`scorpio`), Android 8.0 / MIUI 9, store `/data/misc/wifi/WifiConfigStore.xml`. Menu flow, scan-and-connect, password cancel, cache and guard all verified on the device |
| **Tested on (NM)** | postmarketOS on Redmi Note 4X (musl, NM 1.4x): `backend`, `list`, `status`, `ip`, `scan` (nmcli fallback), `add`, `del`, `backups`, `revert` |
| **Tested on (wpa)** | Debian host with a synthetic `wpa_supplicant.conf`: `list`, `add`, `del`, `backups`, `revert` |
| **Expected to work** | Android 7.0–10 (same store format); any distro with NetworkManager ≥1.10 or wpa_supplicant ≥2.6 |
| **Android 11+** | Auto-detects `/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml`. Same `WifiConfigStoreData` XML, so it should work — **not tested yet** |
| **Not supported** | Android ≤ 6 (use `N2WIFI_BACKEND=wpa`), non-root shells, ROMs that keep Wi-Fi config somewhere else |

Requirements:

- **root** (uid 0) — writes to system config, and on Android also `kill system_server`
- **Python 3.6+** (standard library only)
- One of: `nmcli` + running NetworkManager, `wpa_cli`/`wpa_supplicant.conf`, or `iw`
  (`iw` is optional on the `nm` backend — scanning falls back to `nmcli`; an Android chroot
  without `iw` uses `/system/bin/iw` through `/proc/1/root`)
- `/proc` mounted
- The menu needs a terminal (tty); non-interactive environments should use subcommands

No Wi-Fi hardware? `scan` and `status` need a wireless interface; `add` / `del` work without it.
Set `N2WIFI_IFACE=wlp3s0` if auto-detection picks the wrong one.

### Regression tests (shipped in `tests/`, offline, touch nothing)

| Script | What it proves |
|---|---|
| `tests/guard_offline_test.py` | every branch of `guard_run()` with fakes, including the real `do_rollback()` sequence |
| `tests/snapshot_test.py` | real file I/O for `snapshot_config()` / `restore_snapshot()` (android + wpa) |
| `tests/switch_test.py` | offline `switch` behaviour: unknown SSID refused, same network is a no-op, … |
| `tests/install_deps_test.sh` | stub package managers show `install.sh` picks the right one and skips a failing one |
| `tests/bounce_live.py` | live radio power-cycle check on a real box (run detached from ssh) |

```sh
python3 tests/guard_offline_test.py
python3 tests/snapshot_test.py
python3 tests/switch_test.py
sh tests/install_deps_test.sh
```

## Install

### Fastest: the release tarball (currently 2.4.1)

```sh
curl -fL https://github.com/wvivi5/n2wifi/releases/latest/download/n2wifi-2.4.1.tar.gz | tar xz
cd n2wifi-2.4.1 && ./install.sh
```

Each release also carries a `.zip`, the standalone `n2wifi` file, `sync_wifi.sh` and `SHA256SUMS`.
To resolve the newest version inside a script:

```sh
V=$(curl -fsSL https://api.github.com/repos/wvivi5/n2wifi/releases/latest \
    | grep -m1 '"tag_name"' | cut -d'"' -f4 | sed 's/^v//')
curl -fL "https://github.com/wvivi5/n2wifi/releases/latest/download/n2wifi-${V}.tar.gz" | tar xz
cd "n2wifi-${V}" && ./install.sh
```

Only want the tool itself, without running `install.sh` at all? Download the standalone
`n2wifi` asset, `chmod 755` it and put it somewhere on your `PATH`.

### One command (as root; **python3 gets installed if it is missing**)

```sh
curl -fsSL https://codeload.github.com/wvivi5/n2wifi/tar.gz/refs/heads/main \
  | tar xz -C /tmp && sh /tmp/n2wifi-main/install.sh
```

`n2wifi` itself is one file, but it needs python3. When the target does not have
it, `install.sh` installs it through whatever package manager the box has
(`apk` / `apt` / `dnf` / `yum` / `pacman` / `zypper` / `xbps` / `opkg` are all
recognised) and then carries on -- you will not be dropped into a "go fix your
dependencies" dead end. Use `--no-deps` (or `N2WIFI_NO_DEPS=1`) to keep it away
from the package manager; it will then tell you exactly which command to run.

### 0. Straight from GitHub (no local copy of the repo)

`n2wifi` is a single file, but **avoid** the `raw.githubusercontent.com`
one-liner -- that host is frequently reset (or resolves to IPv6 only) on
mainland networks, which shows up as `curl: (35) Recv failure: Connection
reset by peer`. Use one of these instead:

**A. With `git` (recommended -- `git pull` upgrades later)**

```sh
git clone --depth 1 https://github.com/wvivi5/n2wifi.git
cd n2wifi && ./install.sh          # already root? skip sudo
```

The clone itself sometimes dies on HTTP/2 (`RPC failed; curl 16 Error in the
HTTP2 framing layer` / `fatal: expected flush after ref listing`). That is the
network, not your typing. Force HTTP/1.1 -- the repo is tiny, the slowdown does
not matter:

```sh
git -c http.version=HTTP/1.1 clone --depth 1 https://github.com/wvivi5/n2wifi.git
```

Still failing? Use B below.

> If `sudo` itself is broken (`/etc/sudo.conf is owned by uid ...`, which happens
> on a rootfs that was unpacked as a non-root user), do not fix sudo -- log in as
> root and run `./install.sh` directly.

**B. Without `git`** -- grab the tarball from `codeload` (GitHub's archive
host, usually reachable):

```sh
curl -fsSL -o /tmp/n2wifi.tgz \
  https://codeload.github.com/wvivi5/n2wifi/tar.gz/refs/heads/main
mkdir -p /tmp/n2wifi && tar xzf /tmp/n2wifi.tgz -C /tmp/n2wifi --strip-components=1
sudo /tmp/n2wifi/install.sh
```

Then:

```sh
n2wifi --version && n2wifi backend
```

Upgrading is the same command again (`git pull`, or a fresh tarball); the
configuration, the `.n2bak-*` backups and the `.n2snap-*` snapshots are left
alone.

> Do not download `install.sh` on its own: it reads `n2wifi` from its **own
> directory** and fails with `error: ./n2wifi not found`.
>
> If `raw.githubusercontent.com` happens to work from your network, the
> single file is still the shortest route: `sudo curl -4 -fsSL -o
> /usr/local/bin/n2wifi https://raw.githubusercontent.com/wvivi5/n2wifi/main/n2wifi
> && sudo chmod 755 /usr/local/bin/n2wifi`

### A. On this machine (you already have a copy of the repo)

```sh
sudo ./install.sh                 # installs to /usr/local/bin/n2wifi and prints the backend
```

`install.sh` installs to `/usr/local/bin/n2wifi` by default (`DEST=... ./install.sh`
picks another path) and prints the version plus the detected backend. Or by hand:

```sh
sudo install -m 755 n2wifi /usr/local/bin/n2wifi
n2wifi backend                    # what did it detect?
```

### B. Over ssh (the phone already has Wi-Fi)

```sh
./install.sh root@192.168.1.50 8022
```

or by hand:

```sh
scp -P 8022 n2wifi root@192.168.1.50:/usr/local/bin/n2wifi
ssh -p 8022 root@192.168.1.50 'chmod 755 /usr/local/bin/n2wifi && n2wifi --version'
```

### C. No Wi-Fi yet — USB bootstrap (the chicken-and-egg case)

Plug USB, forward the phone's ssh port over adb, then push it:

```sh
adb forward tcp:8022 tcp:8022
scp -P 8022 n2wifi root@127.0.0.1:/usr/local/bin/n2wifi
ssh -p 8022 root@127.0.0.1 'chmod 755 /usr/local/bin/n2wifi && n2wifi scan'
```

On Windows:

```powershell
.\deploy.ps1 -Serial 4bbc97a9
```

### D. Windows, over the LAN (one host or a whole range)

```powershell
.\deploy.ps1 -IPs 192.168.1.50
.\deploy.ps1 -Range 192.168.1.50-59
.\deploy.ps1 -IPs 192.168.1.162 -Port 22      # a normal Linux host
```

`deploy.ps1` uses `scp` + `ssh` (OpenSSH client, built into Windows 10+). Exit code is the
number of failures.

## Quick start

```sh
n2wifi backend                   # which backend / config file / interface
n2wifi status                    # what is connected, how strong, which IP
n2wifi scan                      # what is around?
n2wifi add "SiteB-5G" "password" # save it (does not disturb the current link)
n2wifi apply                     # make the backend use it
```

Switching right now, in one step:

```sh
n2wifi join "SiteB-5G" "password"
```

If that network is **already saved**, skip the password and just switch to it:

```sh
n2wifi switch "SiteB-5G"
```

From a computer: `ssh -p 8022 root@<phone-ip>`, run `n2wifi`, and the whole flow is
arrow keys, Enter and one password.

After a reboot the machine reconnects on its own — the config is the platform's own store,
nothing is injected at boot.

## Interactive menu

Run `n2wifi` with no arguments on a terminal (or `n2wifi --menu`) for a
full-screen menu — no subcommands to remember:

- **Up / Down** move the cursor, **Enter** selects, **Esc** goes back
  (at the main menu, Esc quits)
- **L** switches the interface between 中文 and English on the spot (or pick the «Language» entry)
- everything is menu-driven; only the Wi-Fi password is typed (not echoed)
- needs a tty; scripts should use subcommands

Entries: status · saved networks · scan nearby APs (pick & connect) · switch to a saved
network (no password) · join a new network (pick SSID or type it) · delete a saved
network · backups / revert · last guard result · language · quit.

### Scan and connect

Picking "Scan nearby APs" opens the fresh scan as a menu (signal / band / security /
`current`·`saved`·`open` tags on one line). Move with ↑/↓, press Enter on the network you
want, and the flow branches by network type:

- already saved: no password, switches straight away
- open networks: detected automatically, no password prompt
- new network: a password page opens first — pick «Type the password…» or «← Cancel, go back»;
  the password is not echoed, Enter submits; cancelling (or Esc) returns to the AP list with
  the scan still loaded
- "Join a new network" also offers «Type SSID manually…», where an empty password means an open network

**Scan results are cached for 30 seconds**: after one scan, reopening the list or coming back
from the password page reuses it instead of running `iw scan` again (measured ~0.16 s on the
phone). Pick **«↻ Rescan now (ignore cache)»** at the bottom of the list to refresh immediately.

Non-ASCII SSIDs used to show as `\xe7\x9f\xb3`-style escapes from `iw`; they are decoded now.

### One-word launcher from a computer

If the device is on another machine on the LAN (or behind frp), `contrib/` holds
two launchers: put one on your PATH and typing `n2wifi` on the computer opens the
interactive menu over ssh (LAN address first, frp tunnel as fallback). Extra
arguments are forwarded to the matching subcommand on the device (`n2wifi scan`,
`n2wifi status`, …).

- `contrib/n2wifi` — for Git Bash / Linux / macOS / WSL (`chmod +x`, on PATH)
- `contrib/n2wifi.cmd` — for Windows terminals (CMD / PS) (on PATH, e.g. `%USERPROFILE%\bin`)

Both scripts carry fixed defaults at the top: LAN `192.168.1.100:8022`, tunnel fallback
`frp.example.com:11221`, key `~/.ssh/id_ed25519`. For your own device, edit those first few
variables.

## Commands

| Command | What it does |
|---|---|
| `n2wifi` / `n2wifi --menu` | Interactive menu (needs a tty) |
| `n2wifi backend` | Which backend was detected, which config file it uses, which interface, and why |
| `n2wifi list` | List saved networks, marking the connected one |
| `n2wifi status` | Current SSID, signal, band, IP, and the saved list |
| `n2wifi ip` | Print just the IPv4 address (exit 2 if not connected) — handy in scripts |
| `n2wifi scan` | Scan nearby APs: signal / band / channel / security; merges same-SSID BSSes, keeps the strongest |
| `n2wifi scan --all` | Same, but every BSSID (see how many APs / roaming points a SSID has) |
| `n2wifi add <SSID> <pass>` | Write the network to the store (takes effect on the next reload/reboot) |
| `n2wifi add <SSID> --open` | Add an open network |
| `n2wifi join <SSID> <pass>` | `add` + `apply`, with automatic self-rescue (next section) |
| `n2wifi switch <SSID>` | Activate an **already-saved** profile; no password needed, same self-rescue |
| `n2wifi del <SSID>` | Remove a saved network (needs `apply` to take effect) |
| `n2wifi apply` | Make the backend reload its config (see the backend table for the cost) |
| `n2wifi guard` | What the last `join` / `switch` guard decided, and why |
| `n2wifi backups` | List the automatic backups |
| `n2wifi revert [file]` | Restore a backup (default: newest), then `apply` |
| `--lang en\|zh` | Output language. When omitted: `N2WIFI_LANG`, `LC_ALL`, `LC_MESSAGES`, `LANG` in that order; no locale at all (bare ssh root shell) means **Chinese**, any other locale means English |
| `-h` / `--help`, `-V` / `--version` | Help / version |

Exit codes: `0` ok, `1` error, `2` not connected (`ip`).

### Environment

| Variable | Meaning |
|---|---|
| `N2WIFI_BACKEND` | `android` / `nm` / `wpa` — force a backend |
| `N2WIFI_IFACE` | e.g. `wlan0`, `wlp3s0` — force the wireless interface |
| `N2WIFI_XML` | path to `WifiConfigStore.xml` (android) |
| `N2WIFI_CONF` | path to `wpa_supplicant.conf` (wpa) |
| `N2WIFI_STATE_DIR` | where the guard keeps its state (default `/run`, else `/tmp`) |
| `N2WIFI_LANG` | interface/output language (`zh` / `en`) |
| `N2WIFI_NO_DEPS` | for `install.sh`: `1` means never touch the package manager |

## Copy one box's Wi-Fi to the rest of them

`sync_wifi.sh` is not a n2wifi subcommand but a companion script: it reads every wireless profile
(SSID / password / priority) off one machine that is already on the network — usually the gateway —
and pushes them to the others.

```sh
sh sync_wifi.sh                 # default host list, offline machines are skipped
sh sync_wifi.sh max1 n04        # only these hosts (ssh aliases or IPs)
sh sync_wifi.sh --from max1     # use a different source box, default rn4x
```

- Idempotent: existing profiles get `nmcli connection modify` (password + priority), missing ones get `add`.
- **It never brings a profile up**, so the target's current ssh session is untouched. With `autoconnect=yes`
  the machine picks the best network by priority the next time it loses one.
- Priorities are copied as-is: 5G usually 100, 2.4G 10 — i.e. "5G preferred, 2.4G as the safety net".
- Targets need NetworkManager (`nmcli`). Android / wpa backends should use `n2wifi add` per network instead.

## A bad switch cannot strand the box: `join` rolls back

On a headless box Wi-Fi *is* the uplink. A failed `join` is therefore not "wrong network",
it is "the box is gone" — no ssh, no way in, until somebody power-cycles it.

So `join` carries a guard. **Before** the switch is applied it spawns a detached process
that watches the link and, if the switch fails, climbs a three-step ladder — cheapest first:

| Step | What happens | Cost | When it is enough |
|---|---|---|---|
| 0 | nothing: the backend's own `autoconnect` picks the old network back up | 1-3 s | most of the time, `nm` sorts itself out |
| 1 | turn the new profile's `autoconnect` off → **power-cycle the radio** (`nmcli radio wifi off/on`; `svc wifi disable/enable` on android; restart the supplicant on wpa) → wait `--bounce-wait` seconds | 3-30 s | the backend is stuck retrying the dead profile |
| 2 | put the pre-switch config back (android/wpa) / delete the new profile and activate the old one (nm) | seconds to minutes | the first two did not work |

The guard runs in its own session (`setsid`), so the ssh connection dying mid-switch
cannot kill the thing that is supposed to rescue you.

```
$ n2wifi join "SiteB" "password"
[ok] added: SiteB  (1 -> 2 networks)
[guard] safety net armed (pid 28411); was on: SiteA
        no uplink -> power-cycle the radio first, roll back only if that fails (timeout 60s, check=ip)
activating SiteB via NetworkManager ...
     [armed] armed: target=SiteB old=SiteA check=ip timeout=60s
     [bounce] no uplink after 60s (ssid=- ip=-); power-cycling the radio to let the backend re-pick a saved network
[ok] the switch failed but a radio power-cycle got the link back:
     radio power-cycle (nmcli radio wifi off/on) brought the link back on SiteA (192.168.1.9/24)

Connected : SiteA
...
```

If step 1 fails too, step 2 takes over and the output looks like this:

```
[!] switch failed -> rolled back: re-activated SiteA; back on SiteA (192.168.1.9/24)
     the new network was removed from the config; run join again to retry
```

Ask it later what it decided:

```sh
n2wifi guard          # last record: phase / target / old / msg
cat /run/n2wifi-guard.log
```

### What counts as a failure

| After the switch | Default | `--strict` |
|---|---|---|
| On the target network | success | success |
| Still on the old network (or another one) with an IP | **left alone**, only the new profile's `autoconnect` is turned back off | roll back |
| Associated to the target but DHCP never completes | roll back | roll back |
| No SSID / no IP at all | power-cycle the radio first, roll back if that fails | skip step 1, roll back |
| Nothing was connected before the switch | no rollback (nothing to go back to), only noted in the log | same |

How strictly "still has an uplink" is judged is `--check`:

| `--check` | Connected means |
|---|---|
| `link` | there is an SSID (or the interface carrier is up); IP is ignored |
| `ip` (default) | there is an IPv4 address |
| `ping` | IPv4 exists **and** the default gateway answers (catches "associated but dead") |

`--timeout N` is how long to give the new link *after* the switch was applied
(default 120 / 60 / 45 s for android / nm / wpa). `--bounce-wait N` is how long the
radio power-cycle gets to reconnect (default 30 s). `--no-bounce` skips step 1.
`--no-guard` turns the net off (the 2.0 behaviour).

### What the rollback actually does

| Backend | Rollback |
|---|---|
| `android` | copy `WifiConfigStore.xml` back from the pre-join snapshot → restart `system_server` → the old network reconnects |
| `wpa` | copy `wpa_supplicant.conf` back from the snapshot → `wpa_cli reconfigure` (or restart the service) |
| `nm` | `nmcli connection delete <new>` → `connection reload` → `connection up <old>` |

The snapshot is a sibling file `<config>.n2snap-prejoin` (mode `0600`), kept apart from the
`.n2bak-<timestamp>` backups so `backups` / `revert` never mix the two up.
Because the rollback restores the config as it was, **the newly added entry is gone after a
rollback** — just run `join` again to retry.

### What it cannot save you from

- **A broken config write** (right SSID/password, corrupt format): the rollback uses the same
  write path, so it can fail the same way. Use `n2wifi revert` to go back to a `.n2bak-*` backup.
- **You deleted the old network yourself** (`n2wifi del`, then found the new one does not work):
  there is no "old" left to return to; the guard says so in its log.
- **A reboot or a kernel hang** — that is not a Wi-Fi problem.
- **A radio that is really off** (`rfkill` hard block, driver crashed, chip not powered):
  the step-1 `radio off/on` cannot bring it back either, so you are left waiting for the
  rollback. Look at `dmesg`; no config change fixes that.
- The guard restores *connectivity*, not the *IP address* — DHCP may hand out a different
  address after changing AP, so reserve addresses on the router for these boxes.

### Same command, different backend

| | `android` | `nm` | `wpa` |
|---|---|---|---|
| `add` writes to | cloned `<Network>` block in the XML | a new profile with `autoconnect no` | `network={…}` appended to the conf, or `wpa_cli add_network` + `save_config` |
| `del` | removes the block | `nmcli connection delete` | removes the block / `remove_network` |
| `apply` | restart `system_server` (30–60 s) | `connection up`, 1–3 s | `wpa_cli reconfigure`, <1 s |
| `scan` source | `iw` (or `/system/bin/iw` via chroot) | `iw` if present, otherwise `nmcli device wifi list` | same as `nm` |
| backup target | `WifiConfigStore.xml.n2bak-*` | `*.nmconnection.n2bak-*` | `wpa_supplicant.conf.n2bak-*` |

`add` never switches the link on any backend: NetworkManager profiles are created with
`autoconnect no`, and the Android/wpa paths only touch the file. `join`/`apply` is what
actually activates.

## How it works

### Shared by every backend

- **Scan** uses `iw dev <iface> scan` when `iw` exists. If it does not (a stock
  postmarketOS has NetworkManager but no `iw`), `n2wifi` falls back to
  `nmcli -t -f BSSID,SSID,SIGNAL,FREQ,SECURITY device wifi list`, which reports signal as a
  percentage instead of dBm — the table shows `%` in that case. `iw` is also given up on if
  it is installed but the kernel refuses the scan.
  In a stripped-down Android chroot, missing `iw` / `ip` are taken from
  `/proc/1/root/system/bin/…` instead.
- **SSID decoding**: `iw` prints non-ASCII SSIDs as `\xNN` escapes; the tool turns them back
  into real text.
- **Interface** is the first entry under `/sys/class/net/*/wireless` **after skipping `p2p*`**
  (preferring `wlan0`), else what `nmcli device status` calls a `wifi` device, else `wlan0`.
  Override with `N2WIFI_IFACE`.
- **Backups** are copies placed next to the original as `<file>.n2bak-<YYYYmmdd-HHMMSS>`;
  a `-2`, `-3`… suffix is added when two writes land in the same second. The newest 20 are
  kept and older ones are pruned, so a script in a loop cannot fill the disk.
- **`add` never activates anything** — see the per-backend table above.

### `android` backend

1. **Find the store.** `/data/misc/wifi/WifiConfigStore.xml` (Android 7–10) or
   `/data/misc/apexdata/com.android.wifi/WifiConfigStore.xml` (Android 11+). Override with
   `N2WIFI_XML=...`. Inside a chroot the path is reached through `/proc/1/root/...`.
2. **Clone, never invent.** A new `<Network>` block is cloned from the last saved network and
   only the fields that matter are rewritten (`SSID`, `ConfigKey`, `PreSharedKey`, key-mgmt
   bytes, status flags). Android's parser silently drops blocks with missing fields — a
   hand-written block without `CreationTime`, for example, vanishes on the next framework
   restart. Cloning keeps the format exactly as the system writes it, on every Android version.
3. **Write atomically.** New content goes to `WifiConfigStore.xml.n2tmp`, is re-parsed as XML
   and checked for `WifiConfigStoreData` + `NetworkList`, then `rename()`d over the original
   with owner `1000:1000` and mode `0600`. If the self-check fails, the original is untouched.
4. **Back up first.** Every write first copies the store to
   `WifiConfigStore.xml.n2bak-<YYYYmmdd-HHMMSS>`.
5. **`apply` = restart `system_server`.** The framework only reads the store at startup, so
   `n2wifi` kills `system_server`; zygote exits, init starts a fresh one, and the new
   `system_server` re-reads the store. `netd` and `wpa_supplicant` are not restarted, but the
   framework restart does blip `wlan0` — an ssh session over Wi-Fi usually drops for ~30–60 s
   and then reconnects.

### `nm` backend

`add` runs `nmcli connection add type wifi con-name <SSID> ssid <SSID>
connection.autoconnect no` plus either `wifi-sec.key-mgmt wpa-psk wifi-sec.psk <pass>` or
`wifi-sec.key-mgmt none` for `--open`. The profile name is deliberately the SSID so that
`list` and `del` stay predictable. `del` snapshots the keyfile first, then
`nmcli connection delete`. `apply` flips `connection.autoconnect yes` and runs
`connection up`.

One gotcha this code handles: `nmcli -t` prints the raw settings name, so a Wi-Fi profile
appears as `802-11-wireless` rather than `wifi` — both spellings are accepted, otherwise
`list` looks empty on postmarketOS.

### `wpa` backend

If the control socket answers (`wpa_cli -i <iface> ping` → `PONG`), everything goes through
`wpa_cli`: `add_network`, `set_network … ssid/psk/key_mgmt`, `enable_network`, then
`save_config`. If `save_config` is refused (the socket is often read-only in containers),
it falls through to editing `wpa_supplicant.conf` directly. If there is no socket at all —
the normal case on a system where NetworkManager owns the radio — only the file is edited and
`apply` restarts the service.

The passphrase is written in plaintext inside quotes. That is valid for wpa_supplicant ≥2.0
and avoids a dependency on `wpa_passphrase`; the file is still `0600`.

## What `apply` / `join` really does to your phone

Measured on the test device (Mi Note 2, MIUI 9, Android 8.0):

- `system_server` is restarted and the new one is up in **~20–30 s**.
- The phone **does not reboot** — uptime keeps counting across `apply`.
- The Wi-Fi link blips while the framework comes back, so **your ssh session drops**
  and works again about 30–60 s later. The config is already on disk at that point;
  just reconnect.
- If you are connected through `adb forward` over USB: the USB gadget is owned by
  `system_server`, so adb disappears with it. Re-plug the cable or run
  `adb reconnect` (the phone keeps running).
- Some vendor ROMs do treat the death of `system_server` as a crash and reboot
  instead. It was not observed here, but it is out of this tool's control — if you
  cannot power-cycle the phone, use `n2wifi add` (write only) and let the config take
  effect at the next reboot you were going to do anyway.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `error: must run as root (uid 0)` | not root | run inside the chroot / `su -c` |
| `error: cannot find the Wi-Fi config store` | Android ≤ 6, or an unusual ROM | `N2WIFI_XML=/data/.../WifiConfigStore.xml n2wifi list` |
| `error: iw not found` | no `iw` anywhere | `apt-get install -y iw` in the chroot, or use Android's `/system/bin/iw` |
| `scan failed: ... wlan0` | Wi-Fi is off / `wlan0` is down | `svc wifi enable`, wait ~10 s, scan again |
| `no AP found` | Wi-Fi off, or `wlan0` has no scan results yet | `svc wifi enable`, then `n2wifi scan` |
| AP list does not change for 30 s | scan cache (by design) | pick «↻ Rescan now (ignore cache)» at the bottom |
| Typing the password shows nothing | it is not echoed (`getpass`) | expected — type it and press Enter |
| `interactive menu needs a terminal` | not a tty (pipe / script) | use a subcommand, or run it in a real terminal / ssh |
| ssh dies during `join` / `apply` | the framework restart blips `wlan0` | wait ~1 min and reconnect; the config was already written, the phone never rebooted |
| adb disappears during `join` / `apply` (USB) | `system_server` owns the USB gadget and was restarted | re-plug the cable or `adb reconnect`; the phone keeps running |
| Phone unreachable after `join` | wrong SSID / password, or the AP is out of range | plug USB (`adb forward tcp:8022 tcp:8022`), or use a USB Ethernet adapter |
| Old network still connected after `add` | `add` only writes the file | `n2wifi apply` |
| Network disappears after a reboot | store format mismatch on that Android version | `n2wifi revert`, then send the `<Network>` block of your `WifiConfigStore.xml` in an issue |
| A Chinese SSID shows as `\xe7\x9f\xb3` | old build did not decode `iw` escapes | upgrade to 2.4.0 or newer |
| `WPA2 passphrase must be 8-63 characters` | invalid password length | — |

## FAQ

**Does it need the screen?** No. Everything is done over adb or ssh; a terminal is enough.

**How do I open and leave the menu?** Run `n2wifi` in a terminal; at the main menu press Esc
(or pick «Quit»).

**Why does the scan list stay the same for 30 s?** Deliberate cache, so opening the list does
not rescan every time; pick «↻ Rescan now (ignore cache)» to refresh.

**I picked the wrong network on the password page.** Pick «← Cancel, go back» or press Esc to
return to the AP list — the scan is still loaded. Esc once more goes to the main menu.

**Does it survive reboots / power loss?** Yes — it edits the config the platform itself uses.

**Does it work without root?** No. It writes `/data/misc/wifi` and restarts `system_server`.

**Can I script it?** `n2wifi ip` prints the address; exit codes are `0` / `1` / `2`; output
language via `--lang en|zh`.

**Does it support WEP / enterprise (802.1X)?** WEP no. WPA2-PSK and open networks, yes.
Enterprise networks are not handled by this tool.

**Is the Wi-Fi password stored in clear text?** It goes into `WifiConfigStore.xml` as
`PreSharedKey`, exactly like when you type it into the settings UI — same file, same format.

**No root / no chroot on the phone?** This tool needs root and Python 3; non-root setups such
as plain Termux are not supported (it writes the system config store).

## Release history

| Version | Date | Highlights |
|---|---|---|
| v2.4.1 | 2026-12-27 | 30-second scan cache + «Rescan now»; password page can cancel back to the AP list |
| v2.4.0 | 2026-12-27 | "Scan nearby APs" becomes the picker: Up/Down → password page → Enter connects; Chinese SSIDs decoded |
| v2.3.0 | 2026-12-27 | Unified naming `n2wifi` (program / docs / scripts / `N2WIFI_*` env vars); Chinese default when no locale is set |
| v2.2.0 | 2026-12-27 | Full-screen bilingual menu (↑↓ / Enter / Esc / L); computer-side one-word launcher |
| v2.1.4 | 2026-12-27 | `status` / `scan` fixed in stripped chroots (no `iw` / `ip`); prefers `wlan0`, skips `p2p0` |
| v2.1.3 | 2026-11-17 | `switch <SSID>`: jump to a saved network without re-typing the password |
| v2.1.2 | 2026-11-17 | `join` guard with a three-step self-rescue; failure now means "no uplink"; one-command install bootstraps python3; three backends; `sync_wifi.sh` |
| v1.0.0 | 2026-10-20 | First public release: headless Android `scan` / `add` / `join` / `del` / `status` / `ip`, atomic writes + self-check + automatic backups + `revert` |

Full notes on the [Releases](https://github.com/wvivi5/n2wifi/releases) page.

## License

MIT — see [LICENSE](LICENSE).
