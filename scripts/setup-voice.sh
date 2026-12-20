#!/bin/zsh
# Installs the local speech model Harbor uses for dictation (Qwen3-ASR 1.7B through MLX). Run once.
set -euo pipefail
dir="$HOME/Library/Application Support/Harbor/voice"
mkdir -p "$dir"
# The arm64 Python from Homebrew: MLX has no Intel build.
uv venv -q --allow-existing -p /opt/homebrew/bin/python3 "$dir/.venv"
uv pip install -q -p "$dir/.venv" "mlx-audio==0.6.12"
"$dir/.venv/bin/python" -I -c 'from mlx_audio.stt.utils import load_model; load_model("mlx-community/Qwen3-ASR-1.7B-8bit")'
echo "Voice model ready in $dir"
