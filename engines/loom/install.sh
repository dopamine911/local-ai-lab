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
# Reasoning default: the package's chat program defaults to effort "none" (no thinking; its card says on). big thinks at
# medium by default, so marvin's llama-swap adds reasoning_effort medium when a request has none (big-loom filters,
# set-if-undefined). Tested 2026-12-04 and not used: llm_config.json loom_thinking_default, and the advertised default in
# chat.loom text_chat_reasoning_v2: neither changes an empty request. Package files stay as published.
# loom-fetch writes some files as 600; the engine runs as nobody (engines/marvin.json): make the package readable.
chmod -R a+rX /srv/models/loom/pkg
ls -la /srv/models/loom/pkg
