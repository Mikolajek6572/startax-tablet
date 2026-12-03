#!/bin/bash
# Sklada system Startax z obrazu portu UBports: modem (ofono binder) + logi diag + pulpit Startax w unity8
# (pulpit pod apkami, warstwa wyjscia z apek, ladowarki aktualizacji z GitHuba).
set -e
W=/root/x606/sys; mkdir -p $W/mnt; cd $W
K=/mnt/c/Users/mikol/SartaXTablet/kernel
R=/mnt/c/Users/mikol/SartaXTablet/sartax-tablet
mountpoint -q mnt && umount mnt
simg2img /mnt/c/Users/mikol/SartaXTablet/ubports/out/system.img system.raw
mount -o loop system.raw mnt
trap 'umount $W/mnt 2>/dev/null || true' EXIT

# 1) modem + uslugi Startax
cp mnt/etc/ofono/ril_subscription.conf mnt/etc/ofono/ril_subscription.conf.orig
tr -d '\r' < $K/ril_subscription.conf > mnt/etc/ofono/ril_subscription.conf
tr -d '\r' < $K/startax-diag.conf > mnt/etc/init/startax-diag.conf
tr -d '\r' < $K/startax-dev.conf > mnt/etc/init/startax-dev.conf
chmod 644 mnt/etc/ofono/ril_subscription.conf mnt/etc/init/startax-diag.conf mnt/etc/init/startax-dev.conf

# 2) pulpit Startax: ladowarki + wersja wbudowana
S=mnt/usr/share/startax
mkdir -p $S
tr -d '\r' < $R/bootstrap/startax.qml > $S/startax.qml
tr -d '\r' < $R/bootstrap/overlay.qml > $S/overlay.qml
tr -d '\r' < $R/shell/startax.qml > $S/builtin.qml
tr -d '\r' < $R/shell/overlay.qml > $S/builtin-overlay.qml
tr -d '\r' < $R/shell/gadajka.qml > $S/gadajka.qml
tr -d '\r' < $R/shell/sklep.qml > $S/sklep.qml
cp $R/system/tapeta.png $S/tapeta.png
cp $R/shell/ikona.svg $S/ikona.svg
chmod 755 $S; chmod 644 $S/*
python3 $K/patch-unity8.py $W/mnt
python3 $K/patch-unity8-v2.py $W/mnt/usr/share/unity8
python3 $K/patch-unity8-v3.py $W/mnt/usr/share/unity8 /usr/share/startax
grep -n "startax" mnt/usr/share/unity8/Shell.qml mnt/usr/share/unity8/Stage/Stage.qml | head

umount mnt; trap - EXIT
e2fsck -fn system.raw | tail -1
img2simg system.raw $K/system-startax.img
ls -la $K/system-startax.img
# Po flashu: updater do domu phablet -> ~/startax/updater/startax-update.py + ~/.config/upstart/startax-update.conf
