mkdir -p /root/.ssh
chmod 700 /root/.ssh
echo 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICKQNFP7LPKCcEuL+EEtNUQAtzM13fnbvzDgwcBZIx9q a23-tablet' >> /root/.ssh/authorized_keys
chmod 600 /root/.ssh/authorized_keys
echo "AUTHKEYS:"
cat /root/.ssh/authorized_keys
echo "=== SSHD CONFIG ==="
grep -iE 'PermitRootLogin|PubkeyAuthentication|AuthorizedKeysFile' /etc/ssh/sshd_config 2>/dev/null
echo "=== DONE ==="
