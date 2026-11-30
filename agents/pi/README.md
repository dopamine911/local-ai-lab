# pi (Open Design's agent) with the lab models

`models.json` here is the copy of `~/.pi/agent/models.json` (or `$PI_CODING_AGENT_DIR/models.json`) on the machine that
runs pi, as of 2026-11-30. The key is not in this file: `"apiKey": "$ZAPHOD_KEY"` makes pi read it from the environment.
The live file on that machine may still hold the key literally; never copy that version into the repo.

Install on a rebuilt machine:
1. `mkdir -p ~/.pi/agent && cp agents/pi/models.json ~/.pi/agent/models.json`
2. Set `ZAPHOD_KEY` in the environment pi starts with (or put the key in the file, outside the repo).
3. Restart pi. **Good:** `/model` lists `lab/marvin/big`, `lab/coder`, `lab/coder-2`; a message with thinking "minimal" answers normally.

Why the settings (plans/daisyrose-timeline.md, 2026-11-30):
- `thinkingLevelMap` `minimal → low`, `high → xhigh`: our Qwen models' chat template accepts only low / medium / xhigh.
  pi sends the level name as `reasoning_effort` unless it is mapped. The compression extension (`billion-context-pi`)
  asks for "minimal"; unmapped, `big` returned 500 and the session ended.
- `marvin/big` `contextWindow` 196608 (192K; was 131072): marvin's `big` has 256K shared by 2 slots (`-kvu`), so one
  conversation can go past 128K. The compression extension reads this number, so pi compresses later and less often.
  Leaves 64K for a second client; two long conversations on `big` at once can still overflow the 256K.
- `coder` / `coder-2` stay at 128K: that is each server's own limit (`-c 131072 -np 1`).
