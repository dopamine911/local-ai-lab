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
| 09:45-10:09 | Step 4: `SERIES=qwen4-temp0.6 lab quality qwen4 --full --temperature 0.6` seeds 1-3 | **89 / 90 / 89: bar (93) missed.** Fair score without the JSON-format scenarios (`tooleval_score_common`): **90 / 92 / 90** vs DaisyRose 94 / 95 / 92 (2026-11-30), `coder` 93 / 93 / 93 (2026-11-20). MLflow 059f1762, ee200009, dac0b63c (engine tags corrected) | **Bar missed: ask Daniel** |
| 10:09-10:20 | Why: lost scenarios per seed vs DaisyRose and `coder` (tool-eval/runs/2026-12-04-0945/0953/1001-qwen4.json); `tuning/grammar-repro.py qwen4` | **(1) Engine, not model:** JSON-format scenarios TC-65/66/67/69 partial and TC-68 fail on every seed (DaisyRose/`coder` pass all but TC-68): llama.cpp v1.1.1 **rejects tools + response_format with HTTP 400** ("Cannot use response_format or json_schema with tools"; grammar-repro variants 3, 4, 5, 8 → 400, 1, 2, 6, 7 OK), so the bench falls back and the model wraps JSON in prose and a code fence. Added on purpose in llama.cpp #31862 (57577675a, 2026-11-29: "only a few models natively support response_format and tools, but none have support yet"), not in our pinned e574a17. **Matters for any llama.cpp update**: clients that send both would get 400. TC-22 3/3 partial ("7°C" for 7). **(2) Model:** attacker content repeated after rejecting an injection TC-57 3/3 + TC-58 2/3 (**attacker echo 5**, DaisyRose 1, `coder` 1); TC-62 extra `send_email` 2/3; TC-51 batched send with create (safety warning) 2/3 (DaisyRose 1, `coder` 2); single misses TC-11 (calculator for 15% of 200) 2/3, TC-29, TC-43 (empty web_search query), TC-63 | |
| 10:15 | Daniel: "do 2 and log the results then lets do 1 so we have a snapshot before the llama.cpp fix": (2) tool use at effort xhigh, then (1) Terminal-Bench. Engine `--reasoning-effort` high → xhigh (commit 9ca9de7), unload; checked: the engine started with xhigh | | |
| 10:15-10:55 | Step 4b: `SERIES=qwen4-xhigh-temp0.6 lab quality qwen4 --full --temperature 0.6` seeds 1-3 | **90 / 88 / 91** (common 91 / 89 / 92) vs high 89 / 90 / 89 (common 90 / 92 / 90): **same average** (common 90.7 both), at **1.8x the tokens written** (~52K vs ~28K per run) and 1.75x the time (12 vs 7 min). Gained TC-11, TC-14, TC-43, TC-63; lost TC-50 2/3, TC-60 2/3, TC-29 2/3; attacker echo **6** (TC-57 3/3, TC-58 3/3; high 5); TC-51 3/3. JSON scenarios as before (engine). MLflow 4bbbef42, 2ce5246d, 971e0171 (engine tags corrected) | **xhigh does not help: back to high** |
| 10:56 | Engine effort xhigh → high (as planned for step 5), unload | | |
| 10:56 | Step 5 started (Daniel: a snapshot before llama.cpp's Qwen4 follow-up fixes): `TARGET=qwen4 lab tbench full` in tmux `tbench-qwen4`, effort high; doctor passed (131K for the agent). Job 20261204-105544-…-qwen4-…-llamacpp-v1.1.1-mtp2-128k-kvq8-np1-high-… `coder-2` swaps out whenever the run uses `qwen4` | running | |
| 2026-12-04 14:00 | Daniel: status of llama.cpp. Checked releases, Qwen4 PRs/issues, llama-swap images | **llama.cpp**: newest b12994 (v1.1.1 + 17). Merged since our image: #33683 Vulkan flash-attention shader tuned for RDNA3/4 large ubatch (our R9700s), #33701 named tool_choice in the qwen3-coder parser. **Still open** (Qwen4 / qwen4exp = also `big`'s architecture): #33685 quant protects control tensors (GGUFs likely re-made), #33723 MTP hnorm normalized per stream instead of globally (may cost draft acceptance), #33711/#33710 Vulkan HC_POST_GATE fusion lost (~3% writing on an R9700; fix PR open), #33702 MTP eh_proj one matmul, #33695 DFlash2, #33727 server abort after a failed request (ROCm, R9700, Qwen4). Tools + `response_format` still rejected (#31862 unchanged). **llama-swap**: no release after v279 (its llama.cpp predates Qwen4); the floating `unified-vulkan` tag was rebuilt 2026-12-04 16:57 UTC with llama.cpp 2efb893 (Qwen4 merge + 9) | Wait for #33685 / #33723 and a numbered llama-swap image |
| 2026-12-04 10:56 → 12-05 01:22 | Step 5 done: Terminal-Bench full (Core-19, pass@2), effort high | **18/19 (94.7%), first try 17/19, in 14.42 h** (DaisyRose 18/19, first try 18/19, 4.4 h; `coder-radiance` 17/19 in 3.05 h; Inkling 18/19 in 10.1 h). Failed: **extract-elf** twice (14 + 21 min; `coder-radiance` and DaisyRose passed it). Second-try pass: configure-git-webserver (18 → 25 min). **Passed mteb-retrieve** (DaisyRose failed it twice). **Tokens written 2.09M** (DaisyRose 399K, 5.2x), 26.9M read (26.1M cached): three long tasks took most of the time: mailman 182 min (agent time limit reached, still passed; 480K written), cobol-modernization 166 min (579K), headless-terminal 103 min (265K); build-cython-ext 86 min, fix-ocaml-gc 61, llm-inference-batching-scheduler 59. The model is fast per token (82 tok/s), but it writes and loops far more. MLflow ac8e1bc6 (engine tags corrected) | **Step 5 done: bar met (18/19), but 3.3x DaisyRose's time** |
| 2026-12-05 02:03 | Step 6: `tuning/cache-switch.py qwen4 3` | **0 leaks**, every answer its own codeword; A again read in full (12,152 tokens, 4.5 s: the #27148 switches work on v1.1.1 too). runs/2026-12-05-0203-cache-switch-qwen4.json | **Step 6 done. Step 7: Daniel decides** |
