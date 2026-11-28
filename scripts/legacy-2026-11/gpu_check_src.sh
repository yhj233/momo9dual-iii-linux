echo "=== CURRENT SOURCES ==="
cat /etc/apt/sources.list
echo "=== BAK EXISTS ==="
ls -l /etc/apt/sources.list.bakgpu 2>/dev/null || echo NO_BAK
echo "=== TOOLS NOW ==="
for t in glxinfo eglinfo es2_info; do printf '%s: ' "$t"; command -v "$t" || echo MISSING; done
echo "=== DONE ==="
