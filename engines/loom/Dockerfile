# AMD Loom (hrx-loom 0.3.0: loom-serve, loom-fetch) for the big-loom test on marvin (plans/loom-timeline.md, #71).
# Built on marvin: docker build -t lab-loom:0.3.0 engines/loom  (then pin the image id in engines/marvin.json).
# Same pinned Python image as marvin's stats containers (Debian trixie, glibc 2.41: the wheel needs 2.39+).
# Every package pinned by version and sha256 (requirements.txt from requirements.in: uv pip compile --generate-hashes).
FROM python:3.13.18-slim-trixie@sha256:168d3a5d10f2152f8e8d77b6843ac82c22a846cfefeef7afdf9aa630404e82a7
COPY requirements.txt /tmp/requirements.txt
RUN pip install --no-cache-dir --require-hashes --only-binary=:all: -r /tmp/requirements.txt && rm /tmp/requirements.txt
# Unprivileged by default; the launcher also sets the user. HOME in /tmp (tmpfs) for any JIT cache.
ENV HOME=/tmp
USER 65534:65534
ENTRYPOINT ["loom-serve"]
