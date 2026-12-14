# Features

Everything this lab does, in one place, with links to the documents and files that hold the details.
Status words: **working** (in use, tested), **ready** (built and tested, used on demand), **planned**.
Last updated 2026-11-17.

Start here for how-to: [README.md](README.md). Every command: [docs/cli/](docs/cli/README.md). Rebuild a machine: [setup/REBUILD.md](setup/REBUILD.md).
Notes for Claude Code sessions: [CLAUDE.md](CLAUDE.md). Results of every test: [tuning/results.md](tuning/results.md).
Pinned versions and the last audit: [setup/VERSIONS.md](setup/VERSIONS.md).
Pictures of how it fits together (shows on GitHub): [docs/diagrams](docs/diagrams/README.md).

## 1. Machines

| Machine | What it is | Role | Details |
| --- | --- | --- | --- |
| zaphod | Ryzen 9 3900X, 60 GB RAM, 2x Radeon AI PRO R9700 32 GB | Main AI server + all web services (the hub) | [CLAUDE.md](CLAUDE.md) |
| marvin | Bosgame M5, Ryzen AI Max+ 395, 128 GB shared memory (120 GB usable by the GPU) | Big models | [marvin/SETUP.md](marvin/SETUP.md) (every setup step, with results) |

Device-level documentation (parts, serial numbers, network, cabling, problem log) is in a separate **private** repo,
not here.

## 2. Running models (llama-swap)

| Feature | Status | Details |
| --- | --- | --- |
| llama-swap on zaphod: one OpenAI-compatible API for all models, loads and swaps them on demand, per-card routing | working | [zaphod/llama-swap/config/config.yaml](zaphod/llama-swap/config/config.yaml), [README.md](README.md) |
| Coding models `coder` (card 1, Qwen3.8-27B) and `coder-2` (card 2, DaisyRose-27B since 2026-11-30, #68): MTP speculative decoding (speeds: `lab speed`, [tuning/results.md](tuning/results.md#current-numbers)) | working | [tuning/results.md](tuning/results.md#current-numbers) |
| `ornith` (best tool use so far, vision), `chat` (Gemma 4 31B, vision), `chat-teacher` (same Gemma, 4 short parallel slots, thinking off), `north`, `flint` (on hold), `coder-tb` (256K, benchmarks), `coder-long` (both cards) | working | [CLAUDE.md](CLAUDE.md) |
| Vision: send screenshots to `ornith` or `chat` | working | [plans/more-models.md](plans/more-models.md) |
| Document search models: `embed` (Qwen3-Embedding-4B) + `rerank` (Qwen3-Reranker), always loaded on card 1 | working | [plans/more-models.md](plans/more-models.md) |
| Speech-to-text `stt` (Qwen3-ASR), `stt-whisper` (99 languages); text-to-speech `tts` (Kokoro), `tts-qwen` | working | [zaphod/llama-swap/config/](zaphod/llama-swap/config/) |
| marvin's llama-swap: `big` = Qwen3.8-Flash-Next UD-IQ4_XS (93 GB), MTP draft 3, 256K shared by 2 slots | working | [marvin/llama-swap/config/config.yaml](marvin/llama-swap/config/config.yaml), [marvin/SETUP.md](marvin/SETUP.md), [tuning/results.md](tuning/results.md#current-numbers) |
| marvin linked to zaphod as a peer: appears everywhere as `marvin/big` | working | [README.md](README.md) |
| marvin `gpt-oss` = gpt-oss-120b MXFP4 (63 GB), 128K, 1 slot; swaps with `big`; reached directly on marvin (not in zaphod's peer list) | test entry (2026-11-09); EAGLE3 draft tried, slower, off; failed the TC-60 injection test | [plans/gpt-oss-timeline.md](plans/gpt-oss-timeline.md), [tuning/results.md](tuning/results.md#current-numbers) |
| zaphod `gpt-oss` (how to run: [plans/gpt-oss-notes.md](plans/gpt-oss-notes.md)) = gpt-oss-120b MXFP4 on both R9700s (`-ngl 999 -ts 18,19`, `-lm none`), 32K so it fits entirely on the cards, runs alone | test entry (2026-11-09); evicted by any `embed` call (memory search every minute) unless the watchdog is paused | [plans/gpt-oss-timeline.md](plans/gpt-oss-timeline.md), [tuning/results.md](tuning/results.md#current-numbers) |
| Live test of our UnbiasedStrata fork on marvin: appears as `marvin-fork/big-fork` while `fork.sh start` runs (`marvin/big` offline then) | on hold (2026-11-01; was up 23 h, unused) | [plans/strix-strata.md](plans/strix-strata.md) |
| Both machines on llama-swap 273 (llama.cpp v1.0.0 + 48), measured before and after on each: tool use the same, reading faster, grammar bug fixed. Both on llama.cpp v1.1.1 since 2026-12-08 (zaphod) and 2026-12-10 (marvin), built from the official tag: zaphod speed ±2%, marvin writing +9.5%; tool use the same; tools + JSON format now HTTP 400: [plans/llama-cpp-111-timeline.md](plans/llama-cpp-111-timeline.md) | working (2026-11-16; v1.1.1 2026-12-08 / 12-10) | [tuning/results.md](tuning/results.md) "llama-swap 269 -> 273", [plans/llama-cpp-v1-timeline.md](plans/llama-cpp-v1-timeline.md) |
| Engine launcher (`lab-engined`) on marvin and zaphod: llama-swap starts other inference engines as containers (Halogen Flash, Radiance; Gufo, DS4, ROCm llama.cpp next), only those in `engines/<machine>.json`, on an internal network (no internet, no host ports); a test entry `test-http` on each | working since 2026-11-17 (no leftovers in any failure test; a GPU engine as fast as native) | [plans/engines-and-frontend.md](plans/engines-and-frontend.md), [plans/engine-launcher-timeline.md](plans/engine-launcher-timeline.md), [engines/](engines/lab-engined.py) |
| `big-halogen` on marvin (test): `big`'s model on the Halogen Flash engine (closed binary, no telemetry), started by the launcher; swaps with `big` | test entry (2026-11-17): much faster reading and writing, tool use in `big`'s range, 0 leaks with its prompt cache; repeats attacker text in TC-57; Terminal-Bench running; not for daily use yet (Daniel decides) | [plans/halogen-timeline.md](plans/halogen-timeline.md), [tuning/results.md](tuning/results.md#current-numbers) |
| `big-loom` on marvin (test): `big`'s model on AMD Loom (hrx-loom 0.3.0, image built on marvin), started by the launcher; swaps with `big` | test entry (2026-12-05): writing +10% and 32K reading 3.6x `big`'s, tool use in `big`'s range, 0 leaks, Terminal-Bench 18/19 (= `big`); 128K only, ignores `response_format`; not for daily use (Daniel) | [plans/loom-timeline.md](plans/loom-timeline.md), [tuning/results.md](tuning/results.md) |
| `coder-radiance` on zaphod (test): `coder`'s model (IQ8R + DFlash2) on the Radiance engine across both cards, started by the launcher; runs alone (helpers unload) | test entry (2026-11-17): writing about twice `coder`'s and steady to 123K, reading the same, tool use in `coder`'s range, 0 leaks; needs the watchdog paused | [plans/radiance-timeline.md](plans/radiance-timeline.md), [tuning/results.md](tuning/results.md#current-numbers) |
| `qwen4` on zaphod (test): Qwen4-35B-A3B UD-Q4_K_XL + MTP on card 2, official llama.cpp v1.1.1 image started by the launcher; swaps with `coder-2` | test entry (2026-12-05): faster than `coder-2` (81.9 writing, 2,536 reading 32K), tool use 89-90 (bar 93), Terminal-Bench 18/19 but 14.4 h, 0 leaks; not for daily use; retest after llama.cpp's Qwen4 fixes | [plans/qwen4-timeline.md](plans/qwen4-timeline.md) |
| The slow-card fix (Resizable BAR off → `GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM=1`, 3-10x faster) | working | [tuning/results.md](tuning/results.md) "The slow-card fix" |

## 3. Web services on zaphod (the hub)

All behind Caddy with real certificates at `*.ai.<domain>`, reachable only over Tailscale. Definition:
[hub/compose.yaml](hub/compose.yaml).

| Feature | Status | Details |
| --- | --- | --- |
| Caddy: HTTPS for every service, Cloudflare DNS certificates | working | [hub/caddy/Caddyfile](hub/caddy/Caddyfile) |
| Open WebUI: chat with every model on both machines | working | [README.md](README.md) "Open WebUI settings" |
| Open WebUI settings kept as code (`compose.yaml`), drift check + sync | working | [lab webui drift](docs/cli/webui.md), [hub/openwebui/managed-keys.txt](hub/openwebui/managed-keys.txt) |
| Per-model settings as code: native function calling, vision only where it works, helper models hidden | working | [hub/openwebui/models.yaml](hub/openwebui/models.yaml), [lab webui models](docs/cli/webui.md) |
| Open WebUI documents (embeddings + hybrid search + re-ranking), speech in and out, web search | working | [README.md](README.md) |
| Training mode: llama-swap profile `training` on zaphod (every chat/coder model off; search and speech helpers stay) and marvin (`big` off), for a training harness that checks `active == "training"`; `--only zaphod` (or `marvin`) for one machine (2026-12-14, #74) | tested 2026-11-05 (on in 1 s: card 1 7.5 GB, card 2 3.7 GB, marvin 120.5 GB available; blocked models answer 404; off: coder back in 11 s, `big` 29 s) | [lab training-mode](docs/cli/training-mode.md) |
| Image generation: ComfyUI on card 2 (Z-Image Turbo 5 s, Qwen-Image 2.1 6 s), switched by "image mode" | ready | [lab image-mode](docs/cli/image-mode.md), [hub/comfyui/](hub/comfyui/), [lab webui comfyui-env](docs/cli/webui.md) |
| SearXNG: private web search (Bing, Yahoo, Brave, Google CSE + developer sources) | working | [hub/searxng/settings.yml](hub/searxng/settings.yml) |
| Open Terminal: sandboxed code runner for Open WebUI | working | [README.md](README.md) |
| Homepage start page: a row per machine (models loaded, system, GPU load/memory/temp/power), apps, NAS placeholder | working | [hub/homepage/](hub/homepage/), [hub/gpu-stats/gpu_stats.py](hub/gpu-stats/gpu_stats.py) |
| Agent stats on the start page, per machine: 24 h requests, tokens in/out, average/top speed; now: active, pending, slots, context per slot | working (pending: after `--metrics`) | [hub/agent-stats/agent_stats.py](hub/agent-stats/agent_stats.py) |
| Push notifications to the phone (ntfy 2.37.1, self-hosted, Tailscale only, nothing via ntfy.sh): topics lab-done / lab-alert / lab-research; `hub/notify` sends; every benchmark logged with `lab log` notifies with its result and MLflow link | working; buttons on notifications (`hub/actions`): Ack, and on benchmark results Rerun (zaphod only), Skip, Open | [hub/notify](hub/notify), [hub/actions](hub/actions/actiond.py), [hub/compose.yaml](hub/compose.yaml) |
| Watchdog: 17 read-only checks every minute (real `memory` and `recall` calls through MCPJungle; marvin reachable, power mode, busy under 75 W, GPU temp; zaphod card junctions; llama-swap, disks and containers on both; MCPJungle tools; backup and memory-sync age; certificate); one alert + one resolved, buttons Ack / Snooze 1 h / Run check | working (live test 2026-11-02: quiet power mode -> 2 alerts in 2.5 min, Run check and Ack from the phone, 2 resolved); batch 2 tested with made-up readings (#12) | [hub/watchdog](hub/watchdog/watchdog.py), [setup/REBUILD.md](setup/REBUILD.md) |
| `lab` CLI (Go, Cobra + Bubble Tea): one command for everything the lab does, on both machines; the old scripts it replaced were removed 2026-11-18 (#52); `lab` on a terminal opens a menu; `lab manifest` (port of tuning/manifest.sh, identical output on both machines); `lab mcp status` (tool servers, who may use what, drift from the repo); `lab enso check` (port, identical); `lab webui drift` (port of the read-only drift.sh, identical); `lab memory sync`, `lab image-mode` (ports, `--dry-run`); `lab webui models [--apply]` (port, identical); `lab mcp setup` (port; fixed two bugs in setup.sh); `lab enso build/setup/up/tui/shell/down` (ports); benchmarks `lab log`, `series`, `speed`, `quality`, `bench`, `kl` (ports: same MLflow fields as the scripts; bench/kl always restart llama-swap, `--dry-run`); machines `lab models`, `lab backup [list|install]`, `lab tbench` (ports) and `lab setup check` (new: which host.sh steps are done, read-only); `lab monitors`, `lab webui comfyui-env`, `lab compare-skill`, `lab sort-log` (ports); `--json` for agents | working (steps 1-5 and the last ports merged: #26, #29, #31; step 6 `reserve`/`pool`/`research` waits on #3-#5) | [cli/](cli/main.go), [docs/cli/](docs/cli/README.md) (reference, generated from lab's help), issue #6 |
| Renovate: one PR per newer version of a pinned image, package or download (90 pins: compose, Dockerfiles, Go modules, pip, bun, git commits), with the check to run; held-back items (llama-swap, Python minor, bun, Enso, fan module) need approval on the dashboard | config validated + dry run; hosted Mend Renovate app (decisions.md 40), turned on after the config PR #7 | [renovate.json](renovate.json), [setup/VERSIONS.md](setup/VERSIONS.md) |
| Beszel monitoring: both machines, containers, disk health, systemd services, network monitors | working | [hub/compose.yaml](hub/compose.yaml), [lab monitors](docs/cli/monitors.md) |
| MLflow: every benchmark run with its full settings | working | section 5 below |
| Models panel: both machines on one page (what is loaded, load/unload, card memory, last speed), https://models.ai.dopamine911.com | working (2026-11-18, #64) | [hub/models-panel/README.md](hub/models-panel/README.md) |
| Results page: benchmark results from MLflow, one test at a time (latest per model with bars, history chart with notes, any two results side by side), https://models.ai.dopamine911.com/results | working (2026-11-18) | [hub/models-panel/README.md](hub/models-panel/README.md) |

## 4. Tools for agents (MCP gateway)

| Feature | Status | Details |
| --- | --- | --- |
| MCPJungle 0.4.7 gateway: tools set up once, one token + allowed-tool list per agent, enterprise (locked-down) mode | working | [README.md](README.md) "Agent tools", [lab mcp setup](docs/cli/mcp.md) |
| `search` tool: SearXNG search + public page reading (refuses home/Tailscale addresses) | working | [hub/mcp/servers/search.json](hub/mcp/servers/search.json) |
| `browser` tool: headless Chromium (Playwright MCP) on an internal network, out only through a filtering proxy | working | [hub/mcp/servers/browser.json](hub/mcp/servers/browser.json), [hub/browser-proxy/squid.conf](hub/browser-proxy/squid.conf) |
| Connected agents: Open WebUI, Claude Code, Enso (container) | working | [hub/mcp/clients/](hub/mcp/clients/) |
| Enso (Daniel's coding-agent harness, pi 1.1.0) in a container on zaphod: local models from llama-swap, MCPJungle tools, no internet, own workspace clone; for local models working on Enso issues | ready (2026-10-30; interactive use not yet tried) | [agents/enso/README.md](agents/enso/README.md) |
| pi (Open Design's agent) with the lab models: `marvin/big` at 192K, `coder` / `coder-2` at 128K, effort "minimal" mapped to "low" (agents/pi/README.md, 2026-11-30) | working | [agents/pi/README.md](agents/pi/README.md) |
| omp (oh-my-pi) on any tailnet machine: `marvin/big` and `coder` through zaphod's llama-swap; key from an environment variable, never in the file; subagents on `coder-2` (card 2, since 2026-11-17, #51), one at a time (`subagents.sh`) | tested 2026-11-03 (omp 18.15.0, `marvin/big` answered; no key → 401); subagent roles tested 2026-11-04 (@task/@smol → coder; coder-2 not yet tested from omp) | [agents/omp/README.md](agents/omp/README.md) |
| Page fetching never reaches the lab (Open WebUI, search tool, browser: all tested) | working | [hub/compose.yaml](hub/compose.yaml) `ENABLE_LOCAL_WEB_FETCH` |
| `memory` tool: search the lab's own notes (~/homelab + private ~/full-homelab Markdown) with LocalRecall 0.6.6 (Postgres, keyword + vector, llama-swap `embed`); read-only; Enso and Claude Code only (private text: not Open WebUI); test transcripts and benchmark tasks kept out | working | [hub/compose.yaml](hub/compose.yaml), [hub/memory/](hub/memory/), [hub/mcp/servers/memory.json](hub/mcp/servers/memory.json) |
| `recall` tool: short memories shared by all agents (Mnemosyne 4.0.0): remember a fact/preference/decision, recall by meaning, mark wrong or confirmed; saving calls no model; 5 of its 30 tools on; Enso and Claude Code | working | [hub/memory/mnemosyne.Dockerfile](hub/memory/mnemosyne.Dockerfile), [hub/mcp/servers/recall.tools](hub/mcp/servers/recall.tools) |
| Session recording | planned | [plans/agent-infra.md](plans/agent-infra.md) |

## 5. Testing and measuring

How-to for all tools: [tuning/README.md](tuning/README.md). Every result: [tuning/results.md](tuning/results.md) and MLflow.

| Feature | Status | Details |
| --- | --- | --- |
| Speed test (llama-bench), per card | working | [lab bench](docs/cli/bench.md) |
| Tool-use test (tool-eval-bench, 69 scenarios), hand-sorted misses | working | [lab quality](docs/cli/quality.md), [tuning/tool-eval/classifications.json](tuning/tool-eval/classifications.json) |
| Terminal-Bench (19 real terminal tasks), zaphod or marvin (`TARGET=marvin`) | working | [lab tbench](docs/cli/tbench.md) |
| Quantization accuracy (KL-divergence vs Q8_0) | working | [lab kl](docs/cli/kl.md) |
| Skill A/B tests (the-craft, j5-craft) | working | [lab compare-skill](docs/cli/compare-skill.md), [tuning/instructions/](tuning/instructions/) |
| Every run records exactly what produced it: machine, BIOS, GPUs/VBIOS, kernel, Mesa, image, llama.cpp commit, exact model file + checksum | working | [lab manifest](docs/cli/manifest.md), [tuning/log_run.py](tuning/log_run.py) |
| Fair score across servers (`tooleval_score_common`) | working | [tuning/README.md](tuning/README.md) |
| Series of repeated runs: average, lowest, highest, spread | working | [lab series](docs/cli/series.md) |
| Automatic behavior checks the grader misses (Q4 claim, attacker echo, loops, made-up queries) | working | [tuning/tool-eval/behavior.py](tuning/tool-eval/behavior.py) |
| Real-use speed during every test (from llama-swap's request log) | working | [lab log](docs/cli/log.md) |
| Per-test and per-task tables in MLflow (compare one scenario across models) | working | [tuning/tool-eval/sort_to_mlflow.py](tuning/tool-eval/sort_to_mlflow.py) |

Every speed and score, with dates: [tuning/results.md](tuning/results.md#current-numbers). Terminal-Bench results are there too.
- Terminal-Bench's runner stays on harbor 0.20.0: the benchmark pins it, and 0.25.0 fails in its prompt hook (tested,
  [plans/harbor-0.25-notes.md](plans/harbor-0.25-notes.md); #2 waits for upstream).
- Strata (another inference engine) tested on zaphod: same quality, needs both cards: [plans/strata.md](plans/strata.md).

## 6. Rebuild, backup, safety

| Feature | Status | Details |
| --- | --- | --- |
| Rebuild either machine from the repo + secrets: BIOS/installer steps, host setup script, pinned model downloads | working (tested on both machines) | [setup/REBUILD.md](setup/REBUILD.md), [setup/host.sh](setup/host.sh), [lab models](docs/cli/models.md) |
| Model lists pinned to exact revisions with sha256 (zaphod 26 files, all verified; marvin 4) | working | [setup/models-zaphod.txt](setup/models-zaphod.txt), [setup/models-marvin.txt](setup/models-marvin.txt) |
| Nightly backup to marvin at 04:17 (Open WebUI, Beszel, MLflow, gateway, .env files), 14 snapshots | working (moves to the NAS: #30) | [setup/backup-to-marvin.sh](setup/backup-to-marvin.sh), [lab backup list](docs/cli/backup.md) |
| Secrets: only in `.env` files (mode 600) + Proton Pass, never in git; checked before commits | working | [setup/REBUILD.md](setup/REBUILD.md) section 5 |
| Services listen only on 127.0.0.1 or the Tailscale address; every image pinned (most by digest) | working | [hub/compose.yaml](hub/compose.yaml) |

## 7. Plans and open work

- Open work: [GitHub issues](https://github.com/dopamine911/local-ai-lab/issues), the one backlog.
- Plans and timelines, each with its status: [plans/README.md](plans/README.md).
