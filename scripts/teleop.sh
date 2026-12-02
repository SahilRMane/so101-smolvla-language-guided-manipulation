#!/usr/bin/env bash
# Teleop test: move the leader, the follower copies it.
# Usage:  ./scripts/teleop.sh            # no cameras
#         ./scripts/teleop.sh cams       # with top + wrist camera view (rerun window)
# Before starting: hold the leader in roughly the same pose as the follower,
# otherwise the follower jumps. Ctrl+C stops (follower torque goes off - hold it).
# MAX_STEP limits how far the follower may move per step (safety), default 10.
set -euo pipefail
source "$(dirname "$0")/config.sh"

EXTRA=()
if [ "${1:-}" = "cams" ]; then
  EXTRA=(--robot.cameras="$CAMERAS" --display_data=true)
fi

lerobot-teleoperate \
  --robot.type=so101_follower --robot.port="$FOLLOWER_PORT" --robot.id="$FOLLOWER_ID" \
  --robot.max_relative_target="${MAX_STEP:-10}" \
  --teleop.type=so101_leader --teleop.port="$LEADER_PORT" --teleop.id="$LEADER_ID" \
  "${EXTRA[@]}"
