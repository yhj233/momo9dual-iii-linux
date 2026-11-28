# 02 烧写与首次启动

## 分区布局

| 分区 | 大小 | 类型 | 挂载 | 内容 |
| --- | --- | --- | --- | --- |
| mmcblk0p1 | 16 MB | vfat | /boot | zImage、sun8i-a23-q8-tablet.dtb、boot.scr |
| mmcblk0p2 | 3.7 GB | ext4 | / | Debian 12 armhf 根文件系统 |

SPL 写在卡的最前面 8 KB 偏移处（不是分区，是裸区）。

## 烧写方式一：从 Android 侧写（最稳）

设备原本是 Android，可以用 adb 拿到 root shell 后直接 dd 到自己这张卡：

```sh
# 1) 推 rootfs（xz 压缩后约 380 MB）
adb push rootfs.img.xz /data/

# 2) 设备端解压写入 p2
adb shell 'xz -dc /data/rootfs.img.xz | dd of=/dev/block/mmcblk0p2 bs=4096'

# 3) 写 SPL（8 KB 偏移）
adb shell 'dd if=/data/spl.bin of=/dev/block/mmcblk0 bs=512 seek=16'

# 4) 更新 p1 的 zImage / dtb / boot.scr
```

**坑**：Android 的 toybox `dd` 不认 `bs=1M`，会当 1 字节处理，必须用 `bs=4096`。
另外 WSL 里 `dd | adb shell dd` 这种管道不转发数据（全打到终端上），
所以必须先 push 到设备、在设备端本地解压。

## 烧写方式二：读卡器 + 整盘镜像

见 [10-image.md](10-image.md)。适合"已经跑起来、要复制一份"的场景。

## U-Boot 的 bootcmd

原厂 U-Boot 会去扫各种设备，经常启动到 Android。解决办法是重编 U-Boot，
把 `CONFIG_BOOTCOMMAND` 写死成固定的加载顺序：

```sh
for dev in 0 1; do
  for part in 1 2; do
    if load mmc ${dev}:${part} 0x43000000 zImage; then
      load mmc ${dev}:${part} 0x49000000 sun8i-a23-q8-tablet.dtb
      bootz 0x43000000 - 0x49000000
    fi
  done
done
```

注意 `CONFIG_BOOTCOMMAND` 是 **C 宏**，不是 Kconfig 选项，
写 `.config` 没用，要在 `include/configs/sunxi-common.h` 那一层通过源码 patch 改
（仓库里 `patch_bootcmd.py` 就是干这个的）。

## boot.scr

p1 里的 `boot.scr` 由 `boot.cmd` 用 `mkimage -T script` 生成，内容等价于上面的 bootcmd，
作为 U-Boot 的兜底。改完 cmd 记得重新 mkimage，否则改动不生效。

## 首次启动检查清单

1. 串口有没有 `Starting kernel ...`（没有 → SPL/U-Boot 阶段问题）
2. 有没有挂到 `/dev/mmcblk0p2`（`root=` 或分区类型问题）
3. 屏幕是否有背光无画面（→ 看 [04-display.md](04-display.md)）
4. 触摸能不能点（→ 看 [05-touch.md](05-touch.md)）
5. `df -h /` 是不是 3.6 G（根分区如果只有 1.6 G，需要在线扩容 `resize2fs`）
