"""Harbor's speech-to-text helper. Runs on this Mac only.

Reads one JSON request per line on stdin: {"id": 1, "path": "/tmp/a.wav"}.
Writes one JSON answer per line on stdout: {"id": 1, "text": "...", "ms": 412}.
"""
import json
import sys
import time

from mlx_audio.stt.utils import load_model

MODEL = "mlx-community/Qwen3-ASR-1.7B-8bit"

model = load_model(MODEL)
print(json.dumps({"ready": True}), flush=True)

for line in sys.stdin:
    request = json.loads(line)
    started = time.time()
    try:
        text = model.generate(request["path"], language="Korean").text.strip()
        answer = {"id": request["id"], "text": text, "ms": round((time.time() - started) * 1000)}
    except Exception as error:
        answer = {"id": request["id"], "error": str(error)}
    print(json.dumps(answer, ensure_ascii=False), flush=True)
