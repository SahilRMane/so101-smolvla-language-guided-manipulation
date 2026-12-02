# Policy trials (model 2 = SmolVLA, 93 episodes, 5000 steps on H200)

| Time | Object | Result | Evidence | Note |
|---|---|---|---|---|
| 18:52 | orange box | 3 of 3 picks (reported by the team) | `rollout_orange_1852.mp4` | one 34 s run, box put back in zone A after each place; `INFER=sync` |
| 18:49 | cable gland | not confirmed | `rollout_gland_1849.mp4` | arm reaches the gland several times; gland not seen in zone B in the stills |
| 18:48 | black box | no video | - | run stopped before it was saved |
| 18:47 | orange box | partial video | `rollout_orange_1847.mp4` | run stopped while saving |

Model 1 (44 episodes, 3000 steps), 17:26: reached the objects, shook, missed the grasps.
Changes between model 1 and 2: +49 episodes (one home pose, 34 with the first 1.5 s cut), step limit 10 -> 25 deg.
