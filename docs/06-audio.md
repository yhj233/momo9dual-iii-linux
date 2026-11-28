# 06 音频

## 硬件

只有一块声卡，一路立体声 playback：

```
card 0: A23 Audio Codec [CDC PCM Codec-0]
  device 0: hw:0,0   16bit, FL/FR
```

没有独立的硬件音量控件，音量是软件音量。

## 服务拓扑

```
a23-audio-bus.service     私有 dbus-daemon：unix:path=/run/lomiri/a23-audio-bus
a23-pipewire.service      PipeWire 0.3.65，XDG_RUNTIME_DIR=/run/lomiri
a23-pipewire-pulse.service  pulse 兼容层，socket = /run/lomiri/pulse/native
a23-wireplumber.service   WirePlumber 0.4，必须常驻（见下）
```

三件套都是**独立 systemd 单元**，不挂在 lomiri.service 的 cgroup 里。

### 为什么必须独立

wiliwili 需要 DRM master，启动前会 `systemctl stop lomiri`。
如果 WirePlumber 寄生在 lomiri 的 cgroup 里，就会被一起杀掉 →
`wpctl` 报 `default-nodes-api: -1`、系统里再没有可用的 sink。

改成独立单元后，停 lomiri 不会再带走音频。

### WirePlumber 0.4 的额外要求

WirePlumber 0.4 没有会话总线会直接退出（exit 70），
所以要给它一个**私有** dbus（`a23-audio-bus.service`），
不能依赖 `dbus-run-session` 那个生命周期很短的会话总线。

`/run/lomiri` 是共享的 XDG_RUNTIME_DIR（Lomiri 也用它），
`PIPEWIRE_RUNTIME_DIR` 同样指过去，这样 desktop 侧和系统侧的客户端看到同一个实例。

## /etc/asound.conf

```conf
pcm.!default { type plug; slave.pcm "hw:0,0" }
ctl.!default { type hw; card 0 }
```

原因：ALSA 的 `default` 被别人占着的时候（pulse 插件注册了占位），
打开 `default` 会返回 `-112 EHOSTDOWN`，mpv 的四个 AO（pipewire→pulse→alsa→jack）
一路失败后**静默降级**，表现就是"画面在走但没声音"。

直接把 `default` 指到 `hw:0,0`，mpv 一定能拿到设备。

## 音量

| 路径 | 实现 |
| --- | --- |
| 面板滑块 | `a23-indicator-sound.py` 暴露 `org.gtk.Actions`，`SetState("volume", double)` → `wpctl set-volume` |
| 物理音量键 | `a23-power-key.py` 直接读 input event，调 `wpctl set-volume ... 5%±` |
| wiliwili 内 | mpv 自己的 `player_volume`（写在 wiliwili_config.json） |

指示器的细节：

- 菜单项类型必须是 `org.ayatana.indicator.slider` 才会渲染成滑块
- `IndicatorMenuItemFactory.qml` 里滑块默认 `enabled: menuData && menuData.sensitive`，
  而 `sensitive` 这个属性在 `libIndicatorsQml.so` 里**不存在** → 恒 false → 滑块不可拖
- 所以打了补丁：只把 sliderMenu 那一处改成 `enabled: true`，`serverValue` 用
  `getExtendedProperty(menuData,"actionState",0.5)` 兜底
- 改完必须 `rm -rf /root/.cache/lomiri/qmlcache*`，否则加载的还是旧字节码

## 已知限制

- **面板滑块管不到 wiliwili**。wiliwili 走 ALSA 直通（`hw:0,0`），PipeWire 的音量对它无效。
  想让滑块管到它，就得把 mpv 接回 PipeWire —— 那样 mpv 的 pipewire AO 拿不到稳定时钟，
  视频会永远停在第 1 帧（评论、列表正常，只有视频链路卡住）。
- `Activate("indicator.volume", 1)` 的步进方式不生效（SetState 绝对值正常），
  实际使用不受影响，因为物理音量键走的是自己的 wpctl 调用。
- Lomiri 没有音量 OSD。

## 自检

```sh
export XDG_RUNTIME_DIR=/run/lomiri
wpctl status | head -20
wpctl get-volume @DEFAULT_AUDIO_SINK@
wpctl inspect @DEFAULT_AUDIO_SINK@ | head
```
