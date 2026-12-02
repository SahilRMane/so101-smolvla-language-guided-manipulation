"""Check that all 6 servos of an SO-101 arm answer reliably.

Usage (inside the lerobot env):
    unset PYTHONPATH
    python scripts/check_arm.py                # default /dev/ttyACM0
    python scripts/check_arm.py /dev/ttyACM1

Steps:
  1. ping every servo 20x and print how often it answered
  2. LeRobot handshake (same check lerobot-calibrate / lerobot-record do)
  3. read joint positions 50x and print the read success rate
"""

import sys
import time
import warnings

warnings.filterwarnings("ignore", category=DeprecationWarning)

from lerobot.motors import Motor, MotorNormMode
from lerobot.motors.feetech import FeetechMotorsBus

PORT = sys.argv[1] if len(sys.argv) > 1 else "/dev/ttyACM0"
NAMES = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
motors = {n: Motor(i + 1, "sts3215", MotorNormMode.RANGE_M100_100) for i, n in enumerate(NAMES)}

bus = FeetechMotorsBus(PORT, motors)
print(f"Port: {PORT}")

# 1) raw ping test (no handshake)
bus.connect(handshake=False)
N = 20
print(f"\n[1] Ping test ({N} tries per servo)")
all_ok = True
for name, m in motors.items():
    ok = sum(bus.ping(m.id) is not None for _ in range(N))
    flag = "OK " if ok == N else ("FLAKY" if ok else "DEAD ")
    all_ok &= ok == N
    print(f"  {flag} id {m.id} {name:<14} {ok}/{N}")
bus.disconnect(disable_torque=False)

# 2) LeRobot handshake
print("\n[2] LeRobot handshake")
try:
    bus.connect(handshake=True)
    print("  OK  handshake passed: all 6 servos found with the right model")
except Exception as e:
    print(f"  FAIL handshake: {e}")
    bus.connect(handshake=False)

# 3) position read test
R = 50
good = 0
last = None
for _ in range(R):
    try:
        last = bus.sync_read("Present_Position", normalize=False, num_retry=1)
        good += 1
    except Exception:
        pass
    time.sleep(0.02)
print(f"\n[3] Position reads: {good}/{R} succeeded")
if last:
    print("  last raw positions:", {k: int(v) for k, v in last.items()})
bus.disconnect(disable_torque=False)

print("\nRESULT:", "ARM OK - go calibrate" if all_ok and good == R else
      "PROBLEM - check servo power supply (right voltage, switched on) and the 3-pin cables of FLAKY/DEAD servos")
