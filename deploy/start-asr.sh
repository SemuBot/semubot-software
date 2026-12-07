#!/bin/bash
# Start the brain's speech recognition service (semubot_brain asr_server) on 127.0.0.1:8081.
# Model files: SEMUBOT_ASR_MODEL_DIR in semubot.env, default ~/.local/share/semubot/zipformer-et
# (encoder/decoder/joiner .int8.onnx and tokens.txt from TalTechNLP/streaming-zipformer.et-en).
exec "$(dirname "$(readlink -f "$0")")/run.sh" bash -c 'exec ros2 run semubot_brain asr_server --model-dir "${SEMUBOT_ASR_MODEL_DIR:-$HOME/.local/share/semubot/zipformer-et}" --int8 --threads "${SEMUBOT_ASR_THREADS:-4}" --port 8081'
