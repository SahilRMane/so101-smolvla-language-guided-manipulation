#!/usr/bin/env bash
# Interactive recording, task by task. Task set (15:00): every object from zone A to zone B.
# Type e.g. "orange 5" at the prompt. Long form "orange table A 5" still works.
cd "$(dirname "$0")/.."; source scripts/config.sh
while true; do
  echo; echo "Dataset: $HF_LEROBOT_HOME/$DATASET"
  echo "Next batch as: <orange|black|gland> [N]   = from zone A to zone B   (q = quit, lock = lock cameras)"
  read -r -p "> " LINE || break
  case "$LINE" in q|quit) break ;; lock) ./scripts/lock_cameras.sh; continue ;; "") continue ;; esac
  DRY_RUN=1 ./scripts/record.sh $LINE || continue
  read -r -p "Hold the LEADER in the follower's pose. ENTER = start, n = cancel: " OK
  [ "$OK" = n ] && continue
  mkdir -p logs
  pkill -f "rerun --port=9876" 2>/dev/null && sleep 1   # old viewer (e.g. from run_policy.sh) would swallow the new camera view
  # ">(tee)" and not "| tee": the camera viewer keeps the output open after the recording ends,
  # and a pipe would make this loop wait for it (the "stuck after the batch" problem of 15:16).
  ./scripts/record.sh $LINE > >(tee -a "logs/record_$(date +%H%M%S).log") 2>&1 \
    || echo "!!! recording ended with an error (see above)"
  pkill -f "rerun --port=9876" 2>/dev/null   # close the leftover camera viewer of this batch
  sleep 1; echo; echo "=== Batch finished and saved. Episodes in dataset: $(python3 -c "import json;print(json.load(open('$HF_LEROBOT_HOME/$DATASET/meta/info.json'))['total_episodes'])" 2>/dev/null || echo 0) ==="
done
