import QtQuick 2.9
import QtQuick.LocalStorage 2.0

// Startax OS - warstwa nad aplikacjami: sposoby wyjscia do pulpitu Startax.
// Ustawienia czyta z tej samej bazy co pulpit (Ustawienia > Wyjscie z aplikacji).
// Gesty sa na zwyklych MouseArea (bez SwipeArea i modulow unity8), zeby warstwa zawsze sie wczytala.
// Stan zapisuje w bazie ("ovStan"), a pulpit pokazuje go w Ustawieniach > Informacje.
Item {
    id: ov
    anchors.fill: parent

    // od powloki (Shell.qml)
    property bool appOpen: false
    property real edgeSize: 24
    property var goHome: null

    // ustawienia
    property bool exitLeft: true
    property bool exitBottom: true
    property bool exitButton: false
    readonly property color accent: "#7ff5c8"
    readonly property color red: "#ff5a5a"
    readonly property real edge: Math.max(edgeSize, 36)
    property string lastGesture: "brak"

    function db() { return LocalStorage.openDatabaseSync("SartaXPodglad", "1.0", "SartaX", 10000) }
    function loadPrefs() {
        db().transaction(function(tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS kv(k TEXT PRIMARY KEY, v TEXT)")
            function get(k, d) {
                var q = tx.executeSql("SELECT v FROM kv WHERE k = ?", [k])
                return q.rows.length ? q.rows.item(0).v : d
            }
            exitLeft = get("exitLeft", "1") === "1"
            exitBottom = get("exitBottom", "1") === "1"
            exitButton = get("exitButton", "0") === "1"
            btn.x = parseFloat(get("btnX", "-1")); btn.y = parseFloat(get("btnY", "-1"))
        })
        if (btn.x < 0 || btn.x > width - btn.width) btn.x = width - btn.width - 24
        if (btn.y < 0 || btn.y > height - btn.height) btn.y = height * 0.6
        report()
    }
    function put(k, v) {
        try { db().transaction(function(tx) { tx.executeSql("INSERT OR REPLACE INTO kv VALUES(?, ?)", [k, v]) }) } catch (e) {}
    }
    function saveBtn() { put("btnX", String(btn.x)); put("btnY", String(btn.y)) }
    // stan warstwy dla Ustawien > Informacje (pomaga znalezc, czemu gest nie dziala)
    function report() {
        put("ovStan", JSON.stringify({ v: "0.5.6", at: Date.now(), app: appOpen, home: !!goHome,
                                       w: Math.round(width), h: Math.round(height), gest: lastGesture,
                                       lewo: exitLeft, dol: exitBottom, przycisk: exitButton }))
    }
    onAppOpenChanged: if (appOpen) loadPrefs(); else report()
    Component.onCompleted: loadPrefs()

    function home(how) {
        lastGesture = how + " " + Qt.formatTime(new Date(), "hh:mm:ss")
        flash.restart()
        if (goHome) goHome()
        report()
    }

    // ---------- gest od lewej krawedzi ----------
    MouseArea {
        id: leftEdge
        enabled: ov.appOpen && ov.exitLeft
        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
        anchors.topMargin: ov.height * 0.08          // gorny rog zostaje dla paska
        width: ov.edge
        preventStealing: true
        property real startX: 0
        property real distance: 0
        property bool dragging: false
        onPressed: { startX = mouse.x; distance = 0; dragging = true }
        onPositionChanged: distance = Math.max(0, mouse.x - startX)
        onReleased: { dragging = false; if (distance > ov.width * 0.10) ov.home("lewo"); distance = 0 }
        onCanceled: { dragging = false; distance = 0 }
    }
    // podglad gestu: mietowa poswiata, ktora rosnie z palcem
    Rectangle {
        visible: leftEdge.dragging && leftEdge.distance > 4
        x: -width / 2; anchors.verticalCenter: parent.verticalCenter
        width: Math.min(leftEdge.distance * 1.4, ov.width * 0.5); height: width
        radius: width / 2
        color: ov.accent
        opacity: Math.min(leftEdge.distance / (ov.width * 0.10), 1) * 0.35
    }
    Text {
        visible: leftEdge.dragging && leftEdge.distance > ov.width * 0.10
        x: 30; anchors.verticalCenter: parent.verticalCenter
        text: "Startax"; color: "#03140c"; font.bold: true; font.pixelSize: 40
    }

    // ---------- gest od dolu ----------
    MouseArea {
        id: bottomEdge
        enabled: ov.appOpen && ov.exitBottom
        anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
        anchors.leftMargin: ov.edge; anchors.rightMargin: ov.edge   // rogi zostaja dla innych gestow
        height: ov.edge
        preventStealing: true
        property real startY: 0
        property real distance: 0
        property bool dragging: false
        onPressed: { startY = mouse.y; distance = 0; dragging = true }
        onPositionChanged: distance = Math.max(0, startY - mouse.y)
        onReleased: { dragging = false; if (distance > ov.height * 0.08) ov.home("dol"); distance = 0 }
        onCanceled: { dragging = false; distance = 0 }
    }
    Rectangle {   // pasek, ktory podnosi sie z palcem
        visible: ov.appOpen && ov.exitBottom
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 18 - Math.min(bottomEdge.dragging ? bottomEdge.distance : 0, ov.height * 0.25)
        width: bottomEdge.dragging ? 260 : 160; height: 10; radius: 5
        color: bottomEdge.dragging && bottomEdge.distance > ov.height * 0.08 ? ov.accent : "#88ffffff"
        Behavior on width { NumberAnimation { duration: 150 } }
    }

    // ---------- plywajacy przycisk Startax ----------
    Item {
        id: btn
        width: 110; height: 110
        visible: ov.appOpen && ov.exitButton
        opacity: bma.drag.active ? 1 : 0.8
        Rectangle {
            anchors.fill: parent; radius: width / 2
            color: "#e006231a"; border.color: ov.accent; border.width: 4
            scale: bma.pressed ? 0.88 : 1
            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
            Rectangle { anchors.centerIn: parent; width: parent.width * 0.6; height: 10; radius: 5; color: ov.accent }
            Rectangle { anchors.centerIn: parent; width: 10; height: parent.height * 0.6; radius: 5; color: "#2bb673" }
            Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: ov.red }
        }
        MouseArea {
            id: bma
            anchors.fill: parent
            drag.target: btn
            drag.minimumX: 0; drag.maximumX: ov.width - btn.width
            drag.minimumY: 0; drag.maximumY: ov.height - btn.height
            property bool moved: false
            onPressed: moved = false
            onPositionChanged: moved = true
            onReleased: {
                if (moved) {   // przyklej do blizszej krawedzi
                    btn.x = btn.x + btn.width / 2 < ov.width / 2 ? 16 : ov.width - btn.width - 16
                    ov.saveBtn()
                } else ov.home("przycisk")
            }
        }
        Behavior on x { enabled: !bma.drag.active; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
    }

    // blysk przy powrocie do pulpitu
    Rectangle {
        id: flashRect
        anchors.fill: parent
        color: ov.accent
        opacity: 0
        SequentialAnimation on opacity {
            id: flash
            running: false
            NumberAnimation { to: 0.18; duration: 90 }
            NumberAnimation { to: 0; duration: 260 }
        }
    }
}
