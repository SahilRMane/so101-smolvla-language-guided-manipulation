"""Give ONE servo its correct id (and the default 1 Mbps baud rate).

The servo must be the ONLY one connected to the controller board:
unplug the 3-pin cable from the board to the arm, and plug a single servo
directly into the board instead (any cable).

Usage (inside the lerobot env, `unset PYTHONPATH` first):
    python scripts/fix_servo_id.py 5          # make the connected servo wrist_roll (id 5)
    python scripts/fix_servo_id.py 6 /dev/ttyACM0

ids: 1 shoulder_pan, 2 shoulder_lift, 3 elbow_flex, 4 wrist_flex, 5 wrist_roll, 6 gripper
"""

import sys
import warnings

warnings.filterwarnings("ignore", category=DeprecationWarning)

from lerobot.motors import Motor, MotorNormMode
from lerobot.motors.feetech import FeetechMotorsBus

NAMES = ["shoulder_pan", "shoulder_lift", "elbow_flex", "wrist_flex", "wrist_roll", "gripper"]
target = int(sys.argv[1])
port = sys.argv[2] if len(sys.argv) > 2 else "/dev/ttyACM0"
name = NAMES[target - 1]

input(f"Only the servo for '{name}' (-> id {target}) is connected to {port}? Press Enter...")
bus = FeetechMotorsBus(port, {name: Motor(target, "sts3215", MotorNormMode.RANGE_M100_100)})
bus.setup_motor(name)  # searches all ids/baud rates, then writes the new id
print(f"Done: servo now has id {target}. Ping:", bus.ping(name, num_retry=3))
bus.disconnect(disable_torque=False)
