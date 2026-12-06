# Rebuild zaphod or marvin from scratch

Everything a machine needs is either **code in this repo** (run a script) or a **numbered step below** (for things
that can't be scripted: BIOS, the installer, web logins). If a step here is still manual, that's a to-do for code.

Rule: every change to a machine lands here or in a script **in the same commit**.

What you need besides this repo:
- **Secrets** (not in git): the `.env` files listed in section 5. Keep a copy in your password manager.
- **Accounts:** GitHub (dopamine911; your SSH keys come from there), Tailscale, Cloudflare (DNS for the domain).
- **Data** that is not in git: Open WebUI chats and settings, Beszel history, MLflow runs. See section 6.

## 1. BIOS (by hand, before installing)

| Machine | Setting | Value | Why |
| --- | --- | --- | --- |
| zaphod | CSM Support | **Enabled** | Ubuntu was installed in legacy mode; it won't boot without CSM |
| zaphod | Resizable BAR | Off (forced by CSM) | Why `GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM=1` is needed |
| marvin | UMA frame buffer (GPU memory) | **512 MB** | Linux gives the GPU shared memory instead (set in `host.sh`) |
| marvin | Power mode (Quiet / Balanced / Performance) | **Performance** | Shipped on Quiet: GPU held at 54-55 W, reading long prompts at half speed (2026-10-29, plans/strix-strata.md). Check: GPU power above 55 W during a long prompt |

BIOS versions seen: zaphod board Gigabyte B550I AORUS PRO AX; cards 113-APM107573-101 (card 1), 113-R9700AT-F40 (card 2).
marvin board AXB35-02, BIOS 1.07.

If zaphod is ever reinstalled: install in **UEFI** mode instead. Then CSM can be turned off and Resizable BAR on,
which may make the `GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM` switch unnecessary. Untested: measure before and after.

## 2. Ubuntu installer (by hand)

1. Ubuntu Server 26.04, booted from the USB stick's **"UEFI:"** entry.
2. Hostname `zaphod` or `marvin`; username `daniel`.
3. Storage: whole disk with LVM. On the summary screen, **edit `ubuntu-lv` and set it to the maximum size**
   (the default is only 100 GB). If you forget: `sudo lvextend -l +100%FREE -r /dev/ubuntu-vg/ubuntu-lv`.
4. Tick **Install OpenSSH server**. No extra snaps.
5. Network: Ethernet cable if possible. `setup/host.sh` step 6e turns on DHCP for `eno1` (the installer leaves it off when no cable is plugged in; found 2026-11-09, both machines were on Wi-Fi with the cable plugged in).

Good: `ls /sys/firmware/efi` works; `df -h /` shows the full disk.

## 3. Host setup (script)

On the machine, logged in as daniel:
```
sudo apt update && sudo apt full-upgrade -y
git clone https://github.com/dopamine911/local-ai-lab.git ~/homelab
sudo ~/homelab/setup/host.sh
```
It installs Docker and tools, adds you to the docker/render/video groups, imports your SSH keys from GitHub,
logs in to Tailscale (open the link it prints), shares port 8080 on the tailnet, makes `/srv/models`, links
`~/llama-swap`, sets the time zone to America/Chicago, and on marvin sets the GPU memory boot setting. Then **reboot**.

Good: from zaphod, `ssh marvin` (or the other way) works without a password; `docker ps` works without sudo.
After the reboot, `lab setup check` (read-only, no sudo) checks every host.sh step on this machine and prints the fix
for any that is not done. Good: every line `ok` ("10 lab CLI" stays BAD while the repo is newer than the installed lab).

zaphod only: `gh auth login` (GitHub CLI, installed by host.sh; used to open issues). Good: `gh auth status` says logged in.

Firewall: ufw is installed but inactive (zaphod checked 2026-10-29; marvin is a fresh install, where Ubuntu leaves it inactive), so there are no rules to restore.
Protection comes from where services listen: 127.0.0.1, or the Tailscale IP. Keep it that way in every compose file.

marvin only, with its screen and keyboard attached (fan-chip module, read-only; Secure Boot needs its key enrolled):
1. `sudo ~/homelab/marvin/fan/ec-module.sh prepare`: installs dkms, makes the signing key, asks for a one-time
   password (5 characters or fewer, remember it for one minute).
2. `sudo systemctl reboot`. At the blue MOK Manager screen: press a key, Enroll MOK, Continue, Yes, the password,
   Reboot.
3. `sudo ~/homelab/marvin/fan/ec-module.sh install`. Good result: `signed by: ...`, `module loaded`, then the check
   says BIOS power mode `performance` and every fan mode `auto`.
4. After the reboot nothing on marvin restarts by itself: `cd ~/homelab/marvin/llama-swap && docker compose start
   llama-swap`, and check the Beszel agent is up.
5. Fan curve, only if the test in plans/marvin-fan-timeline.md kept it: `sudo ~/homelab/marvin/fan/curve.sh boot on`.
   Good result: `active`, and `~/homelab/marvin/fan/curve.sh check` shows every fan in mode `curve`.

## 4. Models (script, takes hours)

```
tmux new -s models
lab models
```
Downloads everything in `setup/models-<machine>.txt` (pinned versions, sha256 checked). Good: ends with `MODELS-OK`.
It lists any file it can't download by itself ("get by hand").

## 5. Secrets and services

Restore the `.env` files from your password manager (or make new ones; each `.env.example` says how):

| File | Keys | If lost |
| --- | --- | --- |
| `zaphod/llama-swap/.env` | `ZAPHOD_KEY`, `MARVIN_KEY` (same as marvin's), `MARVIN_FORK_KEY` (only while the fork test runs: same as marvin:~/strata-fork/key, made by `fork.sh start`) | New one: `printf 'ZAPHOD_KEY=%s\n' "$(openssl rand -hex 24)"`; then update hub/.env and every app that uses it |
| `marvin/llama-swap/.env` | `MARVIN_KEY`, `BESZEL_KEY`, `TAILSCALE_IP` | New `MARVIN_KEY` as above; `BESZEL_KEY` = same as hub/.env; `TAILSCALE_IP` = `tailscale ip -4` |
| `hub/.env` | `DOMAIN`, `TS_IP`, `CF_API_TOKEN`, `ZAPHOD_KEY`, `MARVIN_KEY`, `BESZEL_KEY`, `BESZEL_USER`, `BESZEL_PASSWORD`, `MCP_SEARXNG_TOKEN`, `LOCALRECALL_API_KEY`, `LOCALRECALL_DB_PASSWORD`, `MNEMOSYNE_MCP_TOKEN`, `NTFY_PHONE_PASSWORD`, `NTFY_SENDER_TOKEN`, `NTFY_AUTH_USERS`, `NTFY_AUTH_TOKENS`, `ACTION_SECRET` (notification buttons), `MCP_TOKEN_*` (one per agent: `OPENWEBUI`, `CLAUDE_CODE`, `ENSO`, `WATCHDOG`), `OPENWEBUI_API_KEY`, `UNRAID_URL`, `UNRAID_KEY` (after NAS rebuild), `OPEN_TERMINAL_API_KEY`, `SEARXNG_SECRET`, `WEBUI_SECRET_KEY` | `CF_API_TOKEN`: new token in Cloudflare (Zone → DNS → Edit). `BESZEL_KEY`: shown in Beszel's "Add system". Others: `openssl rand -hex 32` |

Then build and start (each `compose.yaml` has its `build:` lines):

**marvin**
```
cd ~/llama-swap && docker compose build && docker compose up -d
docker compose --profile agent up -d beszel-agent
```
**zaphod**
```
cd ~/llama-swap && docker compose build && docker compose up -d
# LocalRecall's database runs as uid 999; if it can't write its folder it silently uses /tmp and loses the
# search index on every restart. Also needed after a restore (the backup copies files as daniel).
mkdir -p ~/homelab/hub/data/localrecall-db && sudo chown 999:999 ~/homelab/hub/data/localrecall-db
cd ~/homelab/hub && docker compose --profile images build && docker compose up -d   # includes localrecall, mcp-localrecall, mnemosyne
docker compose --profile agent up -d beszel-agent
lab mcp setup     # MCP gateway: CLI, admin, tool servers, agent logins (tokens from hub/.env)
lab memory sync && lab memory sync --install   # memory (LocalRecall): index the notes, then hourly at :41; good result: 'sync: N uploaded'
lab webui drift   # Open WebUI settings come from compose.yaml; good result: 0 setting(s) differ
lab webui models --apply   # per-model settings (needs OPENWEBUI_API_KEY); good result: then 0 model(s) differ
lab enso build && lab enso setup   # Enso in a container (agents/enso/README.md)
lab enso up && lab enso check       # good result: ok models, ok no internet, ok tools
```
Good: `docker compose logs --tail 40 | grep 'Health check passed'` lists the preloaded models; `lab mcp setup` ends with
`== client ...: Servers accessible: ...` for each agent. Restoring `hub/data/mcpjungle/` from backup also brings back
the gateway's database; then copy `~/.mcpjungle.conf` from Proton Pass ("MCPJungle admin") or re-run `lab mcp setup`.

### Phone notifications (ntfy, issue #11)
1. On the Android phone (Tailscale on): install the ntfy app.
2. App ⋮ → Settings → **Default server**: `https://notify.<DOMAIN>`. Without this, new topics go to the public
   ntfy.sh, where anyone can post to them (happened on the first setup, 2026-11-01).
3. Settings → Manage users → add server `https://notify.<DOMAIN>`, user `daniel`, password `NTFY_PHONE_PASSWORD`
   (hub/.env, Proton Pass "ntfy phone").
4. Subscribe to `lab-done`, `lab-alert`, `lab-research`. Check: the grey text under each topic says
   `notify.<DOMAIN>`, not ntfy.sh. Turn on **Instant delivery** for each, and set Android → Apps → ntfy → Battery →
   **Unrestricted**.
5. On zaphod: `~/homelab/hub/notify "test" "rebuild check"`. Good result: the phone shows it within seconds, and
   `docker compose -f ~/homelab/hub/compose.yaml logs --tail 2 ntfy` shows `subscribers=3` (one per topic).
   "Send test notification" in the app fails with "not authorized" on purpose: `daniel` can only read.
   Messages are kept 24 h: a phone offline longer misses them.
6. Desktop (GNOME): Ntfyr (Flathub `io.github.tobagin.Ntfyr`, maintained fork of ranfdev/Notify):
   `flatpak install flathub io.github.tobagin.Ntfyr`. Account: server `https://notify.<DOMAIN>` (no trailing `/`), user
   `daniel`; subscriptions on that exact same server text. It checks a new account against the topic `stats`, so
   compose gives `daniel` read on `stats` (nothing publishes there). Good result: `subscribers` in the ntfy log rises
   by one per desktop topic.
7. Buttons (`hub/actions/actiond.py`, service `lab-actions`, installed by `setup/host.sh` step 6c; needs
   `ACTION_SECRET` in hub/.env). Check: `curl -s https://act.<DOMAIN>/health` -> `ok`, then
   `b=$(~/homelab/hub/actions/actiond.py button ack Ack "rebuild check"); ~/homelab/hub/notify -a "$b" "test" "tap Ack"`.
   Good result: tapping **Ack** clears it and "Acknowledged" arrives; `actiond.py log` shows the phone's
   Tailscale address with `200 ok`.
   Benchmark notifications from `lab log` carry **Rerun** (zaphod runs only until reservations, #3; one at a
   time; output in `~/.local/state/lab-actions/jobs/`), **Skip** (MLflow tag `reviewed=skipped`) and **Open**.
   After changing `actiond.py`: `sudo systemctl restart lab-actions` (this also stops a running rerun).
8. Watchdog (`hub/watchdog/watchdog.py`, service `lab-watchdog`, `setup/host.sh` step 6d; issue #12): 17 read-only
   checks every minute: marvin reachable, power mode, busy under 75 W, GPU temperature; zaphod card junctions;
   llama-swap on both; disk under 10% free and containers restarting/unhealthy on both; MCPJungle servers without
   tools; a real `memory` search and `recall` through MCPJungle (agent login `watchdog`, memory+recall only, token
   `MCP_TOKEN_WATCHDOG`); nightly backup older than 26 h; memory sync failed or late; HTTPS certificate within 14 days. One alert to `lab-alert` when a problem starts (with Ack / Snooze 1 h / Run check), one "Resolved" when it
   ends, one reminder after 4 h unless acked; at most 12 messages an hour. Install after step 7 (its buttons need
   lab-actions). Check: `~/homelab/hub/watchdog/watchdog.py once` (every line `ok`), `systemctl is-active lab-watchdog`,
   `watchdog.py status`; log `~/.local/state/lab-watchdog/watchdog.log`. Thresholds and commands live in its CHECKS table.
9. Both machines: engine launcher (`engines/lab-engined.py`, service `lab-engined`, `setup/host.sh` step 6f;
   plans/engine-launcher-timeline.md). Starts only the containers in `engines/<machine>.json` (images by digest,
   read-only mounts), on the internal Docker network `lab-engines` (no internet, no host ports), when llama-swap asks
   (`cmd`/`cmdStop`: `engines/lab-engine`). Needs nothing secret. Install before starting that machine's llama-swap (its
   compose mounts `~/.local/state/lab-engined` and joins `lab-engines`). Check:
   `curl -s --unix-socket ~/.local/state/lab-engined/engined.sock http://x/status` → `[]`; `lab setup check` line 6f;
   log `journalctl -u lab-engined`. After changing the allowlist: nothing to restart (read on every request).
   Locally built engine images (allowlisted by full image ID, not a registry digest): `lab-loom:0.3.0` =
   `docker build -t lab-loom:0.3.0 ~/homelab/engines/loom`, on marvin (`big-loom`) and on zaphod (`coder-loom`, also
   in engines/loom/install-zaphod.sh). The same Dockerfile gives a different image ID on each build (2026-12-06:
   marvin 88674b20f9e4, zaphod e234fa72de10; the contents are pinned: Python image by digest, hashed packages), so
   after a rebuild put the new ID (`docker image inspect lab-loom:0.3.0 --format '{{.Id}}'`) in engines/<machine>.json
   and in the install script.

## 6. Web pages and outside services (by hand for now; each is a to-do for code)

1. **Cloudflare DNS:** `A` records `ai.dopamine911.com` and `*.ai.dopamine911.com` → zaphod's Tailscale IP, DNS only (grey cloud).
2. **Open WebUI** (`https://chat.<DOMAIN>`): first account becomes admin (always allowed, even with ENABLE_SIGNUP=false; sign-up is closed
   for everyone after it, checked in the v0.12.4 source). All other settings come from `hub/compose.yaml`. Then create an admin API key
   (Settings > Account > API keys) for scripts: `OPENWEBUI_API_KEY` in `hub/.env` and Proton Pass.
3. **Beszel** (`https://monitor.<DOMAIN>`): create the account; **Add system** for each machine:
   zaphod = host `127.0.0.1`, port `45876`; marvin = host `100.101.162.9` (its Tailscale IP), port `45876`.
   Then `lab monitors` (asks for the Beszel login) adds the network monitors.
4. **Models panel:** nothing to do (`hub/models-panel/index.html` is in git; Caddy serves it). Check: https://models.<DOMAIN> lists both machines.

Data not in git (lost in a rebuild unless backed up): Open WebUI (`hub/data/open-webui`), Beszel (`hub/data/beszel`),
MLflow (`hub/data/mlflow`). They are backed up every night at 04:17 (Chicago time) to marvin by `setup/backup-to-marvin.sh`
(last 14 nights; log in `~/.cache/backup-to-marvin.log`). Temporary: moves to the NAS after its rebuild (issue #30).
On a rebuilt zaphod, run `setup/backup-to-marvin.sh install` to turn the nightly backup back on.
Not backed up on purpose (rebuilt empty, nothing lost that matters): `~/.local/state/lab-actions/` (button tokens, 24 h;
tap log; rerun output) and `~/.local/state/lab-watchdog/` (current problems, snoozes; log).

### lab CLI (issue #6)
`setup/host.sh` step 10 builds and installs it on both machines (`~/homelab/cli/build.sh install`; pinned Go container,
nothing installed on the host). Good result: `lab version` prints a commit id, `lab manifest` has no "unknown", and
`lab setup check` ends with "all done". Without a terminal `lab` prints help (safe in scripts). Every command: `lab --help`,
reference in docs/cli/. The old scripts (tuning/speed, hub/image-mode, ...) were removed 2026-11-18 (#52): use `lab`. Still scripts: `setup/host.sh` (it installs Docker and builds lab),
`setup/backup-to-marvin.sh` (cron; it moves with the NAS, #30; the memory sync cron runs `lab memory sync` since #52), the Strata
scripts (on hold).

### Renovate (issue #7, decisions.md 40)
After `renovate.json` is on main: https://github.com/apps/renovate → Install → **Only select repositories** →
`local-ai-lab`. (Installing before the config is on main makes it open its own onboarding PR with default, grouped
settings: close that PR.) Good result: within about an hour a "Dependency Dashboard" issue and the first update PRs
(label `versions`, at most 2 an hour). Merge one at a time and run the check in its body.

### GitHub repo settings (issue #8)
Secret scanning and push protection on the public repo (enabled 2026-10-30; free for public repos):
```
gh api -X PATCH repos/dopamine911/local-ai-lab -F 'security_and_analysis[secret_scanning][status]=enabled' \
  -F 'security_and_analysis[secret_scanning_push_protection][status]=enabled'
```
Good: `gh api repos/dopamine911/local-ai-lab --jq .security_and_analysis` shows both `enabled`. (Generic "non-provider
patterns" are not available on this plan: they stay disabled.) The local gitleaks hook stays the first layer.

### Restore from marvin (after section 5, before starting the hub)
1. See the snapshots: `~/homelab/setup/backup-to-marvin.sh list`. Pick the newest, e.g. `2026-10-29_0417`.
2. Stop the hub: `cd ~/homelab/hub && docker compose down`.
3. Copy back (sudo, because the containers' files belong to root):
   ```
   S=backups/zaphod/2026-10-29_0417
   sudo rsync -a -e "ssh -i /home/daniel/.ssh/id_ed25519" daniel@marvin:$S/hub-data/ ~/homelab/hub/data/
   rsync -a marvin:$S/llama-swap-data/ ~/homelab/zaphod/llama-swap/data/
   ```
   The `.env` files are in `marvin:$S/env/` too (and in Proton Pass).
4. `sudo chown -R 999:999 ~/homelab/hub/data/localrecall-db` (the backup stores it as daniel; the database must own it).
5. Start: `docker compose up -d`. Good: your old chats are in Open WebUI; Beszel shows its history.
   If the memory search finds nothing (watchdog `mcp-calls`), re-index: plans/switch-move-timeline.md 20:59.
