#!/usr/bin/env python3
"""Cycle the mapping entry that matches the CURRENT posture through all four
orientations, so whatever way the user is holding the tablet gets tested.

Each step logs: time, which key was cycled, the value, and the raw vector.
When the user says "this one is right" we look up the log by timestamp."""
import json
import os
import time

CONF = '/etc/a23-orient.json'
LOG = '/tmp/orient_cycle.log'
ACC = '/run/a23/accel'
STEPS = [2, 8, 1, 4]
BASE = {'flat': 1, 'x+': 2, 'x-': 8, 'y+': 2, 'y-': 1}


def write_map(m):
    tmp = CONF + '.tmp'
    with open(tmp, 'w') as fh:
        json.dump(m, fh)
    os.replace(tmp, CONF)


def current_key():
    try:
        x, y, z = [float(p) for p in open(ACC).read().strip().split(',')]
    except (OSError, ValueError):
        return 'flat', (0, 0, 0)
    if abs(z) > 6.0:
        return 'flat', (x, y, z)
    if abs(x) >= abs(y):
        return ('x+' if x > 0 else 'x-'), (x, y, z)
    return ('y+' if y > 0 else 'y-'), (x, y, z)


def log(text):
    with open(LOG, 'a') as fh:
        fh.write('%s %s\n' % (time.strftime('%H:%M:%S'), text))


log('--- start ---')
for rnd in (1, 2):
    for v in STEPS:
        key, vec = current_key()
        m = dict(BASE)
        m[key] = v
        write_map(m)
        log('round=%d key=%s value=%d vec=(%.1f,%.1f,%.1f)'
            % (rnd, key, v, vec[0], vec[1], vec[2]))
        time.sleep(10)
write_map(dict(BASE))
log('restored base map')
