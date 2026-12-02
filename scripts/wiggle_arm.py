"""Handshake + small safe test motion, one joint at a time. No calibration needed.

Height check: before any joint wiggles, the arm is LIFTED (shoulder_lift and
elbow_flex move "up" by LIFT ticks) so the gripper is clear of the table.
Because the arm is not calibrated, the script does not know which direction is
"up": it makes a tiny test move and asks you. It prints the signs at the end so
next time you can skip the questions:
    UP_SHOULDER=-1 UP_ELBOW=1 python scripts/wiggle_arm.py

At the end the arm goes back to its start pose slowly, then torque goes OFF
(hold it lightly). Any move stops immediately if the servo load gets too high
(it hit something).

Usage (lerobot env, `unset PYTHONPATH` first):
    python scripts/wiggle_arm.py                 # lift, then wiggle all joints
    python scripts/wiggle_arm.py gripper         # lift, then wiggle one joint
    DELTA=150 LIFT=400 python scripts/wiggle_arm.py
Settings (env vars): PORT, DELTA (wiggle size, default 80 ticks ~ 7 deg),
LIFT (default 300 ticks ~ 26 deg), MAX_LOAD (default 600 = 60 %).
"""

import os
import sys
import time
import warnings

warnings.filterwarnings("ignore", category=DeprecationWarning)

from lerobot.motors import Motor, MotorNormMode
from lerobot.motors.feetech import FeetechMotorsBus

PORT = os.environ.get("PORT", "/dev/ttyACM0")
DELTA = int(os.environ.get("DELTA", 80))
LIFT = int(os.environ.get("LIFT", 300))
MAX_LOAD = int(os.environ.get("MAX_LOAD", 600))
NAMES = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
LIFT_JOINTS = {"shoulder_lift": "UP_SHOULDER", "elbow_flex": "UP_ELBOW"}
only = sys.argv[1:] or NAMES


class Blocked(Exception):
    pass


bus = FeetechMotorsBus(PORT, {n: Motor(i + 1, "sts3215", MotorNormMode.RANGE_M100_100) for i, n in enumerate(NAMES)})
bus.connect(handshake=True)
print(f"Handshake OK on {PORT}: all 6 servos answer")

start = {k: int(v) for k, v in bus.sync_read("Present_Position", normalize=False).items()}
print("Start positions (raw ticks):", start)


def pos(name):
    return int(bus.read("Present_Position", name, normalize=False))


def load(name):
    v = abs(int(bus.read("Present_Load", name, normalize=False)))
    return v - 1024 if v >= 1024 else v  # bit 10 is the direction bit


def move(name, target, seconds=1.0, steps=30):
    """Slowly interpolate one joint to target; stop and hold if load is too high."""
    cur = pos(name)
    for s in range(1, steps + 1):
        bus.write("Goal_Position", name, int(cur + (target - cur) * s / steps), normalize=False)
        time.sleep(seconds / steps)
        if s % 5 == 0 and (l := load(name)) > MAX_LOAD:
            here = pos(name)
            bus.write("Goal_Position", name, here, normalize=False)  # hold where it is
            raise Blocked(f"{name}: load {l} > {MAX_LOAD} at {here} - blocked, stopped")
    time.sleep(0.3)
    return pos(name)


def ask_yes(q):
    return input(q + " [y/n] ").strip().lower().startswith("y")


def find_up_sign(name):
    env = LIFT_JOINTS[name]
    if env in os.environ:
        return int(os.environ[env])
    p0 = pos(name)
    input(f"\nHeight check: small test move of {name}. Watch the gripper, press Enter...")
    move(name, p0 + 60, seconds=0.6)
    up = ask_yes("  Did the gripper go UP (away from the table)?")
    move(name, p0, seconds=0.6)
    return 1 if up else -1


signs = {}
try:
    for n, p in start.items():  # goal = current position before torque on: nothing jumps
        bus.write("Goal_Position", n, p, normalize=False)
    bus.enable_torque()
    print("Torque ON")

    # ---- height check: lift the arm clear of the table ----
    for j in LIFT_JOINTS:
        signs[j] = find_up_sign(j)
    input(f"\nLifting arm by {LIFT} ticks (shoulder, then elbow). Hands clear, press Enter...")
    for j in LIFT_JOINTS:
        tgt = start[j] + signs[j] * LIFT
        print(f"   lift {j:<14} {start[j]} -> {tgt}   reached {move(j, tgt, seconds=1.5)}")
    if not ask_yes("Is the gripper now clearly above the table, with room to wiggle?"):
        raise SystemExit("Stopped: not enough height. Try a bigger LIFT, e.g. LIFT=450")
    lifted = {k: int(v) for k, v in bus.sync_read("Present_Position", normalize=False).items()}

    # ---- wiggle each joint around the lifted pose ----
    for n in only:
        p0 = lifted[n]
        input(f"\nNext: {n:<14} (+/-{DELTA} ticks). Keep hands clear, press Enter...")
        try:
            for tgt in (p0 + DELTA, p0, p0 - DELTA, p0):
                reached = move(n, tgt)
                print(f"   goal {tgt:5d}  reached {reached:5d}  (error {reached - tgt:+d})")
        except Blocked as e:
            print("   !!", e)
            move(n, p0)
        temp = bus.read("Present_Temperature", n, normalize=False)
        print(f"   temp {temp} C, load {load(n)}")
    print("\nAll requested joints moved.")
except Blocked as e:
    print("!!", e)
finally:
    try:
        input("\nReturning to start pose (elbow, then shoulder) - press Enter...")
        for j in ["wrist_flex", "wrist_roll", "gripper", "shoulder_pan", "elbow_flex", "shoulder_lift"]:
            move(j, start[j], seconds=1.5)
    except (Blocked, EOFError, KeyboardInterrupt) as e:
        print("!! could not finish return:", e)
    try:
        input("Hold the arm lightly, torque goes OFF now. Press Enter...")
    except (EOFError, KeyboardInterrupt):
        pass
    bus.disable_torque()
    bus.disconnect(disable_torque=False)
    print("Torque OFF, disconnected.")
    if signs:
        print("Next time skip the direction questions with:  " + " ".join(f"{LIFT_JOINTS[j]}={s}" for j, s in signs.items()))
