#!/bin/bash
# Start the brain with the robot profile as its parameter file.
exec "$(dirname "$(readlink -f "$0")")/run.sh" bash -c 'exec ros2 run semubot_brain llm_controller --ros-args --params-file "$SEMUBOT_PROFILE_FILE"'
