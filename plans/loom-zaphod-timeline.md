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
