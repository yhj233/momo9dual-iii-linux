export DEBIAN_FRONTEND=noninteractive
cat > /etc/apt/sources.list <<'EOF'
deb [trusted=yes] https://archive.devuan.org/merged beowulf main contrib non-free
deb [trusted=yes] https://archive.devuan.org/merged beowulf-updates main contrib non-free
deb [trusted=yes] https://archive.devuan.org/merged beowulf-security main contrib non-free
EOF
timeout 150 apt-get update >/tmp/aptupd4.log 2>&1
echo "UPDATE_RC=$?"
grep -E '^(Get|Hit|Ign|Err|E:|W:)' /tmp/aptupd4.log | tail -12
echo "=== DONE ==="
