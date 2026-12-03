#!/usr/bin/env python3
"""Startax: wbudowuje pulpit Startax w powloke unity8 (warstwa pod oknami apek + przycisk home wraca do Startax)."""
import sys

root = sys.argv[1]  # zamontowany system, np. /root/x606/sys/mnt


def patch(rel, pairs):
    p = root + rel
    s = open(p, encoding='utf-8').read()
    if 'startax' in s:
        print('juz przerobione:', rel)
        return
    for old, new in pairs:
        if s.count(old) != 1:
            sys.exit('NIE ZNALAZLEM (%d) w %s:\n%s' % (s.count(old), rel, old))
        s = s.replace(old, new)
    open(p + '.orig', 'w', encoding='utf-8').write(open(p, encoding='utf-8').read())
    open(p, 'w', encoding='utf-8').write(s)
    print('ok:', rel)


STAGE_LOADER = '''            z: -2
        }

        // startax: pulpit Startax OS pod oknami aplikacji
        Loader {
            id: startaxHome
            objectName: "startaxHome"
            x: root.availableDesktopArea ? root.availableDesktopArea.x : 0
            y: root.availableDesktopArea ? root.availableDesktopArea.y : 0
            width: root.availableDesktopArea ? root.availableDesktopArea.width : parent.width
            height: root.availableDesktopArea ? root.availableDesktopArea.height : parent.height
            z: -1
            asynchronous: true
            source: "file:///usr/share/startax/startax.qml"
            onLoaded: {
                item.embedded = true;
                item.startApp = function(appId, args) {
                    if (args && args.length) root.applicationManager.startApplication(appId, args);
                    else priv.startApp(appId);
                };
            }
        }
'''

patch('/usr/share/unity8/Stage/Stage.qml', [
    ('''            source: root.background
            // Make sure it's the lowest item. Due to the left edge drag we sometimes need
            // to put the dash at -1 and we don't want it behind the Wallpaper
            z: -2
        }
''', '''            source: root.background
            // Make sure it's the lowest item. Due to the left edge drag we sometimes need
            // to put the dash at -1 and we don't want it behind the Wallpaper
''' + STAGE_LOADER),
    ('    function closeSpread() {',
     '    // startax: przycisk home = schowaj apki i pokaz pulpit Startax\n'
     '    function startaxHome() {\n'
     '        priv.goneToSpread = false;\n'
     '        priv.minimizeAllWindows();\n'
     '    }\n\n'
     '    function closeSpread() {'),
])

patch('/usr/share/unity8/Shell.qml', [
    ('''            if (!greeter.active) {
                launcher.toggleDrawer(false);''',
     '''            if (!greeter.active) {
                stage.startaxHome(); // startax: zamiast szuflady apek'''),
    # startax: bez lewego paska Ubuntu (i logo), wszystko w pulpicie Startax
    ('''            available: tutorial.launcherEnabled''',
     '''            available: false && tutorial.launcherEnabled // startax'''),
    ('''            lockedVisible: (lockedByUser || shell.atDesktop) && lockAllowed''',
     '''            lockedVisible: false // startax'''),
    ('''        Launcher {
            id: launcher''',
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

        Launcher {
            id: launcher'''),
])
