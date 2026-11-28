# 早期调试脚本存档（2026-11-20 ~ 11-28）

这里是从 `images/` 目录里抢救出来的**早期一次性调试脚本**，按原文件名原样保留，
不再维护。想复现某次排查时可以翻，但当前在用的脚本在上层 `scripts/` 目录。

大致分类：

| 前缀 | 用途 |
| --- | --- |
| `dev_*` | 设备侧临时动作：装内核/dtb、切 rootfs、探触摸、看 wifi 状态 |
| `flash_*` / `push_*` / `stream_*` | 刷机与推 rootfs |
| `wsl_*` | 在 PC 的 WSL 里交叉编译（wiliwili、phosh、sysroot、工具链） |
| `mc-*` / `mckey.py` | Minecraft 启动与按键 |
| `serial_*` / `*.ps1` 相关 | Windows 串口操作（真正的 ps1 在 `tools/windows/legacy-2026-11/`） |
| `gen_*` / `parse_*` / `dump_*` | 解析 boot.img、script.bin、sys_config、CTP 参数 |
| `gpu_*` / `gl-probe*` / `lima_test.c` | Mali-400 / Lima 与 GL 探测 |
| `i2c_*` / `ts_*` / `dev_touch*` | GSLX680 触摸屏标定 |
| `fix_*` | 修掉某一时刻的具体故障（mce、tklock、vt、cma…） |

## 凭据约定

脚本里不再写任何密码或家庭 WiFi 名，运行前按需设置：

| 变量 | 用途 |
| --- | --- |
| `A23_PASS` | 串口 / SSH 的 root 密码（PowerShell 里是 `$env:A23_PASS`） |
| `A23_WIFI_SSID` | `wifi_autoconnect.sh` / `flow_test.py` 的 WiFi 名 |
| `A23_WIFI_PASS` | `wifi_autoconnect.sh` 生成 wpa.conf 用的密码 |
| `A23_WIFI_CONN` | NetworkManager 连接名（测试脚本测试完恢复连接用） |

历史上这些值曾以明文出现在脚本里，已从当前版本移除。
