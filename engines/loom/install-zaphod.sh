#!/usr/bin/env bash
# Install the Loom package for coder-loom into /srv/models/loom/pkg-qwen27 (plans/loom-zaphod-timeline.md, #72). Run on zaphod.
# Needs: the files from `lab models zaphod loom/src` (sha256 checked) and the image from engines/loom/Dockerfile
# (built on zaphod: lab-loom:0.3.0, ID in engines/zaphod.json). As install.sh (marvin): loom-fetch reads the package
# at a pinned commit from Hugging Face and takes the weights from the local downloads (--origin), checked against the
# package's model.json.lock (size + sha256); tokenizer.json comes with the package.
# Good result: loom-fetch ends with "Complete"; /srv/models/loom/pkg-qwen27/model.json exists.
set -euo pipefail
IMG=sha256:e234fa72de107f1cf1f332b2e0f64c44fb24e939ab29e62d80da3620d8babc3c   # lab-loom:0.3.0 built on zaphod
REV=3939c15012552dab1dcff16b67dfa67be1b11328                                    # loom-fun/unsloth-Qwen3.8-27B-UD-Q4_K_XL
docker run --rm -u "$(id -u):$(id -g)" -e HOME=/tmp --tmpfs /tmp -v /srv/models/loom:/models --entrypoint loom-fetch "$IMG" \
  "huggingface:loom-fun/unsloth-Qwen3.8-27B-UD-Q4_K_XL:chat-r9700@$REV" \
  --origin=checkpoint=/models/src/checkpoint --origin=vision=/models/src/vision \
  --output=/models/pkg-qwen27 --no-input
# Reasoning default: as on marvin, zaphod's llama-swap adds reasoning_effort medium when a request has none (coder-loom
# filters, set-if-undefined; coder thinks at medium). Package files stay as published.
# loom-fetch writes some files as 600; the engine runs as nobody (engines/zaphod.json): make the package readable.
chmod -R a+rX /srv/models/loom/pkg-qwen27
ls -la /srv/models/loom/pkg-qwen27
