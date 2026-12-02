#!/usr/bin/env bash
# Fine-tune SmolVLA on the recorded dataset (plan A).
#
# Usage:  ./scripts/train.sh                 # 12000 steps, batch size 8
#         STEPS=8000 BATCH=8 ./scripts/train.sh
#         ./scripts/train.sh resume outputs/smolvla_pick3_1620    # continue a stopped run
#
# No own dataloader is needed: lerobot-train reads the LeRobot dataset itself
# (random frames, 2 camera images + 6 joint values + task sentence -> next 50 actions).
#
# The base model names its cameras camera1/2/3; our dataset has `top` and `wrist`,
# so RENAME maps them. Use the SAME mapping when the policy runs on the robot.
set -euo pipefail
source "$(dirname "$0")/config.sh"
cd "$(dirname "$0")/.."

RENAME='{"observation.images.top": "observation.images.camera1", "observation.images.wrist": "observation.images.camera2"}'
mkdir -p logs

if [ "${1:-}" = resume ]; then
  OUT=${2:?output dir of the run to continue}
  echo ">>> Resuming $OUT"
  lerobot-train --config_path="$OUT/checkpoints/last/pretrained_model/train_config.json" --resume=true \
    2>&1 | tee -a "logs/train_$(basename "$OUT").log"
  exit "${PIPESTATUS[0]}"
fi

OUT=outputs/smolvla_pick3_$(date +%H%M)
echo ">>> Training on $HF_LEROBOT_HOME/$DATASET  ->  $OUT   steps=${STEPS:-12000} batch=${BATCH:-8}"
lerobot-train \
  --policy.path=lerobot/smolvla_base \
  --dataset.repo_id="$DATASET" \
  --dataset.root="$HF_LEROBOT_HOME/$DATASET" \
  --rename_map="$RENAME" \
  --batch_size="${BATCH:-8}" \
  --steps="${STEPS:-12000}" \
  --save_freq="${SAVE_FREQ:-2000}" \
  --log_freq=100 \
  --num_workers="${WORKERS:-4}" \
  --output_dir="$OUT" \
  --job_name="$(basename "$OUT")" \
  --policy.device=cuda \
  --policy.push_to_hub=false \
  2>&1 | tee "logs/train_$(basename "$OUT").log"
exit "${PIPESTATUS[0]}"
