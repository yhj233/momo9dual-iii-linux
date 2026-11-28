# PLOYER MOMO9 双核版 III 平板 Linux 移植

把 **PLOYER MOMO9 双核版 III（机型标识 momo9Dual-III）** 这块 2013 年前后的 Android 平板，跑成能日常用的
Debian 12 + Lomiri 桌面环境。本文档记录硬件摸底、内核/U-Boot 构建、桌面栈适配、踩过的坑，
以及配套的所有脚本。

> 目标不是"能开机"，是能看视频、能打字、能调音量、能休眠唤醒的可用设备。

## 硬件

| 项目 | 规格 |
| --- | --- |
| 型号 | PLOYER MOMO9 双核版 III，momo9Dual-III |
| SoC | Allwinner A23（sun8i，双核 Cortex-A7，Mali-400 MP2） |
| 内存 | 512 MB |
| 屏幕 | 800×480 LCD（sun4i-drm / display-engine） |
| 触摸 | Silead GSL1680（i2c0，地址 0x40，芯片 ID 0xA0820000） |
| 音频 | A23 内置 CDC PCM Codec（ALSA `hw:0,0`） |
| WiFi | Realtek RTL8188EU（`/root/r8188eu.ko`） |
| 存储 | microSD 3.7 GB：p1 16 MB FAT（/boot）+ p2 ext4（/） |
| 串口 | USB CDC ACM gadget，Windows 侧 COM64，115200 |

设备树 `model = "Q8 A23 Tablet"`，用的是 `sun8i-a23-q8-tablet.dtb`（主板与 Inet86DZ/Q8 同源，
触摸、电源管理芯片都一致）。

## 软件栈

```
U-Boot（自编 SPL + u-boot，bootcmd 写死） 
  └─ Linux 6.1.0（自编，CI 构建）
       ├─ 显示：sun4i-drm（KMS）+ lima（Mesa 22.3.6，GLES2）
       ├─ 桌面：Lomiri 1.3（Mir full-shell，QPA 走 wayland-egl）
       ├─ 音频：PipeWire 0.3.65 + WirePlumber 0.4（独立 systemd 单元）
       └─ 应用：wiliwili（KMS 直通播放器）、文件管理器、相册、计算器
```

系统本体是 Debian GNU/Linux 12 (bookworm) armhf，systemd 252。

## 当前状态

- [x] 内核、U-Boot、boot.scr 全部自编，CI 出包
- [x] 屏幕出图、背光保持、GPU 加速（lima/GLES2）
- [x] 触摸单点、坐标跟手（Silead 固件 + DTB 量程 970×628）
- [x] WiFi 联网、下拉面板网络开关
- [x] 音量：PipeWire 音量滑块可拖、物理音量键生效
- [x] 屏幕键盘（zwp_virtual_keyboard_v1 注入）
- [x] 自动旋转 + 旋转锁
- [x] wiliwili 播放视频（KMS 直通，ALSA 独占输出）
- [ ] Lomiri 无音量 OSD（指示器自绘能力有限）
- [ ] wiliwili 从桌面启动到出画约 13 秒（Mir 收尾 + 播放器初始化）

## 目录

```
docs/                 11 篇分主题文档，见下方索引
scripts/              设备端运行的服务与工具（python / sh）
scripts/patch/        对系统内置文件做的就地改动脚本（带备份逻辑）
scripts/tools/        一次性诊断工具
scripts/legacy-2026-11/  早期调试脚本归档（分类说明见该目录 README）
units/                systemd 单元、lomiri-session 启动器、asound.conf
ui/                   自绘 QML 界面（键盘、Wi-Fi 对话框、电源菜单等）
protocol/             Wayland 协议 XML（生成代码用）
c/                    C 源码（键盘注入器、输入法探针等）
patches/dtb/          调过的设备树二进制
patches/input/        触摸芯片配置（.idc / .kl）
patches/boot/         U-Boot 启动脚本
patches/configs/      内核配置留存
tools/windows/        Windows 侧串口与 dump 工具
tools/windows/legacy-2026-11/  早期串口脚本归档（已脱敏）
screenshots/          调试过程截图
backup/               整盘镜像与 sha256（不进 git）
archive/              中间产物与 framebuffer dump（不进 git）
```

## 文档索引

| 文档 | 内容 |
| --- | --- |
| [01 硬件摸底](docs/01-hardware.md) | 主板血缘、SoC / 屏幕 / 触摸 / 音频、分区与串口 |
| [02 烧写安装](docs/02-install.md) | 整盘 dd、SPL 位置、首次启动 |
| [03 内核与 U-Boot](docs/03-kernel.md) | 自编内核、DTB、CI 出包 |
| [04 显示](docs/04-display.md) | sun4i-drm、背光、lima/GLES2 |
| [05 触摸](docs/05-touch.md) | GSL1680 固件、DTB 量程、坐标校准 |
| [06 音频](docs/06-audio.md) | PipeWire/WirePlumber、ALSA default、wiliwili 独占输出 |
| [07 键盘](docs/07-keyboard.md) | virtual_keyboard 注入、无窗口注入器、按需拉起 |
| [08 桌面](docs/08-desktop.md) | Lomiri 会话、指示器、音量滑块、user@0 被回收的坑 |
| [09 踩坑总表](docs/09-pitfalls.md) | 现象 → 原因 → 处理速查 |
| [10 镜像制作](docs/10-image.md) | 隐私清理、镜像约定、登录凭据 |
| [11 镜像清单](docs/11-image-manifest.md) | SHA256、分区结构、dump/校验/离线清理全流程、Release 下载 |

## 快速开始

1. 烧写：见 [docs/02-install.md](docs/02-install.md)
2. 内核与 U-Boot 的构建走 CI 仓库 `yhj233/a23-kernelbuild`，见 [docs/03-kernel.md](docs/03-kernel.md)
3. 桌面栈怎么拼起来的，见 [docs/08-desktop.md](docs/08-desktop.md)
4. 想复现某个坑之前，先看 [docs/09-pitfalls.md](docs/09-pitfalls.md)
5. 现成镜像的校验值、制作流程与交付方式：见 [docs/11-image-manifest.md](docs/11-image-manifest.md)

## 串口

USB 口通过 gadget 提供 CDC ACM 串口（`console=ttyGS0,115200`），Windows 上一般是 COM64：

串口控制台登录 `root`，密码 **`123456`**（SSH 和串口同一个）。

`sshd` 已显式放开 root 密码登录，配置文件是
`/etc/ssh/sshd_config.d/99-a23-rootlogin.conf`：

```
PermitRootLogin yes
PasswordAuthentication yes
```

Debian 默认的 `prohibit-password`（只认公钥）在装机阶段被 `authorized_keys` 误删时
会把人一起锁在门外，只能靠串口救场，所以直接放开。密码与串口控制台一致。
