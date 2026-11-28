#!/bin/bash
# 加 -DUSE_GLES2=1 重编 wiliwili：让 SDL 平台走 GLES2 上下文 + nvgCreateGLES2
# （lima/Mali400 只有 GLES2；默认分支会按桌面 GL3.2 core 创建，失败后 nvgCreateFont 空指针崩溃）
# 同时保留 -Wl,--wrap=gladLoadGLLoader 的 FBO 补丁
set -u
H=/opt/armhf-host
S=/root/sys-buster
SRC=/root/wiliwili
BUILD=$SRC/build-armhf
INC=/opt/armhf-inc
EXT=/opt/armhf-ext

export LD_LIBRARY_PATH=$H
export PATH=/opt/armhf-tc/usr/bin:$PATH
CC=/opt/armhf-tc/usr/bin/arm-linux-gnueabihf-gcc-8
CXX=/opt/armhf-tc/usr/bin/arm-linux-gnueabihf-g++-8

FLAGS_COMMON="-O2 -DUSE_GLES2=1 -DCURL_PROGRESSFUNC_CONTINUE=0x10000001 -Dcurl_multi_poll=curl_multi_wait -I$INC -I/opt/sdl214/usr/include/arm-linux-gnueabihf -L$EXT"

echo "=== reconfigure with USE_GLES2 ==="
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
  -DCMAKE_EXE_LINKER_FLAGS="-L$EXT -pthread -static-libstdc++ -static-libgcc -Wl,--as-needed -Wl,--allow-shlib-undefined -lgssapi_krb5 -lcom_err -lkrb5 -lk5crypto -lkrb5support -Wl,--wrap=gladLoadGLLoader /root/wbd_fbo_wrap.o" \
  -DCMAKE_FIND_ROOT_PATH="$S" \
  -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY \
  -DCMAKE_PREFIX_PATH="$S/usr" \
  > /root/gles2-cfg.log 2>&1
echo "CONFIGURE_RC=$?"
tail -5 /root/gles2-cfg.log

cd "$BUILD" || exit 1
ninja -j8 > /root/ninja11.log 2>&1
echo "NINJA_RC=$?"
grep -m3 -E "error:|undefined reference" /root/ninja11.log
ls -lh wiliwili 2>/dev/null
