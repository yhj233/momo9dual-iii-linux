#!/usr/bin/env python3
"""Cycle the x+ mapping through all four orientations so the user can pick the
right one by eye.  Each step is logged with a timestamp; afterwards we simply
look up which value was active when the user said "this one"."""
import json
import os
import time

CONF = '/etc/a23-orient.json'
LOG = '/tmp/orient_cycle.log'
STEPS = [2, 8, 1, 4]

base = {'flat': 1, 'x+': 2, 'x-': 8, 'y+': 2, 'y-': 1}


def write_map(v):
    m = dict(base)
    m['x+'] = v
    tmp = CONF + '.tmp'
    with open(tmp, 'w') as fh:
        json.dump(m, fh)
    os.replace(tmp, CONF)


with open(LOG, 'a') as fh:
    fh.write('--- start %s ---\n' % time.strftime('%H:%M:%S'))
for rnd in (1, 2):
    for v in STEPS:
        write_map(v)
        line = '%s round=%d x+=%d\n' % (time.strftime('%H:%M:%S'), rnd, v)
        with open(LOG, 'a') as fh:
            fh.write(line)
        time.sleep(12)
write_map(2)
with open(LOG, 'a') as fh:
    fh.write('%s restored x+=2\n' % time.strftime('%H:%M:%S'))
