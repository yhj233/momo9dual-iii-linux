# 07 屏幕键盘

## 为什么不能直接装 maliit

Lomiri 1.3 这套实现里：

- **没有**启用 `zwp_text_input_v2` 协议（maliit 需要它）
- maliit 自己用的是已废弃的 `zwp_text_input_v1`
- 板子内核**没有** `CONFIG_INPUT_UINPUT`，`/dev/uinput` 不存在 → 也没法用 uinput 注入按键

结论：系统里没有任何现成的软键盘可用，只能在 shell 内部自绘，再用 Wayland 的
`zwp_virtual_keyboard_v1` 把按键注入给焦点窗口。

## 组成

```
A23Keyboard.qml            自绘键盘界面（Lomiri shell 内的 layer surface）
a23-kbd2.c                 键盘进程：收 FIFO 命令 → 通过 virtual keyboard 协议注入
a23-kbd-bridge.py          HTTP 127.0.0.1:9530/k?c=<key> → FIFO，按需拉起 a23-kbd2
protocol/*.xml             wlr-layer-shell-unstable-v1.xml、virtual-keyboard-unstable-v1.xml
```

### a23-kbd2

用 `wayland-scanner` 把两个协议 XML 生成 `layer.c` / `vk.c` 后 gcc 编译。
它的定位是**纯注入器**：

- `A23_KBD_HEADLESS=1` 时**不建 layer surface、不绘制、不注册指针/触摸**
- 连接 wayland 最多等 90 秒（原来没有等待，`Restart=always` 一轮轮重启，
  每 3 秒新建一个空图层 —— 就是"开机老是出现一个 a23-kbd2 空窗口"的元凶）
- `wl_display_dispatch() < 0` 立即退出
- FIFO：`/run/lomiri/a23-kbd2-fifo`，日志 `/tmp/a23-kbd2.log`

### a23-kbd-bridge

会话内启动（**不是**系统服务）：

- 监听 `127.0.0.1:9530`，请求 `/k?c=<key>` 就往 FIFO 写一行
- 没有注入器时按需 `Popen`（带 `A23_KBD_HEADLESS=1`）
- 空闲 120 秒后 SIGTERM 自己并删掉 FIFO

这样桌面不开键盘的时候，系统里就没有任何多余进程和图层。

## 曾经踩过的坑

### 装错二进制

`/usr/local/bin/a23-kbd2` 一度被换成了 `a23-vkbd`（那个会 `set_size(1,1)` 建一个 1×1 图层），
结果开机就有一个空窗口挂在屏幕上。

### 用 systemd 单元去拉起

早期用 `a23-kbd2.service` + `Restart=always`，wayland 还没起来就启动 → 不断失败重启 →
不断新建图层。后来把 **所有 kbd 相关 systemd 单元**移到 `/root/a23-disabled/`，
改成按需拉起，问题消失。

结论：这套东西的生命周期应该跟着"有没有人要用键盘"走，而不是跟着系统启动走。

## 按键怎么落到应用里

```
QML 按键 → HTTP /k?c=a → FIFO → a23-kbd2 → zwp_virtual_keyboard_v1.key(...)
```

文字输入（中文）走的是 QML 侧的候选/组词逻辑，最终仍以按键事件发给焦点窗口，
所以对任何 Wayland 客户端都有效。

## 自检

```sh
ls -l /run/lomiri/a23-kbd2-fifo
curl -s "127.0.0.1:9530/k?c=a"
tail -f /tmp/a23-kbd2.log
pgrep -a a23-kbd2
```

如果点键盘没反应，先确认 `pgrep a23-kbd2` 有进程、FIFO 存在、
日志里没有 `dispatch < 0`。
