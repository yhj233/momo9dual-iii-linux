# 05 触摸

## 结论先行

| 项 | 值 |
| --- | --- |
| 芯片 | Silead GSL1680（probe 报 chip ID `0xA0820000`） |
| 总线 | i2c0，地址 0x40，中断 PB5，使能 PH1 |
| 固件 | `/lib/firmware/silead/gsl1680-a082-q8-700.fw` |
| DTB 量程 | `touchscreen-size-x/y = <970 628>` |
| 单点 | `silead,max-fingers = <1>` |
| 供电 | `vddio-supply` 和 `avdd-supply` 都指向 LDO_IO1（phandle 0x5e） |

`TOUCHSCREEN_SILEAD` 在新内核里本来就编好了，**不需要重编内核**，只改 DTB + 固件。

## DTB 需要动的节点

```dts
&i2c0 {
    touchscreen@40 {
        compatible = "silead,gsl1680";
        reg = <0x40>;
        status = "okay";
        firmware-name = "silead/gsl1680-a082-q8-700.fw";
        touchscreen-size-x = <970>;
        touchscreen-size-y = <628>;
        vddio-supply = <&reg_ldo_io1>;
        avdd-supply  = <&reg_ldo_io1>;
        power-gpios  = <&pio 7 1 GPIO_ACTIVE_HIGH>;
        silead,max-fingers = <1>;
    };
};
```

改完用 `images/fix_dtb_touch.py`（或项目里的 `patches/dtb/` 里那几份）反编译 dts 再改，
`dtc` 编回 dtb，经串口 base64 传到设备覆盖 `/boot/sun8i-a23-q8-tablet.dtb`（保留 `dtb.bak`）。

## 两个必须知道的坑

### 1. 固件加载不到（error -2）

silead_ts 在 initcall 阶段 probe（约 1.6 s），那时 rootfs 还没挂载，
`/lib/firmware` 不存在 → `Direct firmware load failed with error -2`。

不用重编内核，系统起来后手动 rebind 一次即可：

```sh
echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/unbind
echo 0-0040 > /sys/bus/i2c/drivers/silead_ts/bind
```

固化成一个 init 脚本 `/etc/init.d/silead-reprobe`（`after bootmisc; before xorg`），
内部就是上面两行 + 轮询 `/sys/class/input/input*/name` 等 `silead_ts` 出现。

### 2. 报两个触点导致点偏左

a082 原厂固件每次上报 2 个触点（s0≈240、s1≈840，固定相差约 600），
libinput 取第一个 → 指针永远落在手指左边很远，dmesg 里有
`More touches reported then supported 2 > 1`。

两层解法叠加：

1. 换 `gsl1680-a082-q8-700.fw`（单点、坐标线性）
2. DTB 加 `silead,max-fingers = <1>` 硬限单点

## 量程为什么是 970×628 而不是 800×480

驱动上报的是触摸面板原始量程，内核再按 `touchscreen-size-x/y` 线性映射到屏幕坐标。
直接用 800/480 会导致手指按屏幕下方时坐标超出边界（Y 报 553 > 480）。
按 970×628 标定后跟手。

## 自检

```sh
dmesg | grep -i silead          # 看 chip ID 和固件名
cat /sys/class/input/input*/name | grep -i silead
evtest /dev/input/eventX        # 看单点还是双点
```
