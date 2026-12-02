#!/usr/bin/env bash
# Calibrate one arm. Run ONE arm at a time, never paste two commands at once
# (the second line acts as ENTER and ends the recording immediately).
#
# Usage:  ./scripts/calibrate.sh follower      # claw arm with wrist camera
#         ./scripts/calibrate.sh leader        # handle arm you move by hand
#
# Procedure (identical for both arms):
#  1. Put the arm in the SAME middle pose for both arms (the SO-101 docs pose):
#       base pointing straight forward, upper arm and forearm forming an "L"
#       (upper arm vertical, forearm horizontal), wrist straight, gripper half open.
#     -> press ENTER
#  2. "Recording positions": move EVERY joint slowly from one end stop to the other
#       shoulder_pan, shoulder_lift, elbow_flex, wrist_flex, gripper (fully open + closed).
#       Each MIN/MAX should spread by >1000 ticks (gripper a few hundred).
#     -> press ENTER
set -euo pipefail
source "$(dirname "$0")/config.sh"

case "${1:?follower | leader}" in
  follower)
    echo ">>> Calibrating FOLLOWER (claw arm with wrist camera) on $FOLLOWER_PORT"
    lerobot-calibrate --robot.type=so101_follower --robot.port="$FOLLOWER_PORT" --robot.id="$FOLLOWER_ID" ;;
  leader)
    echo ">>> Calibrating LEADER (handle arm) on $LEADER_PORT"
    lerobot-calibrate --teleop.type=so101_leader --teleop.port="$LEADER_PORT" --teleop.id="$LEADER_ID" ;;
  *) echo "use: follower | leader"; exit 1 ;;
esac
