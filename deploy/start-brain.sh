#!/bin/bash
# Start the brain with the robot profile as its parameter file, and the place overlay after it when there is one.
exec "$(dirname "$(readlink -f "$0")")/run.sh" bash -c 'exec ros2 run semubot_brain llm_controller --ros-args --params-file "$SEMUBOT_PROFILE_FILE" ${SEMUBOT_PLACE_FILE:+--params-file "$SEMUBOT_PLACE_FILE"}'
