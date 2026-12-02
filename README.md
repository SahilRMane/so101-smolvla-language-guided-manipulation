# SO-101 pick-and-place with SmolVLA

Our entry for the Physical AI Hackathon at KIT (28 Nov 2026): one SO-101 arm, one
language-conditioned policy that moves an orange electrical box, a black electrical box or a
white cable gland from taped zone A to taped zone B.

Everything here was built in one day: teleoperation and recording scripts, a 93-episode dataset,
and two SmolVLA fine-tunes.

## Result

| Model | Data | Training | Outcome |
|---|---|---|---|
| 1 | 44 episodes | 3000 steps | Reached the objects, shook, missed the grasps |
| 2 | 93 episodes | 5000 steps (H200) | Orange box: 3 of 3 picks in one 34 s run. Cable gland: not confirmed. Black box: no saved run |

What changed between model 1 and 2: 49 more episodes (one fixed home pose, 34 of them with the
first 1.5 s cut so they start closer to the grasp) and a looser per-step limit on the arm
(10° → 25°). Trial details and videos are in [`results/`](results/RESULTS.md).

## Setup

- **Robot:** SO-101 follower and leader arm (Feetech servos), LeRobot 0.7.0.
- **Cameras:** top webcam on a boom plus a wrist camera, 640×480 at 30 fps, auto exposure and
  white balance.
- **Policy:** `lerobot/smolvla_base` fine-tuned with two camera views and a task sentence.

Task sentences:

```
pick the orange box from zone A and place it in zone B
pick the black box from zone A and place it in zone B
pick the cable gland from zone A and place it in zone B
```

## Install

```bash
conda create -y -n lerobot python=3.12
conda activate lerobot
conda install -y -c conda-forge "ffmpeg>=7"
pip install "lerobot[feetech,smolvla,dataset,core-scripts,viz,pynput-dep,kinematics]==0.7.0"
```

Put your own serial and camera paths into `scripts/config.sh`
(`ls -l /dev/serial/by-id/ /dev/v4l/by-id/`).

## Workflow

```bash
source scripts/config.sh
python scripts/check_arm.py $FOLLOWER_PORT   # all six servos answer?
./scripts/calibrate.sh follower              # one arm per command
./scripts/calibrate.sh leader
python scripts/direction_check.py            # flips joints that move the opposite way
./scripts/teleop.sh cams                     # leader -> follower with both camera views
./scripts/record.sh orange 10                # 10 episodes of one task
./scripts/train.sh                           # fine-tune on a local GPU
bash scripts/cloud_train.sh train            # or on a cloud GPU
./scripts/run_policy.sh orange 30            # run the policy for 30 s
```

| Script | Purpose |
|---|---|
| `config.sh` | Ports, camera paths, dataset name; keeps all LeRobot data in `data/` |
| `check_arm.py`, `live_positions.py`, `fix_servo_id.py`, `wiggle_arm.py` | Servo and wiring diagnostics |
| `calibrate.sh`, `direction_check.py` | Calibration of both arms |
| `teleop.sh` | Leader → follower teleoperation |
| `record.sh`, `record_loop.sh` | Episode recording, one task per run |
| `lock_cameras.sh` | Camera exposure and white-balance mode |
| `train.sh`, `cloud_train.sh` | SmolVLA fine-tuning |
| `run_policy.sh` | Policy rollout on the follower, optionally recorded |

## Lessons from the day

- **Calibration decides everything.** Calibrate one arm per command, use the same middle pose
  for both arms (an "L" shape, gripper half open) and move every joint end stop to end stop.
  Small, lopsided ranges made the follower move opposite to the leader. Do not recalibrate
  once recording has started.
- **Use auto exposure and white balance.** Values locked in sunlight gave dark, green images
  15 minutes later. Use the same camera mode for recording and for running the policy.
- **Use the same camera rename map in training and rollout** (`top` → `camera1`,
  `wrist` → `camera2`), because the base model expects those names.
- **Keep demonstrations consistent.** One home pose, one smooth motion, no idle frames, and
  hands out of the top camera view.
- **Loosen the step limit for rollout.** During recording the leader was up to 30–48° ahead of
  the follower, so a 10° limit per step was too tight for the policy; 25° worked.
- **Cabling.** A USB-A to USB-C cable into a USB-A port was reliable for the arm boards;
  C-to-C was not. If ROS is sourced in `~/.bashrc`, `unset PYTHONPATH` first
  (`config.sh` does this).

## Dataset and models

Both are on the Hugging Face Hub, because they are too large for GitHub:

| | Link |
|---|---|
| Dataset, 93 episodes | [Sah1lMane/so101_pick_three](https://huggingface.co/datasets/Sah1lMane/so101_pick_three) |
| Model 2 (93 episodes, 5000 steps) | [Sah1lMane/smolvla_so101_pick3](https://huggingface.co/Sah1lMane/smolvla_so101_pick3) |
| Model 1 (44 episodes, 3000 steps) | [Sah1lMane/smolvla_so101_pick3_v1](https://huggingface.co/Sah1lMane/smolvla_so101_pick3_v1) |

```bash
source scripts/config.sh
hf download Sah1lMane/so101_pick_three --repo-type dataset --local-dir data/local/so101_pick_three
hf download Sah1lMane/smolvla_so101_pick3 --local-dir outputs/smolvla_pick3_v2/pretrained_model
./scripts/run_policy.sh orange 30
```

The calibration files are not included, because they are specific to our two arms. Calibrate
your own arms with `calibrate.sh`.

## License

MIT, see [LICENSE](LICENSE).
