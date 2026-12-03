import QtQuick 2.9
import QtWebSockets 1.0

// Startax - Gadajka: komunikator Jajferkag (serwery, kanaly tekstowe, wiadomosci prywatne).
// Ten sam serwer co Gadajka na PC (/gd/ws). Glos i ekran tylko na PC.
Rectangle {
    id: g
    color: "#04140d"
    // od pulpitu
    property string token: ""
    property string api: "https://jajferkag-api.mikolaj1657.workers.dev"
    property color accent: "#7ff5c8"
    property string fontName: "Ubuntu"
    property real u: Math.min(width, height) / 1200
    property bool fx: true
    property var close: null
    function dur(ms) { return fx ? ms : 0 }

    readonly property color cText: "#e8fff6"
    readonly property color cDim: "#8fbfa9"
    readonly property color cRed: "#ff5a5a"
    readonly property color cCard: "#0d2b20"

    // ---------- stan ----------
    property string state_: "laczenie"     // laczenie / ok / blad
    property string err: ""
    property var me: null
    property var servers: []
    property var dms: []
    property var users: ({})
    property var reads: ({})
    property var unread: ({})              // ch -> liczba nowych od wejscia
    property int page: 0                   // 0 lista, 1 kanaly serwera, 2 czat
    property var srv: null                 // wybrany serwer
    property string ch: ""                 // wybrany kanal ('dm:<uid>' albo id)
    property string chTitle: ""
    property var msgs: []
    property bool more: false
    property bool loading: false
    property string typingName: ""
    property int rev: 0                    // odswiezenie list

    // ---------- polaczenie ----------
    property int rid: 0
    property var pending: ({})
    function req(t, args, cb) {
        rid++
        var m = args || {}
        m.t = t; m.rid = rid
        if (cb) pending[rid] = cb
        if (ws.status === WebSocket.Open) ws.sendTextMessage(JSON.stringify(m))
        else if (cb) cb("Brak polaczenia", null)
    }
    function wsUrl() { return api.replace(/^http/, "ws") + "/gd/ws?token=" + encodeURIComponent(token) }
    WebSocket {
        id: ws
        url: g.token ? g.wsUrl() : ""
        active: !!g.token && g.visible
        onStatusChanged: {
            if (status === WebSocket.Open) { g.state_ = "laczenie"; sendTextMessage(JSON.stringify({ t: "hello", status: "online" })) }
            else if (status === WebSocket.Error) { g.state_ = "blad"; g.err = errorString || "Nie moge sie polaczyc"; retry.restart() }
            else if (status === WebSocket.Closed && g.visible) { g.state_ = "blad"; g.err = "Rozlaczono, lacze ponownie..."; retry.restart() }
        }
        onTextMessageReceived: g.onMsg(message)
    }
    Timer { id: retry; interval: 3000; onTriggered: { ws.active = false; ws.active = !!g.token && g.visible } }
    Timer { interval: 30000; repeat: true; running: ws.status === WebSocket.Open; onTriggered: ws.sendTextMessage("ping") }
    Timer { id: typingOff; interval: 4000; onTriggered: g.typingName = "" }

    function addUsers(list) {
        if (!list) return
        var x = users
        list.forEach(function(u) { if (u) x[u.id] = u })
        users = x
    }
    function uname(id) { var u = users[id]; return u ? u.name : "#" + id }
    function ucolor(id) { var u = users[id]; return u && u.color ? u.color : accent }

    function onMsg(text) {
        if (text === "pong") return
        var m
        try { m = JSON.parse(text) } catch (e) { return }
        if (m.t === "res") {
            var cb = pending[m.rid]; delete pending[m.rid]
            if (cb) cb(m.error || "", m.data)
            return
        }
        if (m.t === "ready") {
            me = m.me; addUsers(m.users); addUsers([m.me])
            servers = m.servers || []
            ;(m.dms || []).forEach(function(d) { addUsers([d.user]) })
            ;(m.friends || []).forEach(function(f) { addUsers([f.user]) })
            dms = m.dms || []
            reads = m.reads || {}
            state_ = "ok"; err = ""; rev++
            if (ch) openChat(ch, chTitle)     // po ponownym polaczeniu
        } else if (m.t === "msg") {
            if (m.user) addUsers([m.user])
            var c = m.m.ch
            if (c === ch) {
                if (!msgs.some(function(x) { return x.id === m.m.id })) {
                    var a = msgs.slice(); a.push(m.m); msgs = a
                    req("read", { ch: ch, id: m.m.id })
                }
            } else if (!me || m.m.uid !== me.id) {
                var n = unread; n[c] = (n[c] || 0) + 1; unread = n
            }
            if (c.indexOf("dm:") === 0) bumpDm(Number(c.slice(3)), m.m)
            rev++
        } else if (m.t === "msg.update") {
            if (m.m.ch === ch) msgs = msgs.map(function(x) { return x.id === m.m.id ? m.m : x })
        } else if (m.t === "msg.delete") {
            if (m.ch === ch) msgs = msgs.filter(function(x) { return x.id !== m.id })
        } else if (m.t === "server") {
            addUsers(m.users)
            var found = false
            servers = servers.map(function(s) { if (s.id === m.s.id) { found = true; return m.s } return s })
            if (!found) { var s2 = servers.slice(); s2.push(m.s); servers = s2 }
            if (srv && srv.id === m.s.id) srv = m.s
            rev++
        } else if (m.t === "server.gone") {
            servers = servers.filter(function(s) { return s.id !== m.id })
            if (srv && srv.id === m.id) { srv = null; page = 0 }
            rev++
        } else if (m.t === "user") {
            addUsers([m.u]); rev++
        } else if (m.t === "me") {
            if (me) { var mm = me; mm.status = m.status; me = mm }
        } else if (m.t === "typing") {
            if (m.ch === ch) { typingName = uname(m.uid); typingOff.restart() }
        } else if (m.t === "friends") {
            (m.list || []).forEach(function(f) { addUsers([f.user]) })
        }
    }
    function bumpDm(uid, msg) {
        var list = dms.filter(function(d) { return d.uid !== uid })
        list.unshift({ uid: uid, last_id: msg.id, at: msg.at, unread: 0, user: users[uid] })
        dms = list
    }

    // ---------- akcje ----------
    function openServer(s) { srv = s; page = 1 }
    function openChat(c, title) {
        ch = c; chTitle = title; msgs = []; more = false; loading = true; page = 2
        var n = unread; delete n[c]; unread = n; rev++
        req("msg.history", { ch: c }, function(e, d) {
            loading = false
            if (e) { err = e; return }
            if (d.user) addUsers([d.user])
            msgs = d.messages || []; more = !!d.more
            if (msgs.length) req("read", { ch: c, id: msgs[msgs.length - 1].id })
            chatList.positionViewAtEnd()
        })
    }
    function loadOlder() {
        if (loading || !more || !msgs.length) return
        loading = true
        req("msg.history", { ch: ch, before: msgs[0].id }, function(e, d) {
            loading = false
            if (e || !d) return
            var old = d.messages || []
            more = !!d.more
            msgs = old.concat(msgs)
            chatList.positionViewAtIndex(old.length, ListView.Beginning)
        })
    }
    property real lastTyping: 0
    function typed() {
        if (Date.now() - lastTyping > 3000 && ch) { lastTyping = Date.now(); req("typing", { ch: ch }) }
    }
    function send() {
        var t = input.text.trim()
        if (!t || !ch) return
        input.text = ""
        req("msg.send", { ch: ch, text: t }, function(e) { if (e) { err = e; errAnim.restart(); input.text = t } })
    }
    function back() {
        if (page === 2) { ch = ""; page = srv ? 1 : 0 }
        else if (page === 1) { srv = null; page = 0 }
        else if (close) close()
    }
    function chUnread(c) { var d = rev; return unread[c] || 0 }
    function srvUnread(s) {
        var d = rev, n = 0
        ;(s.channels || []).forEach(function(c) { n += unread[c.id] || 0 })
        return n
    }
    function avatar(id) {
        var u = users[id]
        return u && u.avatar_at ? api + "/users/" + encodeURIComponent(u.name) + "/avatar?t=" + u.avatar_at : ""
    }
    function fmtTime(at) {
        var d = new Date(at * 1000), n = new Date()
        return d.toDateString() === n.toDateString() ? Qt.formatTime(d, "HH:mm") : Qt.formatDateTime(d, "d.MM HH:mm")
    }

    // ---------- gora ----------
    Rectangle {
        id: bar
        width: parent.width; height: 120 * u; z: 5
        color: "#06231a"
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2 * u; color: "#1d5a43" }
        Rectangle {
            id: backBtn
            x: 20 * u; anchors.verticalCenter: parent.verticalCenter
            width: 90 * u; height: 90 * u; radius: 45 * u
            color: bma.pressed ? "#16473a" : "transparent"
            scale: bma.pressed ? 0.9 : 1
            Behavior on scale { NumberAnimation { duration: g.dur(120); easing.type: Easing.OutBack } }
            Text { anchors.centerIn: parent; text: "‹"; color: g.accent; font.pixelSize: 80 * u; font.family: g.fontName; anchors.verticalCenterOffset: -6 * u }
            MouseArea { id: bma; anchors.fill: parent; onClicked: g.back() }
        }
        Column {
            x: 130 * u; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 40 * u
            Text {
                width: parent.width; elide: Text.ElideRight
                text: g.page === 0 ? "Gadajka" : g.page === 1 ? (g.srv ? g.srv.name : "") : g.chTitle
                color: g.cText; font.pixelSize: 46 * u; font.bold: true; font.family: g.fontName
            }
            Text {
                width: parent.width; elide: Text.ElideRight
                text: g.state_ === "ok" ? (g.page === 2 && g.typingName ? g.typingName + " pisze..." : (g.me ? "Zalogowany jako " + g.me.name : ""))
                      : g.state_ === "blad" ? g.err : "Lacze z Gadajka..."
                color: g.state_ === "blad" ? g.cRed : g.cDim; font.pixelSize: 28 * u; font.family: g.fontName
            }
        }
    }

    // ---------- strony (przesuwane w bok) ----------
    Item {
        id: pages
        anchors.fill: parent; anchors.topMargin: bar.height
        clip: true

        // ===== 0: lista =====
        ListView {
            id: homeList
            width: parent.width; height: parent.height
            x: (0 - g.page) * pages.width
            Behavior on x { NumberAnimation { duration: g.dur(320); easing.type: Easing.OutCubic } }
            visible: x > -width
            topMargin: 20 * u; bottomMargin: 40 * u
            model: {
                var d = g.rev, r = []
                if (!g.token) return [{ kind: "info", title: "Zaloguj sie kontem Jajferkag", sub: "Konto > Zaloguj w pulpicie Startax" }]
                r.push({ kind: "head", title: "Serwery" })
                g.servers.forEach(function(s) { r.push({ kind: "srv", s: s, title: s.name }) })
                if (!g.servers.length && g.state_ === "ok") r.push({ kind: "info", title: "Nie jestes na zadnym serwerze", sub: "Dolacz na PC przez zaproszenie" })
                r.push({ kind: "head", title: "Wiadomosci prywatne" })
                g.dms.forEach(function(d) { r.push({ kind: "dm", d: d, title: d.user ? d.user.name : g.uname(d.uid) }) })
                if (!g.dms.length && g.state_ === "ok") r.push({ kind: "info", title: "Brak rozmow", sub: "" })
                return r
            }
            delegate: Item {
                width: homeList.width
                height: modelData.kind === "head" ? 90 * u : 140 * u
                property int un: modelData.kind === "srv" ? g.srvUnread(modelData.s)
                               : modelData.kind === "dm" ? g.chUnread("dm:" + modelData.d.uid) + (modelData.d.unread || 0) : 0
                Text {
                    visible: modelData.kind === "head"
                    x: 40 * u; anchors.bottom: parent.bottom; anchors.bottomMargin: 14 * u
                    text: modelData.title.toUpperCase(); color: g.accent; font.pixelSize: 28 * u; font.bold: true; font.letterSpacing: 3 * u; font.family: g.fontName
                }
                Rectangle {
                    visible: modelData.kind !== "head"
                    anchors.fill: parent; anchors.leftMargin: 24 * u; anchors.rightMargin: 24 * u; anchors.topMargin: 8 * u; anchors.bottomMargin: 8 * u
                    radius: 26 * u
                    color: hma.pressed ? "#16473a" : g.cCard
                    border.color: parent.un ? g.accent : "#1d5a43"; border.width: 2 * u
                    scale: hma.pressed ? 0.97 : 1
                    Behavior on scale { NumberAnimation { duration: g.dur(140); easing.type: Easing.OutBack } }
                    Rectangle {   // ikona: pierwsza litera
                        id: av
                        x: 24 * u; anchors.verticalCenter: parent.verticalCenter
                        width: 88 * u; height: width; radius: modelData.kind === "srv" ? 26 * u : width / 2
                        color: modelData.kind === "dm" ? g.ucolor(modelData.d.uid) : "#1d5a43"
                        visible: modelData.kind !== "info"
                        Text { anchors.centerIn: parent; text: (modelData.title || "?").charAt(0).toUpperCase(); color: "#03140c"; font.pixelSize: 44 * u; font.bold: true; font.family: g.fontName }
                        Image {
                            anchors.fill: parent; asynchronous: true; fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(128, 128)
                            source: modelData.kind === "dm" ? g.avatar(modelData.d.uid) : (modelData.kind === "srv" && modelData.s.icon && modelData.s.icon.length === 16 ? g.api + "/gd/img/" + modelData.s.icon : "")
                        }
                        Rectangle {   // kropka obecnosci
                            visible: modelData.kind === "dm"
                            anchors.right: parent.right; anchors.bottom: parent.bottom
                            width: 26 * u; height: width; radius: width / 2; border.color: g.cCard; border.width: 4 * u
                            color: { var u = modelData.kind === "dm" ? g.users[modelData.d.uid] : null; var s = u ? u.status : "offline"; var d = g.rev
                                     return s === "online" ? "#3ddc84" : s === "idle" ? "#f5c542" : s === "dnd" ? g.cRed : "#4a6a5c" }
                        }
                    }
                    Column {
                        x: modelData.kind === "info" ? 40 * u : 140 * u; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 120 * u
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.title; color: g.cText; font.pixelSize: 40 * u; font.family: g.fontName; font.bold: parent.parent.parent.un > 0 }
                        Text {
                            width: parent.width; elide: Text.ElideRight; color: g.cDim; font.pixelSize: 28 * u; font.family: g.fontName
                            text: modelData.kind === "srv" ? (modelData.s.members ? modelData.s.members.length + " osob" : "")
                                : modelData.kind === "dm" ? (function() { var u = g.users[modelData.d.uid]; var d = g.rev; return u && u.ctext ? u.ctext : (u && u.game ? "Gra w " + u.game.title : (u ? u.status : "")) })()
                                : (modelData.sub || "")
                            visible: text !== ""
                        }
                    }
                    Rectangle {   // licznik nowych
                        visible: parent.parent.un > 0
                        anchors.right: parent.right; anchors.rightMargin: 30 * u; anchors.verticalCenter: parent.verticalCenter
                        height: 56 * u; width: Math.max(height, cnt.width + 30 * u); radius: height / 2
                        color: g.cRed
                        Text { id: cnt; anchors.centerIn: parent; text: parent.parent.parent.un; color: "white"; font.pixelSize: 30 * u; font.bold: true; font.family: g.fontName }
                    }
                    MouseArea {
                        id: hma; anchors.fill: parent
                        enabled: modelData.kind === "srv" || modelData.kind === "dm"
                        onClicked: modelData.kind === "srv" ? g.openServer(modelData.s) : g.openChat("dm:" + modelData.d.uid, modelData.title)
                    }
                }
            }
        }

        // ===== 1: kanaly serwera =====
        ListView {
            id: chList
            width: parent.width; height: parent.height
            x: (1 - g.page) * pages.width
            Behavior on x { NumberAnimation { duration: g.dur(320); easing.type: Easing.OutCubic } }
            visible: x > -width && x < pages.width
            topMargin: 20 * u; bottomMargin: 40 * u
            model: {
                var d = g.rev
                if (!g.srv) return []
                var chans = g.srv.channels || [], r = []
                var cats = chans.filter(function(c) { return c.kind === "category" })
                chans.filter(function(c) { return c.kind !== "category" && !c.parent }).forEach(function(c) { r.push(c) })
                cats.forEach(function(k) {
                    r.push({ kind: "head", name: k.name })
                    chans.filter(function(c) { return c.parent === k.id && c.kind !== "category" }).forEach(function(c) { r.push(c) })
                })
                return r
            }
            delegate: Item {
                width: chList.width
                height: modelData.kind === "head" ? 80 * u : 120 * u
                property bool text_: modelData.kind === "text"
                property int un: text_ ? g.chUnread(modelData.id) : 0
                Text {
                    visible: modelData.kind === "head"
                    x: 40 * u; anchors.bottom: parent.bottom; anchors.bottomMargin: 10 * u
                    text: (modelData.name || "").toUpperCase(); color: g.accent; font.pixelSize: 26 * u; font.bold: true; font.letterSpacing: 3 * u; font.family: g.fontName
                }
                Rectangle {
                    visible: modelData.kind !== "head"
                    anchors.fill: parent; anchors.leftMargin: 24 * u; anchors.rightMargin: 24 * u; anchors.topMargin: 6 * u; anchors.bottomMargin: 6 * u
                    radius: 22 * u
                    color: cma.pressed ? "#16473a" : g.cCard
                    opacity: parent.text_ ? 1 : 0.5
                    Text { x: 30 * u; anchors.verticalCenter: parent.verticalCenter; text: parent.parent.text_ ? "#" : "🔊"; color: g.accent; font.pixelSize: 44 * u; font.family: g.fontName }
                    Column {
                        x: 100 * u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 120 * u
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.name || ""; color: g.cText; font.pixelSize: 38 * u; font.family: g.fontName; font.bold: parent.parent.parent.un > 0 }
                        Text { width: parent.width; elide: Text.ElideRight; text: parent.parent.parent.text_ ? (modelData.topic || "") : "Kanal glosowy - tylko na PC"; visible: text !== ""; color: g.cDim; font.pixelSize: 26 * u; font.family: g.fontName }
                    }
                    Rectangle {
                        visible: parent.parent.un > 0
                        anchors.right: parent.right; anchors.rightMargin: 30 * u; anchors.verticalCenter: parent.verticalCenter
                        height: 50 * u; width: Math.max(height, cn2.width + 26 * u); radius: height / 2; color: g.cRed
                        Text { id: cn2; anchors.centerIn: parent; text: parent.parent.parent.un; color: "white"; font.pixelSize: 28 * u; font.bold: true; font.family: g.fontName }
                    }
                    MouseArea { id: cma; anchors.fill: parent; enabled: parent.parent.text_; onClicked: g.openChat(modelData.id, "#" + modelData.name) }
                }
            }
        }

        // ===== 2: czat =====
        Item {
            id: chat
            width: parent.width; height: parent.height
            x: (2 - g.page) * pages.width
            Behavior on x { NumberAnimation { duration: g.dur(320); easing.type: Easing.OutCubic } }
            visible: x < pages.width

            ListView {
                id: chatList
                anchors.fill: parent; anchors.bottomMargin: inputBar.height
                clip: true
                topMargin: 20 * u; bottomMargin: 20 * u
                model: g.msgs
                cacheBuffer: 1200
                onContentYChanged: if (contentY < originY + 200 * u && g.more && !g.loading) g.loadOlder()
                onCountChanged: if (atYEnd || count < 3 || (count && g.me && g.msgs[count - 1].uid === g.me.id)) Qt.callLater(positionViewAtEnd)
                header: Item {
                    width: chatList.width; height: g.loading || !g.more ? 100 * u : 0
                    Text {
                        anchors.centerIn: parent
                        text: g.loading ? "Wczytuje..." : (g.msgs.length ? "To poczatek rozmowy" : "Napisz cos pierwszy!")
                        color: g.cDim; font.pixelSize: 28 * u; font.family: g.fontName
                    }
                }
                delegate: Item {
                    id: mrow
                    width: chatList.width
                    property bool mine: !!g.me && modelData.uid === g.me.id
                    property var reacts: modelData.reacts || {}
                    property bool grouped: index > 0 && g.msgs[index - 1] && g.msgs[index - 1].uid === modelData.uid && modelData.at - g.msgs[index - 1].at < 300
                    height: bubble.height + (grouped ? 8 : 24) * u
                    // nowa wiadomosc wjezdza od dolu
                    property real k: 1
                    transform: Translate { y: (1 - mrow.k) * 40 * u }
                    opacity: k
                    Component.onCompleted: if (g.fx && index === chatList.count - 1 && !g.loading) { k = 0; kin.start() }
                    NumberAnimation { id: kin; target: mrow; property: "k"; to: 1; duration: 260; easing.type: Easing.OutCubic }

                    Rectangle {   // awatar
                        visible: !mrow.mine && !mrow.grouped
                        x: 24 * u; y: (mrow.grouped ? 8 : 24) * u
                        width: 72 * u; height: width; radius: width / 2
                        color: g.ucolor(modelData.uid)
                        Text { anchors.centerIn: parent; text: g.uname(modelData.uid).charAt(0).toUpperCase(); color: "#03140c"; font.pixelSize: 36 * u; font.bold: true; font.family: g.fontName }
                        Image { anchors.fill: parent; asynchronous: true; source: g.avatar(modelData.uid); sourceSize: Qt.size(96, 96); fillMode: Image.PreserveAspectCrop }
                    }
                    Rectangle {
                        id: bubble
                        y: (mrow.grouped ? 8 : 24) * u
                        width: Math.min(chatList.width * 0.78, Math.max(body.implicitWidth, head.implicitWidth, pic.visible ? pic.width : 0) + 50 * u)
                        height: col.height + 34 * u
                        x: mrow.mine ? chatList.width - width - 24 * u : 120 * u
                        radius: 30 * u
                        color: mrow.mine ? Qt.rgba(g.accent.r, g.accent.g, g.accent.b, 0.2) : g.cCard
                        border.color: mrow.mine ? g.accent : "#1d5a43"; border.width: 2 * u
                        Column {
                            id: col
                            x: 25 * u; y: 17 * u
                            width: parent.width - 50 * u
                            spacing: 6 * u
                            Row {
                                id: head
                                visible: !mrow.grouped
                                spacing: 16 * u
                                Text { text: mrow.mine ? "Ty" : g.uname(modelData.uid); color: mrow.mine ? g.accent : g.ucolor(modelData.uid); font.pixelSize: 30 * u; font.bold: true; font.family: g.fontName }
                                Text { text: g.fmtTime(modelData.at) + (modelData.edited ? " (edyt.)" : ""); color: g.cDim; font.pixelSize: 24 * u; font.family: g.fontName; anchors.baseline: parent.children[0].baseline }
                            }
                            Text {
                                visible: !!modelData.reply
                                width: parent.width; elide: Text.ElideRight
                                text: modelData.reply ? "↪ " + (modelData.reply.gone ? "usunieta wiadomosc" : g.uname(modelData.reply.uid) + ": " + (modelData.reply.text || "[obrazek]")) : ""
                                color: g.cDim; font.pixelSize: 26 * u; font.italic: true; font.family: g.fontName
                            }
                            Text {
                                id: body
                                visible: text !== ""
                                width: Math.min(implicitWidth, chatList.width * 0.78 - 50 * u)
                                text: modelData.kind === "invite" ? "Zaproszenie na serwer" : (modelData.text || "")
                                wrapMode: Text.Wrap
                                color: g.cText; font.pixelSize: 36 * u; font.family: g.fontName
                                textFormat: Text.PlainText
                            }
                            Image {
                                id: pic
                                visible: !!modelData.img
                                source: modelData.img ? g.api + "/gd/img/" + modelData.img : ""
                                asynchronous: true
                                width: Math.min(chatList.width * 0.6, 640 * u)
                                height: status === Image.Ready ? width * implicitHeight / Math.max(1, implicitWidth) : 200 * u
                                fillMode: Image.PreserveAspectFit
                                sourceSize.width: 900
                            }
                            Row {
                                visible: Object.keys(modelData.reacts || {}).length > 0
                                spacing: 10 * u
                                Repeater {
                                    model: Object.keys(modelData.reacts || {})
                                    Rectangle {
                                        height: 50 * u; width: rt.width + 26 * u; radius: 25 * u; color: "#16473a"
                                        Text { id: rt; anchors.centerIn: parent; text: { var v = mrow.reacts[modelData]; return modelData + " " + (Array.isArray(v) ? v.length : v) }; color: g.cText; font.pixelSize: 26 * u; font.family: g.fontName }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // pole do pisania
            Rectangle {
                id: inputBar
                anchors.bottom: parent.bottom
                width: parent.width; height: Math.min(input.contentHeight, 260 * u) + 70 * u
                color: "#06231a"
                Rectangle { width: parent.width; height: 2 * u; color: "#1d5a43" }
                Rectangle {
                    x: 24 * u; y: 18 * u
                    width: parent.width - 170 * u; height: parent.height - 36 * u
                    radius: 30 * u; color: g.cCard
                    border.color: input.activeFocus ? g.accent : "#1d5a43"; border.width: 2 * u
                    Behavior on border.color { ColorAnimation { duration: g.dur(200) } }
                    Flickable {
                        anchors.fill: parent; anchors.margins: 18 * u; anchors.leftMargin: 28 * u
                        contentHeight: input.contentHeight; clip: true
                        TextEdit {
                            id: input
                            width: parent.width
                            wrapMode: TextEdit.Wrap
                            color: g.cText; font.pixelSize: 36 * u; font.family: g.fontName
                            onTextChanged: if (text) g.typed()
                            Text { visible: !input.text; text: "Napisz wiadomosc..."; color: "#5f8f7a"; font: input.font }
                        }
                    }
                }
                Rectangle {
                    id: sendBtn
                    anchors.right: parent.right; anchors.rightMargin: 24 * u
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 18 * u
                    width: 110 * u; height: 110 * u; radius: 55 * u
                    property bool can: input.text.trim() !== "" && g.state_ === "ok"
                    color: can ? g.accent : "#1d5a43"
                    scale: sma.pressed ? 0.88 : 1
                    Behavior on color { ColorAnimation { duration: g.dur(200) } }
                    Behavior on scale { NumberAnimation { duration: g.dur(140); easing.type: Easing.OutBack } }
                    Text { anchors.centerIn: parent; text: "➤"; color: "#03140c"; font.pixelSize: 50 * u; font.family: g.fontName }
                    MouseArea { id: sma; anchors.fill: parent; onClicked: g.send() }
                }
            }
        }
    }

    // blad na chwile
    Rectangle {
        id: errBox
        anchors.horizontalCenter: parent.horizontalCenter
        y: bar.height + 30 * u
        width: errT.width + 60 * u; height: 80 * u; radius: 40 * u
        color: "#3a1010"; border.color: g.cRed; border.width: 2 * u
        opacity: 0; visible: opacity > 0
        Text { id: errT; anchors.centerIn: parent; text: g.err; color: g.cText; font.pixelSize: 30 * u; font.family: g.fontName }
        SequentialAnimation {
            id: errAnim
            NumberAnimation { target: errBox; property: "opacity"; to: 1; duration: g.dur(150) }
            PauseAnimation { duration: 2200 }
            NumberAnimation { target: errBox; property: "opacity"; to: 0; duration: g.dur(300) }
        }
    }
}
