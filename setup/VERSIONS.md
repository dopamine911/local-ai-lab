# Pinned versions

Rule (Daniel, 2026-10-30): pin every image, package and download to its **latest** version, exactly (digest, exact
version or sha256). No minimum age. Read a new major version's changelog before switching.

Last audit: **2026-10-30** by hand. From issue #7: **Renovate** (`renovate.json`) watches 90 pins and opens one PR per
update, with this table's check in the PR body; held-back items wait for approval on its Dependency Dashboard issue.
Merge one at a time and run the check. Dry run (changes nothing): see plans/renovate-timeline.md.

**Not covered by Renovate (check by hand at each audit):** harbor (pinned by Terminal-Bench-Local, not in git; #2: at each audit check `HARBOR_VERSION` in kyuz0/terminal-bench-mini's terminal_bench.py, follow when it moves);
Mesa (apt pin in both llama-swap Dockerfiles); Enso's Ubuntu snapshot date (`UBUNTU_SNAPSHOT`); ComfyUI's torch/ROCm
(`TORCH`, `ROCM`; torchvision unpinned); Caddy's Cloudflare plugin (`xcaddy --with`, unpinned); other apt packages
(take the Ubuntu archive of the build day); images we build ourselves (their inputs are covered).

| What | Where pinned | Version | Check after a bump |
| --- | --- | --- | --- |
| Open WebUI | hub/compose.yaml | v0.13.4 (from 0.12.5, Renovate #36, 2026-11-17; image settings now stored as an "image connection" in the DB after the first start, env read only then) | `lab webui drift` and `lab webui models`: 0 differ |
| Open Terminal | hub/compose.yaml | 0.17.20 (from 0.14.7, Renovate #32, 2026-11-17) | container up; a command through its API (`/execute`), key required (401 without) |
| MCPJungle server + CLI | hub/compose.yaml, cli/lab.yaml `mcpjungle.version` | 0.4.7 (from 0.4.6) | `lab mcp setup`: every server and client line |
| mcp-searxng | hub/compose.yaml | 2.11.0 (from 2.9.0, Renovate #37, 2026-11-17) | a search through the `search` tool |
| SearXNG | hub/compose.yaml | 2026.10.30-ffa88e3ba (from 2026.10.25) | same |
| Squid (browser proxy) | hub/compose.yaml | 7.2-26.04_edge, digest 42decc7 (Renovate #35, 2026-11-17; `squid-gnutls -k parse` OK) | browser: public page loads, `http://192.168.1.1/` gets 403 |
| ntfy | hub/compose.yaml | v2.38.1 (from 2.37.1, Renovate #39, 2026-11-17, a security release; 2.35.0 → 2.37.1 was #27, 2026-11-02) | `hub/notify "test" "x"` arrives on the phone; the 10 access checks (plans/notifications-timeline.md) |
| Playwright MCP | hub/compose.yaml | v0.0.83 (latest) | same |
| Beszel + agent | hub/compose.yaml, marvin/llama-swap/compose.yaml | 0.21.1 (latest; digest added) | Beszel page |
| MLflow | hub/compose.yaml | v3.17.2 (latest; digest added) | MLflow page |
| Homepage | hub/compose.yaml | v2.7.0 (latest; digest added) | start page |
| Caddy | hub/caddy/Dockerfile | 2.11.7 (latest; digest added: Docker republished the tag, takes effect at the next Caddy rebuild) | every `*.ai.<domain>` page |
| ComfyUI | hub/comfyui/Dockerfile + the image tag in hub/compose.yaml (Renovate changes only the Dockerfile: fix the tag by hand) | v0.45.0 (from 0.43.0, Renovate #38, 2026-11-17) | image mode |
| Halogen Flash (marvin test engine `big-halogen`) | engines/marvin.json (image by digest) | 0.20.6, sha256:f68892a5 (newest on 2026-11-17). **Not seen by Renovate** (engines/*.json is not in its patterns): check ghcr tags by hand | `lab speed` + `tuning/depth.py` + `tuning/cache-switch.py` / `cache-evict.py` (0 leaks) on `big-halogen` |
| Halogen weights | setup/models-marvin.txt | peonist-ai/halogen-qwen3.8-flash-next @ 5c72aeff (v2 checkpoint, lookup table, draft head r2, tokenizer; 111.2 GiB) | `lab models marvin halogen`: MODELS-OK |
| Radiance (zaphod test engine `coder-radiance`) | engines/zaphod.json (image by digest), engines/radiance-zaphod.yaml, engines/seccomp-radiance.json (from v2.1.0, 2a2b756) | 2.1.0, sha256:c9affc48 (newest on 2026-11-17). **Not seen by Renovate** (engines/*.json): check Docker Hub tags by hand | `lab speed` + `tuning/depth.py` + leak tests (0) on `coder-radiance` |
| Radiance model | setup/models-zaphod.txt | StillDeadcode/qwen3.8-27b-iq8r-dflash @ c127a341 (30.9 GB) | `lab models zaphod radiance`: MODELS-OK |
| LocalRecall + Postgres | hub/compose.yaml | v0.6.6 (latest) | `memory` search |
| LocalRecall MCP / mcp-proxy | hub/memory/mcp-localrecall.Dockerfile | mcps v0.0.4, mcp-proxy 0.14.0 (Renovate #28, 2026-11-02; needs `--allowed-host mcp-localrecall:8080` since 0.13.3); Python 3.12.16 (digest 5e2bdb1, Renovate #42, 2026-11-17) | `memory` search through MCPJungle |
| Mnemosyne | hub/memory/mnemosyne.Dockerfile | 4.0.0 (latest); Python 3.12.16 (digest 5e2bdb1, Renovate #42, 2026-11-17) | `recall` finds the REBUILD rule |
| Python (relays, sync, stats, webui drift) | compose files, cli/lab.yaml `images.python`, cli/internal/webui (lab webui drift) | 3.13.18-slim-trixie, 3.12.16-slim (were floating `3.13-slim-trixie` / a bare digest) | containers up |
| Enso image | agents/enso/Dockerfile | Ubuntu resolute-20261024.1, snapshot 2026-10-30, bun 1.4.4 (from 1.4.0), Enso 537559a, pi 1.1.0 | `lab enso check` |
| lab CLI: Go | cli/build.sh `IMG=` | golang:1.27.3 by digest (e519d3b, Renovate #43, 2026-11-17) | `cli/build.sh` (vet, tests, build) |
| lab CLI: libraries | cli/go.mod + go.sum | cobra v1.10.2, bubbletea v2.1.1, lipgloss v2.0.6, go.yaml.in/yaml v3.0.6 (latest stable; yaml v4 is still rc) | same + `lab manifest` (no "unknown") and `lab setup check` |
| Ubuntu base of llama-swap images | zaphod/ and marvin/llama-swap/Dockerfile | resolute-20261024.1 (was the floating `ubuntu:26.04`); in zaphod's 269-media build (2026-11-02; the comment on the FROM line had broken builds until then) | — |
| Mesa (Vulkan driver) in the llama-swap images | zaphod/llama-swap/Dockerfile, marvin/llama-swap/Dockerfile | 26.0.8-1ubuntu0.3 (pinned 2026-11-02, = current Ubuntu 26.04; was unpinned) | `lab speed` before/after a bump |

## Behind on purpose (each needs a measured before/after; Daniel decides when)

| What | Pinned | Latest | Why not bumped in the audit |
| --- | --- | --- | --- |
| llama-swap (and the llama.cpp build inside it), issue #1 | **zaphod: image `unified-vulkan-273` with llama.cpp v1.1.1 (1579b02, official tag, built in zaphod/llama-swap/Dockerfile; 2026-12-08, #73, plans/llama-cpp-111-timeline.md)** (nightly; its llama-swap program reports v272; until 2026-12-08 its own llama.cpp v1.0.0 + 48, e574a17; 2026-11-16, measured before/after: tuning/results.md, plans/llama-cpp-v1-timeline.md; whisper-server kept from 269). **marvin: `unified-vulkan-273` with llama.cpp v1.1.1** (same binary as zaphod's; 2026-12-10, #73; until then e574a17 since 2026-11-16, measured before/after) | v273 (2026-11-15) | — |
| harbor (Terminal-Bench runner), issue #2 | 0.20.0 | 0.25.0 (2026-10-25) | **Wait for upstream** (Daniel, 2026-11-02): Terminal-Bench-Local pins 0.20.0, and its prompt hook doesn't run on 0.25 (tested: plans/harbor-0.25-notes.md). Bump when Terminal-Bench-Local does, with a fresh baseline |
| pi (inside Enso) | 1.1.0 | 1.4.0 | Enso supports only pi >=1.1.0 <1.2.0 (`SUPPORTED_PI_VERSIONS`); moves when Enso does |
| tool-eval-bench | 3.0.0 | 3.0.0 | current |
