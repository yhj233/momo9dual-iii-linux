# 01 硬件摸底

- 整机型号：**PLOYER MOMO9 双核版 III**，机型标识 `momo9Dual-III`
- SoC：Allwinner A23（sun8i，双核 Cortex-A7 + Mali-400 MP2），512 MB RAM，800×480
- 设备树 `model` 字符串是 `Q8 A23 Tablet` —— 板级与 Q8/inet86dz 同源（见下），
  所以 `momo9Dual-III` 这个型号名在 DTS 里是找不到的，别拿它去匹配 dtb

## 主板血缘

这块板子的 DTB 用的是 `sun8i-a23-q8-tablet`，与上游 U-Boot 里的 `sun8i-a23-inet86dz.dts`
同主板（polaris-inet）。判断依据：

- 触摸芯片一致（Silead GSL1680，i2c0，地址 0x40，中断 PB5，供电使能 PH1）
- 电源管理一致，屏幕时序参数相同
- AXP223/AXP20x 系列 PMIC，`axp20x-pek` 提供电源键

所以**不要**从 Android 原厂固件里猜硬件，直接用 Q8/inet86dz 这套上游 DTS 起步，
需要改的地方只占少数节点。

## 显示

```
display-engine (sun4i-drm)
  └─ timing: 800x480，stride 3200，32bpp
```

- 内核里 simpledrm 和 sun4i-drm 都会注册 fb，最终生效的是 `sun4i-drmdrmfb`
- 早期诊断时写过随机像素到 `/dev/fb0`，屏幕出彩色雪花 → LCD 时序、映射都正常
- `cma=48M` 是启动参数里必须给的，否则 lima 分配不到连续内存

## 触摸（重点）

芯片 ID 通过 silead_ts 驱动 probe 日志读到：**0xA0820000**。
→ 必须用 `gsl1680-a082-q8-700.fw`，不是 `inet86dz` 那个。

用错固件的症状：

- 坐标量程错成 960×640，Y 报 553（> 480），点屏幕下方就飞出边界
- a082 原厂固件每次报 **两个触点**（s0≈240、s1≈840，固定相差 ~600），
  libinput 取第一个 → 指针永远落在手指左边。dmesg 报
  `More touches reported then supported 2 > 1`

最终解法（两层叠加）：

1. `/lib/firmware/silead/gsl1680-a082-q8-700.fw`
2. DTB：`silead,max-fingers = <1>`、`touchscreen-size-x/y = <970 628>`
   （量程不是 800/480，是驱动侧的原始量程，按这个报点才跟手）

固件加载时机的坑见 [09-pitfalls.md](09-pitfalls.md)。

## 音频

```
card 0: A23 Audio Codec [CDC PCM Codec-0]  →  hw:0,0
```

只有一路立体声 playback，没有复杂的 mixer 控件。所以：

- 音量调节靠软件（PipeWire sink volume / mpv volume），硬件没有独立增益
- 独占 `hw:0,0` 时 PipeWire 必须让位（wiliwili 播放前会停掉音频三件套）

## 存储与启动链

```
mmcblk0p1  16M  vfat  /boot     zImage、dtb、boot.scr
mmcblk0p2  3.7G ext4  /         根文件系统
```

内核命令行：

```
console=tty0 console=ttyS0,115200 console=ttyGS0,115200
root=/dev/mmcblk0p2 rootwait panic=10 cma=48M
```

`console=ttyGS0` 是 USB gadget 串口，调试主要靠它。

## USB

- gadget 用 **CDC ACM 串口（g_serial）**，不是 RNDIS。
  Windows 拒装未签名 RNDIS 驱动，会把 VID_0525&PID_A4A2 错绑成 usbser 且打不开。
  换 `CONFIG_USB_G_SERIAL=y` + `CONFIG_USB_F_ACM=y` 后，Windows 出现
  **COM64，VID_0525&PID_A4A7**，能正常打开。
- 同时启用了 `usb0` 网卡（192.168.7.2/24），作为 SSH 之外的备用通道。
