#!/bin/bash
# wiliwili 交叉编译：buster gcc-8 交叉工具链 + buster armhf sysroot（头文件隔离，避免 glibc 头重复）
set -u
TC=/opt/armhf-tc
EXT=/opt/armhf-ext
INC=/opt/armhf-inc
H=/opt/armhf-host
S=/root/sys-buster
SRC=/root/wiliwili
BUILD=$SRC/build-armhf
LOG=/root/wili-build.log

# 只暴露 buster 的 isl/gmp/mpfr/mpc/bfd，绝不暴露 libstdc++（会把宿主 cmake 打断）
rm -rf "$H"; mkdir -p "$H"
for l in libisl.so.19 libgmp.so.10 libmpfr.so.6 libmpc.so.3 \
         libbfd-2.31.1-armhf.so libopcodes-2.31.1-armhf.so; do
  ln -sf /opt/armhf-tc/usr/lib/x86_64-linux-gnu/$l "$H/$l"
done
export LD_LIBRARY_PATH=$H
export PATH=$TC/usr/bin:$PATH
CC=$TC/usr/bin/arm-linux-gnueabihf-gcc-8
CXX=$TC/usr/bin/arm-linux-gnueabihf-g++-8

# 非 glibc 运行库软链（避免把 sysroot 的 libc 混进链接）
rm -rf "$EXT"; mkdir -p "$EXT"
for l in SDL2 mpv curl freetype GL EGL GLESv2 gbm drm webp z png harfbuzz fontconfig expat ass ssl crypto; do
  for f in "$S"/usr/lib/arm-linux-gnueabihf/lib$l.so "$S"/usr/lib/arm-linux-gnueabihf/lib$l.so.*; do
    [ -e "$f" ] || continue
    ln -sf "$f" "$EXT/"
  done
done

# 处理指向绝对路径 /lib/... 的软链（宿主上不存在）
ln -sf "$S/lib/arm-linux-gnueabihf/libz.so.1.2.11" "$EXT/libz.so" 2>/dev/null
ln -sf "$S/lib/arm-linux-gnueabihf/libcom_err.so.2" "$EXT/libcom_err.so" 2>/dev/null
ln -sf "$S/usr/lib/arm-linux-gnueabihf/libkrb5.so.3" "$EXT/libkrb5.so" 2>/dev/null
ln -sf "$S/usr/lib/arm-linux-gnueabihf/libk5crypto.so.3" "$EXT/libk5crypto.so" 2>/dev/null
ln -sf "$S/usr/lib/arm-linux-gnueabihf/libkrb5support.so.0" "$EXT/libkrb5support.so" 2>/dev/null
ln -sf "$S/usr/lib/arm-linux-gnueabihf/libgssapi_krb5.so.2" "$EXT/libgssapi_krb5.so" 2>/dev/null

# 头文件隔离：只放第三方头，不放 glibc 的 limits.h / sys/ 等
rm -rf "$INC"; mkdir -p "$INC"
for d in SDL2 mpv freetype2 libdrm openssl webp harfbuzz fontconfig \
         fribidi ass GL GLES2 GLES3 EGL KHR X11; do
  [ -d "$S/usr/include/$d" ] && ln -sfn "$S/usr/include/$d" "$INC/$d"
done
for f in gbm.h zlib.h expat.h; do
  [ -e "$S/usr/include/$f" ] && ln -sf "$S/usr/include/$f" "$INC/$f"
done
[ -d "$S/usr/include/arm-linux-gnueabihf/curl" ] && ln -sfn "$S/usr/include/arm-linux-gnueabihf/curl" "$INC/curl"
[ -e "$S/usr/include/arm-linux-gnueabihf/expat_config.h" ] && ln -sf "$S/usr/include/arm-linux-gnueabihf/expat_config.h" "$INC/expat_config.h"
# SDL2 用 2.0.14（与设备运行库一致），sysroot 里只有 2.0.9 的头
ln -sfn /opt/sdl214/usr/include/SDL2 "$INC/SDL2"
for f in /opt/sdl214/usr/lib/arm-linux-gnueabihf/libSDL2.so /opt/sdl214/usr/lib/arm-linux-gnueabihf/libSDL2-2.0.so.0; do
  ln -sf "$f" "$EXT/"
done
echo "inc=$(ls "$INC" | wc -l) lib=$(ls "$EXT" | wc -l)"

FLAGS_COMMON="-O2 -DCURL_PROGRESSFUNC_CONTINUE=0x10000001 -Dcurl_multi_poll=curl_multi_wait -I$INC -I/opt/sdl214/usr/include/arm-linux-gnueabihf -L$EXT"

echo "=== configure ===" | tee "$LOG"
rm -rf "$BUILD"
cmake -S "$SRC" -B "$BUILD" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DPLATFORM_DESKTOP=ON \
  -DUSE_SDL2=ON \
  -DUSE_SYSTEM_SDL2=OFF \
  -DSDL_X11=OFF -DSDL_WAYLAND=OFF -DSDL_KMSDRM=ON \
  -DUSE_SYSTEM_CURL=ON \
  -DPKG_CONFIG_EXECUTABLE=/usr/bin/pkg-config \
  -DCMAKE_C_COMPILER=$CC \
  -DCMAKE_CXX_COMPILER=$CXX \
  -DCMAKE_SYSTEM_NAME=Linux \
  -DCMAKE_SYSTEM_PROCESSOR=armv7l \
  -DCMAKE_C_FLAGS="$FLAGS_COMMON" \
  -DCMAKE_CXX_FLAGS="$FLAGS_COMMON" \
  -DCMAKE_EXE_LINKER_FLAGS="-L$EXT -pthread -static-libstdc++ -static-libgcc -Wl,--as-needed -Wl,--allow-shlib-undefined -lgssapi_krb5 -lcom_err -lkrb5 -lk5crypto -lkrb5support" \
  -DCMAKE_FIND_ROOT_PATH="$S" \
  -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY \
  -DCMAKE_PREFIX_PATH="$S/usr" \
  >> "$LOG" 2>&1
echo "CONFIGURE_RC=$?"
tail -4 "$LOG"
