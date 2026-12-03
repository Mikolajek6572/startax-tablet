#!/bin/bash
# Przenosi tablet (phablet, obraz system-sartax3) na nazwe Startax bez flashowania.
# Odpalac NA TABLECIE jako phablet, z plikami repo w ~/startax-nowe/ (shell/, bootstrap/, updater/).
set -e
N=~/startax-nowe
cd ~
initctl --user stop sartax-update 2>/dev/null || true
if [ -d sartax ] && [ ! -L sartax ]; then mv sartax startax; ln -s startax sartax; fi
# ladowarki i wersja wbudowana w dev overlay (system nadal czyta /usr/share/sartax/sartax.qml i overlay.qml)
D=~/startax/dev/sartax
cp $N/bootstrap/startax.qml $D/sartax.qml
cp $N/bootstrap/overlay.qml $D/overlay.qml
cp $N/shell/startax.qml $D/builtin.qml
cp $N/shell/overlay.qml $D/builtin-overlay.qml
cp $N/shell/gadajka.qml $D/gadajka.qml
cp $N/shell/sklep.qml $D/sklep.qml
cp $N/system/tapeta.png $D/tapeta.png
# pasek na gorze i ekran startowy Startax (unity8 z dev overlay, system ma jeszcze /usr/share/sartax)
python3 $N/tools/patch-unity8-v3.py ~/startax/dev/unity8 /usr/share/sartax
cp $N/shell/ikona.svg $D/ikona.svg
# updater
mkdir -p ~/startax/updater
cp $N/updater/startax-update.py ~/startax/updater/
rm -f ~/startax/updater/sartax-update.py
rm -f ~/.config/upstart/sartax-update.conf
cp $N/updater/startax-update.conf ~/.config/upstart/
initctl --user reload-configuration 2>/dev/null || true
initctl --user start startax-update || true
rm -rf $N
echo gotowe
