#!/usr/bin/env bash
# Runs ON THE CLOUD GPU instance (not on the laptop).
#   bash cloud_train.sh setup     # install Miniforge + LeRobot 0.7.0 (same as the laptop)
#   bash cloud_train.sh train     # fine-tune SmolVLA on ~/kit/data/local/so101_pick_three
# Env: STEPS (default 3000), BATCH (default 64), WORKERS (default 14)
# 3000 steps x 64 = 192k samples = twice the laptop plan (12000 x 8).
set -euo pipefail
KIT=$HOME/kit
case "${1:?setup | train}" in
setup)
  if [ ! -d "$HOME/miniforge3" ]; then
    curl -fsSLo /tmp/miniforge.sh https://github.com/conda-forge/miniforge/releases/latest/download/Miniforge3-Linux-x86_64.sh
    bash /tmp/miniforge.sh -b -p "$HOME/miniforge3"
  fi
  source "$HOME/miniforge3/etc/profile.d/conda.sh"
  conda env list | grep -q "^lerobot " || conda create -y -n lerobot python=3.12
  conda activate lerobot
  conda install -y -c conda-forge "ffmpeg>=7"
  pip install "lerobot[smolvla,dataset,core-scripts]==0.7.0"
  python -c "import lerobot, torch; print('SETUP OK lerobot', lerobot.__version__, 'cuda', torch.cuda.is_available(), torch.cuda.get_device_name(0))"
  ;;
train)
  source "$HOME/miniforge3/etc/profile.d/conda.sh"; conda activate lerobot
  unset PYTHONPATH; export HF_LEROBOT_HOME=$KIT/data
  cd "$KIT"; mkdir -p logs
  OUT=outputs/smolvla_pick3_cloud
  rm -rf "$OUT"
  lerobot-train \
    --policy.path=lerobot/smolvla_base \
    --dataset.repo_id=local/so101_pick_three \
    --dataset.root="$KIT/data/local/so101_pick_three" \
    --rename_map='{"observation.images.top": "observation.images.camera1", "observation.images.wrist": "observation.images.camera2"}' \
    --batch_size="${BATCH:-64}" --steps="${STEPS:-3000}" \
    --save_freq="${SAVE_FREQ:-1000}" --log_freq=50 --num_workers="${WORKERS:-14}" \
    --output_dir="$OUT" --job_name=smolvla_pick3_cloud \
    --policy.device=cuda --policy.push_to_hub=false \
    > logs/train_cloud.log 2>&1
  echo "TRAIN EXIT $?" >> logs/train_cloud.log
  ;;
esac
