# llama-swap 273 (2026-11-15; llama.cpp e574a17 = v1.0.0 + 48), pinned by digest. Was 269 (llama.cpp 0ec4027 = b12020):
# plans/llama-cpp-v1-timeline.md. Rollback: image llama-swap-marvin:269 (269 digest sha256:bcb53213...a2edc2a3).
FROM ghcr.io/mostlygeek/llama-swap:unified-vulkan-273@sha256:c5f59a9bf87eebd716ca61c7dfe8bb9f1466dd356d4b2ef8b85d1e6cc9e1824f AS official

# llama.cpp v1.1.1 (2026-12-04, commit 1579b02), built here from the official tag (#73, plans/llama-cpp-111-timeline.md):
# replaces only llama-server and llama-bench; llama-swap stays 273's. Same recipe as llama-swap's
# unified image (docker/unified/base-vulkan.Dockerfile + install-llama.sh at v273): Ubuntu 24.04 builder (GCC 13.3.0, as
# 273's binary), static ggml, GGML_NATIVE off, Vulkan. Shallow clone, so --version says "build 1" (as 273's).
# Not the mg-llama.cpp fork llama-swap uses: that adds only load progress in /health. Same stage as zaphod's
# (zaphod/llama-swap/Dockerfile). Rollback: :273.
FROM ubuntu:24.04@sha256:168a88cc61bdd95c8f871e3903d4e0a525e340c2b28a70dadd6d1503ecc7c391 AS llama111
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      build-essential cmake git ca-certificates libssl-dev pkg-config \
      libvulkan-dev glslang-tools spirv-tools glslc spirv-headers \
    && rm -rf /var/lib/apt/lists/*
RUN git clone --depth 1 --branch v1.1.1 https://github.com/ggml-org/llama.cpp /src \
    && test "$(git -C /src rev-parse HEAD)" = 1579b02545274244eb159d204218d8dfab37baf0
RUN cd /src && cmake -B build -DGGML_NATIVE=OFF -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release \
      -DLLAMA_BUILD_TESTS=OFF -DGGML_CUDA=OFF -DGGML_VULKAN=ON \
    && cmake --build build --config Release -j"$(nproc)" --target llama-server llama-bench \
    && dpkg-query -W gcc cmake glslc libvulkan-dev > /src/build/toolchain.txt

# Ubuntu 26.04, pinned (was the floating ubuntu:26.04). Docker allows no comment after an instruction (fixed 2026-11-02).
FROM ubuntu:resolute-20261024.1@sha256:6a06111c3b0a8600feadb270aec771dc239bf407b25625f93f44ab00e11f4d3c
# Mesa (the Vulkan driver) pinned: a rebuild must not change the driver along with llama.cpp (one change at a time).
# Same version as in llama-swap-marvin:267 (checked 2026-11-02). Bump it on purpose, measured.
# 2026-11-09: 26.2.6 from the kisak PPA tried, +0.8% writing / +1.3% reading on gpt-oss (not clear of heat): rolled back (marvin/SETUP.md rows 24-25).
# 2026-12-08: Ubuntu replaced 26.0.8 in resolute-updates with 26.2.4, so the pin no longer installed (#73). apt now reads
# the archive as it was on 2026-11-16 (snapshot.ubuntu.com; :273 was built that day): same packages, rebuildable.
# ca-certificates comes from the live archive first (the snapshot is https only).
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates \
    && sed -i -E 's#^URIs: http://(archive|security).ubuntu.com/ubuntu/?#URIs: https://snapshot.ubuntu.com/ubuntu/20261116T000000Z#' \
       /etc/apt/sources.list.d/ubuntu.sources \
    && apt-get update && apt-get install -y --no-install-recommends \
      libvulkan1 mesa-vulkan-drivers=26.0.8-1ubuntu0.3 libgomp1 openssl ca-certificates curl \
    && rm -rf /var/lib/apt/lists/*
RUN apt-get update && (apt-get install -y --no-install-recommends rocm-smi || true) \
    && rm -rf /var/lib/apt/lists/*
COPY --from=official /usr/local/bin/llama-swap /usr/local/bin/run.sh /usr/local/bin/
COPY --from=llama111 /src/build/bin/llama-server /src/build/bin/llama-bench /usr/local/bin/
COPY --from=llama111 /src/build/toolchain.txt /usr/local/share/llama-toolchain.txt
RUN ! ldd /usr/local/bin/llama-server /usr/local/bin/llama-bench | grep 'not found'
WORKDIR /models
ENTRYPOINT ["run.sh"]
CMD []
