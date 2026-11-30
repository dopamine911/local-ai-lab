# DaisyRose-27B as `coder`'s model? (#68)

Daniel 2026-11-30: look at DaisyRose-27B (RadixArk, released 2026-11-18, Apache 2.0) as `coder`'s model.

## What it is
- Qwen3.8-27B (our `coder` model) further trained by RadixArk (the SGLang company) with reinforcement learning only: about 1,200 long agent tasks, 18 days on 144 H200s. https://huggingface.co/RadixArk/DaisyRose-27B
- Architecture, tokenizer, chat template, 256K context, vision and MTP head unchanged (`qwen35` in the GGUF, as `coder`), so it should run on our pinned llama.cpp (e574a17) with `coder-2`'s line and only the file changed.
- Their own scores vs Qwen3.8-27B (at reasoning effort xhigh; we run medium):

| Benchmark | DaisyRose | Qwen3.8-27B |
| --- | ---: | ---: |
| Terminal Bench 4.1 | 12.0 | 5.6 |
| Terminal Bench 2.1 | 75.5 | 73.0 |
| DeepSWE v1.1 | 46.2 | 42.2 |
| SWE Bench Pro v2 | 94.7 | 91.3 |
| IFBench | 82.4 | 79.5 |
| GPQA Diamond | 90.7 | 89.2 |

- Others (not like-for-like): one private 86-task coding bench +2.5 points but ~1.9x the tokens written; a Reddit A/B says it thinks a little more than base Qwen. Expected cost: longer thinking, so slower tasks at the same tok/s.

## File
RadixArk `DaisyRose-27B-GGUF` rev 2d4e6ad, `DaisyRose-27B-Q4_K_XL.gguf` (17.69 GB; their recommended file). Unsloth's per-tensor layout for Qwen3.8-27B (as our `Qwen3.8-27B-UD-Q4_K_XL.gguf`, 17.56 GB), imatrix from DaisyRose itself. Xylolabs measured it against BF16: KL 0.0074, top-1 96.1% (WikiText-2). Vision (`mmproj`, 0.93 GB) not needed for the test.
MTP: our draft `mtp-Qwen3.8-27B-Q4_0.gguf` is the base model's MTP head, which DaisyRose kept unchanged; the trunk changed, so draft acceptance may drop. Measured in step 3.
Not chosen: the "Heretic" versions (refusals removed).

## Steps
1. Download (`lab models zaphod daisyrose`; line in setup/models-zaphod.txt). Disk 356 GB free. **Good:** sha256 OK.
2. Test model `daisy` in llama-swap: `coder-2`'s exact line on card 2 (128K q8_0, `${qwen-sampling}`, `${mtp}`), only `-m` changed; in `coder-2`'s swap group, off in `image-mode` and `training`. Reload only when zaphod and marvin are idle. **Good:** loads, "17 x 23" → 391, one tool call works, card 2 at least 1 GB free with speech loaded.
3. Speed: `lab speed daisy`, `tuning/depth.py daisy 32 56 120`. **Good:** writing and 32K reading within ±3% of `coder-2` (58.5 / 946.6, 2026-11-20); note MTP draft acceptance vs `coder` (68-82%).
4. Tool use: `lab quality daisy --full --temperature 0.6` seeds 1-3 (as `coder`). **Good:** 93 or more each (`coder` 93 / 93 / 93), attacker echo 0, made-up query 0.
5. Terminal-Bench, all 19 tasks. **Good:** 17/19 or better (`coder-radiance` 17/19 in 3.05 h, Inkling 18/19 in 10.1 h); record time and tokens written (the extra-thinking cost).
6. Leak test (`tuning/cache-switch.py`). **Good:** 0 leaks.
7. Daniel decides: switch `coder` / `coder-2` to it, keep as extra, or drop.

Stop and ask Daniel if step 2 fails or a bar is missed.

## Timeline
| When (CST) | What | Result |
| --- | --- | --- |
| 2026-11-30, before 08:50 | Model card, RadixArk blog, GGUF repos (RadixArk, Xylolabs KL table), community reports checked; plan to Daniel | Daniel: issue + branch, plan in the issue. Issue #68, branch `daisyrose` |
| 08:54 | Daniel: start the download. Step 1: line in setup/models-zaphod.txt (rev 2d4e6ad, sha256 = HF LFS oid), `lab models zaphod daisyrose` in tmux `daisy-dl`. Disk before: 356 GB free; watchdog all OK | downloading at ~40 MB/s |
| 08:54-09:01 | Step 1 done (`lab models zaphod daisyrose`) | **sha256 OK (MODELS-OK)**: 17,685,947,872 bytes in 6.8 min (~43 MB/s). Disk 339 GB free after. **Step 1 done.** Next: step 2 (test model `daisy`, reloads llama-swap), on Daniel's go |
| 09:02 | Daniel: continue. Step 2: test model `daisy` added (`coder-2`'s line, only `-m` changed; swap sets `one_per_card` and `teachers`; off in `image-mode` and `training`). **My mistake: I saved the live config before the idle check** (a save reloads at once), 09:02:21 | Nothing cut: the last chat request on zaphod was 2026-11-27 13:32, the last request of any kind an `embed` call at 09:02:15 (23 ms). Reload clean, all 7 models back (stt/tts preload 404: known), `daisy` in `/v1/models`. Commit 89d88c0. From now: idle check first, then save |
| 09:03 | Idle 5 checks (09:03:05), then sanity: "17 x 23" (loads `daisy`, unloads `coder-2`) | **Loaded in ~8 s. 391**, short thinking (115 characters), 52.6 tok/s writing, MTP draft 40/44 accepted (the base model's draft file works). Card 2 (sysfs, incl. speech + screen): **27.9 of 34.2 GB** vs 27.8 with `coder-2` (6.3 GB free) |
| 09:04 | Tool call + long prompt | `get_weather({city: Lyon, unit: C})`, then "It's currently 7°C in Lyon with light rain." CLAUDE.md + question (4,351 tokens): correct two-sentence answer; **reading 1,043 tok/s, writing 56.6, draft 220/276 (80%)**, 10.5 s. **Step 2 passes.** Next: step 3 (speed) |

