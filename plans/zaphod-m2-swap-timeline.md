# zaphod: card 1's OCuLink adapter to the CPU's M.2 slot

Daniel 2026-12-15: "That is worth the time investment" (after the finding below).

## Why
Card 1 (R9700, PCI 06:00.0) cannot run MuJoCo Warp: the HIP runtime says "Pcie atomics not enabled, hostcall not
supported", and every simulator kernel with a device-side print (about 20) fails to launch (plans/xgoduck-amd-timeline.md,
2026-12-14 20:24-20:29). Card 2 works. The difference is the path (sysfs, 2026-12-15):

    card 2: CPU root port 00:03.1 (16 GT/s x8) -> card's own switch -> card 2
    card 1: CPU root port 00:01.2 (8 GT/s x4) -> B550 chipset switch (02:00.2, 03:04.0) -> back M.2 slot
            -> OCuLink adapter + cable + dock (passive, no PCIe device) -> card's own switch -> card 1

PCIe atomics need every switch on the path to route them; the B550 chipset's ports most likely do not (confirm with
step 1). The boot SSD (Sabrent Rocket Q4, PCIe 4.0) is in the front M.2 slot, on the CPU (root port 00:01.1, 01:00.0).

Swap the two: OCuLink adapter to the front (CPU) slot, SSD to the back (chipset) slot.
- Card 1: CPU path (atomics expected) and PCIe 4.0 x4 instead of 3.0 x4 (twice the link). Can then train (two runs at
  once on zaphod) and may lose its ~10% MTP penalty in llama.cpp (CLAUDE.md: "Card 1 is ~10% slower with MTP").
- SSD: PCIe 4.0 -> 3.0 x4 (roughly 7 -> 3.5 GB/s): model files load from disk somewhat slower.

Boot is safe to move: legacy BIOS (CSM) boot with GRUB on the SSD itself (i386-pc), /etc/fstab by UUID / LVM id, not by
slot. Only the BIOS boot order may need pointing at the NVMe in its new slot. Do not touch CSM (CLAUDE.md: must stay
Enabled).

## Steps (each: what a good result looks like)
1. Confirm the cause (Daniel, root): `sudo lspci -vvv -s 03:04.0 | grep -i atomic` and the same for `00:01.2`,
   `00:01.1`, `00:03.1`. **Good:** the chipset port shows `AtomicOpsCap: Routing-`, the CPU ports do not.
2. Before: record `lspci -tv`, each card's link (`current_link_speed/width`), `llama-server --list-devices` (Vulkan0 =
   card 2, Vulkan1 = card 1), `lab speed coder` (card 1) and SSD read speed. **Good:** saved in this timeline.
3. Pick the time: after StandUp training (checkpoints every 250 iterations, so a stop loses at most ~14 min) and with
   marvin idle (zaphod's llama-swap is marvin's peer). `lab training-mode off` first.
4. Shut down; swap: adapter to the front M.2 slot, SSD to the back slot. Screen and keyboard ready.
5. First boot: BIOS boot order on the NVMe if it does not boot; CSM unchanged. **Good:** Ubuntu boots, `/` and `/boot`
   mounted, llama-swap and the hub up.
6. Check: card 1 under a CPU root port at 16 GT/s x4, SSD under the chipset at 8 GT/s x4, both cards in
   `llama-server --list-devices` with the same Vulkan numbering (else fix config), atomics (`lspci` as in 1).
   **Good:** all as expected.
7. Card 1 runs MuJoCo Warp: `docker/rocm/check.py` and the step test that failed (HIP_VISIBLE_DEVICES=0) in the
   xgoduck image. **Good:** ALL OK, no "Pcie atomics not enabled".
8. Measure: `lab speed coder` (card 1) vs step 2; training throughput on card 1 (`docker/rocm/bench.sh` with CARD=0)
   vs card 2. **Good:** card 1 no slower than before for llama.cpp; training near card 2's.
9. Docs, same commit as the result: CLAUDE.md (card 1 line), full-homelab devices/zaphod (slot table), xgoduck
   train.sh / bench.sh comments.

Stop and ask Daniel if a step fails.

## Timeline
| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-15 12:22 | Plan written (issue #75) after the xgoduck finding; path checked in sysfs (above); boot: legacy BIOS, GRUB on the SSD, fstab by UUID/LVM id | | open: step 1 (Daniel) |
| 12:27 | Step 1 (Daniel, sudo lspci) | chipset downstream port 03:04.0 **`AtomicOpsCap: Routing-`**; CPU root port 00:01.2 `AtomicOpsCap: Routing+ 32bit+ 64bit+ 128bitCAS-`. Cause confirmed: the B550 chipset does not route PCIe atomics | **step 1 done** |
