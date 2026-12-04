# Loom for big's model on marvin (#71)

Daniel 2026-12-04: try AMD's Loom (`loom-serve`, ROCm hrx-system, tech preview) on marvin for `big`'s model.

## What it is
- Loom: AMD's language, compiler and runtime for CPUs, GPUs and NPUs, with `loom-serve`, an OpenAI-compatible inference server. Model packages carry their own kernels (`.loom` source), compiled on load for the device. No llama.cpp. https://rocm.github.io/hrx-system/loom/ , wheel `hrx-loom` 0.3.0 (PyPI, Apache-2.0 WITH LLVM-exception).
- Package for our model: [loom-fun/unsloth-Qwen3.8-Flash-Next-loom](https://huggingface.co/loom-fun/unsloth-Qwen3.8-Flash-Next-loom) rev 400d4b0 (MIT), a community port that passed its checks against llama.cpp (golden/compare, tool-calling agent loop, vision, spec, consistency, sampling) on Strix Halo with hrx-loom 0.3.0.
- Weights: unsloth `Qwen3.8-Flash-Next-GGUF` rev d962011 **UD-Q4_K_XL** (4 parts, 111.3 GB; `big` uses UD-IQ4_XS, 94.7 GB), shared MTP head Q8_0 (2.8 GB), mmproj BF16 (0.9 GB), tokenizer from Qwen. ~86 GB resident; the 26.8 GiB per-layer embedding table is read from disk on demand. Card: "needs about 118 GB" (marvin: 120 GB usable by the GPU).
- Preset: 4 rows (concurrent requests), 262,144 context, MTP depth 3, **max output 4,096 tokens** (pi asks up to 32,768: needs a change), reasoning effort default xhigh.
- Their numbers on Strix Halo at 123 W (client-timed, thinking off, their file): writing 44.1 tok/s (2k context 39.6, 32k context 37.8), reading 32K 1,546 tok/s, 4 streams 71.6. Ours for `big` (llama.cpp, UD-IQ4_XS, `-ub 2048`): ~40 writing, 477 reading 32K. Already tested on marvin: `big-halogen` 83.6 / 2,144, `big-strix` reading 2.1x, writing +12%.
- Keeps conversation state between requests (sessions, checkpoints): the leak test matters (llama.cpp#27148, issue #10).

## Steps
1. Download (`lab models marvin loom`; lines in setup/models-marvin.txt, sha256 from the package lock). marvin disk 1.5 TB free. **Good:** sha256 OK.
2. Container `lab-loom` (engines/loom/Dockerfile: pinned Python image + `hrx-loom==0.3.0` by hash, unprivileged), built on marvin; install the package with `loom-fetch` at rev 400d4b0 from the downloaded files (`--origin`, verified against the lock). **Good:** builds; `loom-fetch` verifies every file.
3. Engine `big-loom` in engines/marvin.json (`/dev/kfd` + `/dev/dri`, models read-only) and test model `big-loom` in marvin's llama-swap (swaps with `big`). marvin and zaphod idle before marvin's config reload; `big` unloads for every test. **Good:** loads within marvin's memory, "17 x 23" → 391, one tool call works, max output raised to at least 32,768 (or recorded as a limit), memory left for the system at least 4 GB.
4. Speed: `lab speed big-loom`, `tuning/depth.py big-loom 32 56 120`. **Good:** 32K reading at least 2x `big` (477), writing not below `big`.
5. Tool use: `lab quality big-loom --full --temperature 0.6` seeds 1-3. **Good:** 93 or more each (`big` 89-93), attacker echo 0.
6. Leak test (`tuning/cache-switch.py`). **Good:** 0 leaks.
7. Terminal-Bench (`TARGET=marvin-loom`). **Good:** 18/19 or better.
8. Daniel decides: daily `big` engine, keep as test model, or drop.

Stop and ask Daniel if step 3 fails or a bar is missed. Steps 3-7 take `big` away from pi/omp while they run.

Plan and record: plans/loom-timeline.md (branch `loom`).

## Timeline
| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-04 11:10 | Daniel: "open an issue and start loom on marvin". Issue #71, branch `loom` in a separate worktree (~/homelab-loom: Terminal-Bench for #70 runs from ~/homelab on branch `qwen4`). Package lock read (rev 400d4b0); wheel hrx-loom 0.3.0 manylinux_2_39 (sha256 6252bb0d…426f) | | Plan |
| | Step 1: 7 lines in setup/models-marvin.txt (115.0 GB, sha256 from the lock) | | |
| 11:10-11:12 | Step 1 started on marvin: checkout switched `main` (70df16c) → `loom` (only the plan and download list differ for marvin; 3 untracked kld result files removed first: byte-identical to the committed ones); `lab models marvin loom/src` in tmux `loom-dl` (log ~/.cache/loom-download.log) | ~55 MB/s, ~35 min | |
| 11:11-11:13 | Step 2: engines/loom/Dockerfile (python:3.13.18-slim-trixie by digest + hrx-loom 0.3.0 and its 15 dependencies by sha256, requirements.txt from `uv pip compile --generate-hashes`), built on marvin: **image sha256:88674b20…7967**, `loom-serve --help` OK (0.3.0, e2c41a7). The launcher only took registry digests: lab-engined.py now also accepts a full local image ID (tested: ID OK; tag, short ID, ID + extra text rejected); REBUILD.md says how to rebuild the image. **Needs Daniel: `sudo systemctl restart lab-engined` on marvin** | | waiting on Daniel |
| 11:13 | Engine `big-loom` in engines/marvin.json (/dev/kfd + /dev/dri, user nobody, read-only, models read-only), deployment engines/loom/big-loom.json (card preset vision-mtp; **output 4,096 → 32,768; prefix and saved-session caches off**, as `big`'s #27148 switches), engines/loom/install.sh (loom-fetch at rev 400d4b0, weights from the downloads, lock-checked). marvin llama-swap entry `big-loom` written but **not pushed to marvin yet**: a config change reloads marvin's llama-swap (idle check first) | | |
| 11:30 | Daniel restarted lab-engined on marvin | active; allowlist (test-http, big-halogen, big-strix, **big-loom**); status [] | |
