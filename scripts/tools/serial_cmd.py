import sys
import time

import serial

PORT = "COM64"
BAUD = 115200


def run(cmd, wait=1.2, port=PORT):
    ser = serial.Serial(port, BAUD, timeout=0.2)
    time.sleep(0.2)
    ser.reset_input_buffer()
    ser.write(b"\r\n")
    time.sleep(0.3)
    ser.reset_input_buffer()
    ser.write(cmd.encode() + b"\r\n")
    deadline = time.time() + wait
    buf = b""
    while time.time() < deadline:
        buf += ser.read(4096)
        time.sleep(0.05)
    ser.close()
    return buf.decode("utf-8", "replace")


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    wait = float(sys.argv[2]) if len(sys.argv) > 2 else 1.2
    sys.stdout.write(run(cmd, wait))
