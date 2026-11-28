# 10 做镜像与下发

设备已经调好，想把整张卡复制成可再分发的镜像。

## 一、读出整盘镜像（Windows + 读卡器）

先把卡插读卡器，确认物理盘号（**不要写错，写错会毁掉别的盘**）：

```powershell
Get-Disk | Select-Object Number,FriendlyName,Size,BusType
```

确认目标盘（例如 Number = 3，大小 3.7 GB 级）。然后用 dd 读原始扇区：

```bash
# Git Bash，需要管理员权限
dd if='\\.\PhysicalDrive3' of=momo9dual-iii.img bs=4M status=progress
```

要点：

- 读的是**整盘**（含前面 8 KB 的 SPL 裸区），不是分区
- `bs=4M` 在 Windows 上没问题；读卡器慢的话就 `bs=1M`
- 读之前别让 Windows 挂载那几个分区（会锁住），弹出即可

## 二、离线清理（WSL + debugfs）

镜像里还留着一些不该带出去的东西，**不需要挂载**，直接用 `debugfs` 在文件级别操作
（WSL 里自带 e2fsprogs）：

```bash
# 先看分区表，拿到 p2 的起始扇区
fdisk -l momo9dual-iii.img

# 计算偏移（起始扇区 × 512），例如起始 16384 → 8388608
OFF=$((16384*512))

# 列出根目录确认能读
debugfs -R "ls -l /" "momo9dual-iii.img?offset=$OFF"
```

要清的东西：

```bash
IMG="momo9dual-iii.img?offset=$OFF"
debugfs -w -R "rm /etc/NetworkManager/system-connections/<SSID>.nmconnection" "$IMG"
debugfs -w -R "rm /root/wpa.conf" "$IMG"
debugfs -w -R "rm /root/.bash_history" "$IMG"
debugfs -w -R "rm /var/log/journal" "$IMG"   # 目录用 rmdir，或用 find 逐个删
debugfs -w -R "rmdir /root/.cache" "$IMG"
debugfs -w -R "rm /etc/machine-id" "$IMG"
printf '' > /tmp/empty && debugfs -w -R "write /tmp/empty /etc/machine-id" "$IMG"
```

`machine-id` 写成**空文件**，systemd 首次启动会自己生成新的，
不同设备就不会共用同一个 ID。

清理完做一次文件系统检查：

```bash
e2fsck -f -y "momo9dual-iii.img?offset=$OFF"
```

## 三、下发

```bash
# 压缩（3.7 G 的卡，实际数据 2.2 G，xz 后约 400-600 MB）
xz -T0 -9 momo9dual-iii.img

# 恢复到新卡（Linux/macOS）
xz -dc momo9dual-iii.img.xz | sudo dd of=/dev/sdX bs=4M status=progress conv=fsync
```

Windows 侧写卡用 balenaEtcher 或 Win32DiskImager 均可，
但 **注意**：这些工具只写有分区表的部分，8 KB 处的 SPL 在分区表之内（MBR 区），
所以能正常带上；如果你手工只写了 p2，SPL 就丢了，卡不能启动。

## 四、写卡后的首次启动

1. 串口应能看到 U-Boot → kernel → systemd
2. 首次启动会重新生成 machine-id（`/etc/machine-id` 变非空）
3. WiFi 需要重新配置（凭据已清）——用面板的网络开关，或者
   `nmtui` / `nmcli device wifi connect <SSID> password <PASS>`
4. **登录凭据**：`root` / `123456`（串口控制台和 SSH 是同一个密码）。
   `sshd` 已放开 root 密码登录（`/etc/ssh/sshd_config.d/99-a23-rootlogin.conf`，
   `PermitRootLogin yes` + `PasswordAuthentication yes`），
   镜像里也保留了装机时的两把公钥，直接 `ssh root@<ip>` 就能进；
   想收紧的话删掉那个 drop-in 再 `systemctl reload ssh` 即可。
