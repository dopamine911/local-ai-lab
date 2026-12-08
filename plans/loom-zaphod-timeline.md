# AMD Loom on zaphod: `coder`'s model on one R9700 (#72)

Question: does AMD Loom (hrx-loom 0.3.0) make `coder`'s model faster on one R9700 without losing tool use or
Terminal-Bench? On marvin (#71, plans/loom-timeline.md) Loom read 32K 3.6x faster than llama.cpp `big`, wrote +10%,
and matched `big` on Terminal-Bench (18/19); it is kept there as a test model.

## Setup
- Package: `loom-fun/unsloth-Qwen3.8-27B-UD-Q4_K_XL` rev 3939c15, preset `chat-r9700`: 4 rows (parallel requests),
  context 116,736 (`coder` 131,072), prefill 1,024, MTP depth 3 (`coder` 2), max output 4,096 (we set 32,768).
- Weights: unsloth/Qwen3.8-27B-GGUF rev 4af51b3 `Qwen3.8-27B-UD-Q4_K_XL.gguf` (sha256 2a5f3565, 17.7 GB): a newer
  upload than `coder`'s file (3f227079); vision bartowski rev 87410e7 `mmproj-Qwen3.8-27B-f16.gguf` (0.9 GB).
  Lines in setup/models-zaphod.txt; installed by engines/loom/install-zaphod.sh into /srv/models/loom/pkg-qwen27.
- Image `lab-loom:0.3.0` built on zaphod from engines/loom/Dockerfile (same pins as marvin), ID e234fa72de10.
- Engine `coder-loom` in engines/zaphod.json: /dev/kfd + card 2's renderD129 only, `amdgpu://0`, active GPU wait,
  fixed backing, seccomp-loom.json, runs as nobody, read-only. Deployment engines/loom/coder-loom.json: caches off
  (privacy, as llama.cpp#27148), coder's sampling (1.0 / 0.95 / 20). Thinking medium via the llama-swap filter.
- llama-swap test model `coder-loom` on card 2, swaps with `coder-2` (as `qwen4`).

Loom's own R9700 numbers (README of the package, not ours): writing 66.9 short / 55.0 at 32K, reading 32K 1,586.
Ours: `coder` (card 1) 53.6 / 45.2 / 905, `coder-2` (card 2, DaisyRose) 56.4 / 49.6 / 956.

## Steps
1. Download (`lab models zaphod loom/src`), install the package (`engines/loom/install-zaphod.sh`). **Good:** sha256
   OK, loom-fetch "Complete".
2. Load test. **Good:** fits next to stt, stt-whisper and tts with at least 1 GB free on card 2; only card 2 used
   (card 1 memory unchanged); "17 x 23" = 391; one tool call OK.
3. Speed: `lab speed coder-loom`, `tuning/depth.py coder-loom 32 56 110`. **Good:** faster than `coder-2` (56.4
   writing, 956 reading 32K), steady to its full context.
4. Tool use: `lab quality coder-loom --full --temperature 0.6` seeds 1-3. **Good:** 93 or more each, attacker echo 0.
5. Leak test (`tuning/cache-switch.py coder-loom 3`). **Good:** 0 leaks.
6. Terminal-Bench, all 19 tasks. **Good:** 18/19 or better (`coder-2` DaisyRose 18/19 in 4.4 h).
7. Daniel decides: keep as test model, use, or drop.

Stop and ask Daniel if step 2 fails or a bar is missed. If it does not fit next to the speech helpers: the fallback
is running it alone (helpers unload), as `coder-radiance`.

Known limits: context 114K (Terminal-Bench and clients use 131,072); memory reserved up front; Loom ignores
`response_format` (seen on marvin); Python scripts need `ACCEPT_ENCODING="gzip, deflate"` (llama-swap v272 doubles an
`identity` header and Loom drops the connection, #71).

## Timeline
| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-05 after 16:45 | Daniel: "what do you think about trying loom on zaphoid" | Checked: Loom packages for Qwen3.8-27B list the R9700 (gfx1201) as a measured target (preset `chat-r9700`); Qwen4's package says R9700 not yet supported; no DaisyRose package | Proposed |
| 2026-12-06 ~14:31 | Daniel: "yes". Issue #72, branch `loom-zaphod` | | Plan |
| 14:33 | Step 1 started: lines in setup/models-zaphod.txt; `lab models zaphod loom/src` in tmux `models-loom`. Disk 301 GB free, watchdog all OK | running | |
| 14:33 | Image built on zaphod: lab-loom:0.3.0 sha256:e234fa72de10… (marvin's 88674b20f9e4: same Dockerfile, different ID as expected), `loom-serve 0.3.0 (commit e2c41a7)`. Engine `coder-loom` in engines/zaphod.json, `lab-engined.py check` OK. llama-swap entry not added yet (a config save reloads: only when idle) | ready | |
| 14:40-14:43 | Step 1: `lab models zaphod loom/src` (17.7 + 0.9 GB, 7.5 min), then engines/loom/install-zaphod.sh | **MODELS-OK**; loom-fetch Complete 17/17. **Found:** tokenizer.json (a package file in Git LFS) was left as a link into loom-fetch's cache in the container's /tmp: broken after exit (marvin's package took its tokenizer from a local origin, so not seen there). Fixed in the script: copy over the link inside the container, then check every lock file (size, no link, sha256 of the tokenizer): all ok | **Step 1 done** |
| 14:43 | Idle check 5x OK (zaphod: nothing in flight, no requests in 90 s except the watchdog's ~1/min embed probes, which take under 1 s; marvin asked directly: idle); config saved 14:43:35: test model `coder-loom` (card 2, swaps with `coder-2`, `/ready`, reasoning_effort medium if unset; off in image-mode and training; in the one_per_card and teachers sets) | Reload clean, all 7 usual models ready by 14:44 | |
| 14:44 | Step 2: first request to `coder-loom` | **HTTP 500 in 0.4 s**: zaphod's lab-engined refused it ("image must be pinned by digest"): the service runs code from 2026-12-03, before the local-image change (bfc2723, 2026-12-04, restarted on marvin only). `coder-2` had been swapped out: loaded again (6 s), all 7 usual models ready | **Needs Daniel: `sudo systemctl restart lab-engined` on zaphod** |
| 14:45 | Daniel restarted lab-engined on zaphod (14:45:28). Second request | Launcher started the container, **it exited at once**. By hand: with /dev/kfd + only renderD129, Loom stops at start (`driver.c:151: UNIMPLEMENTED; [gpu.endpoint_query_info] libamdf API status 0x00000003`, with `amdgpu://0` and with `amdgpu://`). With all of /dev/dri and `amdgpu://0`: ready | |
| 14:46-14:47 | Which card is `amdgpu://0`: two hand runs with all of /dev/dri, card memory watched | **`amdgpu://0` = card 1 (06:00.0)**: card 1 went to 32,596 of 32,624 MiB. **Side effect (my mistake: test on the wrong card while coder was loaded):** Loom's fixed pool did not fail on the full card, the driver moved `coder`'s, `embed`'s and `rerank`'s card memory out to system RAM (card 1 showed 7,093 MiB used with `coder` "ready"). Also: `timeout` stops only the docker client, the container ran on until its own end | |
| 14:48 | Fix: unloaded `coder`, `embed`, `rerank` (idle), loaded them again, `coder-2` too | Card 1 30,396 MiB, card 2 26,627 MiB (= before); same short story prompt: `coder` 40.5 tok/s, `coder-2` 42.7 (card 1's known MTP gap): back on the card. Nobody was using them (slots idle) | Recovered |
| 14:50 | Engine `coder-loom`: devices /dev/kfd + all of /dev/dri, `amdgpu://1` (card 2), comment warns about the eviction. New tool `tuning/vram-per-model.sh`: per-program card memory (VRAM) vs system RAM through the GPU (GTT), read inside the llama-swap container. Baseline card 2: stt 2,367 MiB VRAM, stt-whisper 1,106, tts 293, `coder-2` 22,814 | Step 2 bar now also: **the helpers keep their card memory** (a fixed pool can push them out instead of failing) | |
| 14:51 | Step 2 on card 2 (`amdgpu://1`): "17 x 23", one tool call, card memory per program | Loads in 22.7 s; **391** (62 tokens, short thinking); tool call OK (`get_weather` `{"city":"Paris"}`). **Card 1 unchanged** (30,402 MiB): only card 2 used. **Card 2 31,979 of 32,624 MiB: ~645 MiB free (bar 1 GB missed)**, Loom ~29.5 GB; **`stt` pushed out**: VRAM 2,367 → 1,019 MiB, system RAM 595 → 1,943 MiB (stt-whisper, tts kept theirs) | **Bar missed: ask Daniel** |
| 14:53 | Card 2 back: unloaded `coder-loom`, restarted `stt`, loaded `coder-2` | stt 2,366 MiB VRAM, `coder-2` 22,806, card 2 26,608 MiB: as before; all 7 usual models ready | Recovered |
| 2026-12-08 ~08:50 | Daniel: "1 try loom with 1 row". Checked first on the CPU (loom-serve `--device=task`, deployment registered `drained`, no weights loaded): `"rows": 1` in the deployment's `definition` is accepted, an unknown field is refused (`unknown model field`) | rows is a real override | |
| 08:55 | Idle 5x OK. Baseline card 2: 26,608 MiB; stt 2,366 VRAM / 595 system RAM, stt-whisper 1,106, tts 293, `coder-2` 22,806. Step 2 again with `rows: 1` (only change) | Loads in 21.9 s, **391**, tool call OK (0.9 s). **Card 2 32,042 MiB: worse than 4 rows** (31,979); this time **stt-whisper pushed out** (VRAM 1,106 → 271, system RAM 69 → 903); stt kept its 2,366. Loom's /v1/status: pool `fixed`, storage reserved = committed **30,419,709,952 bytes (29,010 MiB)**, workspace 4.2 GB (no 4-row reading to compare; status shows no row count, so **not confirmed the setting took effect**). Likely cause (not proven): `--pool_backing=fixed` "backs retained storage eagerly" (loom-serve --help); the default `elastic` commits on demand and takes a `--memory_bytes` budget (ignored with fixed; marvin uses fixed only because the package measured with it). Note: tuning/vram-per-model.sh does not see the Loom process itself, so whether Loom is partly in system RAM is unknown | **Bar missed again** |
| 08:57 | Card 2 back: unloaded `coder-loom`, restarted `stt-whisper`, loaded `coder-2`. Deployment back to the preset (4 rows): 1 row changed card use by nothing measurable | Card 2 26,608 MiB, every program at its baseline, all 7 usual models ready | Recovered |
