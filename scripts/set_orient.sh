#!/bin/sh
# usage: set_orient.sh <value>
DB=/root/.local/share/Canonical/lomiri/QML/OfflineStorage/Databases/3cf29f5ba7a06542d5a68938fe7df068.sqlite
printf "update kv set v='%s' where k='orient';\n" "$1" | sqlite3 "$DB"
sqlite3 "$DB" "select k,v from kv" 2>/dev/null | grep orient
