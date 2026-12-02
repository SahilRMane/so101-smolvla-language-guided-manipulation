# Shared settings for all scripts. Edit ports after running `lerobot-find-port`.
unset PYTHONPATH   # ROS (lyrical, py3.14) paths in ~/.bashrc break the py3.12 lerobot env
FOLLOWER_PORT=/dev/serial/by-id/usb-1a86_USB_Single_Serial_5B90149612-if00   # follower = claw arm with wrist camera (verified 12:57)
LEADER_PORT=/dev/serial/by-id/usb-1a86_USB_Single_Serial_5B91030474-if00     # leader = handle arm you move by hand (verified 12:57)
FOLLOWER_ID=team_follower       # calibration name, keep the same all day
LEADER_ID=team_leader

# Stable camera paths (do not change when re-plugging USB)
TOP_CAM=/dev/v4l/by-id/usb-UGREEN_Camera_UGREEN_Camera_SN0001-video-index0
WRIST_CAM=/dev/v4l/by-id/usb-Xitech_USB_Camera_20250606105-video-index0

CAMERAS="{ top: {type: opencv, index_or_path: ${TOP_CAM}, width: 640, height: 480, fps: 30}, wrist: {type: opencv, index_or_path: ${WRIST_CAM}, width: 640, height: 480, fps: 30} }"

DATASET=local/so101_pick_three   # one dataset for all three objects

# All LeRobot data lives inside this project folder: datasets in data/local/, calibration in data/calibration/
HF_LEROBOT_HOME="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/data"

# Decision 18:15: every new episode is saved either in full or without its first SKIP_START_S
# seconds (so it starts closer to the grasp). SKIP_PROB = share of chopped episodes (0 = never).
SKIP_START_S=1.5
SKIP_PROB=0.5
export HF_LEROBOT_HOME FOLLOWER_PORT LEADER_PORT FOLLOWER_ID LEADER_ID TOP_CAM WRIST_CAM
