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
# Default reasoning as big (plans/loom-timeline.md, 2026-12-04): the package's chat program advertises effort "none"
# as its default (text_chat_reasoning_v2: none=0, low=2, medium=3, xhigh=5), so with no reasoning_effort in the
# request it does not think; its card says thinking is on. big thinks at medium by default and our tests send no
# effort: set the default to medium (3) in our copy. Programs are editable by design (the lock covers weights and
# tokenizer only); llm_config.json's loom_thinking_default had no effect (tested). Sampling defaults: big-loom.json.
F=/srv/models/loom/pkg/program/shared/program/text/qwen3_8/chat.loom
python3 -I - "$F" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
fn = s.index("func.def public @text_chat_reasoning_v2()")
body_end = s.index("func.return", fn)
old = "  %default = scalar.constant 0 : i32\n"
i = s.find(old, fn, body_end)
if i < 0:
    assert "  %default = scalar.constant 3 : i32\n" in s[fn:body_end], "text_chat_reasoning_v2 changed upstream: check by hand"
    print("chat.loom: default effort already medium")
else:
    s = s[:i] + "  %default = scalar.constant 3 : i32\n" + s[i + len(old):]
    open(p, "w").write(s); print("chat.loom: default effort none -> medium")
PY
# loom-fetch writes some files as 600; the engine runs as nobody (engines/marvin.json): make the package readable.
chmod -R a+rX /srv/models/loom/pkg
ls -la /srv/models/loom/pkg
