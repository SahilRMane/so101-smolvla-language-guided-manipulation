#!/usr/bin/env bash
# Record teleop episodes for ONE task into the shared dataset. The task sentence is
# saved with every episode of the run (this is the only annotation the policy needs).
#
# Usage:  ./scripts/record.sh <object> <from> <to> [N]
#           object: orange | black | gland
#           from:   table | A | B        (table = anywhere outside the zones)
#           to:     A | B
#         ./scripts/record.sh orange A B 10      -> "pick the orange box from zone A and place it in zone B"
#         ./scripts/record.sh black table A 10   -> "pick the black box and place it in zone A"
#         ./scripts/record.sh orange 10          (short form = from zone A to zone B, the task set of 15:00)
#
# One run = one task. Start a new run to change the task. The first run creates the
# dataset, later runs append to it. Keys: RIGHT = end episode, LEFT = re-record, ESC = stop.
set -euo pipefail
source "$(dirname "$0")/config.sh"

case "${1:?object: orange | black | gland}" in
  orange) NAME="the orange box"; DEF_TO=A ;;
  black)  NAME="the black box";  DEF_TO=A ;;
  gland)  NAME="the cable gland"; DEF_TO=B ;;
  *) echo "unknown object '$1' (orange | black | gland)"; exit 1 ;;
esac

if [[ "${2:-}" =~ ^[0-9]*$ ]]; then        # short form: object [N] = from zone A to zone B
  FROM=A; TO=B; N=${2:-10}
else
  FROM=$2; TO=${3:?to: A | B}; N=${4:-10}
fi
TO=${TO^^}; [[ "$FROM" != table ]] && FROM=${FROM^^}
[[ "$TO" =~ ^[AB]$ ]] || { echo "to must be A or B"; exit 1; }
[[ "$FROM" =~ ^(table|A|B)$ ]] || { echo "from must be table, A or B"; exit 1; }
[[ "$FROM" != "$TO" ]] || { echo "from and to are the same zone"; exit 1; }
[[ "$N" =~ ^[0-9]+$ ]] || { echo "N must be a number"; exit 1; }

if [ "$FROM" = table ]; then
  TASK="pick $NAME and place it in zone $TO"
else
  TASK="pick $NAME from zone $FROM and place it in zone $TO"
fi

ROOT="$HF_LEROBOT_HOME/$DATASET"
RESUME=false
if [ -d "$ROOT" ]; then
  if ls "$ROOT"/data/*/*.parquet >/dev/null 2>&1; then
    RESUME=true
  elif [ -z "${DRY_RUN:-}" ]; then      # left over from a run that saved no episode
    echo ">>> Removing empty dataset folder $ROOT"; rm -r "$ROOT"
  fi
fi

HAVE=$(python3 -c "import json;print(json.load(open('$ROOT/meta/info.json'))['total_episodes'])" 2>/dev/null || echo 0)
export KIT_SKIP_START_S=${SKIP_START_S:-0} KIT_SKIP_PROB=${SKIP_PROB:-0}
[ "$KIT_SKIP_PROB" = 0 ] && KIT_SKIP_START_S=0
[ "$KIT_SKIP_START_S" != 0 ] && echo ">>> Mixed mode: about $(python3 -c "print(round($KIT_SKIP_PROB*100))")% of the episodes are saved without their first $KIT_SKIP_START_S s, the rest in full"
echo ">>> Task: \"$TASK\"   episodes: $N   resume: $RESUME   (dataset has $HAVE)"
[ -n "${DRY_RUN:-}" ] && exit 0
lerobot-record \
  --robot.type=so101_follower --robot.port="$FOLLOWER_PORT" --robot.id="$FOLLOWER_ID" \
  --robot.cameras="$CAMERAS" \
  --teleop.type=so101_leader --teleop.port="$LEADER_PORT" --teleop.id="$LEADER_ID" \
  --display_data=true \
  --dataset.repo_id="$DATASET" \
  --dataset.root="$ROOT" \
  --dataset.single_task="$TASK" \
  --dataset.num_episodes="$N" \
  --dataset.episode_time_s=30 \
  --dataset.reset_time_s=25 \
  --dataset.fps=30 \
  --dataset.push_to_hub=false \
  --dataset.no_stamp=true \
  --resume="$RESUME"
