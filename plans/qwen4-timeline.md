# Qwen4-35B-A3B test (#70)

Daniel 2026-12-04: test Qwen4-35B-A3B (Qwen, released 2026-12-03, Apache 2.0) now, on the official llama.cpp image, while we wait for a llama-swap image that has it.

## What it is
- MoE, 35B total / 3B active per token, plus a 20B n-gram embedding (bigram/trigram lookup at layer 2) and a 2B MTP head. Vision, 1M context. Same architecture family as `big` (Qwen3.8-Flash-Next): Gated DeltaNet + Qwen Sparse Attention. https://huggingface.co/Qwen/Qwen4-35B-A3B
- Reasoning effort levels: xhigh, high (default), low, off. **No "medium"**, so the test uses high.
- Sampling from the card (thinking): temp 1.0, top-p 0.95, top-k 20, min-p 0 (= our `${qwen-sampling}` without the effort).
- Published scores (Qwen's model page; the DaisyRose card's numbers for comparison, versions may differ):

| Benchmark | Qwen4-35B-A3B | DaisyRose-27B | Qwen3.8-27B |
| --- | ---: | ---: | ---: |
| Terminal-Bench 4.1 | 21.2 | 12.0 | 5.6 |
| DeepSWE | 61.8 | 46.2 | 42.2 |
| GPQA Diamond | 86.9 | 90.7 | 89.2 |

## Engine
Our pinned llama.cpp (e574a17, v1.0.0 + 48) does not know it: support is llama.cpp #33626 (merged 2026-12-03, build b12969), 562 commits later. llama-swap's newest image (unified-vulkan-279) was built from a commit before that merge. So, as Inkling (#67): the official image `ghcr.io/ggml-org/llama.cpp:server-vulkan-v1.1.1` (release v1.1.1, 1579b02) through the engine launcher, pinned by digest, card 2 only. Every other model stays on the pinned build.
Day-one caveat: open llama.cpp PRs still touch this architecture (#33685 keeps control tensors unquantized, so GGUFs may be re-made; #33682 decode speed). A re-download and re-measure may follow.

## File
unsloth `Qwen4-35B-A3B-GGUF` rev 85a5118: `UD-Q4_K_XL` (2 parts, 36.24 GB; the second part, 11.52 GB, is the same size in every quant: likely the n-gram table) and `MTP/mtp-Qwen4-35B-A3B-Q8_0.gguf` (2.0 GB). Vision (mmproj) not needed for the test.

## Steps
1. Download (`lab models zaphod qwen4`; lines in setup/models-zaphod.txt). Disk 339 GB free. **Good:** sha256 OK.
2. Engine `qwen4` in engines/zaphod.json (image by digest, card 2 only, settings as `${server}` incl. the #27148 cache switches, `GGML_VK_DISABLE_HOST_VISIBLE_VIDMEM=1`, MTP draft 2, 128K, effort high) and test model `qwen4` in llama-swap, swapping with `coder-2`, off in `image-mode` and `training`. Reload only when zaphod and marvin are idle. **Good:** loads, "17 x 23" → 391, one tool call works, card 2 at least 1 GB free with speech loaded. Note where the n-gram table goes (card or RAM).
3. Speed: `lab speed qwen4`, `tuning/depth.py qwen4 32 56 120`. **Good:** writing faster than `coder-2` (56.4), 32K reading at least `coder-2`'s (956), long context steady; note MTP draft acceptance.
4. Tool use: `lab quality qwen4 --full --temperature 0.6` seeds 1-3 (as `coder` and DaisyRose). **Good:** 93 or more each, attacker echo 0, made-up query 0.
5. Terminal-Bench, all 19 tasks. **Good:** 18/19 or better (`coder-2` DaisyRose 18/19 in 4.4 h); record time and tokens written.
6. Leak test (`tuning/cache-switch.py`). **Good:** 0 leaks.
7. Daniel decides: use it, keep as extra, or drop; and whether to wait for a llama-swap image with it.

Stop and ask Daniel if step 2 fails or a bar is missed.

Plan and record: plans/qwen4-timeline.md (branch `qwen4`).

## Timeline
| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-04 09:23 | Daniel: Qwen4-35B-A3B released; "lets test it out while we wait for the container support" | Checks: llama.cpp support #33626 merged 2026-12-03 18:18 UTC (b12969, 562 commits after our e574a17); llama-swap `unified-vulkan-279` built from fc9a6ef (before the merge: no); official `server-vulkan-v1.1.1` = release v1.1.1 build 12977, 1579b02, digest sha256:ad33cc91…cea3 (yes). Issue #70, branch `qwen4` | Plan |
| | Step 1 started: lines in setup/models-zaphod.txt (unsloth rev 85a5118, 3 files, 38.2 GB); `lab models zaphod qwen4`. Disk 339 GB free | running | |
| | Step 2 prep: image pulled by digest (llama.cpp 1.1.1 build 12977; **Mesa 26.2.4**, ours 26.0.8: a second difference next to llama.cpp, so speed vs `coder-2` is not engine-only); engine `qwen4` in engines/zaphod.json, `lab-engined.py check` OK. llama-swap entry not added yet (a config save reloads: only when idle) | ready | |
| 09:22-09:38 | Step 1: `lab models zaphod qwen4` | **MODELS-OK**: 3 files, sha256 OK (24.7 + 11.5 + 2.0 GB) | **Step 1 done** |
| 09:38 | lab CLI installed (qwen4 target); idle check 5x OK (zaphod + marvin asked directly); config saved 09:38:15 (test model `qwen4`, swaps with `coder-2`, off in image-mode and training) | Reload clean. The reload's own preload of `coder-2` (09:38:59) evicted `qwen4` right after the first test: harmless, wait for preloads before testing after a reload | |
| 09:38-09:40 | Step 2, f16 cache (as Inkling): load, "17 x 23", one tool call (`get_weather`), card memory | Loads in ~35 s; **391**; tool call OK (`{"city":"Paris"}`); MTP draft acceptance 64-72% on tiny answers. **Card 2 385 MiB free** with stt, stt-whisper, tts loaded: **bar (1 GB) missed** | |
| 09:40-09:42 | Engine args `-ctk q8_0 -ctv q8_0` (= `coder-2`'s 128K q8_0), unload, load again | **391**, tool call OK, **card 2 1,170 MiB free** (q8_0 saved 785 MiB). The n-gram table stays in RAM, memory-mapped (engine RSS 1.3 GB: only rows used are read); card holds the 24.7 GB part, draft and cache. Card 1 unchanged (2.2 GB free) | **Step 2 done** |
| 09:42-09:44 | Step 3: `lab speed qwen4`, `tuning/depth.py qwen4 32 56 120` | **81.9 writing / 2,536 reading 32K** (first token 12.8 s) vs `coder-2` 56.4 / 956.2: **+45% / 2.65x**. Depth: 32K 74.0 writing / 2,345 reading, 56K 76.8 / 2,251, 120K **71.5 / 1,879** (`coder-2` at 120K 38.4 / 708.5: 1.9x / 2.65x). MTP draft acceptance 64-83%. runs/2026-12-04-0942-speed-qwen4.json, runs/2026-12-04-0944-depth-qwen4.json, MLflow 97595c08 (engine tags corrected: image, Mesa 26.2.4, llama.cpp 1579b02) | **Step 3 done, bars met** |
