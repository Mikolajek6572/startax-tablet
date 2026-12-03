import QtQuick 2.9

// Startax - Sklep: apki i gry z Jajferkaga. Te oznaczone "Startax" instaluje sie jednym stuknieciem
// (pobiera je program aktualizacji ~/startax/updater, sprawdza sume SHA-256 z GitHuba).
Rectangle {
    id: s
    color: "#04140d"
    property string api: "https://jajferkag-api.mikolaj1657.workers.dev"
    property color accent: "#7ff5c8"
    property string fontName: "Ubuntu"
    property real u: Math.min(width, height) / 1200
    property bool fx: true
    property var close: null
    property var startApp: null
    property string focusId: ""          // otworz od razu ta gre
    function dur(ms) { return fx ? ms : 0 }

    readonly property color cText: "#e8fff6"
    readonly property color cDim: "#8fbfa9"
    readonly property color cRed: "#ff5a5a"
    readonly property color cCard: "#0d2b20"
    readonly property var platNames: ({ windows: "Windows", macos: "macOS", linux: "Linux", startax: "Startax" })

    property var games: []
    property var installed: ({})        // id -> wersja
    property string err: ""
    property bool loading: true
    property int tab: 0                  // 0 na tablet, 1 wszystko
    property var open_: null             // szczegoly gry
    property bool folder: false          // otwarty folder "Aplikacje"
    function isApp(g) { return g.category === "aplikacje" }
    // lista: aplikacje (Notatnik, Kalkulator...) siedza w folderze, zeby nie mieszaly sie z grami
    function shown(t) {
        var list = games.filter(function(g) { return t === 1 || onTablet(g) })
        if (folder) return list.filter(isApp)
        var apps = list.filter(isApp)
        var rest = list.filter(function(g) { return !isApp(g) })
        if (apps.length) rest.unshift({ id: "__aplikacje", folder: true, title: "Aplikacje", apps: apps,
                                        short: apps.map(function(g) { return g.title }).join(", ") })
        return rest
    }
    property string busyId: ""
    property string msg: ""

    function plats(g) { return String(g.platforms || "windows").split(",").filter(function(p) { return platNames[p] }) }
    function onTablet(g) { return plats(g).indexOf("startax") >= 0 }

    function xhr(method, url, hdr, cb) {
        var x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE) return
            var d = null
            try { d = JSON.parse(x.responseText) } catch (e) {}
            cb(x.status, d)
        }
        x.open(method, url)
        if (hdr) x.setRequestHeader("X-Startax", "1")
        x.send()
    }
    function reload() {
        loading = true; err = ""
        xhr("GET", api + "/games", false, function(st, d) {
            loading = false
            if (st === 200 && d && d.games) {
                games = d.games
                if (focusId === "__aplikacje") { folder = true; focusId = "" }
                if (focusId) { var f = games.filter(function(g) { return g.id === focusId }); if (f.length) open_ = f[0]; focusId = "" }
            } else err = st === 0 ? "Brak internetu" : "Serwer: blad " + st
        })
        refreshInstalled()
    }
    function refreshInstalled() {
        xhr("GET", "http://127.0.0.1:8765/apps", false, function(st, d) {
            var m = {}
            if (d && d.apps) d.apps.forEach(function(a) { m[a.id] = a.version || "?" })
            installed = m
        })
    }
    function install(g) {
        if (busyId) return
        busyId = g.id; msg = "Pobieram " + g.title + "..."
        xhr("POST", "http://127.0.0.1:8765/app/install/" + g.id, true, function(st, d) {
            busyId = ""
            if (st === 0) msg = "Program aktualizacji nie odpowiada"
            else if (st === 404 || (d && d.error === "?")) msg = "Uruchom tablet ponownie - wtedy wejdzie nowy program aktualizacji i sklep zadziala"
            else msg = d && d.ok ? "Zainstalowano " + g.title : (d && d.error ? d.error : "Blad " + st)
            msgAnim.restart(); refreshInstalled()
        })
    }
    function remove(g) {
        xhr("POST", "http://127.0.0.1:8765/app/remove/" + g.id, true, function(st, d) {
            msg = d && d.ok ? "Usunieto " + g.title : "Nie udalo sie usunac"; msgAnim.restart(); refreshInstalled()
        })
    }
    function launch(g) { if (startApp) startApp("startax-app-" + g.id, null) }
    Component.onCompleted: reload()

    // ---------- gora ----------
    Rectangle {
        id: bar
        width: parent.width; height: 120 * u; z: 5; color: "#06231a"
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2 * u; color: "#1d5a43" }
        Rectangle {
            x: 20 * u; anchors.verticalCenter: parent.verticalCenter
            width: 90 * u; height: 90 * u; radius: 45 * u
            color: bk.pressed ? "#16473a" : "transparent"
            Text { anchors.centerIn: parent; anchors.verticalCenterOffset: -6 * u; text: "‹"; color: s.accent; font.pixelSize: 80 * u; font.family: s.fontName }
            MouseArea { id: bk; anchors.fill: parent; onClicked: s.open_ ? s.open_ = null : (s.folder ? s.folder = false : (s.close && s.close())) }
        }
        Text {
            x: 130 * u; anchors.verticalCenter: parent.verticalCenter
            text: s.open_ ? s.open_.title : (s.folder ? "Sklep Startax › Aplikacje" : "Sklep Startax")
            width: parent.width - 160 * u; elide: Text.ElideRight
            color: s.cText; font.pixelSize: 46 * u; font.bold: true; font.family: s.fontName
        }
    }

    // ---------- lista ----------
    Item {
        anchors.fill: parent; anchors.topMargin: bar.height
        opacity: s.open_ ? 0 : 1
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: s.dur(220) } }
        Row {
            id: tabs
            x: 24 * u; y: 20 * u; spacing: 16 * u
            Repeater {
                model: ["Na tablet", "Wszystkie z Jajferkaga"]
                Rectangle {
                    height: 84 * u; width: tt.width + 60 * u; radius: 42 * u
                    color: s.tab === index ? s.accent : "#0f3326"
                    Behavior on color { ColorAnimation { duration: s.dur(200) } }
                    Text { id: tt; anchors.centerIn: parent; text: modelData; color: s.tab === index ? "#03140c" : s.cText; font.pixelSize: 32 * u; font.bold: s.tab === index; font.family: s.fontName }
                    MouseArea { anchors.fill: parent; onClicked: s.tab = index }
                }
            }
        }
        GridView {
            id: grid
            anchors.fill: parent; anchors.topMargin: tabs.y + tabs.height + 20 * u
            leftMargin: 18 * u; rightMargin: 18 * u; bottomMargin: 40 * u
            cellWidth: (width - 36 * u) / (s.width > s.height ? 4 : 2)
            cellHeight: cellWidth * 0.56 + 230 * u
            clip: true
            model: { var t = s.tab; s.folder; return s.shown(t) }
            populate: Transition {
                enabled: s.fx
                SequentialAnimation {
                    PauseAnimation { duration: Math.max(0, Math.min(ViewTransition.index, 10)) * 35 }
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 280 }
                        NumberAnimation { property: "scale"; from: 0.8; to: 1; duration: 360; easing.type: Easing.OutBack }
                    }
                }
            }
            delegate: Item {
                width: grid.cellWidth; height: grid.cellHeight
                scale: gm.pressed ? 0.95 : 1
                Behavior on scale { NumberAnimation { duration: s.dur(140); easing.type: Easing.OutBack } }
                Rectangle {
                    anchors.fill: parent; anchors.margins: 14 * u; radius: 28 * u; clip: true
                    color: s.cCard; border.color: s.installed[modelData.id] || modelData.folder ? s.accent : "#1d5a43"; border.width: 2 * u
                    // folder: okladki 4 apek w kratce
                    Grid {
                        visible: !!modelData.folder
                        width: parent.width; height: parent.width * 0.56; columns: 2; padding: 10 * u; spacing: 8 * u
                        Repeater {
                            model: modelData.folder ? modelData.apps.slice(0, 4) : []
                            Rectangle {
                                width: (parent.width - 28 * u) / 2; height: (parent.height - 28 * u) / 2; radius: 14 * u; clip: true; color: "#16473a"
                                Image { anchors.fill: parent; source: modelData.has_cover ? s.api + "/games/" + modelData.id + "/cover" : ""; sourceSize.width: 320; asynchronous: true; fillMode: Image.PreserveAspectCrop }
                            }
                        }
                    }
                    Image {
                        id: cov
                        visible: !modelData.folder
                        width: parent.width; height: parent.width * 0.56
                        source: modelData.has_cover ? s.api + "/games/" + modelData.id + "/cover" : ""
                        sourceSize.width: 640; asynchronous: true; fillMode: Image.PreserveAspectCrop
                        Rectangle { anchors.fill: parent; color: "#16473a"; visible: cov.status !== Image.Ready && !modelData.folder
                            Text { anchors.centerIn: parent; text: modelData.title.charAt(0); color: s.accent; font.pixelSize: 90 * u; font.bold: true; font.family: s.fontName } }
                    }
                    Column {
                        x: 22 * u; y: cov.height + 14 * u; width: parent.width - 44 * u; spacing: 6 * u
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.folder ? "Folder: Aplikacje (" + modelData.apps.length + ")" : modelData.title; color: s.cText; font.pixelSize: 34 * u; font.bold: true; font.family: s.fontName }
                        Text { width: parent.width; elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap; text: modelData.short || ""; color: s.cDim; font.pixelSize: 24 * u; font.family: s.fontName; height: 64 * u }
                        Flow {
                            width: parent.width; spacing: 8 * u
                            Repeater {
                                model: modelData.folder ? [] : s.plats(modelData)
                                Rectangle {
                                    height: 38 * u; width: pt.width + 24 * u; radius: 10 * u
                                    color: modelData === "startax" ? Qt.rgba(0.5, 0.96, 0.78, 0.18) : "#16473a"
                                    Text { id: pt; anchors.centerIn: parent; text: s.platNames[modelData]; color: modelData === "startax" ? s.accent : s.cDim; font.pixelSize: 22 * u; font.bold: true; font.family: s.fontName }
                                }
                            }
                        }
                    }
                    MouseArea { id: gm; anchors.fill: parent; onClicked: modelData.folder ? s.folder = true : s.open_ = modelData }
                }
            }
        }
        Text {
            anchors.centerIn: parent
            visible: s.loading || s.err !== "" || (!grid.count && !s.loading)
            text: s.loading ? "Wczytuje sklep..." : s.err ? s.err + " - stuknij, zeby sprobowac znowu" : "Nic tu jeszcze nie ma na tablet"
            color: s.err ? s.cRed : s.cDim; font.pixelSize: 34 * u; font.family: s.fontName
            MouseArea { anchors.fill: parent; enabled: s.err !== ""; onClicked: s.reload() }
        }
    }

    // ---------- szczegoly ----------
    Flickable {
        id: det
        anchors.fill: parent; anchors.topMargin: bar.height
        contentHeight: dcol.height + 80 * u
        opacity: s.open_ ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: s.dur(260) } }
        property var g: s.open_ || {}
        Column {
            id: dcol
            width: parent.width; spacing: 24 * u
            Image {
                width: parent.width; height: width * 0.5
                source: det.g.has_cover ? s.api + "/games/" + det.g.id + "/cover" : ""
                sourceSize.width: 1280; asynchronous: true; fillMode: Image.PreserveAspectCrop
            }
            Column {
                x: 40 * u; width: parent.width - 80 * u; spacing: 18 * u
                Text { width: parent.width; wrapMode: Text.Wrap; text: det.g.title || ""; color: s.cText; font.pixelSize: 56 * u; font.bold: true; font.family: s.fontName }
                Text { width: parent.width; wrapMode: Text.Wrap; text: (det.g.official ? "MikroStudios" : (det.g.author_name || "")) + (det.g.downloads ? " · " + det.g.downloads + " pobran" : ""); color: s.cDim; font.pixelSize: 28 * u; font.family: s.fontName }
                Flow {
                    width: parent.width; spacing: 10 * u
                    Repeater {
                        model: det.g.id ? s.plats(det.g) : []
                        Rectangle {
                            height: 52 * u; width: dp.width + 36 * u; radius: 14 * u
                            color: modelData === "startax" ? Qt.rgba(0.5, 0.96, 0.78, 0.18) : "#16473a"
                            Text { id: dp; anchors.centerIn: parent; text: s.platNames[modelData]; color: modelData === "startax" ? s.accent : s.cText; font.pixelSize: 28 * u; font.bold: true; font.family: s.fontName }
                        }
                    }
                }
                // przyciski
                Row {
                    spacing: 20 * u
                    visible: det.g.id ? s.onTablet(det.g) : false
                    Rectangle {
                        width: 420 * u; height: 110 * u; radius: 55 * u
                        property bool inst: !!s.installed[det.g.id]
                        color: s.busyId === det.g.id ? "#1d5a43" : s.accent
                        scale: ib.pressed ? 0.95 : 1
                        Behavior on scale { NumberAnimation { duration: s.dur(120) } }
                        Text { anchors.centerIn: parent; color: "#03140c"; font.pixelSize: 40 * u; font.bold: true; font.family: s.fontName
                               text: s.busyId === det.g.id ? "Pobieram..." : parent.inst ? "Otworz" : "Zainstaluj" }
                        MouseArea { id: ib; anchors.fill: parent; onClicked: parent.inst ? s.launch(det.g) : s.install(det.g) }
                    }
                    Rectangle {
                        visible: !!s.installed[det.g.id]
                        width: 260 * u; height: 110 * u; radius: 55 * u; color: "transparent"; border.color: s.cRed; border.width: 3 * u
                        Text { anchors.centerIn: parent; text: "Usun"; color: s.cRed; font.pixelSize: 36 * u; font.family: s.fontName }
                        MouseArea { anchors.fill: parent; onClicked: s.remove(det.g) }
                    }
                }
                Text {
                    visible: det.g.id ? !s.onTablet(det.g) : false
                    width: parent.width; wrapMode: Text.Wrap
                    text: "Na tablet jeszcze nie ma. Zagrasz na: " + (det.g.id ? s.plats(det.g).map(function(p) { return s.platNames[p] }).join(", ") : "") + " (przez launcher Jajferkag)."
                    color: s.cDim; font.pixelSize: 30 * u; font.family: s.fontName
                }
                Text { width: parent.width; wrapMode: Text.Wrap; text: det.g.short || ""; color: s.cText; font.pixelSize: 34 * u; font.family: s.fontName }
            }
        }
    }

    // komunikat
    Rectangle {
        id: mbox
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 200 * u
        width: mt.width + 70 * u; height: 90 * u; radius: 45 * u
        color: "#0f3326"; border.color: s.accent; border.width: 2 * u
        opacity: 0; visible: opacity > 0
        Text { id: mt; anchors.centerIn: parent; text: s.msg; color: s.cText; font.pixelSize: 32 * u; font.family: s.fontName }
        SequentialAnimation {
            id: msgAnim
            NumberAnimation { target: mbox; property: "opacity"; to: 1; duration: s.dur(150) }
            PauseAnimation { duration: 2200 }
            NumberAnimation { target: mbox; property: "opacity"; to: 0; duration: s.dur(300) }
        }
    }
}
