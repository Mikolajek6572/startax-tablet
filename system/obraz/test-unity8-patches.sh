#!/bin/bash
# Test: kopiuje unity8 z obrazu portu i naklada patche Startax v1-v3 (bez ruszania obrazu).
K=/mnt/c/Users/mikol/SartaXTablet/kernel
SHARE=${1:-/usr/share/startax}
cd /root/x606/sys
mountpoint -q mnt || mount -o loop,ro system.raw mnt
rm -rf /root/x606/u8test
cp -r mnt/usr/share/unity8 /root/x606/u8test
umount mnt
python3 $K/patch-unity8-v2.py /root/x606/u8test
python3 $K/patch-unity8-v3.py /root/x606/u8test $SHARE
grep -c "startax-v3" /root/x606/u8test/Shell.qml /root/x606/u8test/Panel/Panel.qml /root/x606/u8test/Greeter/CoverPage.qml
