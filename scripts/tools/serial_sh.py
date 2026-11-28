"""Minimal serial console driver for the A23 tablet (COM64).

The shell line-editor echoes everything back, so the marker lines used to
frame the output show up twice in the raw stream.  stty -echo is therefore
turned on once the console is open and the reader waits for the *closing*
marker only.
"""
import os
import re
import sys
import time

import serial

PORT = "COM64"
BAUD = 115200
USER = "root"
PASSWORD = os.environ.get("A23_PASS", "")


def _drain(ser, timeout=1.0):
    buf = b""
    end = time.time() + timeout
    while time.time() < end:
        chunk = ser.read(4096)
        if chunk:
            buf += chunk
            end = time.time() + 0.3
        else:
            time.sleep(0.05)
    return buf.decode("utf-8", "replace")


def open_console():
    ser = serial.Serial(PORT, BAUD, timeout=0.2)
    time.sleep(0.3)
    ser.write(b"\x03")
    time.sleep(0.2)
    ser.write(b"q")
    time.sleep(0.2)
    ser.write(b"q\x03\r\n")
    time.sleep(0.6)
    out = _drain(ser, 1.2)
    if re.search(r"login:\s*$", out):
        ser.write(USER.encode() + b"\r\n")
        time.sleep(0.8)
        out2 = _drain(ser, 1.5)
        if "assword" in out2:
            ser.write(PASSWORD.encode() + b"\r\n")
            time.sleep(1.5)
            out2 += _drain(ser, 1.8)
        out += out2
    ser.write(b"export PAGER=cat SYSTEMD_PAGER=cat GIT_PAGER=cat TERM=dumb; "
              b"unset LESS; stty -echo\r\n")
    time.sleep(0.5)
    _drain(ser, 0.9)
    return ser, out


def run(ser, cmd, timeout=6.0):
    tag = str(int(time.time() * 1000) % 100000)
    end_marker = "__E%s__" % tag
    ser.write(("echo __B%s__; %s; echo %s\r\n" % (tag, cmd, end_marker)).encode())
    buf = b""
    end = time.time() + timeout
    # The shell echoes the whole command line back, so the closing marker also
    # appears in the echo.  Only the marker printed on its own line marks the
    # end of the output.
    needle = b"\r\n" + end_marker.encode()
    while time.time() < end:
        chunk = ser.read(4096)
        if chunk:
            buf += chunk
            if needle in buf:
                time.sleep(0.2)
                buf += ser.read(4096)
                break
            end = time.time() + 0.5
        else:
            time.sleep(0.05)
    text = buf.decode("utf-8", "replace").replace("\r\n", "\n")
    text = re.sub(r"__B%s__\n?" % tag, "", text)
    text = text.replace(end_marker, "")
    return text.strip("\n")


def main():
    ser, banner = open_console()
    probe = run(ser, "echo SERIAL_READY", 5.0)
    if "SERIAL_READY" not in probe:
        sys.stdout.write("LOGIN-FAILED\n## banner\n%s\n## probe\n%s\n" % (banner, probe))
        ser.close()
        return 1
    mode = sys.argv[1] if len(sys.argv) > 1 else "cmd"
    if mode == "cmd":
        cmd = sys.argv[2] if len(sys.argv) > 2 else "id"
        tmo = float(sys.argv[3]) if len(sys.argv) > 3 else 8.0
        sys.stdout.write(run(ser, cmd, tmo) + "\n")
    elif mode == "script":
        for line in sys.stdin.read().splitlines():
            if not line.strip():
                continue
            sys.stdout.write("### %s\n" % line)
            sys.stdout.write(run(ser, line) + "\n")
    ser.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
