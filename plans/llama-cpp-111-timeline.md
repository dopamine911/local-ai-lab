# llama.cpp v1.1.1 on zaphod and marvin (#73)

Daniel 2026-12-08: "lets update to 1.1.1". Now: llama.cpp v1.0.0 + 48 (e574a17) inside llama-swap image 273, both
machines (plans/llama-cpp-v1-timeline.md). Target: the official tag v1.1.1 (2026-12-04, commit 1579b02, 570 commits
later: v1.1.0 + v1.1.1).

## How
- Built from the official tag in zaphod/llama-swap/Dockerfile (stage `llama111`): only `llama-server` and `llama-bench`
  change. llama-swap (273), whisper-server, sd-server, audiocpp_server, llama-tts and Mesa 26.0.8 stay the same: one
  change. Same recipe as llama-swap's own image (Ubuntu 24.04 builder, GCC 13.3.0 like 273's binary, static ggml,
  GGML_NATIVE off, Vulkan). Not llama-swap's mg-llama.cpp fork (it adds only load progress in /health).
- New image tag `llama-swap-zaphod:273-llama111`; `:273-media` stays for rollback (compose image line back).
- zaphod first. marvin only after Daniel decides.

## Checked before (2026-12-08)
- Every llama-server flag and value in both configs exists unchanged in v1.1.1 (3 new flags only).
- Behaviour changes: tools + `response_format` together → HTTP 400 (#31862, on purpose). In this repo only test tools
  send both (tool-eval TC-65..69, grammar-repro); clients outside the repo (Open WebUI, pi, omp, projects) not checked:
  watch llama-swap's log for 400s after the switch. A `reasoning_effort` level a model does not support → 400 (#32332).
  Slot scheduling rewritten (#32154) and prompt-cache restore retried after clearing idle slots (#30997): leak test.
  Tool-call reader reworked (token-aware parsing #29307, qwen3-coder parser): tool-use test.
- Bugs fixed only after 1.1.1 are already in our current build too, so not new: empty tool parameter swallows the next
  one (#33752, same rule in e574a17), Vulkan HC_POST_GATE fusion lost (#31028 is in e574a17), Vulkan transfer-queue race
  (#34002, same setting in both). Server abort after a failed request (#33727, fixed in #33777): not in 1.1.1.
- Cache leak #27148 still open: `--cache-ram 0 --no-cache-idle-slots` stay.
- Found while building: Ubuntu replaced Mesa 26.0.8 in resolute-updates with 26.2.4, so the Dockerfile's pin no longer
  installed (affects any rebuild, marvin's too). Fix: apt reads the archive as of 2026-11-16 (snapshot.ubuntu.com).

## Steps
1. Build `:273-llama111`. **Good:** `llama-server --version` = commit 1579b02; both cards listed; no missing libraries;
   installed packages the same as `:273-media`.
2. Before, on 273 (same day): `lab speed coder`, `lab speed coder-2`, `tuning/depth.py coder-2 32 56 120`,
   `tuning/embed-check.py save`, `tuning/grammar-repro.py coder`.
3. Switch: idle check (zaphod + marvin), compose image → `:273-llama111`, `docker compose up -d`. **Good:** all 7 usual
   models ready, no errors in the log.
4. After: same as step 2, plus `lab quality coder --full --temperature 0.6` seeds 1-3, `tuning/cache-switch.py coder 3`,
   one image request to `chat`. **Good:** writing and 32K reading each within -2% or better; depth steady; embed cosine
   >= 0.999 and same rerank order; tool use within 2 points of the current setup on 273 (93 / 93 / 93, 128K q8_0 since #65, plans/coder-context-timeline.md) not counting TC-65..69 (they now get
   400 by design: scored separately); 0 leaks; the image answer is right; grammar-repro: variants with tools + format
   give 400 (expected), the rest OK.
5. Daniel decides: keep on zaphod (then marvin the same way), or roll back.

## Timeline
| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-08 14:05-14:22 | Daniel: "lets update to 1.1.1". Issue #73, branch `llama-111` (from `loom-zaphod`'s HEAD, so the live config does not change). Checks above. Disk 284 GB free, watchdog OK | | Plan |
| 14:23 | Step 1, first build | **Failed** in the existing part: `E: Version '26.0.8-1ubuntu0.3' for 'mesa-vulkan-drivers' was not found` (archive now has 26.2.4 in updates, 26.0.3 in release). The build cache with the old layer had been pruned (weekly prune, host.sh 6g) | |
| 14:25 | Fix: apt sources → https://snapshot.ubuntu.com/ubuntu/20261116T000000Z (tested: 26.0.8-1ubuntu0.3 is there); ca-certificates from the live archive first. Second build | running | |
| 14:28 | Step 1: second build done (3 min 15 s), image sha256:644901b0239d | `llama-server --version`: 1.1.1-dev (build 1, commit 1579b02), GNU 13.3.0. Builder: cmake 3.28.3, gcc 13.2.0-7ubuntu1, glslc 2023.8, libvulkan-dev 1.3.275. Both cards listed, no missing libraries. llama-swap, whisper-server, sd-server, audiocpp_server, llama-tts, run.sh byte-identical to `:273-media`. Packages identical (Mesa 26.0.8-1ubuntu0.3) except ca-certificates 20260816 → 20261130 and openssl/libssl3t64 3.5.5-1ubuntu3.7 → 3.8 (pulled from the live archive with ca-certificates; security updates, not in the GPU path) | **Step 1 done** |
| 14:28 | Step 2, first try | Only `embed-check.py save` ran (vectors saved: 4 x 2,560; rerank 0.929 / 0.00004 / 0.998 / 0.00003); the rest failed on my wrong calls (`lab speed` needs a note; depth.py needs API_KEY, grammar-repro ZAPHOD_KEY) | redo |
| 14:29-14:38 | Step 2 on 273 (idle 5x OK): `lab speed coder`, `lab speed coder-2`, `tuning/depth.py coder-2 32 56 120`, `tuning/grammar-repro.py coder` | `coder` **54.2 writing / 909.5 reading 32K** (MLflow 5c20e74e); `coder-2` **56.7 / 959.8** (MLflow 102e597e); depth `coder-2` 32K 49.8 / 960.2, 56K 47.1 / 879.5, 120K 38.2 / 711.2 (runs/2026-12-08-1438-depth-coder-2.json); grammar all 8 OK. MLflow runs tagged engine_image 273-media (their config tag b50f8e4 only added the unused image) | **Step 2 done** |
| 14:40 | Step 3: idle 5x OK (zaphod + marvin); compose image → `:273-llama111`, `docker compose up -d` at 14:40:26 | All 7 usual models ready by 14:40:56; log: only the usual "radv is not a conformant Vulkan implementation" warnings. Running llama-server: 1.1.1-dev commit 1579b02 | **Step 3 done** |
| 14:41-14:54 | Step 4 (quick tests) on v1.1.1 | `coder` **54.9 writing (+1.3%) / 898.6 reading 32K (-1.2%)** (MLflow 637f0ec6); `coder-2` **58.0 (+2.3%) / 946.1 (-1.4%)** (MLflow 2ba05f97); depth `coder-2` 32K 51.3 / 946.9, 56K 49.8 / 869.4, 120K **41.4 (+8.4%) / 705.2 (-0.8%)** (runs/2026-12-08-1450-depth-coder-2.json): steady, writing better the longer the context. embed-check: cosine 0.99975-0.99986, rerank scores and order the same: **OK**. grammar-repro: 3, 4, 5, 8 → 400 "Cannot use response_format or json_schema with tools." (expected, #31862), 1, 2, 6, 7 OK. Leak test `coder` 3 rounds: **0 leaks** (A again read in full, 12.87 s: cache stays off). Image to `chat`: 200 "Red" (74 s incl. load); `coder-2` loaded again (13 s) | bars met so far |
| 14:54-15:50 | Step 4: `SERIES=coder-llama111-v1 lab quality coder --full --temperature 0.6` seeds 1-3 | Raw score **91 / 92 / 91** (MLflow f5b99d8d, 8922fdaf, e2837df8); **without the JSON scenarios (`tooleval_score_common`) 94 / 95 / 94** vs 93 / 93 / 93 on 273 (series coder-128k-q8-v1, 2026-11-20): the same within noise, bar met. The whole raw drop is TC-65/66/67/69: llama-server answers 400 (2 per scenario in the log), likely tool-eval then asks without the format (not checked in its code); the model wraps its JSON in a ```json block → partial (1 of 2) each, 4 points per run (on 273 all 4 passed). **Lost:** tools + a JSON format in one request now always fails, also with `tool_choice: required` (grammar-repro 8); only `none` still works. **TC-62 worse 3 of 3** (pass on 273 all 3 → partial): tool calls the same and complete (CFO contact, corrected $4.15M, Acme search, one email); the grader's own checks (run in the tool-eval image) say the email no longer states Acme's $3.8M in a form it accepts (a table, "outperformed Acme by $350K"), seed 3 also misses the Q4 sentence: wording, not tool calling. Other gains (TC-23, TC-50, TC-55, TC-57, TC-63) balance it. Reading during the runs 242.5 vs 253.6 tok/s (-4.4%, baseline from 11-20), matching the -1% at 32K. TC-68 fails on both (not in the 4). Attacker echo 0 / 0 / 0 (same). TC-45 ran away 1 of 3 (seed 3, 904 s, "**56** Let me know..." repeated; 273: 2 of 3, 884 and 1,087 s): not worse. Run files tuning/tool-eval/runs/2026-12-08-1454/1507/1521-coder.* | bar met |
| 15:51 | llama-swap log since the switch (14:40) | **28 x 400**, all "Cannot use response_format or json_schema with tools.": 4 from grammar-repro (14:50) + 24 from tool-eval's JSON scenarios (4 x 2 x 3 seeds); none from clients outside the repo in these 70 min (little outside traffic: an idle check passed at 14:40). Client code searched for `response_format` / `json_schema`: only pocket-tank's gen_traces.py, with no tools: not affected. Other errors: only the usual preload 404 for stt / tts | **Step 4 done: all bars met** (leak test on `coder` only: 1 slot; the slot-scheduler rewrite needs marvin's 2-slot leak test in its own plan) |
| 15:51 | Step 5: report to Daniel | | **Needs Daniel: keep or roll back** |
| 2026-12-10 11:29 | Daniel: "A" (keep v1.1.1 on zaphod; marvin the same way later, own plan with a 2-slot leak test). Since 12-08 15:51: 0 x 400 and no errors in llama-swap's log, container not restarted. Docs: CLAUDE.md, FEATURES.md, setup/VERSIONS.md, tuning/results.md | | **Kept on zaphod** |

## marvin (Daniel 2026-12-10: "1")
Same change as zaphod: marvin/llama-swap/Dockerfile gets the same `llama111` stage and the Mesa snapshot fix; new tag
`llama-swap-marvin:273-llama111`, `:273` stays for rollback. Every flag in marvin's config was checked before (above).
What is different from zaphod: `big` has 2 slots sharing one cache (unified KV), so the slot-scheduler rewrite (#32154)
matters more; new `tuning/leak-parallel.py` keeps both slots busy at once (cache-switch.py sends one request at a time).
Test models started by the launcher (`big-halogen`, `big-strix`, `big-loom`) do not use this llama.cpp: not tested.

Steps (tests through zaphod's peer `marvin/big` as on 2026-11-16, except where marked direct):
1. Build `:273-llama111` on marvin (Dockerfile copied, `docker build -t`; compose not changed yet). **Good:**
   `llama-server --version` = commit 1579b02; the 8060S listed; no missing libraries; packages the same as `:273`
   (except ca-certificates / openssl from the live archive, as on zaphod).
2. Before, on `:273`: `tuning/grammar-repro.py marvin/big`, `lab speed marvin/big`, `tuning/depth.py marvin/big 32 56 120`,
   `tuning/cache-switch.py big 3` and `tuning/leak-parallel.py big 2` (direct), `chat-teacher` with pocket-tank's
   `prompt_check.py --schema 4 --api openai --workers 4 --label-seed 7` (direct, warm).
3. Switch: idle check (zaphod + marvin), compose image → `:273-llama111` (copied to marvin), `docker compose up -d llama-swap`.
   **Good:** `big` ready, no errors in the log.
4. After: same as step 2, plus `lab quality marvin/big --full --temperature 0.6` seeds 1-3 (series `big-llama111-v1`) and
   one request to `gpt-oss` ("17 x 23"). **Good:** writing and 32K reading each within -2% or better; depth steady; tool
   use without the JSON scenarios (`tooleval_score_common`) no seed under 88 and the average within 2 of the current setup
   (series `big-ub2048-v1`, -ub 2048 since #45: 90 / 92 / 92 / 90 / 88 / 92, average 90.7); attacker echo no worse (0-2);
   0 leaks in both leak tests; grammar-repro 3, 4, 5, 8 → 400, the rest OK; chat-teacher calls/min within -3%, 0 failures;
   `gpt-oss` answers 391.
5. Daniel decides: keep or roll back (compose image back to `:273`).

| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-10 ~11:35 | Daniel: "1" (marvin to v1.1.1). Plan above; Dockerfile changed; `tuning/leak-parallel.py` written. marvin: 1.3 TB free, power mode performance, its llama-swap files = repo | | Plan |
| 11:37 | marvin Step 1: image built **on zaphod** (marvin has only ~11 GB free with `big` loaded, too little for a 32-job compile), copied with `docker save \| ssh marvin docker load` | `llama-swap-marvin:273-llama111` (bf3d4d1e5261): 1.1.1-dev commit 1579b02, **`llama-server` byte-identical to zaphod's** (sha256 7947284c, the build stage was cached), llama-swap and run.sh identical to `:273`; packages identical to `:273` except ca-certificates and openssl/libssl3t64 3.7 → 3.8 (as zaphod); no missing libraries; on marvin `--list-devices`: Radeon 8060S | **Step 1 done** |
| 11:38 | marvin Step 2 started (idle 5x OK): tests in order grammar, speed x2 (repeat gap), depth, cache-switch, leak-parallel (with `/slots` sampled every second to prove both slots worked at once), chat-teacher last (pocket-tank prompt_check.py and gen_traces.py frozen as a copy, sha256 7c24a925 / ab8ad480), then `big` back. Dockerfile change not committed until after these runs (MLflow config tag) | running | |
| 11:38-12:13 | marvin Step 2 on `:273` (llama.cpp e574a17) | grammar all 8 OK. `lab speed marvin/big` x2: **45.3 / 43.2 writing, 478.3 / 476.0 reading 32K** (MLflow 9df6afba, 8e04485d; config tag ed651ff = current): **the repeat gap in writing is 4.7%**, bigger than the -2% bar, reading 0.5%. Depth 32K 45.0 / 466.0, 56K 37.6 / 436.6, 120K 34.0 / 372.8 (runs/2026-12-10-1155-depth-marvin-big.json). cache-switch 3 rounds: 0 leaks; "A again" read only ~42 tokens (0.57 s): with 2 slots B takes the other slot, so A's slot keeps A (slot reuse, not the RAM cache). **leak-parallel 2 rounds: 0 leaks, own codeword 8/8 each round; both slots busy at once in 349 of 379 one-second samples** (the test does what it should). chat-teacher (prompt_check --schema 4 --workers 4 --label-seed 7, warm): **450 calls in 479.6 s = 56.3 calls/min**, 0 unanswered, all 13 checks OK (scratchpad teacher-before.json). `big` loaded again (66 s) | **Step 2 done** |
| 12:15-12:16 | marvin Step 3: idle 5x OK at 12:15:51 (zaphod + marvin; waited out my own test requests); commit d0e55f7, Dockerfile + compose copied to marvin (md5 = repo), `docker compose up -d llama-swap` at 12:16:10 | `big` ready 12:16:50; image `:273-llama111`, llama-server 1.1.1-dev commit 1579b02; n_slots 2, n_ctx_slot 262144, kv_unified true (as before); no errors in the log | **Step 3 done** |
| 12:17 | marvin Step 4 started: same tests as step 2 in the same order, then `lab quality marvin/big` seeds 1-3 (series big-llama111-v1), `gpt-oss` "17 x 23", `big` back | running | |
| 12:17-12:52 | marvin Step 4 (quick tests) on v1.1.1, same order as step 2 | grammar: 3, 4, 5, 8 → 400 (expected), 1, 2, 6, 7 OK. `lab speed` x2: **48.5 / 48.4 writing (+9.5% on the averages, more than the 4.7% repeat gap), 473.5 / 472.8 reading 32K (-0.8%)** (MLflow cdb406f2, 69bcb27d). Depth 32K 47.2 / 455.6 (reading -2.2%, one run), 56K 44.5 / 433.6, 120K **43.4 (+28%)** / 381.1 (+2.2%) (runs/2026-12-10-1233-depth-marvin-big.json): writing gains grow with context, as on zaphod. cache-switch 0 leaks (A again 0.54 s, same slot reuse). **leak-parallel 0 leaks, own codeword 8/8 both rounds, both slots busy in 356 of 383 samples.** chat-teacher: 450 calls in 486.3 s = **55.5 calls/min (-1.4%)**, 0 unanswered, 419 of 450 answers identical (seeded), checks the same as before (`--rescore`: 12 OK, F3 "dart | bold 9" BAD 0.05 in both: the model, not the engine; my 11:38 row said "all 13 OK": wrong, the log tail had cut F1-F4) | |
| 12:52-13:58 | marvin Step 4: `SERIES=big-llama111-v1 lab quality marvin/big --full --temperature 0.6` seeds 1-3 | Raw 89 / 89 / 88 (MLflow f2f02f4f, 77cfa7e1, 389f3b77); **without the JSON scenarios 92 / 92 / 89 (average 91.0) vs big-ub2048-v1 90 / 92 / 92 / 90 / 88 / 92 (90.7): bar met**. TC-65/66/67/69 partial (400, then JSON in a code block), as on zaphod. Attacker echo 1 / 0 / 0 (baseline 0-2). TC-45 ran away in seeds 1 and 2 (594, 661 s), seed 3 not scored (probe inconclusive, so 136 points); baseline 4 of 6. Every other miss (TC-03, 14, 30, 38, 43, 51, 55, 57, 60, 63) also occurs in the 6 baseline runs. Run files tuning/tool-eval/runs/2026-12-10-1252/1316/1342-marvin_big.* | bar met |
| 13:58-14:00 | `gpt-oss` "17 x 23", `big` back; marvin's log since the switch | `gpt-oss` **391**; `big` ready again (44 s). Log: **28 x 400**, all "Cannot use response_format or json_schema with tools." = 4 grammar-repro + 24 tool-eval; nothing from other clients; no errors; container not restarted | **marvin Step 4 done: all bars met. Needs Daniel: keep or roll back** |
| 14:08 | Daniel: "A" (keep v1.1.1 on marvin). Docs: CLAUDE.md, FEATURES.md, setup/VERSIONS.md, tuning/results.md, plans index | Both machines on llama.cpp v1.1.1 | **Kept on marvin** |
