#!/bin/bash
# Auto-resolve dts includes and compile A23 dtb via WSL dtc
cd /c/Users/USER/WorkBuddy/2026-11-20-19-12-22/images
P='env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY -u ALL_PROXY -u all_proxy'
DTSBASE="https://raw.githubusercontent.com/torvalds/linux/v6.1/arch/arm/boot/dts"
BINDBASE="https://raw.githubusercontent.com/torvalds/linux/v6.1/include/dt-bindings"

fetch() {
  local rel="$1" dst="$2"
  for host in gh-proxy.com gh-proxy.org ghproxy.net; do
    $P curl -sL --noproxy '*' --max-time 25 -o "$dst" "https://$host/$rel" 2>/dev/null
    sz=$(stat -c%s "$dst" 2>/dev/null)
    if [ "${sz:-0}" -gt 100 ]; then echo "  fetched $rel ($sz)"; return 0; fi
  done
  echo "  FAILED $rel"; rm -f "$dst"; return 1
}

for round in $(seq 1 15); do
  echo "===== ROUND $round ====="
  result=$(wsl -d Ubuntu-20.04 --exec bash -lc "cd /tmp/a23dts && cp -r /mnt/c/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/dts/* . 2>/dev/null; rm -rf inc; mkdir -p inc/dt-bindings; cp -r bindings/* inc/dt-bindings/ 2>/dev/null; cpp -nostdinc -I . -I inc -undef -x assembler-with-cpp sun8i-a23-q8-tablet.dts sun8i-a23-q8-tablet.pre.dts 2>&1 | grep -iE 'fatal error|No such file' | head -3")
  if [ -z "$result" ]; then
    echo "Preprocess OK, compiling..."
    wsl -d Ubuntu-20.04 --exec bash -lc "cd /tmp/a23dts && dtc -I dts -O dtb -o sun8i-a23-q8-tablet.dtb sun8i-a23-q8-tablet.pre.dts 2>&1 | head -10; ls -l sun8i-a23-q8-tablet.dtb; strings sun8i-a23-q8-tablet.dtb | grep -iE 'Q8 A23|allwinner,sun8i-a23|q8-a23' | head -5"
    break
  fi
  echo "$result"
  missing=$(echo "$result" | sed -nE "s/.*fatal error: ([^:]+): No such file.*/\1/p" | head -1)
  echo "  -> missing: $missing"
  case "$missing" in
    dt-bindings/*) fetch "$BINDBASE/${missing#dt-bindings/}" "dts/bindings/${missing#dt-bindings/}" ;;
    *event-codes*) fetch "$BINDBASE/input/$missing" "dts/bindings/input/$missing" ;;
    *) fetch "$DTSBASE/$missing" "dts/$missing" ;;
  esac
done
