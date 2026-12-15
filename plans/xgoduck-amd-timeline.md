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
| 13:39 | Daniel: B (zaphod-only training mode, marvin's `big` stays). `lab training-mode on` or `off` with `--only zaphod` (or marvin): changes and waits for that host alone; default unchanged (both). Tests: memory check per host, host list, bad value refused; dry runs: zaphod only unloads zaphod's models and waits only for its cards | tests ok, installed | |
| 13:27-13:35 | Step 1, first build (`~/xgoduck_rl` branch `amd-rocm`: docker/rocm/Dockerfile, requirements-rocm.txt from uv.lock (120 packages, NVIDIA-only ones dropped), src/mjlab_microduck/amd_graphs.py: GPU graphs on HIP, off with XGODUCK_HIP_GRAPHS=0) | **Failed** at my own pin check: I had pinned the tag object (633866e7), not its commit (27b3dd28) | fixed |
| 13:36-13:40 | Second build | **Failed** compiling Warp for gfx1201: `redefinition of 'op<half>'` / `op<bfloat16>` in warp/native/tile_matmul_mma.h. Cause (tested with ROCm 7.2's clang): it reports **both** the gfx11 and the gfx12 WMMA builtins on gfx1201 (gfx1151: only gfx11), while the source assumes "each WMMA builtin exists on exactly one target family" (true for ROCm 10.2, which AMD builds the releases with). Fix: docker/rocm/warp-rocm72-gfx12-wmma.patch (2 lines: gfx11 layouts only when `!defined(__GFX12__)`); a candidate to report to AMD-Ecosystem/warp (Daniel decides) | fixed |
| 13:41-17:42 | Third build with the patch | **Failed** at the last step after 4 h: Warp compiled fine (every file; warp/native/reduce.cu alone took ~1 h 50 min **per GPU target** on one core, gfx1151 then gfx1201, nothing can split one file over cores), then `pip install /opt/src/warp` refused the wheel: setup.py adds "+rocm7.2.amd0" to the version after pip read "1.16.1". The second build (unpatched) had also kept running in parallel until 15:28 (its error came at 13:40, but Warp's build waits for the files still compiling), so the early progress numbers I gave were mixed from two builds | fixed |
| 17:42 | Fourth build: Warp install now `pip install -e` (as AMD's own recipe does) in its **own step**, so a failure there keeps the compiled Warp in the build cache; only gfx1201 (the R9700; gfx1151 for marvin later, +~2 h). AMD's recipe also passes `-Xarch_device -fno-inline` (much faster compile, likely slower GPU code): not used, and this tag has no option for it. Expected: ~2 h 15 min | built 19:58 (Warp compile 2 h 11 min) | done |
| 19:59-20:01 | Step 1 checks (`docker/rocm/check.py`, new) on card 2 | Warp sees the R9700 (HIP 7.2), torch sees it, torch ↔ Warp zero copy OK, 46 tasks registered. **Two problems:** (1) Warp 1.16 moved `wp.context`, which mjlab 1.3.0's graph check reads (AttributeError on the AMD build; mjlab's only use of it): amd_graphs.py now decides on HIP in all cases, graphs off included. (2) MuJoCo Warp failed to compile its sensor code: `_frame_axis` uses `xmat` in its fallback branch without setting it (also in upstream v3.8.1; upstream main rewrote it); Warp 1.12 accepted that, 1.16 refuses. Fix: docker/rocm/mujoco-warp-warp116-frame-axis.patch (1 line: identity matrix, as the file's other fallbacks; real models never reach it) | fixed | |
| 20:04-20:07 | Fifth build with that patch (1.5 min, Warp from cache), checks again | **ALL OK**: both cards listed (cuda:0 = PCI 06:00 = card 1, cuda:1 = 0b:00 = card 2, so `HIP_VISIBLE_DEVICES=1` = card 2); MuJoCo Warp (mujoco 3.10.0) steps the XgoDuck scene, 64 worlds x 100 steps, max difference from CPU MuJoCo 3.0e-3 (falling robot, float32 vs float64; step 2 checks properly). xgoduck branch `amd-rocm` committed locally (not pushed). pip check: only xgoduck's own pin warp-lang==1.12.0 vs 1.16.1 (expected) | **step 1 done** | |
| 20:23 | Idle check (coder, coder-2 slots idle, no chat requests in 10 min), Daniel: "go ahead, start now". `lab training-mode on --only zaphod` | zaphod cards 7.6 / 3.9 GB used (embed, rerank, speech stay), marvin's `big` untouched | ok |
| 20:24-20:25 | Step 2 first tries: mujoco_warp's tests | did not start: the fork's test helpers read `Device.supports_graph_capture` / `supports_cubql`, which exist in the Warp the fork was written for (AMD-Ecosystem/warp default branch `amd-integration` = **1.13.0+amd0**, where graph capture is supported on HIP, "same native capture/replay path as CUDA") but not in v1.16.1-amd0. Test-only shim docker/rocm/mjwarp_test_conftest.py adds them with 1.13's values | fixed (tests only) |
| 20:24-20:29 | Step 3 trial run (graphs off, 256 envs) on **card 1** | **Failed** at startup: `_transmission` launch, HIP error 401. HIP log: "**Pcie atomics not enabled, hostcall not supported**". The simulator's kernels contain device-side prints (~20, e.g. "unrecognized joint type"), which on AMD need hostcall, which needs PCIe atomics; card 1 (OCuLink dock via the chipset M.2 slot) has none, card 2 (x16 slot) has them. Same calls on card 2: OK. Not the kernel's argument count (tested up to 64 on both cards) | **card 1 cannot run MuJoCo Warp**; use card 2 (`HIP_VISIBLE_DEVICES=1`) |
| 20:24-20:34 | Step 2: mujoco_warp's tests (io, smooth, forward, collision_driver, solver) on card 2, with the shim | **530 passed, 3 skipped, 0 failed** (9 min 25 s; skipped: 2 need graph capture, 1 CUDA textures, skipped by the fork on HIP). The "ERROR: user_sdf… must be implemented" lines are prints from passing SDF tests | **step 2 done** |
| 20:34-20:36 | Step 3 trial runs on card 2 (256 envs, 5 iterations, tensorboard, kernel cache kept in ~/.cache/xgoduck) | **Graphs off: works**: 5/5 iterations, losses finite (surrogate -0.003 to -0.024), mean reward -0.82 → -0.79, episode length 21 → 27, 2.7 s per iteration (first 8.75 s with compiling), 82 s in all. **Graphs on: failed** in 9 s: "Cannot synchronize stream while graph capture is active". Cause in the AMD mujoco_warp fork: collision runs on a second stream that `fwd_position` syncs mid-step, and its solver reads convergence to the host every 3 iterations (skipped only inside the fork's own capture). The fork's own graph mode (`WP_HIP_GRAPH_ENABLE=1`, single stream, captures only `step`) runs a fixed solver iteration budget tuned in warmup; its comments say a too-small budget "is silently truncated". amd_graphs.py: graphs now **off by default** on AMD (`XGODUCK_HIP_GRAPHS=1` to try) so `train` works as-is | graphs bar **missed**; asked Daniel |
| 20:37 | Daniel: graphs off, measure, and also try AMD's graph mode (A/B: speed and rewards) | | |
| 20:39-20:46 | Step 4 (graphs off, card 2, Velocity-Flat, 20 iterations each, averages over iterations 5+; `docker/rocm/bench.sh`, new) | 1,024 envs: 6,606 steps/s, 3.7 s/iteration, +1.4 GB; 2,048: 9,496, 5.2 s, +2.1 GB; **4,096: 11,583 steps/s, 8.5 s/iteration (collection 7.96 s, learning 0.52 s), +3.7 GB**; reward rises in 20 iterations (4,096: -0.90 → 0.90). 4,096 fastest and fits easily; simulation is 94% of the time | **step 4 done (graphs off)** |
| 20:46-20:48 | AMD graph mode A/B (`WP_HIP_GRAPH_ENABLE=1`): training at 4,096 envs, and physics check `docker/rocm/hipgraph_check.py` (new; 1,024 worlds, random pushes and motor targets, 500 steps, same start state) | **Training: crashed** after 19 s ("HIP error: invalid argument" when mjlab reads the contact sensors). **Physics: different.** Off vs off (baseline): max 4.7e-10 after 1 step, 7.0e-6 after 10, 1.3e-2 after 100 (chaos grows later). Off vs graph mode: same after 1 step, **0.31 after 10 steps in all 1,024 worlds**, 0.66 after 100. The solver needs only 6-9 of its 100 iterations with the mode off. Graph mode 2.2x faster (1.78 vs 3.86 s for 500 steps) but not the same physics | **graph mode rejected**; graphs stay off |
| 20:48 | Step 5 length at 8.5 s/iteration: StandUp max_iterations 15,000 = ~35 h, Velocity 50,000 = ~118 h (both caps; runs are usually stopped once reward levels off). Training uses card 2 only (~4 GB), so card 1's `coder` could stay up | | asked Daniel |
| 21:05 | Daniel: no solver-check reduction ("thats a cheat"); "I feel like there is something we are missing" | | |
| 21:17-21:22 | Where the time goes (4,096 envs): py-spy profile, card 2 busy % and clock, rocprofv3 kernel trace (6 iterations) | GPU busy 88% (64% of samples ≥ 90%), full clock ~3.5 GHz, ~175 W of 300 W: GPU-bound, not starved by the CPU. Kernels: 44.6 s GPU time, **36% in `_solve_LD_sparse_fused`** (714 µs per call) and other `*_sparse` kernels; **10% in a torch scatter/gather at 6.2 ms per call** | two leads |
| 21:23-21:26 | Lead 1: the training robot is robot_walk_backlash.xml, **nv 34**; jacobian `auto` goes sparse above 32 (same upstream and on NVIDIA). `docker/rocm/jacobian_check.py` (new; 1,024 worlds, floor, pushes): sparse vs dense max 8.0e-5 after 10 steps, smaller than sparse vs sparse (5.3e-4); dense 22% faster stepping. Training `--env.sim.mujoco.jacobian dense` | **11,583 → 17,273 steps/s (+49%)**, 8.49 → 5.69 s/iteration, rewards the same (-0.89 → 0.89) | same physics, faster |
| 21:26-21:29 | Lead 2: BAM (vendor/bam/bam/mjlab.py `_dof_friction_force`) scatters an exact zero into DOF 0 for every non-friction constraint row: hundreds of atomic adds per world on one address. Fix: spread those zeros over the DOFs (sums unchanged; old and new match a float64 reference to 6e-7; 1.23 → 0.30 ms in a synthetic test) | dense + fix: **19,419 steps/s (+68% vs start), 5.06 s/iteration**, rewards -0.87 → 1.00; GPU time for 6 iterations 44.6 → 23.7 s, the scatter 6.2 → 0.87 ms | same physics, faster |
| 21:30-21:33 | Lead 3: the fork forces Cholesky block size 64 on HIP (tuned for MI300's 64-wide waves; R9700 runs 32; upstream 32). Set back to 32 | 19,591 steps/s (+0.9%, noise) | no change, fork default kept |
| 21:33 | Left: `_tile_cholesky_solve` 21% of GPU time; `_site_local_to_global` 1.2 ms per call for a trivial transform (not explained; maybe low clock after host syncs); torch's policy matmuls use 8x8 tiles (untuned for gfx1201, ~10% of the iteration). With dense + fix: StandUp 15,000 iterations ≈ 21 h, Velocity 50,000 ≈ 70 h (caps) | | asked Daniel |
