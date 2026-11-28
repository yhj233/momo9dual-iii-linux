# A23 平板：从 bash 停滞到自动进触控桌面 —— 方案清单

## 一、诊断结论（为什么"卡住"）

屏幕停在 `Run /bin/bash as init process` + 闪烁光标，**不是故障**：
- bootargs 里写了 `init=/bin/bash`，内核据此把 bash 当 PID 1 启动
- bash 在等键盘输入，而你的 USB 口无供电、键盘用不了 → 停住
- 内核、rootfs、framebuffer 全部工作正常（此前 FEL 启动已验证到 LOGIN tty）

## 二、真正的障碍

探测确认：当前 SD 卡 p2 上的 `vi_rootfs.tar.xz`（被误标为"Debian+X11"）其实是**极简 Debian stretch**：
- 无 X server、无窗口管理器、无 SDL、无播放器、无触控工具（只有 xauth）
- apt 源是已归档的 stretch，在线装包困难
- 内核无 WiFi 驱动（RTL8723BS 未编译）、无 modules 目录

所以"让 bash 自动往下走"没意义 —— 下面没有桌面可进。

## 三、方案：换用 Maemo Leste 桌面 rootfs（推荐）

**核心思路**：内核用我们自己编译的 A23 内核（已验证能启动），rootfs 换成 Maemo Leste（专为这块板子的触控桌面发行版）。

已验证 Maemo rootfs（镜像 p2）内含：
- `Xorg` + fbdev/modesetting 驱动（配我们的 DRM/Lima 内核）
- `hildon-desktop` + `matchbox-window-manager`（触控桌面 + WM）
- `hildon-home` 主屏、状态菜单、输入法、通知
- `osso-xterm` 终端、计算器、PDF 阅读、`www-browser` 浏览器
- SDL（charging_sdl）
- 完整启动链：`S02xorg` → `S02xsession` → `S02hildon-desktop`（开机自动进桌面）

### 改动清单（都在 SD 卡上，NAND 全程不碰）

**SD 卡布局**：p1 FAT（zImage / dtb / boot.scr），p2 ext4（rootfs）

1. **p2 分区**：清空后写入 Maemo rootfs（1.7G）
2. **p1 分区**：保留现有 zImage / dtb / boot.scr（我们的 A23 内核，不动）
3. **bootargs**：去掉 `init=/bin/bash` 和 `console=tty0`（后者让 fbcon 占着 framebuffer，可能干扰 Xorg），改为：
   ```
   root=/dev/mmcblk0p2 rootwait panic=10 console=ttyS0,115200
   ```
   —— 这需要重新生成 boot.scr（用 mkimage），或直接改 U-Boot 写死的 bootcmd（走 GitHub workflow 重编）
4. **触控固件**（关键缺口）：从已备份的 `gslX680new.ko` 提取 `gslX680_config_data` 配置数据，转成主线 silead 固件放到 `/lib/firmware/silead/`；并在 dtb 里补 silead 节点（I2C 地址、中断 GPIO、电源）
5. **验证顺序**：先不接触控，确认 Xorg + Hildon 桌面能亮 → 再攻触控

### 已知风险

- **触控**：主线 silead 驱动 vs 内嵌固件的老 ko，格式转换有不确定性，可能需要多轮调试。这是唯一的大风险点。
- **内核版本**：Maemo 为 6.12 设计，我们用 6.1，用户态向后兼容一般没问题，但个别组件可能有差异。
- **视频硬解**：主线内核无 A23 CedarX 驱动，视频只能软解（Mali-400 软解 480p 勉强，720p 吃力）。这是之前就确认的取舍。

## 四、备选方案（如果不换 rootfs）

在现有极简 Debian 上 chroot 装轻量桌面（xserver-xorg + matchbox + SDL），从归档源 archive.debian.org 装包。工作量大、依赖多，且触控固件问题同样存在。**不推荐**。

## 五、需要你拍板的点

1. 是否同意把 SD 卡 p2 换成 Maemo rootfs？（SD 数据你说过不重要）
2. bootargs 改动走哪条路：重新生成 boot.scr（快）vs 重编 U-Boot bootcmd（彻底但要等 GitHub workflow）
3. 触控调试可以接受多轮迭代吗？
