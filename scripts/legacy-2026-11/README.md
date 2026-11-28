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

**注意**：这批脚本里的密码已统一改为从环境变量读取
（`$env:A23_PASS` / `${A23_PASS}` / `os.environ.get("A23_PASS","")`），
运行前先设好；历史上用的是明文，已从仓库移除。
