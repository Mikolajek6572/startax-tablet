#!/bin/bash
# Wydaje nowa wersje pulpitu Startax: bash tools/wydanie.sh 0.2.1 "co nowego"
# Wersja musi sie zgadzac z `readonly property string version` w shell/startax.qml.
set -e
V="$1"; NOTES="${2:-Startax OS $1}"
cd "$(dirname "$0")/.."
[ -n "$V" ] || { echo "podaj wersje"; exit 1; }
grep -q "readonly property string version: \"$V\"" shell/startax.qml || { echo "shell/startax.qml ma inna wersje niz $V"; exit 1; }
python3 -m py_compile updater/startax-update.py
mkdir -p dist
# paczka = pulpit + program aktualizacji (sam sie podmienia) + latka unity8 i tapeta (wgrywane przez program aktualizacji)
P=dist/paczka; rm -rf $P; cp -r shell $P
cp updater/startax-update.py tools/patch-unity8-v3.py system/tapeta.png $P/
T="tar --sort=name --owner=0 --group=0 --numeric-owner -czf"
$T "dist/startax-shell-$V.tar.gz" -C $P .
cp $P/startax.qml $P/sartax.qml          # dla starego ukladu ~/sartax (tablety sprzed migracji)
$T "dist/sartax-shell-$V.tar.gz" -C $P .
rm -rf $P
gh release create "v$V" "dist/startax-shell-$V.tar.gz" "dist/sartax-shell-$V.tar.gz" --repo Mikolajek6572/startax-tablet --title "Startax OS $V" --notes "$NOTES"
