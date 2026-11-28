#!/bin/bash
# Maemo Leste armhf-sunxi image - segmented parallel downloader (proxy-free)
set -u
URL="https://maedevu.maemo.org/images/sunxi/20230122/maemo-leste-1.0-armhf-sunxi-20230122.img.xz"
DEST="/c/Users/USER/WorkBuddy/2026-11-20-19-12-22/images/maemo-sunxi-20230122.img.xz"
TOTAL=399376264
CHUNK=4000000
N=$(( (TOTAL + CHUNK - 1) / CHUNK ))
SEGDIR="/tmp/mseg_maemo"
mkdir -p "$SEGDIR" "$(dirname "$DEST")"

download_seg() {
  i=$1
  s=$((i * CHUNK))
  e=$((s + CHUNK - 1))
  if [ $e -ge $TOTAL ]; then e=$((TOTAL - 1)); fi
  want=$((e - s + 1))
  name=$(printf '%04d' "$i")
  f="$SEGDIR/seg$name"
  have=$(stat -c%s "$f" 2>/dev/null || echo 0)
  if [ "$have" -eq "$want" ]; then return 0; fi
  for try in 1 2 3 4 5; do
    env -u http_proxy -u https_proxy -u HTTP_PROXY -u HTTPS_PROXY -u ALL_PROXY -u all_proxy \
      curl -sL --noproxy '*' --connect-timeout 20 --max-time 900 \
      -r "$s-$e" -o "$f.tmp" "$URL" 2>/dev/null
    got=$(stat -c%s "$f.tmp" 2>/dev/null || echo 0)
    if [ "$got" -eq "$want" ]; then
      mv "$f.tmp" "$f"
      return 0
    fi
    rm -f "$f.tmp"
  done
  echo "FAILED seg $name (want=$want got=$got)" >&2
  return 1
}
export -f download_seg
export URL TOTAL CHUNK SEGDIR

echo "Starting $N segments, 12 parallel..."
seq 0 $((N-1)) | xargs -P 12 -I{} bash -c 'download_seg {}'
rc=$?
if [ $rc -ne 0 ]; then echo "SOME SEGMENTS FAILED rc=$rc"; exit $rc; fi

echo "Concatenating..."
: > "$DEST.tmp"
for i in $(seq 0 $((N-1))); do
  cat "$SEGDIR/seg$(printf '%04d' "$i")" >> "$DEST.tmp" || exit 1
done
mv "$DEST.tmp" "$DEST"
echo "DONE: $DEST"
sha256sum "$DEST"
