#!/usr/bin/env bash
# Install the Loom package for big-loom into /srv/models/loom/pkg (plans/loom-timeline.md, #71). Run on marvin.
# Needs: the files from `lab models marvin loom/src` (sha256 checked) and the image from engines/loom/Dockerfile.
# loom-fetch reads the package (programs, model.json) at a pinned commit from Hugging Face and takes the weights and
# tokenizer from the local downloads (--origin), checking them against the package's model.json.lock (size + sha256);
# same filesystem, so it can hardlink instead of copying.
# Good result: loom-fetch ends with "Complete" and prints the installed card path; /srv/models/loom/pkg/model.json exists.
set -euo pipefail
IMG=sha256:88674b20f9e42cb4a892128f9b7c387fa78255e85532e49c8eb52ba697ab7967   # lab-loom:0.3.0 (engines/marvin.json)
REV=400d4b0f9bd1b8b0a00ca8c9f0c38386de68b8c6                                    # loom-fun/unsloth-Qwen3.8-Flash-Next-loom
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp --tmpfs /tmp -v /srv/models/loom:/models --entrypoint loom-fetch "$IMG" \
  "huggingface:loom-fun/unsloth-Qwen3.8-Flash-Next-loom:vision-mtp@$REV" \
  --origin=quantized=/models/src/quantized --origin=checkpoint=/models/src/checkpoint \
  --output=/models/pkg --no-input
# Defaults as big (plans/loom-timeline.md, 2026-12-04): the package ships thinking OFF by default (loom_thinking_default
# false; its card says on) and effort xhigh. big thinks by default at medium, and our tests send no effort, so set
# thinking on and effort medium in our copy. llm_config.json is not in the lock (asset-scoped: weights + tokenizer).
# Requests can still choose (reasoning_effort, chat_template_kwargs.enable_thinking). Sampling defaults: big-loom.json.
python3 -I - /srv/models/loom/pkg/llm_config.json <<'PY'
import json, sys
p = sys.argv[1]; d = json.load(open(p))
d["loom_thinking_default"] = True
d["chat"]["reasoning_effort_default"] = "medium"
json.dump(d, open(p, "w"), indent=1); open(p, "a").write("\n")
print("llm_config.json: loom_thinking_default", d["loom_thinking_default"], "| reasoning_effort_default", d["chat"]["reasoning_effort_default"])
PY
# loom-fetch writes some files as 600; the engine runs as nobody (engines/marvin.json): make the package readable.
chmod -R a+rX /srv/models/loom/pkg
ls -la /srv/models/loom/pkg
