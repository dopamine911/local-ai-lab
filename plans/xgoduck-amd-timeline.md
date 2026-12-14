# xgoduck_rl on AMD: robot RL training on zaphod's R9700

Daniel 2026-12-14: "https://github.com/LuwuDynamics/xgoduck_rl lets add AMD support to this and start training using
the hardware". Hardware (Daniel, same day): zaphod in training mode, one whole R9700.

## What it is
xgoduck_rl (LuwuDynamics, Apache-2.0, a downstream of Pollen Robotics' microduck_rl) trains a small biped (XgoDuck) with
PPO (rsl_rl) on mjlab 1.3.0, which simulates thousands of robots at once with MuJoCo Warp 3.8.1 on NVIDIA Warp 1.12.0
and PyTorch 2.9.1. README: "You need a CUDA GPU". Policies are exported to ONNX for the real robot.

## Why AMD is possible now (checked 2026-12-14)
- AMD-Ecosystem/warp: Warp ported to HIP. Release v1.16.1-amd0 (2026-12-10, commit 27b3dd28) lists the **Radeon AI PRO
  R9700 (gfx1201) as tested** with Warp's full test suite (Ryzen AI Max gfx1151 only on Windows).
- AMD-Ecosystem/mujoco_warp branch amd-integration: MuJoCo Warp **3.8.1+amd0** (= xgoduck's locked 3.8.1), with HIP
  fixes (early-exit solver, hipGraph, Cholesky, BVH). Latest commit 6b6f5c9a (2026-11-24).
- AMD's own recipe (that fork's docker/rocm/Dockerfile): ROCm 7.2, **torch 2.9.1** for ROCm 7.2 (repo.radeon.com,
  = xgoduck's torch), Warp built from source with `--hip-arch`. A report of mjlab running 4 h on MI300X exists
  (AMD-Ecosystem/warp#29).
- Code in the way: xgoduck itself only names `cuda:0` (also the device name on ROCm). mjlab 1.3.0 turns graph capture
  off when Warp reports no CUDA driver version, which the AMD build always does (`sim.py` `_should_use_cuda_graph`):
  it still runs, slower. That check is the code change for AMD support (measured on and off).
- Not used: Genesis port (Macmachi/microduck-rl-genesis, other simulator), Warp on CPU (too slow).

## Where
- Code: `~/xgoduck_rl` (clone of LuwuDynamics/xgoduck_rl at a4c78aa), branch `amd-rocm`: `docker/rocm/Dockerfile`,
  the graph-check change, README section. Offered upstream only if Daniel says so.
- Runs: in a container on zaphod (`/dev/kfd` + the card), logs in `~/xgoduck_rl/logs/` (ignored by its git).
- GPU: zaphod, training mode (`lab training-mode on` frees both cards; it also unloads marvin's `big`: see step 3).

## Steps
1. Image `xgoduck-rocm:0.1` built on zaphod: ROCm 7.2 base by digest, torch 2.9.1+rocm7.2, Warp v1.16.1-amd0 built for
   gfx1201 (+ gfx1151 for marvin later), mujoco_warp AMD fork 6b6f5c9a, mjlab 1.3.0 and every other package at
   uv.lock's version. No GPU needed. **Good:** builds; `warp.init()` lists both R9700 (gfx1201); torch sees them; a
   torch ↔ Warp zero-copy round trip works; the XgoDuck tasks are registered.
2. Correctness: mujoco_warp's own tests for the parts mjlab uses (forward, collision, solver, smooth, io) on one R9700.
   Needs a few GB of card memory: run in training mode (step 3). **Good:** pass (AMD reports the suite passing on R9700).
3. Training mode on (idle check first; ask Daniel whether marvin's `big` may go off too, or add a zaphod-only option to
   `lab training-mode`). Smoke run: `train Mjlab-Velocity-Flat-XgoDuck --env.scene.num-envs 256 --agent.max-iterations 5`
   as-is (graphs off), then with the graph change. **Good:** both finish, losses finite, rewards similar; graphs faster.
4. Throughput: 1,024 / 2,048 / 4,096 envs, graphs on: steps per second and card memory. **Good:** 4,096 (the README's
   setting) fits in one card; pick the fastest.
5. Training: StandUp-Flat, then Velocity-Flat (their `scripts/train_xgoduck_getup_then_velocity.sh`), timed;
   TensorBoard logs. **Good:** mean reward and episode length rise and level off; `play` (headless video) shows a robot
   that stands up / walks; ONNX export works.
6. Daniel decides: more tasks, keep the image, offer AMD support upstream (a PR is an outward action).

Stop and ask Daniel if a step fails or a bar is missed. Training mode off after every session (models back).

## Timeline
| Time (CST) | Action | Result | Status |
| --- | --- | --- | --- |
| 2026-12-14 13:26 | Daniel: add AMD support and train. Checked: repo (155 stars, Apache-2.0, updated 12-12), AMD Warp / MuJoCo Warp forks, mjlab 1.3.0's CUDA-only parts (above). Daniel chose zaphod in training mode. Cloned to ~/xgoduck_rl (a4c78aa). Disk 280 GB free | | Plan |
| 13:39 | Daniel: B (zaphod-only training mode, marvin's `big` stays). `lab training-mode on|off --only zaphod` (or marvin): changes and waits for that host alone; default unchanged (both). Tests: memory check per host, host list, bad value refused; dry runs: zaphod only unloads zaphod's models and waits only for its cards | tests ok, installed | |
