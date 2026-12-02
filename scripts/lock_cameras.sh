#!/usr/bin/env bash
# Camera exposure and white balance.
#   ./scripts/lock_cameras.sh          -> AUTO (decision 15:20: daylight fades and the demo is at
#                                         night, so the cameras must adapt; fixed values got dark)
#   ./scripts/lock_cameras.sh lock     -> fixed values (TOP_EXP TOP_WB WRIST_EXP WRIST_WB)
# Use the SAME mode for recording and for running the policy. Settings reset on re-plug.
source "$(dirname "$0")/config.sh"
show() { echo "== $1"; v4l2-ctl -d "$1" --get-ctrl=auto_exposure,exposure_time_absolute,white_balance_automatic; }
if [ "${1:-auto}" = lock ]; then
  lock() { v4l2-ctl -d "$1" -c auto_exposure=1 -c exposure_dynamic_framerate=0; v4l2-ctl -d "$1" -c exposure_time_absolute="$2"
           v4l2-ctl -d "$1" -c white_balance_automatic=0; v4l2-ctl -d "$1" -c white_balance_temperature="$3"; show "$1"; }
  lock "$TOP_CAM" "${TOP_EXP:-60}" "${TOP_WB:-4000}"; lock "$WRIST_CAM" "${WRIST_EXP:-100}" "${WRIST_WB:-4400}"
else
  for D in "$TOP_CAM" "$WRIST_CAM"; do
    v4l2-ctl -d "$D" -c white_balance_automatic=1 -c auto_exposure=3 -c exposure_dynamic_framerate=0; show "$D"
  done
fi
