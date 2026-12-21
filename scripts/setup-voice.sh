#!/bin/zsh
# Installs the Python that runs Harbor's speech models through MLX, and the default model, Qwen3-ASR 1.7B. Run once.
set -euo pipefail
dir="$HOME/Library/Application Support/Harbor/voice"
mkdir -p "$dir"
# The arm64 Python from Homebrew: MLX has no Intel build.
uv venv -q --allow-existing -p /opt/homebrew/bin/python3 "$dir/.venv"
uv pip install -q -p "$dir/.venv" "mlx-audio==0.6.12"
# The default model. Others are downloaded from Settings, into the same folder.
HF_HUB_CACHE="$dir/models" "$dir/.venv/bin/python" -I -c 'from huggingface_hub import snapshot_download; snapshot_download("mlx-community/Qwen3-ASR-1.7B-8bit")'
echo "Voice model ready in $dir"
