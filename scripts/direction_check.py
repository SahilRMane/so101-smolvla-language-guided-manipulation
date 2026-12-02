"""Find joints where leader and follower turn in OPPOSITE directions, and fix them.

Run AFTER both arms are calibrated (scripts/calibrate.sh). Torque stays OFF on both arms.
For each joint you move the SAME joint on BOTH arms by hand in the SAME physical
direction (e.g. both shoulders up). The script compares the sign of the change.
For mismatched joints it can flip the leader's `drive_mode` in its calibration file,
which LeRobot applies in software for Feetech servos.

Usage (lerobot env, `unset PYTHONPATH` first):
    source scripts/config.sh
    python scripts/direction_check.py
"""

import json
import os
import warnings
from pathlib import Path

warnings.filterwarnings("ignore", category=DeprecationWarning)

from lerobot.motors import Motor, MotorNormMode
from lerobot.motors.feetech import FeetechMotorsBus

NAMES = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
HINT = {
    "shoulder_pan": "turn both bases LEFT",
    "shoulder_lift": "lift both upper arms UP",
    "elbow_flex": "lift both forearms UP",
    "wrist_flex": "bend both wrists UP",
    "wrist_roll": "roll both wrists CLOCKWISE (seen from behind the gripper)",
    "gripper": "OPEN both grippers",
}
CAL = Path(os.environ.get("HF_LEROBOT_CALIBRATION", Path.home() / ".cache/huggingface/lerobot/calibration"))
leader_file = CAL / "teleoperators/so_leader" / f"{os.environ.get('LEADER_ID', 'team_leader')}.json"


def make_bus(port):
    bus = FeetechMotorsBus(port, {n: Motor(i + 1, "sts3215", MotorNormMode.RANGE_M100_100) for i, n in enumerate(NAMES)})
    bus.connect(handshake=True)
    bus.disable_torque()
    return bus


def pos(bus):
    return {k: int(v) for k, v in bus.sync_read("Present_Position", normalize=False, num_retry=2).items()}


follower = make_bus(os.environ["FOLLOWER_PORT"])
leader = make_bus(os.environ["LEADER_PORT"])
cal = json.loads(leader_file.read_text())
print(f"Both arms connected, torque OFF. Leader calibration: {leader_file}\n")

flip = []
for n in NAMES:
    input(f"[{n}] put both arms' {n} in a middle position, then press Enter...")
    f0, l0 = pos(follower)[n], pos(leader)[n]
    input(f"      now {HINT[n]} by ~30 degrees, then press Enter...")
    df, dl = pos(follower)[n] - f0, pos(leader)[n] - l0
    if abs(df) < 50 or abs(dl) < 50:
        print(f"      moved too little (follower {df:+d}, leader {dl:+d}) - skipped\n")
        continue
    leader_inv = cal[n].get("drive_mode", 0) == 1
    same = (df > 0) == ((dl > 0) != leader_inv)
    print(f"      follower {df:+d}, leader {dl:+d} -> {'OK same direction' if same else 'OPPOSITE'}\n")
    if not same:
        flip.append(n)

follower.disconnect(disable_torque=False)
leader.disconnect(disable_torque=False)

if not flip:
    print("All checked joints turn the same way. Nothing to fix.")
else:
    print("Opposite joints:", flip)
    if input("Flip these in the LEADER calibration file? [y/n] ").lower().startswith("y"):
        leader_file.with_suffix(".json.bak").write_text(leader_file.read_text())
        for n in flip:
            cal[n]["drive_mode"] = 0 if cal[n].get("drive_mode", 0) == 1 else 1
        leader_file.write_text(json.dumps(cal, indent=4))
        print(f"Updated {leader_file} (backup .json.bak). Run ./scripts/teleop.sh again to test.")
