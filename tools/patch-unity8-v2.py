#!/usr/bin/env python3
"""Startax etap 2 (na unity8 juz przerobionym przez patch-unity8.py):
- warstwa nad apkami z /usr/share/startax/overlay.qml (gesty/przycisk wyjscia, aktualizowana z GitHuba)
- pulpit chowany i usypiany, gdy apka zaslania ekran (oszczednosc GPU/baterii)
Uzycie: patch-unity8-v2.py <katalog z Shell.qml i Stage/Stage.qml>"""
import os
import sys

root = sys.argv[1]


def patch(rel, pairs):
    p = os.path.join(root, rel)
    s = open(p, encoding='utf-8').read()
    if 'startax-v2' in s:
        print('juz v2:', rel)
        return
    for old, new in pairs:
        if s.count(old) != 1:
            sys.exit('NIE ZNALAZLEM (%d) w %s:\n%s' % (s.count(old), rel, old))
        s = s.replace(old, new)
    open(p, 'w', encoding='utf-8', newline='\n').write(s)
    print('ok:', rel)


patch('Shell.qml', [(
'''        // startax: gest od lewej krawedzi = powrot do pulpitu Startax
        SwipeArea {
            objectName: "startaxHomeEdge"
            direction: Direction.Rightwards
            enabled: !greeter.shown && !shell.atDesktop
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: shell.edgeSize
            onDraggingChanged: if (!dragging && distance > units.gu(8)) stage.startaxHome()
        }
''',
'''        // startax-v2: warstwa Startax nad apkami (gesty i przycisk wyjscia, z aktualizacji)
        Loader {
            id: startaxOverlay
            objectName: "startaxOverlay"
            anchors.fill: parent
            source: "file:///usr/share/startax/overlay.qml"
            onLoaded: item.goHome = function() { stage.startaxHome(); }
        }
        Binding {
            target: startaxOverlay.item; property: "appOpen"
            value: stage.startaxAppOpen && !greeter.shown
            when: startaxOverlay.status === Loader.Ready
        }
        Binding {
            target: startaxOverlay.item; property: "edgeSize"
            value: shell.edgeSize
            when: startaxOverlay.status === Loader.Ready
        }
''')])

patch('Stage/Stage.qml', [
    ('''    // startax: przycisk home = schowaj apki i pokaz pulpit Startax
    function startaxHome() {''',
     '''    // startax-v2: czy jakas apka jest na ekranie (nie zminimalizowana)
    readonly property bool startaxAppOpen: {
        var n = appRepeater.count;
        for (var i = 0; i < n; i++) {
            var d = appRepeater.itemAt(i);
            if (d && !d.visuallyMinimized && !d.minimized) return true;
        }
        return false;
    }

    // startax: przycisk home = schowaj apki i pokaz pulpit Startax
    function startaxHome() {'''),
    ('''            asynchronous: true
            source: "file:///usr/share/startax/startax.qml"''',
     '''            asynchronous: true
            // startax-v2: chowany i usypiany pod apka (oszczednosc GPU)
            visible: !root.startaxAppOpen || priv.goneToSpread || rightEdgeDragArea.dragging
            source: "file:///usr/share/startax/startax.qml"'''),
    ('''            onLoaded: {
                item.embedded = true;''',
     '''            onLoaded: {
                if (item.hasOwnProperty("shown")) item.shown = Qt.binding(function() { return startaxHome.visible; });
                item.embedded = true;'''),
])
