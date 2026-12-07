#!/bin/bash
# Start the brain's voice service (semubot_brain tts_server, Pocket TTS) on 127.0.0.1:8002.
# Voices: SEMUBOT_TTS_VOICES in semubot.env, default ~/.local/share/semubot/voices, one <speaker>.wav
# per speaker. Model config: SEMUBOT_TTS_CONFIG, default the Estonian model on Hugging Face.
exec "$(dirname "$(readlink -f "$0")")/run.sh" bash -c 'exec ros2 run semubot_brain tts_server --config "${SEMUBOT_TTS_CONFIG:-hf://cbentes/pocket-tts-estonian/estonian.yaml}" --voices "${SEMUBOT_TTS_VOICES:-$HOME/.local/share/semubot/voices}" --port 8002'
