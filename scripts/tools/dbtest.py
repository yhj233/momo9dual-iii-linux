import glob
import json
import os
import sqlite3
import time

inis = glob.glob('/root/.local/share/**/Databases/*.ini', recursive=True)
print("ini files:", inis)
target = None
for i in inis:
    txt = open(i).read()
    if 'Name=a23wifi' in txt:
        target = i[:-4] + '.sqlite'
        print("match:", i, '->', target, '|', txt.replace('\n', ' '))
if not target:
    raise SystemExit("no db")

print("exists:", os.path.exists(target), "size:", os.path.getsize(target))
con = sqlite3.connect(target, timeout=3)
print("tables:", con.execute("SELECT name FROM sqlite_master").fetchall())
con.execute("INSERT OR REPLACE INTO kv VALUES ('req', ?)",
            (json.dumps({"id": 97, "ssid": "DBT3"}),))
con.commit()
print("after write:", con.execute("SELECT * FROM kv").fetchall())
con.close()

time.sleep(2)
con2 = sqlite3.connect(target, timeout=3)
print("reread:", con2.execute("SELECT * FROM kv").fetchall())
