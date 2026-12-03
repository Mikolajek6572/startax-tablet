#!/bin/bash
# Wydaje nowa wersje pulpitu SartaX: bash tools/wydanie.sh 0.2.1 "co nowego"
# Wersja musi sie zgadzac z `readonly property string version` w shell/sartax.qml.
set -e
V="$1"; NOTES="${2:-SartaX OS $1}"
cd "$(dirname "$0")/.."
[ -n "$V" ] || { echo "podaj wersje"; exit 1; }
grep -q "readonly property string version: \"$V\"" shell/sartax.qml || { echo "shell/sartax.qml ma inna wersje niz $V"; exit 1; }
mkdir -p dist
tar --sort=name --owner=0 --group=0 --numeric-owner -czf "dist/sartax-shell-$V.tar.gz" -C shell .
gh release create "v$V" "dist/sartax-shell-$V.tar.gz" --repo Mikolajek6572/sartax-tablet --title "SartaX OS $V" --notes "$NOTES"
