# 03 内核与 U-Boot 构建

内核和 U-Boot 都不在本地编译（A23 太慢，本地交叉编译也麻烦），全部走 GitHub Actions：
仓库 **`yhj233/a23-kernelbuild`**，push 即出包，产物是 artifact。

## 仓库结构

```
.github/workflows/build.yml   构建流程
scripts/config                内核选项开关
patch_bootcmd.py              改 U-Boot 的 CONFIG_BOOTCOMMAND
remote_build.yml              workflow 的正本（用 API 提交时用这个）
```

## workflow 做什么

1. checkout 仓库
2. 装 arm-linux-gnueabihf 工具链
3. 浅克隆 `torvalds/linux`（v6.1 分支）
4. `scripts/config` 显式开关需要的选项 → `olddefconfig`
5. 编译 `zImage` + `sun8i-a23-q8-tablet.dtb`
6. 编译 U-Boot（SPL + u-boot-dtb）
7. `mkimage` 生成 `boot.scr`
8. 上传 artifact（含 `kernel-final.config` 便于核对）

## 关键内核选项

| 选项 | 值 | 为什么 |
| --- | --- | --- |
| CONFIG_DRM_SUN4I | y | 屏幕 KMS |
| CONFIG_DRM_LIMA | y | Mali-400 GPU 加速 |
| CONFIG_DRM_SIMPLEDRM | y | 早期 fbcon 诊断（Uboot 交接阶段） |
| CONFIG_FB_SIMPLE | y | fbcon/simpledrm 依赖 |
| CONFIG_TOUCHSCREEN_SILEAD | y | 触摸 |
| CONFIG_USB_G_SERIAL / CONFIG_USB_F_ACM | y | USB 串口（ttyGS0） |
| CONFIG_CMA_SIZE_MBYTES / cma=48M | - | lima 需要连续内存 |
| CONFIG_INPUT_UINPUT | **没有** | 板子上 `/dev/uinput` 不存在，所以键盘注入走 Wayland 协议而不是 uinput |

`CONFIG_INPUT_UINPUT` 缺失是个硬约束，直接影响了屏幕键盘的实现方式（见 [07-keyboard.md](07-keyboard.md)）。

## 常见坑

### 1. commit message 说改了，实际没改

第一次提交 `eec6d29c`，message 写着启用了 `DRM_SIMPLEDRM`，但 artifact 里的
`kernel-final.config` 还是 `# CONFIG_DRM_SIMPLEDRM is not set` —— 改到了错误的路径。
**教训**：用 GitHub API 提交后必须 `WebFetch` 拿 raw 文件核对内容，不能只看 commit 标题。

### 2. 用 API 提交 workflow 要用 blob→tree→commit

`push_workflow.py` 就是这件事的固化脚本：把本地文件作为 blob 提交到
`.github/workflows/build.yml` 的正确路径，而不是随便写到仓库根。

### 3. 工具链与 glibc

rootfs 是 Debian 12 armhf（gnueabihf，hard-float）。工具链必须一致，
否则编出来的内核模块/用户态程序跑不起来。

## 产物落地

CI 下载的 artifact 解压到本地 `images/kernel_out*/`：

```
images/kernel_out7/
  zImage
  sun8i-a23-q8-tablet.dtb
  boot.scr
  kernel-final.config
  spl/  u-boot-dtb.img
```

固化成卡的脚本在 `images/flash_*.sh`（历史上分 flash_desktop / flash_diag / flash_serial 几版，
都只做一件事：写 SPL、更新 p1 的三个文件）。
