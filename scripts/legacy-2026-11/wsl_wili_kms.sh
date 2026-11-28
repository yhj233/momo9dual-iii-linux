#!/bin/bash
# 修正 SDL KMSDRM 未启用：SDL 的 CMake 用 pkg-config 找 libdrm，
# 之前 pkg-config 指向宿主(x86)，检测失败 → SDL_KMSDRM 被强制 OFF。
# 这里把 pkg-config 指向 buster armhf sysroot，并全新重建（约 2 分钟）。
set -u
H=/opt/armhf-host
S=/root/sys-buster
SRC=/root/wiliwili
BUILD=$SRC/build-armhf
INC=/opt/armhf-inc
EXT=/opt/armhf-ext

export LD_LIBRARY_PATH=$H
export PATH=/opt/armhf-tc/usr/bin:$PATH
export PKG_CONFIG_LIBDIR="$S/usr/lib/arm-linux-gnueabihf/pkgconfig:$S/usr/share/pkgconfig"
export PKG_CONFIG_PATH="$PKG_CONFIG_LIBDIR"
export PKG_CONFIG_SYSROOT_DIR="$S"

CC=/opt/armhf-tc/usr/bin/arm-linux-gnueabihf-gcc-8
CXX=/opt/armhf-tc/usr/bin/arm-linux-gnueabihf-g++-8

echo "=== pkg-config 自检 ==="
pkg-config --exists libdrm && echo "libdrm: $(pkg-config --modversion libdrm)" || echo "libdrm: MISSING"
pkg-config --modversion gbm 2>/dev/null || echo "gbm: (无 pc，靠头文件)"

FLAGS_COMMON="-O2 -DUSE_GLES2=1 -DCURL_PROGRESSFUNC_CONTINUE=0x10000001 -Dcurl_multi_poll=curl_multi_wait -I$INC -I/opt/sdl214/usr/include/arm-linux-gnueabihf -L$EXT"

rm -rf "$BUILD"
echo "=== configure ==="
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
  -DCMAKE_EXE_LINKER_FLAGS="-L$EXT -pthread -static-libstdc++ -static-libgcc -Wl,--as-needed -Wl,--allow-shlib-undefined -lgssapi_krb5 -lcom_err -lkrb5 -lk5crypto -lkrb5support -Wl,--wrap=gladLoadGLLoader /root/wbd_fbo_wrap.o -ldrm" \
  -DCMAKE_FIND_ROOT_PATH="$S" \
  -DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
  -DCMAKE_FIND_ROOT_PATH_MODE_PACKAGE=ONLY \
  -DCMAKE_PREFIX_PATH="$S/usr" \
  > /root/kms-cfg.log 2>&1
echo "CONFIGURE_RC=$?"
grep -E "SDL_KMSDRM|SDL_X11|SDL_OPENGLES" /root/kms-cfg.log | head -5

cd "$BUILD" || exit 1
ninja -j8 > /root/ninja13.log 2>&1
echo "NINJA_RC=$?"
grep -m3 -E "error:|undefined reference" /root/ninja13.log
ls -lh wiliwili 2>/dev/null
