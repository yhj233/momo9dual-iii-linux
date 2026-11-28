#!/usr/bin/env python3
"""Read the BMA222E accelerometer and publish the screen orientation.

Two data paths, IIO first:

1. IIO (preferred).  bmc150_accel is built into the 6.1 kernel but the board
   DTB has no node for the chip, so this script instantiates the i2c client
   itself through /sys/bus/i2c/devices/i2c-1/new_device.  Values are already
   in m/s^2 (raw * in_accel_scale).

2. Raw i2c fallback, used when the driver is absent.  Data registers 0x02..0x07
   hold three 12-bit left aligned signed values at +-2g (1024 LSB/g); verified
   on the device: flat on the desk Z = 0xC101 >> 4 = -1008 -> -0.98 g.

The shell cannot use QtSensors here (qtmir creates its own QOrientationSensor
and the QML instance then never receives a reading), so the orientation is
published through QtQuick.LocalStorage -- the same SQLite channel the Wi-Fi
password dialog uses.  OrientedShell.qml polls it every 200 ms and drives
physicalOrientation from it.

Postures are mapped pairwise: the two postures of one physical orientation
differ by 180 degrees, and mixing the families (one landscape, one portrait)
leaves the shell rotated by 90 degrees, which looks like "only 270 works".
"""

import glob
import json
import os
import sqlite3
import sys
import time

I2C_BUS = 1
I2C_ADDR = 0x19
OUT = '/run/a23/accel'
CONF = '/etc/a23-orient.json'
G = 9.80665
LSB_PER_G = 1024.0
PERIOD = 0.1
IIO_NAME = 'bmc150_accel'

# Posture -> Qt.ScreenOrientation bit value.
#   x axis is the portrait axis of this panel, y axis the landscape one.
DEFAULT_MAP = {
    'flat': 1,   # lying on the desk, panel is landscape
    'x+': 2,     # standing, port towards the user (confirmed upright)
    'x-': 8,     # standing, port away from the user
    'y+': 2,     # held landscape (this pair is what actually worked)
    'y-': 1,     # held landscape, other way up
}

FLAT_ENTER = 8.2     # |z| above this: really lying on the desk (~33 deg off flat)
FLAT_LEAVE = 7.2     # |z| below this: definitely back up in the hand
RATIO = 1.7          # dominant axis must beat the other by this much (~30 deg)
DEBOUNCE = 8         # samples (100 ms each) a candidate must survive


def log(msg):
    sys.stderr.write('a23-accel: %s\n' % msg)
    sys.stderr.flush()


def find_iio():
    for d in glob.glob('/sys/bus/iio/devices/iio:device*'):
        try:
            with open(os.path.join(d, 'name')) as fh:
                if fh.read().strip() == IIO_NAME:
                    return d
        except OSError:
            pass
    return None


def ensure_iio():
    dev = find_iio()
    if dev:
        return dev
    # the i2c adapter can still be probing when systemd starts us at boot
    for _ in range(200):
        if os.path.exists('/sys/bus/i2c/devices/i2c-%d' % I2C_BUS):
            break
        time.sleep(0.1)
    node = '/sys/bus/i2c/devices/i2c-%d/new_device' % I2C_BUS
    try:
        with open(node, 'w') as fh:
            fh.write('%s 0x%02x\n' % (IIO_NAME, I2C_ADDR))
    except OSError as exc:
        # EEXIST / EIO on repeat calls is harmless
        log('new_device: %s' % exc)
    for _ in range(50):
        dev = find_iio()
        if dev:
            return dev
        time.sleep(0.1)
    return None


def read_iio(dev):
    def rd(name):
        with open(os.path.join(dev, name)) as fh:
            return float(fh.read())
    scale = rd('in_accel_scale')
    return (rd('in_accel_x_raw') * scale,
            rd('in_accel_y_raw') * scale,
            rd('in_accel_z_raw') * scale)


def open_i2c():
    try:
        import fcntl
        fd = os.open('/dev/i2c-%d' % I2C_BUS, os.O_RDWR)
        fcntl.ioctl(fd, 0x0703, I2C_ADDR)  # I2C_SLAVE
        for reg, val in ((0x0F, 0x03), (0x10, 0x08), (0x11, 0x00)):
            os.write(fd, bytes([reg, val]))
        return fd
    except OSError as exc:
        log('i2c open failed: %s' % exc)
        return None


def read_i2c(fd):
    os.write(fd, bytes([0x02]))
    buf = os.read(fd, 6)
    if len(buf) != 6:
        raise IOError('short read')
    out = []
    for i in range(3):
        raw = ((buf[2 * i + 1] << 8) | buf[2 * i]) >> 4
        if raw & 0x800:
            raw -= 0x1000
        out.append(raw / LSB_PER_G * G)
    return tuple(out)


def write_atomic(path, text):
    # QtSensors' linuxsys backend keeps the file open and only seeks/reads, so
    # replacing the file (rename) would leave it pointing at a dead inode.
    # Truncate and rewrite the same inode instead.
    try:
        with open(path, 'r+') as fh:
            fh.write(text)
            fh.truncate()
    except FileNotFoundError:
        with open(path, 'w') as fh:
            fh.write(text)


# ---------------------------------------------------------------------------
# QtQuick.LocalStorage channel.
# ---------------------------------------------------------------------------
_db_path = [None]


def db_file():
    if _db_path[0] and os.path.exists(_db_path[0]):
        return _db_path[0]
    patterns = ['/root/.local/share/*/QML/OfflineStorage/Databases/*.ini',
                '/root/.local/share/*/*/QML/OfflineStorage/Databases/*.ini',
                '/root/.local/share/**/Databases/*.ini']
    for pat in patterns:
        for ini in glob.glob(pat, recursive=True):
            try:
                with open(ini) as fh:
                    if 'Name=a23orient' in fh.read():
                        cand = ini[:-4] + '.sqlite'
                        if os.path.exists(cand):
                            _db_path[0] = cand
                            return cand
            except OSError:
                continue
    return None


def db_write(key, value):
    path = db_file()
    if not path:
        return False
    try:
        con = sqlite3.connect(path, timeout=3.0)
        con.execute('PRAGMA busy_timeout=3000')
        con.execute('CREATE TABLE IF NOT EXISTS kv (k TEXT PRIMARY KEY, v TEXT)')
        con.execute('INSERT OR REPLACE INTO kv (k, v) VALUES (?, ?)', (key, value))
        con.commit()
        con.close()
        return True
    except Exception:
        return False


def db_read(key):
    """Last orientation we published, so a restart does not snap to landscape."""
    path = db_file()
    if not path:
        return None
    try:
        con = sqlite3.connect(path, timeout=3.0)
        try:
            row = con.execute('SELECT v FROM kv WHERE k=?', (key,)).fetchone()
        finally:
            con.close()
        return row[0] if row else None
    except Exception:
        return None


def load_map():
    mapping = dict(DEFAULT_MAP)
    try:
        with open(CONF) as fh:
            data = json.load(fh)
        for key in DEFAULT_MAP:
            if key in data:
                mapping[key] = int(data[key])
    except (OSError, ValueError):
        pass
    return mapping


class OrientationFilter:
    """Turns noisy samples into a debounced orientation.

    Two mechanisms keep a hand-held tablet from flapping:

    * hysteresis around the flat/upright boundary (enter 8.2, leave 7.2 m/s^2,
      i.e. only when it really lies down) -- the old 7.0/4.5 pair sat right
      where a tablet held at ~40 degrees lives, so a small roll looked flat;
    * one axis must beat the other by RATIO before the family changes, so
      rolling the tablet a few degrees in landscape no longer pops it into
      portrait;
    * a candidate must be seen on DEBOUNCE consecutive samples (800 ms) before
      it is published.
    """

    def __init__(self, mapping):
        self.map = mapping
        self.flat = None       # unknown until the first sample
        self.cand = None
        self.count = 0
        self.published = 0
        self.smooth = None
        # Last orientation seen while the tablet was held upright.  Lying flat
        # says nothing about rotation around the vertical axis, so that is what
        # we keep instead of snapping to a fixed landscape mode.
        self.last_upright = None

    def update(self, x, y, z):
        if self.smooth is None:
            self.smooth = [x, y, z]
        else:
            for i, v in enumerate((x, y, z)):
                self.smooth[i] = self.smooth[i] * 0.6 + v * 0.4
        sx, sy, sz = self.smooth

        if self.flat is None:
            self.flat = abs(sz) > FLAT_ENTER
        elif self.flat and abs(sz) < FLAT_LEAVE:
            self.flat = False
        elif not self.flat and abs(sz) > FLAT_ENTER:
            self.flat = True

        if self.flat:
            # Lying on the desk.  The accelerometer cannot see rotation about
            # the vertical axis, so hold the last upright orientation rather
            # than jumping to a fixed one.
            cand = (self.last_upright if self.last_upright is not None
                    else self.map['flat'])
        else:
            if self.published and max(abs(sx), abs(sy)) < RATIO * min(abs(sx), abs(sy)):
                # near the diagonal: rolling the tablet a little must not flip it
                cand = self.published
            elif abs(sx) >= abs(sy):
                cand = self.map['x+'] if sx > 0 else self.map['x-']
            else:
                cand = self.map['y+'] if sy > 0 else self.map['y-']
            self.last_upright = cand

        if cand == self.cand:
            self.count += 1
        else:
            self.cand = cand
            self.count = 1

        if self.count == DEBOUNCE and cand != self.published:
            self.published = cand
            return cand
        return None


def main():
    os.makedirs('/run/a23', exist_ok=True)
    filt = OrientationFilter(load_map())
    # Seed from the stored value: a restart while lying flat must not jump the
    # screen into landscape when the user was in portrait a second ago.
    seed = db_read('orient')
    if seed is not None and seed.isdigit() and int(seed) in filt.map.values():
        filt.last_upright = int(seed)
        filt.published = int(seed)
    last_write = [0.0]
    conf_mtime = [0.0]
    iio = ensure_iio()
    fd = None
    if iio:
        log('using IIO %s' % iio)
    else:
        fd = open_i2c()
        if fd is None:
            return 1
        log('IIO missing, falling back to raw i2c')
    while True:
        try:
            val = read_iio(iio) if iio else read_i2c(fd)
            write_atomic(OUT, '%.3f,%.3f,%.3f\n' % val)

            now = time.time()
            if now - conf_mtime[0] > 1.0:
                try:
                    mtime = os.stat(CONF).st_mtime
                except OSError:
                    mtime = 0.0
                if mtime != conf_mtime[0]:
                    conf_mtime[0] = mtime
                    filt.map = load_map()
                    log('map reloaded: %s' % filt.map)

            orient = filt.update(*val)
            if orient is not None:
                ok = db_write('orient', str(orient))
                last_write[0] = now if ok else last_write[0]
                log('orientation %d (x=%.2f y=%.2f z=%.2f) written=%s'
                    % (orient, val[0], val[1], val[2], ok))
            elif now - last_write[0] > 2.0:
                # keep the row alive even when nothing changes
                if db_write('orient', str(filt.published or 1)):
                    last_write[0] = now
        except Exception as exc:
            log('%s' % exc)
            # the iio device can disappear on reset; re-resolve it
            if iio and not os.path.exists(os.path.join(iio, 'name')):
                iio = ensure_iio() or None
                if not iio:
                    fd = open_i2c()
            else:
                time.sleep(1.0)
        time.sleep(PERIOD)


if __name__ == '__main__':
    sys.exit(main())
