#!/usr/bin/env bash
# Per-program GPU memory for zaphod's llama-swap models: VRAM on the card vs GTT (system RAM used through the GPU).
# A model pushed out of card memory shows a large GTT number. Read inside the llama-swap container (processes are root there).
for d in 0000:06:00.0 0000:0b:00.0; do printf "%s used %s MiB  " $d $(( $(cat /sys/bus/pci/devices/$d/mem_info_vram_used)/1048576 )); done; echo
docker exec llama-swap sh -c '
for p in /proc/[0-9]*; do
  c=$(tr "\0" " " < $p/cmdline 2>/dev/null); case "$c" in *"--port 58"*) ;; *) continue;; esac
  port=$(echo "$c" | grep -o -- "--port [0-9]*" | head -1 | cut -d" " -f2)
  name=$(echo "$c" | cut -d" " -f1 | xargs basename)
  cat $p/fdinfo/* 2>/dev/null | awk -v port=$port -v name=$name "
    /^drm-client-id:/ {id=\$2} /^drm-pdev:/ {dev[id]=\$2}
    /^drm-memory-vram:/ {v[id]=\$2} /^drm-memory-gtt:/ {g[id]=\$2}
    END {for (i in dev) printf \"  %-16s port %s  %s  vram %6d MiB  gtt %6d MiB\n\", name, port, dev[i], v[i]/1024, g[i]/1024}"
done'
