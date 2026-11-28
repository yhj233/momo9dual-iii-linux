# 04 显示与 GPU

## 两条显示路径

A23 这块板子上同时存在两个 DRM 设备：

```
card0  lima           (GPU，1c40000.gpu)
card2  sun4i-drm      (display-engine)
```

内核里 `simple-framebuffer @ 5e000000` 会先注册 simpledrm（fb0），
sun4i-drm 起来后再接管。最终 `fb0: sun4i-drmdrmfb`。

## fbcon 与 Xorg 时代的坑（历史）

早期试过 Maemo + Xorg 路线，踩到一个非常隐蔽的问题：

- `xsetroot -solid blue` 之后 `/dev/fb0` 的 MD5 纹丝不动 → 画面只写进了 Xorg 的 shadow buffer
- 解法是 `/etc/X11/xorg.conf.d/99-fbdev.conf`：

```
Section "Device"
    Identifier "fbdev"
    Driver     "fbdev"
    Option     "ShadowFB" "false"
EndSection
```

现在跑的是 Lomiri(Mir)，不再用 Xorg，这条只作为历史记录保留。

## Lomiri / Mir

Lomiri 用 Mir 的 full-shell，走 GBM/KMS：

```
mir:gbm-kms (v2.12.1)
  Quirks: /dev/dri/card2 sun4i-drm, /dev/dri/card0 lima
  → Selected display driver: mir:gbm-kms
```

GL 栈：

```
GL Vendor:   lima
GL Renderer: Mali400
GL Version:  OpenGL ES 2.0 Mesa 22.3.6
```

## 不要随便设 MESA_LOADER_DRIVER_OVERRIDE

在 A23 + lima 上设了这个变量，Mesa 会选错驱动，EGL 拿不到上下文，
wiliwili 直接 `nvgCreateFont` 空指针崩。启动脚本里专门写了注释提醒。

## 背光

- `/sys/class/backlight/*/brightness` 写 10 就是常亮
- `mce`（Maemo 时代的电源管理守护）会定时把背光关成 0，表现为"有背光黑屏"或"突然黑屏"
- 现在系统里没有 mce，但早期有 `keep-backlight.sh`（while true 写 brightness）顶着，
  脚本还留在 `scripts/`，需要时可以直接用

## 熄屏/唤醒

Lomiri 的 dimming 逻辑会调 `disableDimming`，wiliwili 播放时会主动打开它避免播放中熄屏。
电源键走 `a23-power-key.py`（见 [08-desktop.md](08-desktop.md)）。
