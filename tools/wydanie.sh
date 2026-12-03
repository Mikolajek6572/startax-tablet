#!/bin/bash
# Wydaje nowa wersje pulpitu Startax: bash tools/wydanie.sh 0.2.1 "co nowego"
# Wersja musi sie zgadzac z `readonly property string version` w shell/startax.qml.
set -e
V="$1"; NOTES="${2:-Startax OS $1}"
cd "$(dirname "$0")/.."
[ -n "$V" ] || { echo "podaj wersje"; exit 1; }
grep -q "readonly property string version: \"$V\"" shell/startax.qml || { echo "shell/startax.qml ma inna wersje niz $V"; exit 1; }
mkdir -p dist
tar --sort=name --owner=0 --group=0 --numeric-owner -czf "dist/startax-shell-$V.tar.gz" -C shell .
gh release create "v$V" "dist/startax-shell-$V.tar.gz" --repo Mikolajek6572/startax-tablet --title "Startax OS $V" --notes "$NOTES"
