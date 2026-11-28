export DEBIAN_FRONTEND=noninteractive
timeout 150 apt-get update >/tmp/aptupd3.log 2>&1
echo "UPDATE_RC=$?"
grep -E '^(Get|Hit|Ign|Err|E:|W:)' /tmp/aptupd3.log | tail -15
echo "=== DONE ==="
