#!/bin/sh
set -e
cp /tmp/mc-quit.py /tmp/mc-shot.py /tmp/mckey.py /opt/mc/
sed -i 's/\r$//' /opt/mc/mc-quit.py /opt/mc/mc-shot.py /opt/mc/mckey.py
chmod 755 /opt/mc/mc-quit.py /opt/mc/mc-shot.py /opt/mc/mckey.py

cp /tmp/mc-beta173 /opt/mc/mc-beta173.new
sed -i 's/\r$//' /opt/mc/mc-beta173.new
sh -n /opt/mc/mc-beta173.new
cp -a /opt/mc/mc-beta173 /opt/mc/mc-beta173.bak-profile
mv /opt/mc/mc-beta173.new /opt/mc/mc-beta173
chmod 755 /opt/mc/mc-beta173

echo short > /root/.mc-profile
echo 1080 > /root/.wiliwili-base-width

echo "--- profile ---"
cat /root/.mc-profile
echo "--- wiliwili width ---"
cat /root/.wiliwili-base-width
echo "--- python Xlib ---"
python3 -c 'import Xlib; print("XlibOK")' 2>&1
python3 -c 'from PIL import Image; print("PIL OK")' 2>&1
echo "--- files ---"
ls -l /opt/mc/
echo DEPLOY_DONE
