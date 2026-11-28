# 11 镜像清单与交付

## 镜像文件

| 项目 | 值 |
| --- | --- |
| 整机 | PLOYER MOMO9 双核版 III（momo9Dual-III） |
| 源盘 | USB 读卡器上的 microSD，Windows `\\.\PHYSICALDRIVE5`，3.68 GiB |
| 裸镜像 | `backup/momo9dual-iii.img`，**3955228672 字节（3772 MiB）** |
| 镜像 SHA256 | `B8393D4AB6050FCF09443CF06D5943FEC0DC605388E9817BF2D84D0A54ED793D` |
| 压缩包 | `backup/momo9dual-iii.img.xz`，1.2 GiB |
| 压缩包 SHA256 | `94523e25932d7c791a1d8196868c6cd17570bce1a4d3fb8c8df44f4c532593bc` |
| 制作日期 | 2026-11-28 |

裸镜像**按整盘 dd**，从偏移 0 开始，包含 8 KB 处的 SPL、MBR、p1 FAT32 和 p2 ext4。
只写 p2 会丢 SPL，卡无法启动。

## 分区结构

| 分区 | 偏移 | 大小 | 文件系统 | 内容 |
| --- | --- | --- | --- | --- |
| 裸区 | 0 | 1 MiB | — | MBR + 8 KB SPL |
| p1 | 1 MiB | 16 MiB | FAT32 | boot.scr、zImage、dtb |
| p2 | 17 MiB | 3755 MiB | ext4 | 根文件系统 |

p2 的 ext4：块大小 4096，UUID `a27f5555-1847-4cbf-9adc-92b2f12fd9b0`，
验证时 73573/241920 个 inode、579540/961280 个块已用。

## 制作流程（可复现）

1. **整盘 dump**：管理员 PowerShell 运行
   `tools/windows/dump-sdcard.ps1`。脚本以只读方式打开物理磁盘，
   从文件末尾断点续读；遇到 CRC 读错误会降级到 512 字节粒度，
   坏扇区记录到 `backup/dump-sdcard.badsectors.txt`。

   > 本次读到 3768 MiB 时读卡器报 CRC 错误，换 USB 口静置后重跑，
   > 只补最后 4 MiB 即成功，坏扇区 0。所以断点续读这一步很关键，
   > 不要一遇错误就从头重来。

2. **文件系统校验**：`e2fsck -fn 'momo9dual-iii.img?offset=17825792'`，
   五次 Pass 全过、0 错误。`?offset=` 是 e2fsprogs 1.47 支持的语法，
   不用 loop 设备也不用 root。

3. **离线清理**：用 `debugfs -w -f` 在镜像上直接改，不挂载、不动原卡：

   ```
   rm /root/.bash_history
   rm /etc/machine-id
   write /tmp/machine-id-empty /etc/machine-id
   sif /etc/machine-id mode 0100444
   ```

4. **再次校验**：清理后重跑 `e2fsck -fn`，仍然 0 错误；重算 SHA256。

5. **压缩**：`xz -T0 -6 momo9dual-iii.img`（多线程）。

## 清理了什么

- `/etc/machine-id` 与 `/var/lib/dbus/machine-id`：均清空为 0 字节，首次启动时 systemd 重新生成
- `/root/.bash_history`：删除
- WiFi 凭据：设备侧早已删除（`/etc/NetworkManager/system-connections/` 为空，
  `/root/wpa.conf` 和 `/root/.wifi/` 不存在）
- 保留 `/root/.ssh/authorized_keys`（两把公钥），方便刷完直接 SSH

## 登录凭据

`root` / **`123456`**，串口控制台和 SSH 同一个密码。
`sshd` 已放开 root 密码登录，见 `docs/10-image.md`。

## 交付方式

镜像本体（3.7 GiB）**不进 git 仓库**：GitHub 单文件上限 100 MB，
而且这类二进制镜像放进 git 后仓库会永久膨胀。
仓库里保存的是 dump 脚本和本文档；镜像作为 **Release asset** 发布。

**下载地址**：https://github.com/yhj233/momo9dual-iii-linux/releases/tag/v1.0-20261128

Release 里有三个文件：

| 文件 | 说明 |
| --- | --- |
| `momo9dual-iii.img.xz` | 1.2 GiB 整盘镜像压缩包 |
| `checksums.txt` | 压缩包与裸镜像的 SHA256 |
| `DOWNLOAD.txt` | 下载核对与写卡步骤速查 |

需要拿到镜像的人：

1. 从 Release 下载 `momo9dual-iii.img.xz` 和 `checksums.txt`
2. 核对 `checksums.txt` 里的 SHA256
3. 解压：`xz -dk momo9dual-iii.img.xz`
4. 核对裸镜像 SHA256（`sha256sum -c checksums.txt` 会同时核对两项，
   解压后再跑一次；或用 `grep momo9dual-iii.img checksums.txt | sha256sum -c -`）
5. 写卡：`sudo dd if=momo9dual-iii.img of=/dev/sdX bs=4M status=progress conv=fsync`

写卡步骤详见 `docs/02-install.md`。
