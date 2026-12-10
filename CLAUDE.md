# zaphod homelab notes

This repo is public. Personal notes live in ~/.claude/CLAUDE.md, not here. Never commit .env files or keys.

Overview of every feature with links: `FEATURES.md` (keep it updated when adding or changing a feature).

## Machines
- zaphod (this machine): Ubuntu 26.04 server, Ryzen 9 3900X, Gigabyte B550I AORUS PRO AX (mini-ITX), 2x Radeon AI PRO R9700 (32 GB each). On the cable (eno1, 2.5 Gb/s, MikroTik switch) since 2026-11-09 (host.sh step 6e); Wi-Fi stays as backup.
  - Card 1: PCI 06:00.0, /dev/dri/renderD128, on an OCuLink dock via an M.2 adapter in the back (chipset) M.2 slot, PCIe 3.0 x4.
  - Card 2: PCI 0b:00.0, /dev/dri/renderD129, in the x16 slot (links at x8), drives the screen.
  - llama.cpp numbers them the other way round: card 1 = `Vulkan1`, card 2 = `Vulkan0`. Check with `llama-server --list-devices` (free memory per card). Card 1 is ~10% slower with MTP (its PCIe 3.0 x4 link).
- marvin: Bosgame M5, Ryzen AI Max+ 395, 128 GB (120 GB usable by the GPU). Ubuntu 26.04, llama-swap image `llama-swap-marvin:273-llama111` (since 2026-12-10, #73, plans/llama-cpp-111-timeline.md: `:273` with llama.cpp **v1.1.1**, the same `llama-server` binary as zaphod, image built on zaphod because marvin lacks memory to compile with `big` loaded; writing +9.5%, 120K writing +28%, 32K reading -0.8%, tool use 92/92/89 without the JSON scenarios vs 90.7 average, 0 leaks also with both slots busy (`tuning/leak-parallel.py`), chat-teacher -1.4%; rollback `:273`). Before: `llama-swap-marvin:273` (llama.cpp v1.0.0 + 48, e574a17, since 2026-11-16, plans/llama-cpp-v1-timeline.md; `:269` kept for rollback; writing +3.7%, 32K reading +9.4%, tool use the same; Mesa 26.2.6 tried 2026-11-09: +1%, rolled back). Model `big` = Qwen3.8-Flash-Next UD-IQ4_XS, 256K shared by 2 slots (since 2026-11-03; clients cap each conversation at 128K, except pi at 192K since 2026-11-30: agents/pi/README.md), MTP draft 3, `-ub 2048` (since 2026-11-19, #45: 32K reading 329 → 477 tok/s, tool use 6 seeds 89-93; marvin ~11 GB free with it loaded), ~40 tok/s writing (also ~40 in agent use since BIOS Performance; 33 was in Quiet mode). Linked to zaphod as a llama-swap peer: appears there as `marvin/big`. Test model `gpt-oss` (test only, not for daily use; gpt-oss-120b MXFP4, 128K, 1 slot, since 2026-11-09; swaps with `big`; not in zaphod's peer list): 53.4 tok/s writing, 820 tok/s reading 32K with `-b/-ub 4096` (+47% vs default; EAGLE3 draft was slower, off), tool use 82 vs `big` 90 (plans/gpt-oss-timeline.md). Engine launcher `lab-engined` (since 2026-11-17, plans/engine-launcher-timeline.md): llama-swap starts other engines as containers, only those in `engines/marvin.json`; a change to `engines/lab-engined.py` needs `sudo systemctl restart lab-engined` (Daniel); to remove an engine, take it out of llama-swap's config first, then the allowlist (removing both at once left one running on 2026-11-17, since fixed). Test model `big-halogen` (test only; Halogen Flash 0.20.6, same model as `big`): 83.6 tok/s writing, 2,144 reading 32K, tool use 93/93/91, 0 leaks with its prompt cache (plans/halogen-timeline.md); its runs need the engine tags in MLflow (`lab manifest` describes llama-swap, not the engine), and its `/slots` has no busy field. Test model `big-loom` (test only, Daniel 2026-12-05; AMD Loom hrx-loom 0.3.0, image `lab-loom:0.3.0` built on marvin from engines/loom/Dockerfile, `big`'s model as UD-Q4_K_XL from the loom-fun package, MTP 3, 128K, thinking medium via the llama-swap filter, prompt cache off): 50.1 tok/s writing, 1,735 reading 32K, 120K 51.9 / 1,541, tool use 91/93/91, ignores `response_format`, 0 leaks, Terminal-Bench 18/19 in 5.22 h (= `big`); needs engines/seccomp-loom.json (NUMA syscalls) and engine tags in MLflow; scripts send `Accept-Encoding: identity`, which llama-swap v272 turns into a doubled header that Loom drops (502): set `ACCEPT_ENCODING="gzip, deflate"` (plans/loom-timeline.md, #71). Setup log: `marvin/SETUP.md`. On the cable (eno1, 2.5 Gb/s, MikroTik switch) since 2026-11-09 (host.sh step 6e; Wi-Fi stays as backup); zaphod ↔ marvin ~270 MB/s (Wi-Fi was 25-28).

## Layout
| Path | What |
| --- | --- |
| `zaphod/llama-swap/` | zaphod's llama-swap: `compose.yaml`, `config/config.yaml`, `Dockerfile`; `.env` (ZAPHOD_KEY) and `data/` are local only. `~/llama-swap` is a link to here. |
| `hub/` | Caddy, Open WebUI, Beszel, Homepage, MLflow (see README.md) |
| `marvin/llama-swap/` | Files to copy to marvin |
| `tuning/` | Benchmarks and results (see tuning/README.md) |
| `setup/` | Rebuild a machine: REBUILD.md, host.sh, models-<machine>.txt (downloads: `lab models`) |

## llama-swap on zaphod
- Image `llama-swap-zaphod:273-llama111` (since 2026-12-08, #73, plans/llama-cpp-111-timeline.md; kept by Daniel 2026-12-10): `:273-media` below with only `llama-server` and `llama-bench` replaced by llama.cpp **v1.1.1** (1579b02) built from the official tag in the Dockerfile (stage `llama111`); Mesa 26.0.8 now installs from snapshot.ubuntu.com (2026-11-16), because the archive replaced it. Measured: speed ±2% (120K writing +8%), tool use the same without the JSON scenarios (94/95/94 vs 93/93/93), 0 leaks. **Tools + `response_format` in one request → HTTP 400** (llama.cpp #31862, on purpose; also with `tool_choice: required`; only `none` works). Rollback: compose image `:273-media`. Before: image `llama-swap-zaphod:273-media` (2026-11-16 to 2026-12-08, plans/llama-cpp-v1-timeline.md): official image `unified-vulkan-273` (a nightly build: its llama-swap program reports v272, 802f1c4; llama.cpp v1.0.0 + 48, e574a17; plus sd-server, audiocpp_server, llama-tts; whisper-server and its libraries kept from 269, because 273's needs Ubuntu 24.04's FFmpeg 6) on Ubuntu 26.04's Mesa (pinned 26.0.8), built from the Dockerfile. `:269-media` (b12020) kept for rollback; writing and tool use the same, 32K reading +13.8% (tuning/results.md). Models in /srv/models.
- Models: `coder` (card 1): Qwen3.8-27B UD-Q4_K_XL; `coder-2` (card 2): DaisyRose-27B Q4_K_XL since 2026-11-30 (RadixArk's RL-tuned Qwen3.8-27B, same architecture and MTP draft; Terminal-Bench 18/19 first try vs `coder-radiance` 16/19, tool use the same, short writing -3.8%, long context the same, 0 leaks; #68, plans/daisyrose-timeline.md). Both: MTP speculative decoding, 128K q8_0 context (since 2026-11-20, #65; was 64K f16: same card memory, writing at 30-54K -6.5%, 32K reading -3.5%, tool use 93/93/93 vs 96/93/92; clients set 131072; plans/coder-context-timeline.md). `coder-tb`: card 1, 256K context, q8_0 KV, MTP, for Terminal-Bench; swaps with `coder`. Card 2, swapping with `coder-2`, 256K q8_0 context: `ornith` (Ornith-1.5 35B-A3B Q4_K_M + vision; best tool-use score so far), `chat` (Gemma 4 31B, Google QAT Q4_0 + vision, 128K, general chat), `chat-teacher` (same Gemma file, 4 slots of 4K, `--swa-full`, q8_0 cache, thinking off, no vision, 15-min idle unload; for a project's many short parallel requests; 147 calls/min at 4 workers vs `chat` 33; card 2 28.4 GB with helpers), `north`, `flint` (on hold). Speech: `stt` (Qwen3-ASR), `stt-whisper`, `tts` (Kokoro) stay loaded on card 2; `tts-qwen` only next to `coder-2`. Preload logs 404 for the audio.cpp models; harmless. `embed` + `rerank` (document search) stay loaded on card 1. `coder-long`: both cards, 256K, not yet tested. `gpt-oss` (test only, not for daily use: Daniel 2026-11-09): gpt-oss-120b MXFP4 on both cards + RAM, runs alone (helpers unload; the watchdog skips its memory search while a run-alone model is loaded (#52), so only the :41 memory sync needs pausing), `--fit` places it (beats `--n-cpu-moe`), `-lm none`. Now 32K, -b/-ub 2048, split by hand (`-ngl 999 -ts 18,19`, fit off): nothing in RAM, 85.3 tok/s writing, 2,885 reading 32K, tool use = marvin (fit's split left part of 1 layer in RAM: 60.7 / 1,731). How to run: plans/gpt-oss-notes.md (at 128K with a RAM part 54.5 / 1,423; 128K all on cards with q8_0 + ub 512 was fastest, 78.8 / 2,208, but tool use 83 vs 97) (plans/gpt-oss-timeline.md).
- Test model `coder-radiance` (test only; Radiance 2.1.0 on both cards via the engine launcher, engines/zaphod.json): 103 tok/s writing, steady to 123K, tool use 96/93/94, Terminal-Bench 17/19 in 3.05 h, 0 leaks; runs alone (helpers unload: pause the :41 memory sync; the watchdog skips its memory search meanwhile, #52); its MLflow runs need engine tags (plans/radiance-timeline.md).
- Test model `qwen4` (test only, Daniel 2026-12-05; Qwen4-35B-A3B UD-Q4_K_XL + MTP draft 2, card 2, swaps with `coder-2`, 128K q8_0, effort high; official llama.cpp v1.1.1 image via the engine launcher, Mesa 26.2.4): 81.9 tok/s writing, 2,536 reading 32K, tool use 89/90/89 (v1.1.1 rejects tools + `response_format` with 400, llama.cpp #31862), Terminal-Bench 18/19 in 14.42 h (2.09M tokens written, 5x DaisyRose), 0 leaks; its MLflow runs need engine tags; retest after llama.cpp #33685/#33723 (plans/qwen4-timeline.md).
- Listens on 127.0.0.1:8080 only; `tailscale serve --bg --tcp=8080 tcp://localhost:8080` exposes it on the tailnet. Also https://zaphod.ai.dopamine911.com via Caddy.
- Profiles: `image-mode` (card 2 to ComfyUI) and `training` (`lab training-mode on|off|status`: every chat/coder model off on zaphod, `big` off on marvin; helpers stay; a training harness checks `active == "training"`). One profile at a time; a config reload switches it off.
- Config edits reload automatically. Check with `cd ~/llama-swap && docker compose logs --tail 20`. A reload also cuts
  marvin requests that pass through zaphod (peer) and are still running 30 s later ("peer shutdown timed out after 30s";
  2026-11-04 13:19 cut a 121K omp request): reload only when marvin is idle, or warn Daniel to retry.
- Commit every config change: "what · from → to · why". Benchmarks record the last commit that touched `zaphod/llama-swap/`.

## Rebuild
`setup/REBUILD.md` + `setup/host.sh` + `lab models` rebuild either machine. Every change to a machine (package, boot setting, Tailscale, web-UI setting, model) goes into a script or REBUILD.md in the same commit.

Open WebUI: every setting is in `hub/compose.yaml` (open-webui environment). Never tell Daniel to change Open WebUI in the web page: edit compose, then `lab webui drift --sync`; `lab webui drift` alone checks for hand changes. Per-model settings: `hub/openwebui/models.yaml` + `models.sh --apply`.

## Do not undo
- `GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM=1` in compose.yaml. Resizable BAR is off, and without this switch llama.cpp puts part of the model in system RAM: 3-10x slower.
- BIOS: CSM Support must stay Enabled, or Ubuntu won't boot (installed in legacy mode). This is also why Resizable BAR is off.

## Known issues
- marvin's GPU power limit can drop back to ~55 W (BIOS Quiet-like) after a BIOS visit (2026-10-30: happened after a
  fan change; cause not certain). Symptom: GPU 100% busy but 54-55 W, clock ~2,050 MHz, long prompts ~20% slower.
  Watch: the watchdog alerts on it (`hub/watchdog`: power mode not performance, or busy under 75 W for 2 min (was 100 W until 2026-11-04: false alarms on long-context writing at 89-125 W); tested
  2026-11-02 by setting quiet through the fan module: 54 W, 2,085 MHz, -20% reading). Under load it should be ~130-140 W.
  Fix without a BIOS visit (likely the same setting; not yet tried on the real fault):
  `echo performance | sudo tee /sys/class/ec_su_axb35/apu/power_mode` on marvin.
- `tool_choice: "required"` with `coder` can run away: the model answers in plain text, never calls a tool, and
  writes until the token limit (tool-eval TC-45: zaphod `coder` 1 of 3 runs on 269, 3 of 3 on 273; marvin `big` 0 of 2 on 269, 1 of 3 on 273; 2026-11-16). Clients: set `max_tokens`.
- llama.cpp#27148 (open upstream): the RAM prompt cache can put text from an unrelated finished conversation into a new
  request, not only under concurrent load: also one user sending two unrelated long prompts in a row. **Mitigated
  2026-11-02** (issue #10): `--cache-ram 0 --no-cache-idle-slots` (both; either alone still leaks) in the `${server}`
  macro on both machines, so every llama-server model has them. Measured: zaphod `coder` writing same, 32K reading
  +6.5%, but returning to a 12K-token conversation after another took the slot 2.7 → 13.9 s (read again in full);
  marvin `big` (2 slots, unified KV) writing same, 32K reading -6.8% after the first long prompt (likely the idle
  slot's tokens now stay in the shared cache), kept anyway (Daniel: privacy first). Remove, measured, once upstream
  fixes it (issue #34; plans/cache-leak-timeline.md, `tuning/cache-switch.py`).
- **Changed on zaphod 2026-12-08 and marvin 2026-12-10** (llama.cpp v1.1.1): tools + a JSON format now get HTTP 400 "Cannot use response_format or json_schema with tools." (grammar-repro 3, 4, 5, 8); send the format with `tool_choice: "none"` or without tools. marvin the same since 2026-12-10. Earlier: **Fixed on zaphod 2026-11-16** and on marvin the same day (image 273 on both, llama.cpp v1.0.0 includes upstream fix #31956; `tuning/grammar-repro.py` all OK on both; the client workaround below is no longer needed). llama.cpp b11870 and b12020 (llama-swap 267 and 269; re-tested 2026-11-02) reject Qwen3.8 and Ornith requests that combine tools with a required JSON format ("failed to parse grammar"). Flint is unaffected. Cause found 2026-11-02: `common/parsers/qwen3-coder.cpp` makes the grammar lazy even with a response format, so it comes out empty; upstream issue #31342 open, fix PR #31395 closed unreviewed (plans/grammar-bug-timeline.md). Client workaround: `tool_choice` "required" or "none" with the format. Re-test with `tuning/grammar-repro.py` after a llama.cpp update.

## Results
`tuning/results.md` (summary) and MLflow https://mlflow.ai.dopamine911.com (every run). Tools: `lab speed`, `quality`, `bench`, `kl`, `tbench`, `compare-skill`, `series` (one CLI for the lab: `lab --help`, docs/cli/; the old scripts were removed 2026-11-18, #52); see tuning/README.md.

## Open work
GitHub issues are the one backlog (https://github.com/dopamine911/local-ai-lab/issues); `plans/README.md` indexes the plans
with their status. Add new work as an issue, not as a list here.
Standing policy (not a task): llama.cpp stays on the pinned build, updated measured (plans/llama-cpp-v1-timeline.md). If we
need our own fixes: a small patch set on top of a pinned official tag, built from source, each patch offered upstream; not
a long-lived fork.

Disk: root LVM volume expanded 2026-10-28 from 100 GB to the full 929 GB SSD.
Before a big download or image build: `df -h /` and `~/homelab/hub/watchdog/watchdog.py status` (sessions don't see the phone
alerts: on 2026-11-17 zaphod sat under 10% free for 4 h before anyone looked; #50). Build cache is pruned weekly (host.sh 6g).
Hub: DOMAIN=ai.dopamine911.com; Cloudflare A records ai + *.ai -> zaphod's Tailscale IP (DNS only). Models panel https://models.ai.dopamine911.com (hub/models-panel, #64): both machines, load/unload; Caddy passes only its calls.
A changed key in hub/.env reaches Caddy only after `docker compose up -d caddy` (a restart keeps the old value: on 2026-11-18 Caddy still had a 9-character placeholder for MARVIN_KEY).
