"""Handshake + live joint readout. Torque stays OFF: move the arm by hand and watch
the numbers change (raw ticks 0..4095, 2048 = middle). Ctrl+C to quit.

Use it to check an arm before calibrating: every joint you move must change,
and min/max should spread by several hundred ticks.

Usage (lerobot env, `unset PYTHONPATH` first):
    source scripts/config.sh
    python scripts/live_positions.py $FOLLOWER_PORT
    python scripts/live_positions.py $LEADER_PORT
"""

import sys
import time
import warnings

warnings.filterwarnings("ignore", category=DeprecationWarning)

from lerobot.motors import Motor, MotorNormMode
from lerobot.motors.feetech import FeetechMotorsBus

PORT = sys.argv[1] if len(sys.argv) > 1 else "/dev/ttyACM0"
NAMES = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
bus = FeetechMotorsBus(PORT, {n: Motor(i + 1, "sts3215", MotorNormMode.RANGE_M100_100) for i, n in enumerate(NAMES)})
bus.connect(handshake=True)
bus.disable_torque()
print(f"Handshake OK on {PORT}. Torque OFF - move the joints by hand. Ctrl+C to stop.\n")

lo = {n: 4096 for n in NAMES}
hi = {n: -1 for n in NAMES}
try:
    while True:
        p = {k: int(v) for k, v in bus.sync_read("Present_Position", normalize=False, num_retry=2).items()}
        for n in NAMES:
            lo[n], hi[n] = min(lo[n], p[n]), max(hi[n], p[n])
        line = "  ".join(f"{n[:10]:>10} {p[n]:4d} [{hi[n] - lo[n]:4d}]" for n in NAMES)
        print("\r" + line, end="", flush=True)
        time.sleep(0.05)
except KeyboardInterrupt:
    print("\n\nRange moved per joint (ticks): ", {n: hi[n] - lo[n] for n in NAMES})
    still = [n for n in NAMES if hi[n] - lo[n] < 200]
    print("Joints that barely moved:", still or "none - ready to calibrate")
finally:
    bus.disconnect(disable_torque=False)
