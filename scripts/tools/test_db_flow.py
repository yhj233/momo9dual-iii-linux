import glob
import json
import os
import sqlite3
import subprocess
import time

AGENT_LOG = '/run/a23/wifi-agent.log'


def db_path():
    for ini in glob.glob('/root/.local/share/**/Databases/*.ini', recursive=True):
        if 'Name=a23wifi' in open(ini).read():
            return ini[:-4] + '.sqlite'
    return None


def put(k, v):
    path = db_path()
    con = sqlite3.connect(path, timeout=3)
    con.execute("INSERT OR REPLACE INTO kv VALUES (?, ?)", (k, v))
    con.commit()
    con.close()


def tail(path, n=6):
    try:
        return [l.rstrip() for l in open(path).read().splitlines()[-n:]]
    except Exception as exc:
        return ['ERR %s' % exc]


print('db:', db_path())
print('close stale dialog')
put('req', json.dumps({'id': 0, 'ssid': ''}))

_test_conn = os.environ.get("A23_WIFI_CONN", "TEST-SSID")
print('activate %s (needs a password)' % _test_conn)
subprocess.Popen(['nmcli', 'c', 'up', 'id', _test_conn],
                 stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
time.sleep(6)
print('agent log:', tail(AGENT_LOG, 3))

row = sqlite3.connect(db_path(), timeout=3).execute(
    "SELECT v FROM kv WHERE k='req'").fetchone()
print('req row now:', row)
try:
    rid = json.loads(row[0])['id']
except Exception:
    rid = 0
print('answer id=%s with a deliberately wrong psk' % rid)
put('ans', json.dumps({'id': rid, 'psk': 'wrongtest123'}))
time.sleep(10)
print('agent log:', tail(AGENT_LOG, 3))
put('req', json.dumps({'id': 0, 'ssid': ''}))
time.sleep(2)
_conn = os.environ.get('A23_WIFI_CONN', '')
if _conn:
    subprocess.run(['nmcli', 'c', 'up', 'id', _conn],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print('restored %s' % _conn)
else:
    print('A23_WIFI_CONN unset; skip restoring Wi-Fi')
