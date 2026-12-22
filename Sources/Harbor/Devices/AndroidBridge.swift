/// The Python bridge Harbor runs beside an Android emulator. Kept here so the app writes it out
/// next to its Python environment; it needs grpcio and grpcio-tools there.
enum AndroidBridge {
    static let script = #"""
"""Harbor's bridge to an Android emulator's gRPC control service.

Arguments: port, frames file, slot size, stubs folder, folder of emulator_controller.proto.
Each frame is written into one of two slots of the frames file, and a line goes to stdout:
{"width": 720, "height": 1600, "slot": 0}. Commands come on stdin, one JSON per line:
{"touch": [x, y, pressure]} with x and y as shares of the screen, {"text": "a"} or {"key": "Enter"}.
"""
import json
import mmap
import os
import sys
import threading

import grpc

PORT, FRAMES, SLOT, STUBS, PROTOS = sys.argv[1], sys.argv[2], int(sys.argv[3]), sys.argv[4], sys.argv[5]

if not os.path.exists(os.path.join(STUBS, "emulator_controller_pb2_grpc.py")):
    import grpc_tools
    from grpc_tools import protoc
    os.makedirs(STUBS, exist_ok=True)
    include = os.path.join(os.path.dirname(grpc_tools.__file__), "_proto")
    protoc.main(["protoc", f"-I{PROTOS}", f"-I{include}", f"--python_out={STUBS}", f"--grpc_python_out={STUBS}",
                 os.path.join(PROTOS, "emulator_controller.proto")])
sys.path.insert(0, STUBS)
import emulator_controller_pb2 as pb  # noqa: E402
import emulator_controller_pb2_grpc as rpc  # noqa: E402
from google.protobuf import empty_pb2  # noqa: E402

channel = grpc.insecure_channel(f"localhost:{PORT}", options=[("grpc.max_receive_message_length", 64 << 20)])
grpc.channel_ready_future(channel).result(timeout=300)
stub = rpc.EmulatorControllerStub(channel)

# The screen's own size, for touches, which the emulator takes in its pixels.
config = {entry.key: entry.value for entry in stub.getStatus(empty_pb2.Empty()).hardwareConfig.entry}
WIDTH, HEIGHT = int(config.get("hw.lcd.width", "1080")), int(config.get("hw.lcd.height", "2400"))
# Frames come at two thirds of that: sharp in a pane, and a third of the bytes.
SHOWN = (WIDTH * 2 // 3, HEIGHT * 2 // 3)

with open(FRAMES, "r+b") as f:
    shared = mmap.mmap(f.fileno(), SLOT * 2)


def frames():
    # Pictures come in the reply itself: the emulator's own shared-memory transport crashes it on macOS.
    request = pb.ImageFormat(format=pb.ImageFormat.RGBA8888, width=SHOWN[0], height=SHOWN[1])
    slot = 0
    while True:
        try:
            for image in stub.streamScreenshot(request):
                data = image.image
                if len(data) > SLOT or not data:
                    continue
                shared[slot * SLOT: slot * SLOT + len(data)] = data
                print(json.dumps({"width": image.format.width, "height": image.format.height, "slot": slot}), flush=True)
                slot = 1 - slot
        except grpc.RpcError:
            grpc.channel_ready_future(channel).result(timeout=300)


threading.Thread(target=frames, daemon=True).start()

for line in sys.stdin:
    try:
        command = json.loads(line)
        if "touch" in command:
            x, y, pressure = command["touch"]
            touch = pb.Touch(x=int(x * WIDTH), y=int(y * HEIGHT), identifier=0, pressure=int(pressure))
            stub.sendTouch(pb.TouchEvent(touches=[touch]))
        elif "text" in command:
            stub.sendKey(pb.KeyboardEvent(eventType=pb.KeyboardEvent.keypress, text=command["text"]))
        elif "key" in command:
            stub.sendKey(pb.KeyboardEvent(eventType=pb.KeyboardEvent.keypress, key=command["key"]))
    except (grpc.RpcError, ValueError):
        pass
"""#
}
