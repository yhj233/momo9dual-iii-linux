echo "=== sshd process ==="
ps | grep -i sshd | grep -v grep
echo "=== sshd listening ==="
netstat -tlnp 2>/dev/null | grep ':22' || ss -tlnp 2>/dev/null | grep ':22'
echo "=== host keys ==="
ls -la /etc/ssh/ssh_host_*key 2>/dev/null
echo "=== sshd config checks ==="
grep -vE '^\s*#|^\s*$' /etc/ssh/sshd_config 2>/dev/null | head -40
echo "=== try sshd -t (config test) ==="
/usr/sbin/sshd -t 2>&1 | head -20 || echo "SSHD_TEST_FAIL"
echo "=== auth log tail ==="
tail -20 /var/log/auth.log 2>/dev/null || tail -20 /var/log/messages 2>/dev/null | grep -i ssh
echo "=== DONE_SSHD_DIAG ==="
