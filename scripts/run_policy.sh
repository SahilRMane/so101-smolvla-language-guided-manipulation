#!/usr/bin/env bash
# Run a trained policy on the follower arm (no leader needed).
# Usage:  ./scripts/run_policy.sh <orange|black|gland> [seconds]
#         CKPT=outputs/<run>/checkpoints/last/pretrained_model ./scripts/run_policy.sh black 30
# Ctrl+C stops (follower torque goes off: be ready to hold the arm).
# INFER=rtc (default): real-time chunking, plans in the background and blends chunks -> no
#   stall and no jump every time a new chunk starts. INFER=sync = the first, jerky mode.
# MAX_STEP: limit of how far a target may be ahead of the arm (deg). Recording had no limit
#   and the leader was up to 30-48 deg ahead (gripper squeeze, fast moves), so 10 was too tight.
# Same camera mode as in recording (auto) and same camera rename as in training.
set -euo pipefail
source "$(dirname "$0")/config.sh"; cd "$(dirname "$0")/.."
# Default model: version 2 (93 episodes) if it is unpacked, else version 1 (44 episodes).
DEFAULT=outputs/smolvla_pick3_cloud/pretrained_model
[ -f outputs/smolvla_pick3_v2/pretrained_model/model.safetensors ] && DEFAULT=outputs/smolvla_pick3_v2/pretrained_model
CKPT=${CKPT:-$DEFAULT}
case "${1:?object: orange | black | gland}" in
  orange) NAME="the orange box" ;; black) NAME="the black box" ;; gland) NAME="the cable gland" ;;
  *) echo "unknown object"; exit 1 ;;
esac
TASK="pick $NAME from zone A and place it in zone B"
[ -f "$CKPT/model.safetensors" ] || { echo "no model in $CKPT"; exit 1; }
INFER=${INFER:-rtc}
EXTRA=(--inference.type="$INFER")
[ "$INFER" = rtc ] && EXTRA+=(--inference.rtc.execution_horizon="${HORIZON:-10}")
# REC=1 also saves this run (both camera videos + joints) as its own small dataset in data/local/.
STRAT=(--strategy.type=base)
if [ -n "${REC:-}" ]; then
  RUN=rollout_so101_${1}_$(date +%H%M%S)
  STRAT=(--strategy.type=episodic --dataset.repo_id="local/$RUN" --dataset.root="$HF_LEROBOT_HOME/local/$RUN"
         --dataset.single_task="$TASK" --dataset.num_episodes=1 --dataset.episode_time_s="${2:-30}"
         --dataset.reset_time_s=1 --dataset.fps=30 --dataset.push_to_hub=false --dataset.no_stamp=true)
  echo ">>> Recording this run to data/local/$RUN"
fi
echo ">>> Policy: $CKPT"; echo ">>> Task:   \"$TASK\"   for ${2:-30} s   inference: $INFER"
pkill -f "rerun --port=9876" 2>/dev/null && sleep 1   # close an old camera viewer first
lerobot-rollout \
  "${STRAT[@]}" "${EXTRA[@]}" \
  --policy.path="$CKPT" \
  --robot.type=so101_follower --robot.port="$FOLLOWER_PORT" --robot.id="$FOLLOWER_ID" \
  --robot.cameras="$CAMERAS" \
  --robot.max_relative_target="${MAX_STEP:-25}" \
  --rename_map='{"observation.images.top": "observation.images.camera1", "observation.images.wrist": "observation.images.camera2"}' \
  --task="$TASK" --duration="${2:-30}" --fps=30 --device=cuda --display_data=true
