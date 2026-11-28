# 08 桌面环境（Lomiri）

## 启动链

```
lomiri.service (system)
  ExecStart=/usr/local/bin/lomiri-native
      ├─ sleep 8               等 WiFi/DBus 稳定
      ├─ 建 /run/lomiri /run/user/0，chmod 700
      ├─ export XDG_RUNTIME_DIR=/run/lomiri, PULSE_SERVER=unix:/run/lomiri/pulse/native
      ├─ systemctl start user@0.service   （必须在 Mir 绑 wayland-0 之前）
      └─ exec dbus-run-session -- /usr/local/bin/lomiri-session
                                    └─ exec lomiri --mode=full-shell
```

`user@0.service` 要在 Mir 绑定 `wayland-0` 之前起来，否则用户管理器会把
`/run/user/0` 重置、把 socket 删掉，之后新的 Wayland 客户端连不上。

## lomiri-session 里额外做的事

`/usr/local/bin/lomiri-session`（备份在 `units/lomiri-session.cur`）负责：

1. best-effort 拉起音频三件套（兜底，正常情况下 systemd 已经起了）
2. 启动 `a23-kbd-bridge`、`a23-indicator-sound`、旋转锁桥、各 ayatana 指示器
3. 最后 `exec /usr/bin/lomiri --mode=full-shell`

> 早期这里是启动 wireplumber 的，后来音频改成独立单元，这段已删除。

## 自绘组件

| 文件 | 作用 |
| --- | --- |
| `ui/A23Keyboard.qml` | 屏幕键盘 |
| `ui/A23WifiDialog.qml` | Wi-Fi 密码输入对话框（走 a23-nm-agent） |
| `ui/A23PowerMenu.qml` | 长按电源键菜单 |
| `scripts/a23-nm-agent.py` | NetworkManager 的 polkit 代理，供上面的对话框调用 |
| `scripts/a23-power-key.py` | 电源键/音量键守护（读 input event） |
| `scripts/a23-rotation-lock-bridge.py` | 下拉面板"旋转锁"开关 ↔ 传感器桥 |
| `scripts/a23-accel.py` | 加速度计 → 自动旋转 |
| `scripts/a23-indicator-sound.py` | 音量指示器（见 [06-audio.md](06-audio.md)） |

### 旋转

加速度计读 IIO，判断当前朝向 → 调 `set_orient.sh` 设 Mir 的显示旋转。
"放下就转到对侧"是因为阈值抖动，`a23-accel.py` 里做了滞回（连续若干次同向才切换）。
旋转锁打开时只记状态不改方向。

## 应用启动：lomiri-app-launch（LAL）

Lomiri 点图标不是直接 fork 进程，而是：

```
QML 点击 → qtmir 里的 liblal → 用户总线(/run/user/0/bus) → user@0 的 systemd
        → 起 transient 单元 lomiri-app-launch--application-legacy--<app>--<id>.service
        → Exec 里的命令
```

这条链**要求 `user@0` 一直活着**。如果 `/run/user/0` 被回收，Lomiri 手里的连接会永久
变成 closed，症状是：点图标只出现一个转圈占位符（`prependPlaceholder`），
应用根本不会启动，日志里只有一行

```
lomiri: Unable to emit event to start application: The connection is closed
```

修复：`loginctl enable-linger root`（让 user@0 常驻），然后重启一次 lomiri 让连接重建。
详见 [09-pitfalls.md](09-pitfalls.md)。

## wiliwili（KMS 直通）

`/usr/local/bin/wiliwili-kms` 是启动器，由 `.desktop` 的 Exec 经
`systemd-run --unit=wiliwili-kms --collect` 拉起（放进独立 cgroup，
这样停 lomiri 不会把它一起杀掉）。

流程：

1. 并行停音频三件套（<0.3 s，card0 必须让出来）
2. `systemctl stop --no-block lomiri`，轮询最多 3 秒，超时才 KILL
3. `sleep 1` 等 DRM master 释放
4. `SDL_VIDEODRIVER=kmsdrm` 跑 `/opt/wiliwili/wiliwili`
5. 退出时 trap 里按顺序拉回 lomiri 和音频三件套

环境变量要点：

| 变量 | 值 | 说明 |
| --- | --- | --- |
| SDL_VIDEODRIVER | kmsdrm | 直通，不经 Mir |
| XDG_RUNTIME_DIR | /tmp/xdg-root | 不跟桌面抢 /run/lomiri |
| WILIWILI_BASE_WIDTH | 1024 | UI 布局基准宽度，取值顺序：环境变量 > `/root/.wiliwili-base-width` > 1024 |
| LD_LIBRARY_PATH | /opt/wiliwili/lib | |

**不要**设 `PIPEWIRE_RUNTIME_DIR` / `PULSE_SERVER`：接上 PipeWire 后
mpv 的 pipewire AO 打开但拿不到时钟，视频永远停在第 1 帧。

## 已知现象

点图标到出画约 13 秒，其中：

- 约 5 秒是 Mir 收尾（`systemctl stop lomiri`）+ 音频停机 + 1 秒等待
- 约 8 秒是 wiliwili 自己的初始化（SDL/GL/字体/资源，跑在 SD 卡上）

这段时间屏幕上会留着 Lomiri 最后一帧（通常就是那个转圈占位符），因为 wiliwili
是 KMS 直通程序，永远不会向 Mir 提交窗口。
