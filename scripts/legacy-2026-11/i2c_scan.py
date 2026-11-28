#!/usr/bin/env python3
import fcntl, os

I2C_SMBUS = 0x0720
I2C_SMBUS_WRITE = 0
I2C_SMBUS_QUICK = 0

class I2CSmbusData:
    pass

import struct

def i2c_probe(bus, addr):
    fd = os.open("/dev/i2c-%d" % bus, os.O_RDWR)
    try:
        # i2c_smbus_ioctl_data { read_write, command, size, data }
        # data union: use byte (u8) at offset
        args = struct.pack("BBB", I2C_SMBUS_WRITE, 0, I2C_SMBUS_QUICK) + b"\x00"*8
        data = bytearray(12)
        data[0:3] = args[0:3]
        result = fcntl.ioctl(fd, I2C_SMBUS, bytes(data), data)
        return True
    except OSError:
        return False
    finally:
        os.close(fd)

for bus in [0, 1]:
    if not os.path.exists("/dev/i2c-%d" % bus):
        continue
    print("=== i2c-%d ===" % bus)
    found = []
    for addr in range(0x03, 0x78):
        if i2c_probe(bus, addr):
            found.append("0x%02x" % addr)
    print("  devices:", " ".join(found) if found else "(none)")
