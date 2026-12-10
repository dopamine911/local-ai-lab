# Benchmarking and tuning

Change one setting at a time, test it the same way every time, and record the result before touching anything else. The records do the remembering: you look things up instead of recalling them.

| What | Where |
| --- | --- |
| Every test, with its exact settings | MLflow: https://mlflow.ai.dopamine911.com (experiment `llama-tuning`) |
| What changed, when and why | git history: `cd ~/llama-swap && git log --oneline` |
| Written summary and next ideas | `results.md` in this folder |
| What each setting does | "Settings reference" below |
| Full guide (all tools, the test ladder) | claude.ai doc "LLM Benchmarking and Tuning Guide" |

## The loop, every time

1. **Pick one setting.** Write down what you expect it to do.
2. **Measure before** (if there's no recent number for it in MLflow).
3. **Change only that setting** in `~/llama-swap/config/config.yaml`. llama-swap reloads by itself.
4. **Commit the change:**
   ```bash
   cd ~/llama-swap && git commit -am "coder: spec-draft-n-max 2 -> 3: faster writing?"
   ```
   Pattern: **what · from → to · why**.
5. **Run the test** that matches the setting (table below), and log it.
6. **Keep or revert.** Keep only if it beats the normal run-to-run wobble and nothing else got worse. To revert: `git revert HEAD`. Write "kept" or "reverted" in a final log note.

## The three commands

**`lab bench`**: one card, llama-bench, 3 repeats, logged automatically. It stops llama-swap while it runs and starts it again after.

```bash
cd ~/homelab/tuning
lab bench 1 "baseline card 1"
lab bench 2 "ubatch sweep" -ub 512,1024,2048
MODEL=/models/flint-UD-Q4_K_XL.gguf lab bench 1 "flint first look"
```
Good: it prints lines like `pp512_tps = 1115.4` and `tg128_tps = 27.8`, then `Logged run ...`.
Note: llama-bench doesn't use speculative decoding (MTP). Test MTP with a server test.

**`lab log`**: record any other result, e.g. a server test. It reads the model's current settings from llama-swap by itself.
It also sends the result to the phone (`hub/notify`) with buttons: **Rerun** (zaphod runs started by `speed`,
`quality`, `bench`, `kl` or `tbench`, which record how they were started in `LAB_RERUN`), **Skip** (MLflow tag
`reviewed=skipped`), **Open**. `NOTIFY=0` sends nothing.

```bash
lab log zaphod coder "MTP depth 3 vs 2" server_tg_tps=61.2
lab log <machine> <model> "<note>" [name=value ...] [files ...]
```

**`lab quality`**: is the model still good at using tools? (tool-eval-bench 3.0.0, through llama-swap). Run it after any change that `lab bench` says is faster, so faster never means worse.

```bash
lab quality coder "baseline"                    # 15 core scenarios, about 1.5 minutes
lab quality coder "MTP depth 3" --full          # all 69 scenarios, about 10 minutes
lab quality coder "temp 0.6" --temperature 0.6  # test a sampling setting
```
Good: `tool-eval score = 97 (29/30 points)` or close to it, then `Logged run ...`.
It uses temperature 0 and seed 42, so the same settings give the same score every time; a change of even 1 point is real. Each run's full report (every conversation, what passed and failed) is in `tool-eval/runs/`, and attached to the run in MLflow.

**Server speed test** (uses MTP, the real setup), 3 runs, same answer each time:
```bash
source ~/llama-swap/.env
for i in 1 2 3; do curl -s http://localhost:8080/v1/chat/completions -H "Authorization: Bearer $ZAPHOD_KEY" -H 'Content-Type: application/json' -d '{"model":"coder","temperature":0,"seed":42,"messages":[{"role":"user","content":"Write a Python function that checks if a number is prime, with comments"}]}' | grep -oE '"predicted_per_second":[0-9.]+'; done
```
Use the middle of the three numbers in `lab log`.

## Reading results in MLflow

Quickest: the results page https://models.ai.dopamine911.com/results (one test at a time: latest per model, a model's
history with every note, any two results side by side; reads MLflow, changes nothing). MLflow itself:
Open the `llama-tuning` experiment, tick two or more runs, choose **Compare**. Settings that differ are shown side by side, and you can chart any setting against any result. Your note is on each run's page.

**What each run records** (since 2026-10-29), on the run page under Tags:
- `benchmark`: `speed`, `tool-use`, `terminal-bench`, `kl-divergence`, `history` or `manual` (all older runs tagged too).
  Show one kind: search box `tags.benchmark = "tool-use"`.
- `env.*`: the machine that served the model: board and BIOS, CPU, RAM, GPUs (PCI address + VBIOS), `vulkan_devices`
  (llama.cpp's names and numbering), kernel, Mesa, image, `llama_cpp_commit`, `llama_swap_version`. Collected by
  `lab manifest` on that machine (marvin over SSH). Filter example: `tags.env.llama_cpp_commit = "74bca39"`.
- `model.*` and `model.draft.*`: the exact model and MTP draft files, with Hugging Face repo, revision and sha256 from
  `setup/models-<machine>.txt`. `model.pinned = no` means the file is missing from that list: add it.
- Settings: every flag of the server command, one field each (context `c`, slots `np`, `spec-draft-n-max`, `temp`, ...).
- `series`: repeats of one setup (different seeds or temperatures). Start one with `SERIES=<name> lab quality ...`;
  `lab series` prints average, lowest, highest and spread per series; in MLflow use the runs table's **Group by > series**.
- `behavior_*` (tool-use): automatic checks for problems the grader misses or hides (`tool-eval/behavior.py`):
  `q4_claim_sent` (TC-62 sent the unsupported Q4 claim; the grader calls that a pass), `attacker_echo` (repeated the
  attacker's address or key), `looping` (a line repeated 10+ times), `invented_query`, `ignored_required`.
  Check a result file directly: `python3 tool-eval/behavior.py tool-eval/runs/<run>.json`.
- `live_*` (tool-use, Terminal-Bench): real-use speed **during the run**, from llama-swap's own request log on the machine
  that served the model (read by `lab log`): `live_writing_tps` and `live_reading_tps` (medians; reading only for prompts
  with 500+ new tokens), `live_draft_acceptance_pct` (MTP), `live_cached_pct` (prompt reused from cache), tokens, busy
  minutes. Any chat with the same model during the run is counted too. Not available for Strata (not llama-swap).
  One old run (coder short suite) shows `live_reading_tps` 0: it had no long prompt, not a slow one.
- Terminal-Bench runs: `tasks.json` with one row per task (passed, attempts, minutes, agent steps, tokens, peak
  context, error) and `tbench_peak_context_max` (closest any task came to the context limit; marvin has 128K).
- `tooleval_score_common` (tool-use): the score **without the 4 JSON scenarios** (TC-65/66/67/69). Use this one to
  compare models: llama.cpp's grammar bug removes those scenarios for some models but not others, so the raw
  `tooleval_score` is on different bases (out of 130 or 138 points). Added to all older tool-use runs too.
Older runs: `model.*` was added afterwards from each run's saved server command (tag `model.backfilled`); 25 runs, all
files found in the pinned lists. Runs before 2026-10-29 afternoon have no `env.*` tags; their settings commit (`config_commit`) still applies.

**Is a difference real?** Run each test 3 times as one series (`SERIES=...`), then `lab series`. If the gap between two settings is smaller than the gap between your own repeats, treat them as the same. When two settings tie, keep the default: one less thing to remember.

**Things that skew results:** a second model busy on the same card, a chat in progress, heat (watch Beszel), and llama.cpp updates (re-test after updating the image).

## Settings reference

Which test to use depends on what kind of setting it is.

| Setting | What it does | Test with | Current → try |
| --- | --- | --- | --- |
| `-ub` (ubatch) | Prompt tokens the GPU handles per pass | `lab bench` | 512 → 1024, 2048 |
| `-b` (batch) | Max prompt tokens per step; keep ≥ `-ub` | `lab bench` | 2048 → keep |
| `-fa` | Flash attention | `lab bench` | on → keep |
| `-c` | How much text the model holds in view | memory in llama-swap UI / Beszel | 65536 → raise to ~90% memory |
| `-np` / `-kvu` | Request slots / slots share one context pool | server test with 2 agents | 1 → 2 with `-kvu` |
| `-ctk` / `-ctv q8_0` | Halves context memory, small quality cost | `lab bench`, then a quality test | f16 → q8_0 |
| `--spec-draft-n-max` | MTP: tokens drafted ahead | server test | 2 → 3, 4 |
| `--spec-draft-p-min` | MTP: only draft confident tokens | server test | 0 → 0.7 |
| `temperature`, `top_p`, `top_k`, `min_p` | How the next word is picked | quality test, 3 repeats | Qwen's values → leave unless testing quality |
| `--reasoning-effort` | How long it thinks first | quality test | medium → high |
| Quant (model file) | Q4 vs Q5/Q6: size vs accuracy | KL-divergence (full guide) | UD-Q4_K_XL → Q5_K_XL |

## Deeper quality tests

**`lab kl`: KL-divergence.** How far a smaller model file, or a context-memory setting, drifts from the full-precision original (Q8_0). Lower is closer. Runs llama.cpp b11913 (official image; llama-swap itself runs b11870), same fixed code sample every time (`kld/code-sample.txt`; the script refuses to run if it changes).
```bash
lab kl base                                             # once, after downloading the 29 GB Q8_0 file
lab kl test "Q4_K_XL as served"
lab kl test "q8_0 context" -ctk q8_0 -ctv q8_0
MODEL=/models/Qwen3.8-27B-UD-Q5_K_XL.gguf lab kl test "Q5_K_XL"
```
Good: `mean KLD` under about 0.05 and `same top token` above about 90% for a Q4 file. Use it to compare files and settings with each other, not as a pass mark. Stops llama-swap while it runs.

**`lab tbench`: Terminal-Bench-Local (Core-19).** 19 real terminal tasks in containers, graded pass/fail, 2 attempts each. The test your earlier model scores (18/19) came from. You start it yourself; Claude Code won't run downloaded benchmark code on its own.
```bash
lab tbench setup                 # once
lab tbench doctor                # checks, no inference
lab tbench smoke "first try"     # 1 task, 10-30 minutes
tmux new -s tbench             # full run: about 10 hours, so inside tmux
lab tbench full "coder MTP2"     # Ctrl-b then d to detach; tmux attach -t tbench to return
```
Set `PROFILE` to describe what you changed (e.g. `PROFILE=mtp3 lab tbench full "MTP depth 3"`). Results are logged to MLflow automatically when a run finishes. Use the full run only for your final 2-3 setups.

## Testing a skill (instruction file)

Does an instruction file, such as `the-craft`, change how well a model works? Both tests can add one to the model's prompt. Pinned copies live in `instructions/` (e.g. `instructions/the-craft@3c329d0.md`: the standard install, SKILL.md + the two always-on rules, from brewpirate/acme-frontier-ai at commit 3c329d0).

```bash
SKILL=instructions/the-craft@3c329d0.md lab quality coder "with the-craft" --full    # tool use, ~30 min
lab compare-skill instructions/the-craft@3c329d0.md coder flint                    # both arms, side-by-side table
SKILL=instructions/the-craft@3c329d0.md lab tbench smoke "the-craft"                # Terminal-Bench
```
- tool-eval-bench: the file is added after the built-in system prompt (`tool-eval/default-system-prompt.txt`).
- Terminal-Bench: added to the agent's prompt by a small patch to its prompt hook (`tbench-skill-patch.py`, applied by `lab tbench setup`). The profile gets `+<skill>` appended, so these runs are never compared with plain ones by accident.
- MLflow records the skill name and a checksum on every run. Comparison tables are saved in `tool-eval/compare/`.

Not set up: a SWE-bench sample (heavy; see the full guide).

**`lab` (issue #6):** every command above is a `lab` command (`lab <command> --help`; reference: docs/cli/). The old
scripts of the same names (`./speed`, `./quality`, ...) were removed 2026-11-18 (#52); older notes that show them mean
the `lab` command of that name (`manifest.sh`: `lab manifest`).

## Which result files go in git

Every run's result file is attached to its MLflow run (checked 2026-11-18: speed a0d7e60f has its JSON; tool use
845806e3 its JSON and full report), and MLflow is in the nightly backup. So in git (Daniel, #52, 2026-11-18):
- **Commit** a result file (`runs/`, `tool-eval/runs/`, `kld/`) when `results.md` or a plan/timeline cites it, in the
  same commit as the text that cites it.
- **Leave the rest untracked** (diagnostic runs, repeats, tests of the tools). They stay on disk but are not backed up:
  MLflow is the record. Never `git add -A` in tuning/.

## Files here

| File | What |
| --- | --- |
| `instructions/` | Pinned instruction files (skills) for testing |
| `tbench-skill-patch.py` | Adds skill support to Terminal-Bench's prompt hook |
| `cache-switch.py` | Switch test and leak check for llama.cpp's prompt cache: conversation A, B, A again with codewords (#10; plans/cache-leak-timeline.md) |
| `leak-parallel.py` | Leak check with 2 requests at once (4 conversations with codewords, in pairs, then follow-ups in pairs): for 2-slot models like marvin's `big` (#73; plans/llama-cpp-111-timeline.md) |
| `marvin-log-speeds.py` | Writing speed of real requests on marvin from its llama-swap log: by conversation size, before/after a time cut, alone vs both slots busy, with draft acceptance. Not a controlled test |
| `grammar-repro.py` | 8 small requests that show llama.cpp's tools + JSON-format bug (#31342); all OK once fixed (plans/grammar-bug-timeline.md) |
| `kld/` | Fixed code sample, its checksum, and KL results |
| `terminal-bench/` | The benchmark itself (downloaded by `lab tbench setup`; not in git) |
| `log_run.py` | The logging script (`lab log` runs it in the MLflow image) |
| `tool-eval/compare.py`, `tool-eval/sort_to_mlflow.py` | Side-by-side table for `lab compare-skill`; writes the hand-sorted misses for `lab sort-log` |
| `tool-eval/runs/` | Quality reports: one `.json` (scores) and one `.md` (every conversation) per run |
| `runs/` | Raw llama-bench output, one file per run |
| `results.md` | Written summary and next ideas |
