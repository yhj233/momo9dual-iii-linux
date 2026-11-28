# 09 踩坑总表

按"症状 → 原因 → 解决"排，方便以后直接对号入座。按时间顺序，越靠后越是最近的。

## 启动 / 烧写

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| 开机进 Android 不进 Linux | 原厂 U-Boot bootcmd 会扫多设备 | 重编 U-Boot，`CONFIG_BOOTCOMMAND` 写死（C 宏，不是 Kconfig，见 [03](03-kernel.md)） |
| `dd` 写进去只有几百字节 | Android toybox 不认 `bs=1M` | 用 `bs=4096` |
| WSL 里 `dd \| adb shell dd` 没数据 | 管道不转发，全打到终端 | 先 push 到设备，设备端本地解压写 |
| 根分区只有 1.6 G | 镜像分区比卡小 | 在线 `resize2fs` 扩到 3.6 G |

## 屏幕 / GPU

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| 有背光没画面（Xorg 时代） | fbdev 驱动 shadow buffer 不同步 | `Option "ShadowFB" "false"` |
| 桌面跑一会儿变黑，按电源键也不亮 | Xorg 卡死不再刷新 fb0（mmap 正常） | kill Xorg 重起；后来换 Lomiri 后不再出现 |
| 背光莫名其妙归零 | mce 定时熄屏 | `keep-backlight.sh` 顶住 |
| wiliwili 崩溃在 `nvgCreateFont` | 设了 `MESA_LOADER_DRIVER_OVERRIDE`，EGL 拿不到上下文 | 别设这个变量 |

## 触摸

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| `Direct firmware load failed with error -2` | probe 早于 rootfs 挂载 | 系统起来后 unbind/bind 一次，或做 init 脚本 |
| 点哪儿都偏，位置飞出去 | 固件量程不对（960×640 / 800×480） | 用 a082 固件 + DTB 量程 970×628 |
| 指针永远在手指左边 | 每次报 2 个触点，libinput 取第一个 | 换固件 + `silead,max-fingers = <1>` |

## 键盘

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| 开机多一个空窗口，反复出现 | `a23-kbd2` 装成了会建 1×1 图层的 `a23-vkbd`，且 `Restart=always` 每次失败重启又建图层 | 编正确的源码；加 90 秒等 wayland；`dispatch<0` 即退；最后删掉所有 systemd 单元 |
| 键盘点了没反应 | `/dev/uinput` 不存在（内核没 `CONFIG_INPUT_UINPUT`） | 走 `zwp_virtual_keyboard_v1` 协议注入 |
| maliit 装不上 | Lomiri 不启用 `zwp_text_input_v2` | 自绘 QML + 注入器 |

## 音频

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| 整个系统没声音 | ALSA `default` 被 pulse 插件占位，open 返回 `-112 EHOSTDOWN`，mpv 四个 AO 全失败后静默降级 | `/etc/asound.conf` 把 default 指到 `hw:0,0` |
| 停 lomiri 后 `wpctl` 报 `default-nodes-api: -1` | WirePlumber 在 lomiri 的 cgroup 里被一起杀了 | 音频三件套改独立 systemd 单元 |
| WirePlumber 起不来，exit 70 | 0.4 版没有会话总线就退出 | 给它私有 dbus（`a23-audio-bus.service`） |
| 视频只出第 1 帧，评论正常 | mpv 的 pipewire AO 打开了但拿不到时钟 | 不给 wiliwili 设 `PIPEWIRE_RUNTIME_DIR`/`PULSE_SERVER`，播放前停音频三件套 |
| 面板音量滑块拖不动 | QML 里 `enabled: menuData.sensitive`，而 `sensitive` 这个属性在 libIndicatorsQml.so 里不存在 → 恒 false | 只改 sliderMenu 一处为 `enabled: true`，`serverValue` 用 `actionState` 兜底 |
| 改了 QML 没效果 | QML 字节码缓存 | `rm -rf /root/.cache/lomiri/qmlcache*` |

## 桌面 / 应用启动

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| 点 wiliwili 只出现转圈，应用不启动 | `/run/user/0` 被回收（`user@0.service` 被 logind 停掉），Lomiri 的 LAL 连接永久 closed | `loginctl enable-linger root`，再重启一次 lomiri |
| 开机日志 `Ordering cycle found, skipping lomiri.service` | `a23-pipewire.service` 的 `After=multi-user.target` 成环 | 改 `After=systemd-udevd.service` |

## 运维 / 镜像

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| 清隐私时删掉 `authorized_keys`，SSH 直接进不去 | sshd 原本是 `PermitRootLogin prohibit-password`，只认公钥，密码也进不去 | 用 USB CDC ACM 串口（COM64/115200）登进去把公钥写回；随后加 drop-in 放开 root 密码登录，避免再次自锁 |
| 整盘 dump 读到 3768 MiB 报 CRC 错误 | 读卡器连续读 3.5 分钟后过热，卡尾读失败 | 卡静置降温、换 USB 口，脚本从文件末尾断点续读，只补最后 4 MiB；先用 ext4 块位图确认缺失块确有数据，不能跳过 |
| 镜像离线清理后文件系统是否可靠 | `debugfs -w` 直接改镜像，担心破坏元数据 | 清理前后各跑一次 `e2fsck -fn`，都是 0 错误才交付 |
| `git push` 报 `cannot lock ref ... expected <旧 SHA>` | 上次 push 其实到达了 GitHub，只是本地没收到确认，`origin/master` 引用是旧的 | `git fetch origin` 同步引用即可，不要强推 |
| 点图标后黑屏十几秒 | Mir 收尾 5 秒 + 播放器初始化 8 秒；中间屏幕留着 Lomiri 最后一帧 | `--no-block` + 轮询、音频并行停、sleep 2 降 1；剩余时间无法消除 |

## 构建

| 症状 | 原因 | 解决 |
| --- | --- | --- |
| commit 说改了但 artifact 没变 | 用 API 提交时写错路径 | 提交后 `WebFetch` 拿 raw 核对内容 |
| 编出来的程序跑不起来 | 工具链 ABI 不一致（gnueabihf） | 统一用 arm-linux-gnueabihf |

## 一条经验

这个平台上"能跑"和"能用"之间有大量坑，而且很多坑的根因都指向同一件事：
**这块 SoC 的资源、协议支持、内核选项都刚好缺一点点**。所以任何改动之前先确认：

1. 内核有对应 CONFIG 吗（`uinput`、`DRM_LIMA`、`TOUCHSCREEN_SILEAD`）
2. Lomiri 有没有启用对应协议（`zwp_text_input_v2` 就没有）
3. 生命周期归属对不对（谁停了会不会连累别人）
