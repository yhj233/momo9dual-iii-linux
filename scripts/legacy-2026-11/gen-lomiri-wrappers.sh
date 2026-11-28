#!/bin/bash
# 为 chroot 里的 DBus session services 生成"宿主 namespace 直跑"包装
set -eu
R=/opt/phosh/rootfs
W=/usr/local/lib/lomiri/bin
S=/usr/local/share/dbus-1/services
LIBPATH="$R/lib/arm-linux-gnueabihf:$R/usr/lib/arm-linux-gnueabihf:$R/usr/lib/arm-linux-gnueabihf/pulseaudio:$R/usr/lib/arm-linux-gnueabihf/lomiri"

mkdir -p "$W" "$S"

for f in "$R"/usr/share/dbus-1/services/*.service; do
  name=$(basename "$f")
  exec_line=$(grep -m1 '^Exec=' "$f" | sed 's/^Exec=//') || continue
  prog=$(printf '%s' "$exec_line" | awk '{print $1}')
  case "$prog" in
    /*) ;;
    *) continue ;;
  esac
  base=$(basename "$prog")

  cat > "$W/$base" <<EOF
#!/bin/sh
exec "$R/lib/ld-linux-armhf.so.3" --library-path "$LIBPATH" "$R$prog" "\$@"
EOF
  chmod +x "$W/$base"

  sed "s|^Exec=$prog|Exec=$W/$base|" "$f" > "$S/$name"
done

echo "wrappers: $(ls "$W" | wc -l)"
echo "services: $(ls "$S" | wc -l)"
echo "--- dconf now ---"
grep '^Exec=' "$S/ca.desrt.dconf.service"
