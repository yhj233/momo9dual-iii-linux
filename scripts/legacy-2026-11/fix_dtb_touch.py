import re, sys, os

BASE = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(BASE, 'cur.dts')
s = open(src, encoding='utf-8').read()

# ---------- 1. enable touchscreen node ----------
old_ts = """			touchscreen@0 {
				interrupt-parent = <0x08>;
				interrupts = <0x01 0x05 0x02>;
				pinctrl-names = "default";
				pinctrl-0 = <0x19>;
				power-gpios = <0x08 0x07 0x01 0x00>;
				status = "disabled";
				phandle = <0x46>;
			};"""

new_ts = """			touchscreen@0 {
				interrupt-parent = <0x08>;
				interrupts = <0x01 0x05 0x02>;
				pinctrl-names = "default";
				pinctrl-0 = <0x19>;
				power-gpios = <0x08 0x07 0x01 0x00>;
				reg = <0x40>;
				compatible = "silead,gsl1680";
				firmware-name = "gsl1680-a082-q8-700.fw";
				touchscreen-size-x = <960>;
				touchscreen-size-y = <640>;
				vddio-supply = <0x5e>;
				avdd-supply = <0x5e>;
				status = "okay";
				phandle = <0x46>;
			};"""

if old_ts not in s:
    print('ERROR: touchscreen node pattern not found')
    sys.exit(1)
s = s.replace(old_ts, new_ts)
print('[ok] touchscreen node enabled with silead,gsl1680 @0x40')

# ---------- 2. ldo_io1 always on ----------
old_ldo = """					ldo_io1 {
						regulator-name = "vcc-touchscreen";
						status = "okay";
						regulator-min-microvolt = <0x325aa0>;
						regulator-max-microvolt = <0x325aa0>;
						phandle = <0x5e>;
					};"""

new_ldo = """					ldo_io1 {
						regulator-name = "vcc-touchscreen";
						status = "okay";
						regulator-min-microvolt = <0x325aa0>;
						regulator-max-microvolt = <0x325aa0>;
						regulator-always-on;
						phandle = <0x5e>;
					};"""

if old_ldo not in s:
    print('WARN: ldo_io1 pattern not found, skipping always-on')
else:
    s = s.replace(old_ldo, new_ldo)
    print('[ok] ldo_io1 (vcc-touchscreen) -> regulator-always-on')

# ---------- 3. keep alias path valid (node name unchanged) ----------
assert 'touchscreen = "/soc@1c00000/i2c@1c2ac00/touchscreen@0";' in s, 'alias missing'
print('[ok] alias path unchanged (node name kept as touchscreen@0)')

out = os.path.join(BASE, 'ts_fixed.dts')
open(out, 'w', encoding='utf-8').write(s)
print('written ' + out)
