python3 -c "import tkinter; print('TK_OK')" 2>&1 | tail -1
echo "=== XBINS ==="
ls /usr/bin | grep -E "^x" | head -25
echo "=== DISPLAY ==="
ls /home/user/.Xauthority 2>&1
