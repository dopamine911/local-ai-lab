# llama-swap 273 (2026-11-15; llama.cpp e574a17 = v1.0.0 + 48, 2026-11-15), pinned by digest. Was 269 (llama.cpp 0ec4027 = b12020):
# plans/llama-cpp-v1-timeline.md. Rollback: image llama-swap-zaphod:269-media (269 digest sha256:bcb53213...a2edc2a3).
FROM ghcr.io/mostlygeek/llama-swap:unified-vulkan-273@sha256:c5f59a9bf87eebd716ca61c7dfe8bb9f1466dd356d4b2ef8b85d1e6cc9e1824f AS official
# whisper-server stays the 269 one (with its own libggml/libwhisper): 273's is built against Ubuntu 24.04's FFmpeg 6
# (libavformat.so.60 + ~90 more libraries), and Ubuntu 26.04 only has FFmpeg 8. Only whisper-server uses these shared
# libraries (llama-server has ggml built in). Checked 2026-11-16; plans/llama-cpp-v1-timeline.md.
FROM ghcr.io/mostlygeek/llama-swap:unified-vulkan-269@sha256:bcb532139b072e4c34ba1dece004db1c5c25cbffd8d099fa26d92caa29edc2a3 AS whisper269

# llama.cpp v1.1.1 (2026-12-04, commit 1579b02), built here from the official tag (#73, plans/llama-cpp-111-timeline.md):
# replaces only llama-server and llama-bench; llama-swap, whisper/sd/audio/llama-tts stay 273's. Same recipe as llama-swap's
# unified image (docker/unified/base-vulkan.Dockerfile + install-llama.sh at v273): Ubuntu 24.04 builder (GCC 13.3.0, as
# 273's binary), static ggml, GGML_NATIVE off, Vulkan. Shallow clone, so --version says "build 1" (as 273's).
# Not the mg-llama.cpp fork llama-swap uses: that adds only load progress in /health. Rollback: :273-media.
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
# Same version as in :267-media (checked 2026-11-02). Bump it on purpose, measured.
# 2026-12-08: Ubuntu replaced 26.0.8 in resolute-updates with 26.2.4, so the pin no longer installed (#73). apt now reads
# the archive as it was on 2026-11-16 (snapshot.ubuntu.com; 273-media was built that day): same packages, rebuildable.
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
# Speech and images (image tag 267-media): whisper-server (speech-to-text), sd-server (images),
# audiocpp_server and llama-tts (text-to-speech). whisper-server needs the shared ggml/whisper
# libraries; llama-server has ggml built in, so these libraries don't affect it.
RUN apt-get update && apt-get install -y --no-install-recommends libmp3lame0 \
    && rm -rf /var/lib/apt/lists/*
COPY --from=whisper269 /usr/local/bin/whisper-server /usr/local/bin/
COPY --from=official /usr/local/bin/sd-server \
     /usr/local/bin/audiocpp_server /usr/local/bin/llama-tts /usr/local/bin/
COPY --from=official /usr/local/bin/espeak-ng-data /usr/local/bin/espeak-ng-data
COPY --from=whisper269 /usr/local/lib/libggml*.so* /usr/local/lib/libwhisper.so* /usr/local/lib/
RUN ldconfig && ! ldd /usr/local/bin/llama-server /usr/local/bin/llama-bench \
      /usr/local/bin/whisper-server /usr/local/bin/sd-server /usr/local/bin/audiocpp_server \
      /usr/local/bin/llama-tts | grep 'not found'
WORKDIR /models
ENTRYPOINT ["run.sh"]
CMD []
