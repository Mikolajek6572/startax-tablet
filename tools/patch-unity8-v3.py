#!/usr/bin/env python3
"""Startax etap 3 (na unity8 po patch-unity8.py i patch-unity8-v2.py):
- pasek na gorze w kolorach Startax (ciemna zielen, mietowa kreska) z napisem Startax po lewej
- ekran startowy (blokada / powitanie): tapeta Startax i napis Startax OS zamiast wygladu Ubuntu
Uzycie: patch-unity8-v3.py <katalog unity8> [/usr/share/startax]"""
import os
import sys

root = sys.argv[1]
share = sys.argv[2] if len(sys.argv) > 2 else '/usr/share/startax'


def patch(rel, pairs):
    p = os.path.join(root, rel)
    s = open(p, encoding='utf-8').read()
    if 'startax-v3' in s:
        print('juz v3:', rel)
        return
    for old, new in pairs:
        if s.count(old) != 1:
            sys.exit('NIE ZNALAZLEM (%d) w %s:\n%s' % (s.count(old), rel, old))
        s = s.replace(old, new)
    open(p, 'w', encoding='utf-8', newline='\n').write(s)
    print('ok:', rel)


patch('Panel/Panel.qml', [(
'''        Rectangle {
            id: panelAreaBackground
            color: callHint.visible ? theme.palette.normal.activity : theme.palette.normal.background
''',
'''        Rectangle {
            id: panelAreaBackground
            // startax-v3: pasek w kolorach Startax
            color: callHint.visible ? theme.palette.normal.activity : "#06231a"
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                height: units.dp(2)
                color: "transparent"
                Row {
                    anchors.fill: parent
                    Rectangle { width: parent.width * 0.45; height: parent.height; color: "#7ff5c8" }
                    Rectangle { width: parent.width * 0.4; height: parent.height; color: "#3ddc84" }
                    Rectangle { width: parent.width * 0.15; height: parent.height; color: "#ff5a5a" }
                }
                opacity: 0.8
            }
            Text {
                anchors.left: parent.left; anchors.leftMargin: units.gu(1.5)
                anchors.verticalCenter: parent.verticalCenter
                visible: !callHint.visible && rowLabel.text === ""
                text: "Starta<font color='#ff5a5a'>x</font>"
                textFormat: Text.StyledText
                color: "#7ff5c8"; font.bold: true; font.pixelSize: parent.height * 0.6
            }
'''), (
'''                color: theme.palette.selected.backgroundText
                text: (root.partialWidth && !callHint.visible) ? PanelState.title : ""''',
'''                color: "#e8fff6"
                text: (root.partialWidth && !callHint.visible) ? PanelState.title : ""''')])

patch('Shell.qml', [(
'''        candidates: [
            AccountsService.backgroundFile,''',
'''        // startax-v3: tapeta Startax na ekranie startowym
        candidates: [
            "file://%s/tapeta.png",
            AccountsService.backgroundFile,''' % share)])

patch('Greeter/CoverPage.qml', [(
'''    // Darkens wallpaper so that we can read text on it and see infographic
    Rectangle {
        id: backgroundShade''',
'''    // startax-v3: napis Startax OS na ekranie startowym
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: units.gu(9)
        spacing: units.gu(0.5)
        z: 1
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Starta<font color='#ff5a5a'>x</font>"
            textFormat: Text.StyledText
            color: "#7ff5c8"; font.bold: true; font.pixelSize: units.gu(5)
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "przesun w gore, zeby wejsc"
            color: "#8fbfa9"; font.pixelSize: units.gu(1.8)
        }
    }

    // Darkens wallpaper so that we can read text on it and see infographic
    Rectangle {
        id: backgroundShade''')])
