import QtQuick 2.9
import QtQuick.LocalStorage 2.0
import Qt.labs.folderlistmodel 2.1
import QtGraphicalEffects 1.0

// Startax OS - pulpit (menu krzyzowe / kafelki, logowanie Jajferkag, prawdziwe dane z tabletu)
Rectangle {
    id: root
    width: 1200; height: 1920
    color: "#04140d"
    property string fontName: "Ubuntu"
    property bool embedded: false        // true = wbudowany w powloke (pulpit)
    property var startApp: null          // funkcja z powloki: startApp(appId, args)
    property var shellReload: null       // z ladowarki: przeladuj pulpit po aktualizacji
    property bool shown: true            // false = zasloniety przez apke: animacje i odswiezanie spia
    readonly property string version: "0.5.6"

    // ---------- animacje ----------
    property bool fx: true                // Ustawienia > Animacje
    function dur(ms) { return fx ? ms : 0 }
    property bool listIntro: false        // wjazd listy po zmianie kategorii
    Timer { id: introOff; interval: 600; onTriggered: root.listIntro = false }
    onShownChanged: if (shown) { refreshSystem(); updRefresh(); clock.now = new Date() }

    // ---------- wyjscie z aplikacji (czyta je warstwa overlay.qml) ----------
    property bool exitLeft: true
    property bool exitBottom: true
    property bool exitButton: false
    function toggleExit(k) {
        var v = { exitLeft: exitLeft, exitBottom: exitBottom, exitButton: exitButton }
        v[k] = !v[k]
        if (!v.exitLeft && !v.exitBottom && !v.exitButton) { toast("Zostaw chociaz jeden sposob wyjscia"); return }
        root[k] = v[k]; save(k, v[k] ? "1" : "0")
        toast(v[k] ? "Wlaczone" : "Wylaczone")
    }
    // ---------- strony na caly ekran: Gadajka, Sklep ----------
    property bool pageOpen: false
    property string pageSrc: ""
    property string pageFocus: ""
    function openPage(src, focusId) {
        if (pageOpen) return
        pageFocus = focusId || ""
        pageSrc = src; pageLd.active = true; pageOpen = true
    }
    // ---------- powitanie po zalogowaniu i "Co dodalismy" ----------
    property bool welcomeOpen: false
    property bool newsOpen: false
    function showWelcome() { if (me) welcomeOpen = true }
    function maybeNews() {
        if (welcomeOpen || newsOpen || !started) return
        if (load("seenVer", "") === version) return
        save("seenVer", version)
        newsOpen = true
    }
    onStartedChanged: if (started) newsTimer.restart()
    Timer { id: newsTimer; interval: 900; onTriggered: root.maybeNews() }
    function openGadajka() {
        if (!token) { toast("Zaloguj sie najpierw kontem Jajferkag"); return }
        openPage("gadajka.qml")
    }

    // ---------- tapeta i widgety ----------
    property string wall: "fale"          // fale / noc / mieta / zachod / file:///...
    property bool widgets: true
    readonly property var walls: [
        { id: "fale", name: "Fale", a: "#06231a", b: "#04140d", c: "#0a1f12" },
        { id: "noc", name: "Noc", a: "#050d1a", b: "#02060d", c: "#0b1424" },
        { id: "mieta", name: "Mieta", a: "#0d3b2e", b: "#062019", c: "#0f4434" },
        { id: "zachod", name: "Zachod", a: "#2b0d0d", b: "#120606", c: "#1f2b0d" }
    ]
    function wallDef() { for (var i = 0; i < walls.length; i++) if (walls[i].id === wall) return walls[i]; return walls[0] }
    property bool wallPicker: false

    // ---------- wyszukiwarka ----------
    property bool searchOpen: false
    property string query: ""
    function searchResults() {
        var q = query.trim().toLowerCase(), r = [], seen = {}
        if (!q) return r
        var d = tick + apps.length + games.length
        for (var c = 0; c < cats.length; c++) {
            itemsFor(c).forEach(function(it) {
                if (!it || it.kind === "none" && !it.sub) return
                var key = it.title + "|" + (it.arg || it.kind)
                if (seen[key]) return
                if ((it.title + " " + (it.sub || "")).toLowerCase().indexOf(q) >= 0) { seen[key] = 1; r.push({ it: it, cat: cats[c].name }) }
            })
        }
        return r.slice(0, 40)
    }
    function toast(t) { toastText.text = t; toastAnim.restart() }

    // ---------- aktualizacje (program ~/startax/updater na 127.0.0.1:8765) ----------
    property var upd: null
    property string updMsg: ""
    function updCall(method, path, cb) {
        var x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE) return
            var d = null
            try { d = JSON.parse(x.responseText) } catch (e) {}
            cb(x.status, d)
        }
        x.open(method, "http://127.0.0.1:8765" + path)
        x.send()
    }
    // stary program aktualizacji (sprzed 0.5.2) nie umie sie sam podmienic: pulpit wgrywa mu nowa wersje
    // z wlasnej paczki (sprawdzonej suma z GitHuba); zadziala po ponownym uruchomieniu tabletu
    property bool updFixed: false
    function fixOldUpdater() {
        var here = String(Qt.resolvedUrl("."))
        if (here.indexOf("/sartax/shell/") < 0) return
        updCall("GET", "/apps", function(st, d) {
            if (st !== 404) return
            var g = new XMLHttpRequest()
            g.onreadystatechange = function() {
                if (g.readyState !== XMLHttpRequest.DONE || (g.responseText || "").indexOf("def self_update") < 0) return
                var body = g.responseText
                var target = String(Qt.resolvedUrl("../../updater/sartax-update.py"))
                var w = new XMLHttpRequest()
                w.onreadystatechange = function() {
                    if (w.readyState !== XMLHttpRequest.DONE) return
                    readFile(target.replace("file://", ""), function(t) {
                        if (t === body) { updFixed = true; toast("Program aktualizacji odswiezony - uruchom tablet ponownie") }
                    })
                }
                w.open("PUT", target)
                w.send(body)
            }
            g.open("GET", Qt.resolvedUrl("startax-update.py"))
            g.send()
        })
    }
    function updRefresh() {
        updCall("GET", "/status", function(st, d) { upd = d; tick++ })
    }
    function updAction() {
        if (upd && upd.busy) return
        if (upd && upd.available) {
            updMsg = "Pobieram " + upd.latest + "..."; tick++
            updCall("POST", "/install", function(st, d) {
                if (d && d.ok) {
                    updMsg = "Zainstalowano " + d.version + ", przeladowuje..."; tick++
                    if (shellReload) reloadTimer.start()
                    else updMsg = "Zainstalowano " + d.version + ". Uruchom ponownie."
                } else updMsg = d && d.error ? d.error : "Blad aktualizacji"
                updRefresh()
            })
        } else {
            updMsg = "Sprawdzam..."; tick++
            updCall("POST", "/check", function(st, d) { upd = d; updMsg = ""; tick++ })
        }
    }
    Timer { id: reloadTimer; interval: 1200; onTriggered: shellReload() }
    Timer { interval: 60000; running: root.shown; repeat: true; triggeredOnStart: true; onTriggered: updRefresh() }
    function updSub() {
        if (updMsg) return updMsg
        if (!upd) return "Program aktualizacji nie odpowiada"
        if (upd.busy) return "Instaluje..."
        if (upd.available) return "Dostepna " + upd.latest + " - stuknij, zeby zainstalowac"
        if (upd.error) return upd.error
        return "Masz najnowsza (" + version + ") - stuknij, zeby sprawdzic"
    }

    // ---------- kolory (zielono-mietowo-czerwone, bez fioletu) ----------
    readonly property var accents: [
        { name: "Mietowy",  c: "#7ff5c8" },
        { name: "Zielony",  c: "#3ddc84" },
        { name: "Czerwony", c: "#ff5a5a" }
    ]
    property int accentIdx: 0
    property color accent: accents[accentIdx].c
    readonly property color cText: "#e8fff6"
    readonly property color cDim: "#8fbfa9"
    readonly property color cRed: "#ff5a5a"
    readonly property color cGreen: "#2bb673"
    readonly property real u: Math.min(width, height) / 1200   // skala

    readonly property string api: "https://jajferkag-api.mikolaj1657.workers.dev"
    readonly property string icons: "file:///usr/share/icons/suru/"

    // ---------- stan ----------
    property bool started: false          // po ekranie logowania
    property string token: ""
    property var me: null                 // konto Jajferkag
    property int layoutMode: 0            // 0 krzyzowe, 1 kafelki
    property int cat: 1
    property var curIdx: [0, 0, 0, 0, 0, 0, 0]
    property int tick: 0                  // wymusza odswiezenie list

    // dane systemu
    property string battPct: "?"
    property string battStatus: ""
    property string battTemp: ""
    property string wifiState: "?"
    property bool btOn: false
    property string memInfo: "?"
    property string kernel: "?"
    property string uptimeStr: "?"
    property string ipAddr: "?"
    property string ovInfo: "?"
    property var apps: []
    property var games: []
    property string gamesErr: ""

    // ---------- zapis ustawien ----------
    function db() { return LocalStorage.openDatabaseSync("SartaXPodglad", "1.0", "SartaX", 10000) }
    function save(k, v) {
        db().transaction(function(tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS kv(k TEXT PRIMARY KEY, v TEXT)")
            tx.executeSql("INSERT OR REPLACE INTO kv VALUES(?, ?)", [k, String(v)])
        })
    }
    function load(k, d) {
        var r = d
        db().transaction(function(tx) {
            tx.executeSql("CREATE TABLE IF NOT EXISTS kv(k TEXT PRIMARY KEY, v TEXT)")
            var q = tx.executeSql("SELECT v FROM kv WHERE k = ?", [k])
            if (q.rows.length) r = q.rows.item(0).v
        })
        return r
    }

    // ---------- czytanie plikow systemowych ----------
    function readFile(path, cb) {
        var x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState === XMLHttpRequest.DONE) cb(x.responseText || "")
        }
        x.open("GET", "file://" + path)
        x.send()
    }
    function refreshSystem() {
        readFile("/sys/class/power_supply/battery/capacity", function(t) { if (t.trim()) battPct = t.trim() })
        readFile("/sys/class/power_supply/battery/status", function(t) {
            var m = { "Charging": "laduje sie", "Discharging": "na baterii", "Full": "pelna", "Not charging": "nie laduje" }
            battStatus = m[t.trim()] || t.trim()
        })
        readFile("/sys/class/power_supply/battery/temp", function(t) { if (t.trim()) battTemp = (parseInt(t) / 10).toFixed(1) + " °C" })
        readFile("/sys/class/net/wlan0/operstate", function(t) { wifiState = t.trim() === "up" ? "polaczone" : (t.trim() ? "rozlaczone" : "brak karty") })
        readFile("/sys/class/bluetooth/hci0/uevent", function(t) { btOn = t.length > 0 })
        readFile("/proc/meminfo", function(t) {
            var tot = /MemTotal:\s+(\d+)/.exec(t), av = /MemAvailable:\s+(\d+)/.exec(t)
            if (tot && av) memInfo = ((tot[1] - av[1]) / 1048576).toFixed(1) + " / " + (tot[1] / 1048576).toFixed(1) + " GB"
        })
        readFile("/proc/sys/kernel/osrelease", function(t) { kernel = t.trim() })
        readFile("/proc/net/fib_trie", function(t) {   // adresy IP: linie przed "/32 host LOCAL"
            var re = /\|--\s+([0-9.]+)\s*\n\s*\/32 host LOCAL/g, m, out = []
            while ((m = re.exec(t))) if (m[1].indexOf("127.") !== 0 && out.indexOf(m[1]) < 0) out.push(m[1])
            ipAddr = out.length ? out.join(", ") : "brak"
        })
        readFile("/proc/uptime", function(t) {
            var s = Math.floor(parseFloat(t)); var h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60)
            uptimeStr = (h ? h + " h " : "") + m + " min"
        })
        // stan warstwy wyjscia z apek (zapisuje go overlay.qml)
        var ov = null
        try { ov = JSON.parse(load("ovStan", "")) } catch (e) {}
        if (!ov) ovInfo = "nie wczytana - uruchom tablet ponownie"
        else ovInfo = "dziala (" + ov.v + ") · ostatni gest: " + ov.gest + " · ekran " + ov.w + "x" + ov.h + (ov.home ? "" : " · BRAK polaczenia z powloka")
        // bez tick++: listy odswieza zmiana samych wartosci (mniej przebudowan)
    }

    // ---------- aplikacje z plikow .desktop ----------
    property var appBuf: ({})
    function parseDesktop(path, text) {
        if (text.indexOf("[Desktop Entry]") < 0) return
        function val(key) {
            var m = new RegExp("^" + key + "=(.*)$", "m").exec(text)
            return m ? m[1].trim() : ""
        }
        if (val("NoDisplay") === "true" || val("X-Ubuntu-Touch") !== "true") return
        if (/content-hub|sartax-podglad|online-accounts|unity8|history-daemon|telephony-service|sync-monitor/.test(path)) return
        var name = val("Name\\[pl\\]") || val("Name")
        var icon = val("Icon"), dir = val("Path")
        if (icon && icon.charAt(0) !== "/") icon = dir ? dir + "/" + icon : ""
        var appId = val("X-Ubuntu-Application-ID"), url, shortId
        var p = appId.split("_")
        if (p.length === 3) { url = "appid://" + p[0] + "/" + p[1] + "/current-user-version"; shortId = p[0] + "_" + p[1] }
        else { url = "application:///" + path.split("/").pop(); shortId = path.split("/").pop().replace(/\.desktop$/, "") }
        var low = (appId || path).toLowerCase()
        var media = /camera|gallery|music|mediaplayer|youtube|sartax-dzwiek/.test(low)
        appBuf[path] = { title: name, sub: media ? "Multimedia" : "Aplikacja", icon: icon ? "file://" + icon : "",
                         kind: "url", arg: url, appId: shortId, media: media }
        apps = Object.keys(appBuf).filter(function(k) { return appBuf[k] }).map(function(k) { return appBuf[k] })
                     .sort(function(a, b) { return a.title.localeCompare(b.title) })
    }
    FolderListModel { id: fUser; folder: "file:///home/phablet/.local/share/applications"; nameFilters: ["*.desktop"]; showDirs: false
        onCountChanged: scanApps() }
    FolderListModel { id: fSys; folder: "file:///usr/share/applications"; nameFilters: ["*.desktop"]; showDirs: false
        onCountChanged: scanApps() }
    function scanApps() {
        [fUser, fSys].forEach(function(f) {
            for (var i = 0; i < f.count; i++) {
                var p = f.get(i, "filePath")
                if (appBuf[p] === undefined) {
                    appBuf[p] = null
                    ;(function(path) { readFile(path, function(t) { parseDesktop(path, t) }) })(p)
                }
            }
        })
    }

    // ---------- Jajferkag ----------
    function apiCall(method, path, body, cb) {
        var x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE) return
            var d = null
            try { d = JSON.parse(x.responseText) } catch (e) {}
            cb(x.status, d)
        }
        x.open(method, api + path)
        x.setRequestHeader("Content-Type", "application/json")
        if (token) x.setRequestHeader("Authorization", "Bearer " + token)
        x.send(body ? JSON.stringify(body) : null)
    }
    function loadGames() {
        apiCall("GET", "/games", null, function(st, d) {
            if (st === 200 && d && d.games) { games = d.games; gamesErr = "" }
            else gamesErr = st === 0 ? "Brak internetu" : "Serwer: blad " + st
            tick++
        })
    }
    function checkMe() {
        if (!token) return
        apiCall("GET", "/me", null, function(st, d) {
            if (st === 200 && d && d.user) { me = d.user; started = true }
            else if (st === 401 || st === 403) { token = ""; save("token", "") }
            tick++
        })
    }
    function logout() {
        apiCall("POST", "/auth/logout", null, function() {})
        token = ""; me = null; save("token", ""); started = false
    }

    // ---------- zawartosc kategorii ----------
    readonly property var cats: [
        { name: "Konto",       icon: "actions/scalable/account.svg" },
        { name: "Aplikacje",   icon: "actions/scalable/stock_application.svg" },
        { name: "Multimedia",  icon: "apps/scalable/music-app-symbolic.svg" },
        { name: "Jajferkag",   icon: "apps/scalable/system-users-symbolic.svg" },
        { name: "Sieci",       icon: "devices/scalable/network-wifi-symbolic.svg" },
        { name: "Ustawienia",  icon: "actions/scalable/settings.svg" },
        { name: "System",      icon: "actions/scalable/info.svg" }
    ]
    function passName(p) { return ["", "PLUS", "MEGA", "EXTRA"][p] || "" }
    function itemsFor(c) {
        var dep = tick + apps.length + games.length   // zaleznosci do odswiezania
        var r = []
        if (c === 0) {
            if (me) {
                r.push({ title: me.name, sub: "Konto Jajferkag" + (me.role !== "user" ? " · " + me.role : ""),
                         icon: me.avatar_at ? api + "/users/" + encodeURIComponent(me.name) + "/avatar?t=" + me.avatar_at : icons + "actions/scalable/account.svg", kind: "none" })
                r.push({ title: "Gamepass", sub: me.pass ? passName(me.pass) + (me.pass_until ? " do " + new Date(me.pass_until * 1000).toLocaleDateString(Qt.locale("pl_PL"), "d.MM.yyyy") : "") : "brak",
                         icon: icons + "actions/scalable/starred.svg", kind: "none" })
                r.push({ title: "Wyloguj", sub: "Wroc do ekranu logowania", icon: icons + "actions/scalable/system-log-out.svg", kind: "logout", red: true })
            } else {
                r.push({ title: "Gosc", sub: "Nie jestes zalogowany", icon: icons + "actions/scalable/account.svg", kind: "none" })
                r.push({ title: "Zaloguj kontem Jajferkag", sub: "Nazwa i haslo jak w launcherze", icon: icons + "actions/scalable/contact.svg", kind: "login" })
            }
        } else if (c === 1 || c === 2) {
            apps.forEach(function(a) { if (a && a.media === (c === 2)) r.push(a) })
            if (!r.length) r.push({ title: "Wczytuje...", sub: "", icon: "", kind: "none" })
        } else if (c === 3) {
            r.push({ title: "Gadajka", sub: me ? "Czat Jajferkag: serwery i wiadomosci" : "Najpierw zaloguj sie kontem Jajferkag", icon: icons + "apps/scalable/messaging-app-symbolic.svg", kind: "gadajka" })
            if (gamesErr) r.push({ title: gamesErr, sub: "Stuknij, zeby sprobowac znowu", icon: icons + "actions/scalable/reload.svg", kind: "games", red: true })
            else if (!games.length) r.push({ title: "Wczytuje gry...", sub: "", icon: "", kind: "none" })
            r.splice(1, 0, { title: "Sklep Startax", sub: "Apki i gry na tablet jednym stuknieciem", icon: icons + "apps/scalable/ubuntu-store-symbolic.svg", kind: "store" })
            // aplikacje (Notatnik, Kalkulator...) jako jeden folder - otwiera go Sklep
            var appsF = games.filter(function(g) { return g.category === "aplikacje" })
            if (appsF.length) r.push({ title: "Aplikacje (" + appsF.length + ")", sub: appsF.map(function(g) { return g.title }).join(", "),
                                       icon: icons + "places/scalable/folder-symbolic.svg", kind: "game", arg: "__aplikacje" })
            games.forEach(function(g) {
                if (g.category === "aplikacje") return
                var pl = String(g.platforms || "windows").split(",")
                var names = { windows: "Windows", macos: "macOS", linux: "Linux", startax: "Startax" }
                r.push({ title: g.title, sub: (pl.indexOf("startax") >= 0 ? "Na tablet! · " : "") + pl.map(function(x) { return names[x] || x }).join(", "),
                         icon: icons + "apps/scalable/system-users-symbolic.svg", kind: "game", arg: g.id })
            })
        } else if (c === 4) {
            r.push({ title: "WiFi", sub: wifiState, icon: icons + "devices/scalable/network-wifi-symbolic.svg", kind: "url", arg: "settings:///system/wifi" })
            r.push({ title: "Bluetooth", sub: btOn ? "wlaczony" : "wylaczony", icon: icons + "status/scalable/bluetooth-active.svg", kind: "url", arg: "settings:///system/bluetooth" })
            r.push({ title: "Siec komorkowa", sub: "modem LTE", icon: icons + "status/scalable/network-cellular-lte.svg", kind: "url", arg: "settings:///system/cellular" })
        } else if (c === 5) {
            r.push({ title: "Aktualizacje", sub: updSub(), icon: icons + "actions/scalable/reload.svg", kind: "update", red: !!(upd && upd.available) })
            r.push({ title: "Uklad menu", sub: layoutMode === 0 ? "Krzyzowe" : "Kafelki", icon: icons + "actions/scalable/view-grid-symbolic.svg", kind: "layout" })
            r.push({ title: "Kolor", sub: accents[accentIdx].name, icon: icons + "actions/scalable/edit.svg", kind: "accent" })
            r.push({ title: "Tapeta", sub: wall.indexOf("file:") === 0 ? "Twoje zdjecie" : wallDef().name, icon: icons + "actions/scalable/image-x-generic-symbolic.svg", kind: "wall" })
            r.push({ title: "Widgety", sub: widgets ? "Wlaczone (zegar, bateria, Jajferkag)" : "Wylaczone", icon: icons + "actions/scalable/view-grid-symbolic.svg", kind: "widgets" })
            r.push({ title: "Animacje", sub: fx ? "Pelne" : "Wylaczone (szybciej, mniej baterii)", icon: icons + "actions/scalable/media-playback-start.svg", kind: "fx" })
            r.push({ title: "Wyjscie: gest od lewej", sub: exitLeft ? "Wlaczone · przesun palcem od lewej krawedzi" : "Wylaczone", icon: icons + "actions/scalable/go-next.svg", kind: "exitLeft" })
            r.push({ title: "Wyjscie: gest od dolu", sub: exitBottom ? "Wlaczone · przesun palcem z dolu do gory" : "Wylaczone", icon: icons + "actions/scalable/go-up.svg", kind: "exitBottom" })
            r.push({ title: "Wyjscie: przycisk Startax", sub: exitButton ? "Wlaczony · plywajacy krzyzyk, mozna go przesuwac" : "Wylaczony", icon: icons + "actions/scalable/add.svg", kind: "exitButton" })
            r.push({ title: "Co dodalismy", sub: "Nowosci w Startax " + version + " i wczesniejszych", icon: icons + "actions/scalable/starred.svg", kind: "news" })
            r.push({ title: "Wycieczka po Startaxie", sub: "Pokaz jeszcze raz powitanie i podpowiedzi", icon: icons + "actions/scalable/help.svg", kind: "tour" })
            r.push({ title: "Ekran i jasnosc", sub: "Ustawienia Ubuntu", icon: icons + "status/scalable/display-brightness-symbolic.svg", kind: "url", arg: "settings:///system/brightness" })
            r.push({ title: "Dzwiek", sub: "Ustawienia Ubuntu", icon: icons + "devices/scalable/audio-speakers-symbolic.svg", kind: "url", arg: "settings:///system/sound" })
            r.push({ title: "Wszystkie ustawienia", sub: "", icon: icons + "actions/scalable/settings.svg", kind: "url", arg: "settings:///" })
        } else if (c === 6) {
            r.push({ title: "Bateria", sub: battPct + "% · " + battStatus + (battTemp ? " · " + battTemp : ""), icon: icons + "status/scalable/battery-full-symbolic.svg", kind: "none" })
            r.push({ title: "Pamiec RAM", sub: memInfo, icon: icons + "actions/scalable/info.svg", kind: "none" })
            r.push({ title: "Jadro", sub: kernel, icon: icons + "actions/scalable/info.svg", kind: "none" })
            r.push({ title: "Adres IP", sub: ipAddr, icon: icons + "devices/scalable/network-wifi-symbolic.svg", kind: "none" })
            r.push({ title: "Czas pracy", sub: uptimeStr, icon: icons + "actions/scalable/clock.svg", kind: "none" })
            r.push({ title: "Wyjscie z apek (warstwa)", sub: ovInfo, icon: icons + "actions/scalable/go-up.svg", kind: "none", red: ovInfo.indexOf("dziala (") !== 0 })
            r.push({ title: "Startax OS", sub: "wersja " + version + " · baza Ubuntu Touch (Halium 9)", icon: icons + "actions/scalable/info.svg", kind: "none" })
        }
        return r
    }
    function activate(it, px, py) {
        if (!it) return
        if (it.kind === "url") {
            if (px !== undefined) launchFx.play(px, py)
            if (startApp) {
                if (it.appId) startApp(it.appId, null)
                else startApp("ubuntu-system-settings", [it.arg])
            } else Qt.openUrlExternally(it.arg)
        }
        else if (it.kind === "layout") { layoutMode = 1 - layoutMode; save("layout", layoutMode) }
        else if (it.kind === "accent") { accentIdx = (accentIdx + 1) % accents.length; save("accent", accentIdx) }
        else if (it.kind === "logout") logout()
        else if (it.kind === "login") started = false
        else if (it.kind === "games") { gamesErr = ""; loadGames() }
        else if (it.kind === "update") updAction()
        else if (it.kind === "gadajka") openGadajka()
        else if (it.kind === "store") openPage("sklep.qml")
        else if (it.kind === "game") openPage("sklep.qml", it.arg)
        else if (it.kind === "wall") wallPicker = true
        else if (it.kind === "widgets") { widgets = !widgets; save("widgets", widgets ? "1" : "0") }
        else if (it.kind === "fx") { fx = !fx; save("fx", fx ? "1" : "0") }
        else if (/^exit/.test(it.kind)) toggleExit(it.kind)
        else if (it.kind === "news") newsOpen = true
        else if (it.kind === "tour") { if (me) welcomeOpen = true; else toast("Zaloguj sie kontem Jajferkag, a cie oprowadzimy") }
        if (it.kind !== "url") tick++
    }
    function setCat(c) {
        c = Math.max(0, Math.min(cats.length - 1, c))
        if (c === cat) return
        if (fx) { listIntro = true; introOff.restart() }
        cat = c
    }
    function setIdx(i) {
        var n = itemsFor(cat).length
        var a = curIdx.slice(); a[cat] = Math.max(0, Math.min(n - 1, i)); curIdx = a
    }

    // zegar tylko gdy go widac (w powloce zegar jest w pasku Ubuntu, a z logowania korzysta ekran startowy)
    Timer { interval: 1000; running: root.shown && (!embedded || !started); repeat: true; onTriggered: clock.now = new Date() }
    Timer { interval: 15000; running: root.shown; repeat: true; onTriggered: refreshSystem() }

    Component.onCompleted: {
        layoutMode = parseInt(load("layout", "0"))
        accentIdx = parseInt(load("accent", "0"))
        fx = load("fx", "1") === "1"
        wall = load("wall", "fale")
        widgets = load("widgets", "1") === "1"
        exitLeft = load("exitLeft", "1") === "1"
        exitBottom = load("exitBottom", "1") === "1"
        exitButton = load("exitButton", "0") === "1"
        token = load("token", "")
        refreshSystem(); loadGames(); checkMe()
        fixOldUpdater()
        intro.start()
    }

    // wejscie pulpitu: delikatne pojawienie sie i przyblizenie
    ParallelAnimation {
        id: intro
        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: dur(520); easing.type: Easing.OutCubic }
        NumberAnimation { target: content; property: "scale"; from: 1.06; to: 1; duration: dur(620); easing.type: Easing.OutCubic }
    }

    Item {   // cala zawartosc (do animacji wejscia)
    id: content
    anchors.fill: parent
    // ================= TLO =================
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: root.wallDef().a; Behavior on color { ColorAnimation { duration: dur(600) } } }
            GradientStop { position: 0.55; color: root.wallDef().b; Behavior on color { ColorAnimation { duration: dur(600) } } }
            GradientStop { position: 1.0; color: root.wallDef().c; Behavior on color { ColorAnimation { duration: dur(600) } } }
        }
    }
    Image {   // wlasne zdjecie
        id: wallImg
        anchors.fill: parent
        visible: root.wall.indexOf("file:") === 0
        source: visible ? root.wall : ""
        asynchronous: true; fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1200
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: dur(500) } }
        Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.45 }   // przyciemnienie pod napisy
    }
    Repeater {   // plynace fale
        model: root.wall.indexOf("file:") === 0 ? 0 : 3
        Rectangle {
            width: root.width * 2.2; height: root.height * 0.22
            x: -root.width * 0.6
            y: root.height * (0.34 + index * 0.09)
            radius: height / 2
            color: index === 1 ? root.cRed : root.accent
            opacity: index === 1 ? 0.035 : 0.06
            rotation: -8 + index * 6
            SequentialAnimation on rotation {
                loops: Animation.Infinite
                running: root.shown && root.fx
                NumberAnimation { to: -2 + index * 7; duration: 9000 + index * 2500; easing.type: Easing.InOutSine }
                NumberAnimation { to: -8 + index * 6; duration: 9000 + index * 2500; easing.type: Easing.InOutSine }
            }
        }
    }

    // ================= PASEK GORNY =================
    Item {
        id: topBar
        width: parent.width; height: 90 * u
        z: 10
        Text {
            x: 36 * u; anchors.verticalCenter: parent.verticalCenter
            text: "Starta<font color='" + root.cRed + "'>x</font>"
            textFormat: Text.StyledText
            color: root.accent; font.pixelSize: 44 * u; font.family: root.fontName; font.bold: true
        }
        Text {
            id: clock
            property var now: new Date()
            visible: !embedded
            anchors.centerIn: parent
            text: Qt.formatTime(now, "HH:mm")
            color: root.cText; font.pixelSize: 40 * u; font.family: root.fontName
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 36 * u
            anchors.verticalCenter: parent.verticalCenter
            spacing: 22 * u
            Rectangle {
                visible: root.started
                width: 140 * u; height: 60 * u; radius: 30 * u; anchors.verticalCenter: parent.verticalCenter
                color: sbm.pressed ? "#16473a" : "#0f3326"; border.color: "#1d5a43"; border.width: 2 * u
                Text { anchors.centerIn: parent; text: "Szukaj"; color: root.accent; font.pixelSize: 28 * u; font.family: root.fontName }
                MouseArea { id: sbm; anchors.fill: parent; onClicked: { root.query = ""; root.searchOpen = true; searchIn.forceActiveFocus() } }
            }
            Text { visible: !!(upd && upd.available); text: "Aktualizacja!"; color: root.cRed; font.bold: true; font.pixelSize: 30 * u; font.family: root.fontName; anchors.verticalCenter: parent.verticalCenter }
            Text { text: me ? me.name : "gosc"; color: root.cDim; font.pixelSize: 30 * u; font.family: root.fontName; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: !embedded; text: wifiState === "polaczone" ? "WiFi" : "WiFi ✕"; color: wifiState === "polaczone" ? root.accent : root.cRed; font.pixelSize: 30 * u; font.family: root.fontName; anchors.verticalCenter: parent.verticalCenter }
            Text { visible: !embedded; text: battPct + "%" + (battStatus === "laduje sie" ? " ⚡" : ""); color: parseInt(battPct) < 15 ? root.cRed : root.cText; font.pixelSize: 30 * u; font.family: root.fontName; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ================= EKRAN LOGOWANIA =================
    Item {
        id: loginScreen
        anchors.fill: parent
        opacity: started ? 0 : 1
        scale: started ? 0.92 : 1
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: dur(380); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: dur(420); easing.type: Easing.OutCubic } }
        z: 5
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width * 0.8, 900 * u)
            spacing: 30 * u
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Starta<font color='" + root.cRed + "'>x</font> OS"
                textFormat: Text.StyledText
                color: root.accent; font.pixelSize: 130 * u; font.family: root.fontName; font.bold: true
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(clock.now, "HH:mm") + "  ·  " + clock.now.toLocaleDateString(Qt.locale("pl_PL"), "dddd, d MMMM")
                color: root.cDim; font.pixelSize: 38 * u; font.family: root.fontName
            }
            Item { width: 1; height: 40 * u }
            Text { text: "Zaloguj sie kontem Jajferkag"; color: root.cText; font.pixelSize: 42 * u ; font.family: root.fontName}
            Rectangle {
                width: parent.width; height: 110 * u; radius: 22 * u
                color: "#0f3326"; border.color: nameIn.activeFocus ? root.accent : "#1d5a43"; border.width: 3 * u
                TextInput {
                    id: nameIn
                    anchors.fill: parent; anchors.margins: 30 * u
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.cText; font.pixelSize: 42 * u; font.family: root.fontName
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                    onAccepted: passIn.forceActiveFocus()
                    Text { visible: !nameIn.text; text: "Nazwa"; color: "#5f8f7a"; font: nameIn.font; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Rectangle {
                width: parent.width; height: 110 * u; radius: 22 * u
                color: "#0f3326"; border.color: passIn.activeFocus ? root.accent : "#1d5a43"; border.width: 3 * u
                TextInput {
                    id: passIn
                    anchors.fill: parent; anchors.margins: 30 * u
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.cText; font.pixelSize: 42 * u; font.family: root.fontName
                    echoMode: TextInput.Password
                    inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase | Qt.ImhSensitiveData
                    onAccepted: loginBtn.go()
                    Text { visible: !passIn.text; text: "Haslo"; color: "#5f8f7a"; font: passIn.font; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Text { id: loginErr; text: ""; color: root.cRed; font.pixelSize: 34 * u; font.family: root.fontName; visible: text !== ""; wrapMode: Text.Wrap; width: parent.width }
            Rectangle {
                id: loginBtn
                width: parent.width; height: 120 * u; radius: 60 * u
                color: lma.pressed ? Qt.darker(root.cGreen, 1.3) : root.cGreen
                property bool busy: false
                function go() {
                    if (busy) return
                    var n = nameIn.text.trim(), p = passIn.text
                    if (!n || !p) { loginErr.text = "Wpisz nazwe i haslo."; return }
                    busy = true; loginErr.text = ""
                    apiCall("POST", "/auth/login", { name: n, password: p }, function(st, d) {
                        busy = false
                        if (st === 200 && d && d.token) {
                            token = d.token; me = d.user; save("token", token)
                            passIn.text = ""; showWelcome(); started = true; tick++
                        } else loginErr.text = d && d.error ? d.error : (st === 0 ? "Brak internetu." : "Blad " + st)
                    })
                }
                Text { anchors.centerIn: parent; text: loginBtn.busy ? "Loguje..." : "Zaloguj"; color: "#03140c"; font.pixelSize: 46 * u; font.family: root.fontName; font.bold: true }
                MouseArea { id: lma; anchors.fill: parent; onClicked: loginBtn.go() }
            }
            Rectangle {
                width: parent.width; height: 110 * u; radius: 55 * u
                color: "transparent"; border.color: root.accent; border.width: 3 * u
                Text { anchors.centerIn: parent; text: "Wejdz bez konta"; color: root.accent; font.pixelSize: 40 * u ; font.family: root.fontName}
                MouseArea { anchors.fill: parent; onClicked: { started = true; tick++ } }
            }
        }
    }

    // ================= MENU KRZYZOWE =================
    Item {
        id: cross
        anchors.fill: parent
        opacity: started && layoutMode === 0 ? 1 : 0
        scale: started && layoutMode === 0 ? 1 : 1.08
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: dur(380); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: dur(450); easing.type: Easing.OutCubic } }
        readonly property real rowY: parent.height > parent.width ? parent.height * 0.20 : parent.height * 0.28
        readonly property real catW: 260 * u
        readonly property real itemH: 150 * u
        property real dragX: 0
        property real dragY: 0
        property var items: itemsFor(cat)

        // widgety: zegar, bateria, Jajferkag
        Row {
            id: widgetRow
            visible: root.widgets && root.width < root.height
            anchors.horizontalCenter: parent.horizontalCenter
            y: topBar.height + 26 * u
            spacing: 22 * u
            readonly property real wh: Math.max(120 * u, cross.rowY - topBar.height - 60 * u)
            Rectangle {   // zegar
                width: 470 * u; height: widgetRow.wh; radius: 34 * u
                color: "#990d2b20"; border.color: "#1d5a43"; border.width: 2 * u
                Column {
                    anchors.centerIn: parent
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(clock.now, "HH:mm"); color: root.cText; font.pixelSize: Math.min(110 * u, widgetRow.wh * 0.5); font.bold: true; font.family: root.fontName }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: clock.now.toLocaleDateString(Qt.locale("pl_PL"), "dddd, d MMMM"); color: root.cDim; font.pixelSize: 30 * u; font.family: root.fontName }
                }
            }
            Rectangle {   // bateria
                width: 290 * u; height: widgetRow.wh; radius: 34 * u
                color: "#990d2b20"; border.color: "#1d5a43"; border.width: 2 * u
                property real pct: Math.max(0, Math.min(100, parseInt(root.battPct) || 0))
                Rectangle {   // pasek naladowania od dolu
                    anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right; anchors.margins: 2 * u
                    height: (parent.height - 4 * u) * parent.pct / 100; radius: 32 * u
                    color: parent.pct < 15 ? Qt.rgba(1, 0.35, 0.35, 0.25) : Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.18)
                    Behavior on height { NumberAnimation { duration: dur(800); easing.type: Easing.OutCubic } }
                }
                Column {
                    anchors.centerIn: parent
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.battPct + "%"; color: parent.parent.pct < 15 ? root.cRed : root.cText; font.pixelSize: Math.min(80 * u, widgetRow.wh * 0.4); font.bold: true; font.family: root.fontName }
                    Text { anchors.horizontalCenter: parent.horizontalCenter; text: root.battStatus === "laduje sie" ? "laduje ⚡" : root.battStatus; color: root.cDim; font.pixelSize: 28 * u; font.family: root.fontName }
                }
            }
            Rectangle {   // Jajferkag
                width: 290 * u; height: widgetRow.wh; radius: 34 * u
                color: jwm.pressed ? "#16473a" : "#990d2b20"; border.color: "#1d5a43"; border.width: 2 * u
                Column {
                    anchors.centerIn: parent; width: parent.width - 40 * u
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: "Jajferkag"; color: root.accent; font.pixelSize: 32 * u; font.bold: true; font.family: root.fontName }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; text: root.me ? root.me.name : "gosc"; color: root.cText; font.pixelSize: 36 * u; font.family: root.fontName }
                    Text { width: parent.width; horizontalAlignment: Text.AlignHCenter; text: root.games.length ? root.games.length + " gier i apek" : ""; color: root.cDim; font.pixelSize: 24 * u; font.family: root.fontName }
                }
                MouseArea { id: jwm; anchors.fill: parent; onClicked: root.openPage("sklep.qml") }
            }
        }

        // kategorie poziomo przez srodek
        Item {
            id: catRow
            x: root.width / 2 - cross.catW / 2 - cat * cross.catW + cross.dragX
            y: cross.rowY
            Behavior on x { enabled: cross.dragX === 0; NumberAnimation { duration: dur(420); easing.type: Easing.OutBack; easing.overshoot: 1.1 } }
            Repeater {
                model: cats
                Item {
                    x: index * cross.catW; width: cross.catW; height: 230 * u
                    property bool sel: index === cat
                    Image {
                        id: ci
                        source: icons + modelData.icon
                        width: (sel ? 120 : 84) * u; height: width
                        sourceSize: Qt.size(160, 160)
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: sel ? 0 : 20 * u
                        visible: false
                        Behavior on width { NumberAnimation { duration: dur(360); easing.type: Easing.OutBack } }
                        Behavior on y { NumberAnimation { duration: dur(360); easing.type: Easing.OutBack } }
                    }
                    ColorOverlay {
                        anchors.fill: ci; source: ci
                        cached: true
                        color: sel ? root.accent : root.cDim
                        opacity: sel ? 1 : 0.55
                        Behavior on opacity { NumberAnimation { duration: dur(250) } }
                    }
                    Rectangle {   // poswiata pod wybrana kategoria
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 205 * u; height: 6 * u; radius: 3 * u
                        width: sel ? 90 * u : 0
                        color: root.accent; opacity: sel ? 1 : 0
                        Behavior on width { NumberAnimation { duration: dur(380); easing.type: Easing.OutBack } }
                        Behavior on opacity { NumberAnimation { duration: dur(250) } }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 140 * u
                        text: modelData.name
                        color: sel ? root.cText : root.cDim
                        opacity: sel ? 1 : 0.6
                        font.pixelSize: (sel ? 40 : 32) * u; font.family: root.fontName; font.bold: sel
                    }
                }
            }
        }

        // lista w pionie pod wybrana kategoria
        Item {
            id: listArea
            x: root.width / 2 - 170 * u
            width: root.width / 2 + 140 * u
            y: cross.rowY + 250 * u
            height: root.height - y
            Repeater {
                model: cross.items
                Item {
                    property int rel: index - curIdx[cat]
                    property bool sel: rel === 0
                    property bool suru: (modelData.icon || "").indexOf("suru") >= 0
                    id: row
                    width: listArea.width; height: cross.itemH
                    y: rel * cross.itemH + (rel > 0 ? 40 * u : 0) + cross.dragY
                    visible: rel >= -2 && y < listArea.height
                    opacity: (rel < 0 ? 0.25 : (sel ? 1 : 0.75)) * introK
                    property real introK: 1
                    transform: Translate { x: (1 - row.introK) * 160 * u }
                    Behavior on y { enabled: cross.dragY === 0; NumberAnimation { duration: dur(260); easing.type: Easing.OutBack; easing.overshoot: 0.9 } }
                    Component.onCompleted: if (root.listIntro && rel >= 0 && rel < 8) { introK = 0; introA.start() }
                    SequentialAnimation {
                        id: introA
                        PauseAnimation { duration: Math.max(0, row.rel) * 45 }
                        NumberAnimation { target: row; property: "introK"; to: 1; duration: 380; easing.type: Easing.OutCubic }
                    }
                    Rectangle {
                        id: hl
                        anchors.fill: parent; anchors.rightMargin: 40 * u
                        radius: 24 * u
                        color: sel ? Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.13) : "transparent"
                        border.color: sel ? root.accent : "transparent"; border.width: 2 * u
                        Behavior on color { ColorAnimation { duration: dur(200) } }
                        // oddech zaznaczenia (tylko gdy pulpit widac)
                        SequentialAnimation on border.width {
                            running: row.sel && root.shown && root.fx
                            loops: Animation.Infinite
                            NumberAnimation { to: 4 * u; duration: 900; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 2 * u; duration: 900; easing.type: Easing.InOutSine }
                        }
                    }
                    Image {
                        id: ii
                        x: 24 * u; anchors.verticalCenter: parent.verticalCenter
                        width: 96 * u; height: 96 * u
                        sourceSize: Qt.size(128, 128)
                        asynchronous: true
                        fillMode: Image.PreserveAspectFit
                        source: modelData.icon || ""
                        visible: !parent.suru
                    }
                    ColorOverlay {
                        anchors.fill: ii; source: ii
                        cached: true
                        visible: parent.suru
                        color: modelData.red ? root.cRed : (parent.sel ? root.accent : root.cDim)
                    }
                    Column {
                        x: 150 * u; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - 60 * u
                        Text { text: modelData.title; color: modelData.red ? root.cRed : root.cText; font.pixelSize: (row.sel ? 44 : 38) * u; font.family: root.fontName; elide: Text.ElideRight; width: parent.width }
                        Text { text: modelData.sub || ""; visible: text !== ""; color: root.cDim; font.pixelSize: 30 * u; font.family: root.fontName; elide: Text.ElideRight; width: parent.width }
                    }
                }
            }
        }

        // gesty: poziomo = kategorie, pionowo = lista, stukniecie = wybierz/otworz
        MouseArea {
            anchors.fill: parent
            anchors.topMargin: topBar.height
            property real sx: 0
            property real sy: 0
            property bool horiz: false
            property bool decided: false
            onPressed: { sx = mouse.x; sy = mouse.y; decided = false }
            onPositionChanged: {
                var dx = mouse.x - sx, dy = mouse.y - sy
                if (!decided && (Math.abs(dx) > 25 || Math.abs(dy) > 25)) { decided = true; horiz = Math.abs(dx) > Math.abs(dy) }
                if (decided) { if (horiz) cross.dragX = dx; else cross.dragY = dy }
            }
            onReleased: {
                var gy = mouse.y + topBar.height
                if (decided && horiz) {
                    var steps = Math.round(-cross.dragX / cross.catW)
                    if (steps === 0 && Math.abs(cross.dragX) > 60) steps = cross.dragX < 0 ? 1 : -1
                    cross.dragX = 0; setCat(cat + steps)
                } else if (decided) {
                    var s = Math.round(-cross.dragY / cross.itemH)
                    cross.dragY = 0; setIdx(curIdx[cat] + s)
                } else if (gy > cross.rowY - 20 * u && gy < cross.rowY + 240 * u) {
                    setCat(cat + Math.round((mouse.x - root.width / 2) / cross.catW))
                } else {
                    var ly = gy - listArea.y
                    if (ly >= 0) {
                        var rel = ly < cross.itemH ? 0 : Math.floor((ly - 40 * u) / cross.itemH)
                        if (rel === 0) activate(cross.items[curIdx[cat]], listArea.x + 72 * u, listArea.y + cross.itemH / 2)
                        else if (curIdx[cat] + rel < cross.items.length) setIdx(curIdx[cat] + rel)
                    } else if (gy > cross.rowY + 240 * u) {
                        setIdx(curIdx[cat] - 1)
                    }
                }
            }
        }
    }

    // ================= KAFELKI =================
    Item {
        id: tiles
        anchors.fill: parent
        anchors.topMargin: topBar.height
        opacity: started && layoutMode === 1 ? 1 : 0
        scale: started && layoutMode === 1 ? 1 : 1.08
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: dur(380); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: dur(450); easing.type: Easing.OutCubic } }
        ListView {
            id: tabs
            width: parent.width; height: 120 * u
            orientation: ListView.Horizontal
            model: cats
            spacing: 14 * u
            leftMargin: 24 * u; rightMargin: 24 * u
            delegate: Item {
                height: tabs.height; width: tl.width + 60 * u
                Rectangle {
                    anchors.centerIn: parent
                    height: 90 * u; width: parent.width; radius: 45 * u
                    color: index === cat ? root.accent : "#0f3326"
                    Behavior on color { ColorAnimation { duration: dur(220) } }
                }
                Text { id: tl; anchors.centerIn: parent; text: modelData.name; font.pixelSize: 34 * u; font.family: root.fontName; color: index === cat ? "#03140c" : root.cText; font.bold: index === cat }
                MouseArea { anchors.fill: parent; onClicked: setCat(index) }
            }
        }
        GridView {
            id: grid
            y: tabs.height + 20 * u
            width: parent.width; height: parent.height - y
            leftMargin: 30 * u; rightMargin: 30 * u
            cellWidth: (width - 60 * u) / (root.width > root.height ? 5 : 3)
            cellHeight: cellWidth * 1.05
            clip: true
            model: itemsFor(cat)
            populate: Transition {
                enabled: root.fx
                SequentialAnimation {
                    PauseAnimation { duration: Math.max(0, Math.min(ViewTransition.index, 12)) * 30 }
                    ParallelAnimation {
                        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 300 }
                        NumberAnimation { property: "scale"; from: 0.7; to: 1; duration: 380; easing.type: Easing.OutBack }
                    }
                }
            }
            delegate: Item {
                id: tile
                width: grid.cellWidth; height: grid.cellHeight
                scale: tma.pressed ? 0.93 : 1
                Behavior on scale { NumberAnimation { duration: dur(160); easing.type: Easing.OutBack } }
                property bool suru: (modelData.icon || "").indexOf("suru") >= 0
                Rectangle {
                    anchors.fill: parent; anchors.margins: 14 * u; radius: 30 * u
                    color: tma.pressed ? "#16473a" : "#0d2b20"
                    border.color: modelData.red ? root.cRed : "#1d5a43"; border.width: 2 * u
                    Image {
                        id: ti
                        anchors.horizontalCenter: parent.horizontalCenter; y: parent.height * 0.14
                        width: parent.width * 0.42; height: width
                        sourceSize: Qt.size(160, 160); fillMode: Image.PreserveAspectFit; asynchronous: true
                        source: modelData.icon || ""
                        visible: !parent.parent.suru
                    }
                    ColorOverlay { anchors.fill: ti; source: ti; cached: true; visible: parent.parent.suru; color: modelData.red ? root.cRed : root.accent }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.66; width: parent.width - 30 * u
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.title; color: modelData.red ? root.cRed : root.cText
                        font.pixelSize: 32 * u; font.family: root.fontName; elide: Text.ElideRight
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.80; width: parent.width - 30 * u
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.sub || ""; color: root.cDim; font.pixelSize: 24 * u; font.family: root.fontName; elide: Text.ElideRight
                    }
                    MouseArea { id: tma; anchors.fill: parent; onClicked: { var p = tile.mapToItem(root, tile.width / 2, tile.height / 2); activate(modelData, p.x, p.y) } }
                }
            }
        }
    }

    Rectangle {
        visible: started && layoutMode === 0
        anchors.bottom: parent.bottom; width: parent.width; height: 220 * u
        gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 0.6; color: "#05150e" } }
    }
    // podpowiedz na dole
    Text {
        visible: started && layoutMode === 0
        anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * u
        anchors.horizontalCenter: parent.horizontalCenter
        text: "◀ ▶ przesun kategorie   ·   ▲ ▼ przesun liste   ·   stuknij, zeby otworzyc"
        color: root.cDim; opacity: 0.6; font.pixelSize: 26 * u; font.family: root.fontName
    }
    }   // content

    // wybuch przy otwieraniu apki: kolo w kolorze akcentu rosnie z miejsca stukniecia
    Rectangle {
        id: launchFx
        property real cx: 0
        property real cy: 0
        function play(x, y) { if (!root.fx) return; cx = x; cy = y; launchAnim.restart() }
        width: 40 * u; height: width; radius: width / 2
        x: cx - width / 2; y: cy - height / 2
        color: root.accent; opacity: 0; visible: opacity > 0
        ParallelAnimation {
            id: launchAnim
            NumberAnimation { target: launchFx; property: "width"; from: 40 * u; to: Math.max(root.width, root.height) * 2.4; duration: 420; easing.type: Easing.InCubic }
            SequentialAnimation {
                NumberAnimation { target: launchFx; property: "opacity"; from: 0; to: 0.45; duration: 120 }
                PauseAnimation { duration: 180 }
                NumberAnimation { target: launchFx; property: "opacity"; to: 0; duration: 260 }
            }
        }
    }

    // komunikat na dole
    Rectangle {
        id: toastBox
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 260 * u
        width: toastText.width + 80 * u; height: 90 * u; radius: 45 * u
        color: "#0f3326"; border.color: root.accent; border.width: 2 * u
        opacity: 0; visible: opacity > 0
        Text { id: toastText; anchors.centerIn: parent; color: root.cText; font.pixelSize: 34 * u; font.family: root.fontName }
        SequentialAnimation {
            id: toastAnim
            ParallelAnimation {
                NumberAnimation { target: toastBox; property: "opacity"; from: 0; to: 1; duration: dur(160) }
                NumberAnimation { target: toastBox; property: "scale"; from: 0.85; to: 1; duration: dur(260); easing.type: Easing.OutBack }
            }
            PauseAnimation { duration: 1600 }
            NumberAnimation { target: toastBox; property: "opacity"; to: 0; duration: dur(300) }
        }
    }

    // strony (Gadajka, Sklep) wjezdzaja od dolu na caly ekran
    Loader {
        id: pageLd
        width: parent.width; height: parent.height
        z: 50
        active: false
        y: root.pageOpen ? 0 : root.height
        Behavior on y { NumberAnimation { duration: dur(380); easing.type: Easing.OutCubic } }
        visible: y < root.height
        onYChanged: if (y >= root.height && !root.pageOpen) { active = false; root.pageSrc = "" }
        source: root.pageSrc
        onLoaded: {
            if (item.hasOwnProperty("token")) item.token = Qt.binding(function() { return root.token })
            if (item.hasOwnProperty("startApp")) item.startApp = root.startApp
            if (item.hasOwnProperty("focusId")) item.focusId = root.pageFocus
            item.api = root.api
            item.accent = Qt.binding(function() { return root.accent })
            item.fontName = root.fontName
            item.fx = Qt.binding(function() { return root.fx })
            item.close = function() { root.pageOpen = false }
        }
    }

    // ---------- wyszukiwarka ----------
    Rectangle {
        id: searchLayer
        anchors.fill: parent; z: 45
        color: "#e604140d"
        opacity: root.searchOpen ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: dur(220) } }
        MouseArea { anchors.fill: parent; onClicked: root.searchOpen = false }
        Rectangle {
            id: sbox
            x: 40 * u; y: (root.searchOpen ? 60 : 20) * u
            Behavior on y { NumberAnimation { duration: dur(320); easing.type: Easing.OutBack } }
            width: parent.width - 80 * u; height: 120 * u; radius: 60 * u
            color: "#0f3326"; border.color: root.accent; border.width: 3 * u
            TextInput {
                id: searchIn
                anchors.fill: parent; anchors.leftMargin: 50 * u; anchors.rightMargin: 130 * u
                verticalAlignment: TextInput.AlignVCenter
                color: root.cText; font.pixelSize: 44 * u; font.family: root.fontName
                inputMethodHints: Qt.ImhNoPredictiveText
                onTextChanged: root.query = text
                onVisibleChanged: if (!visible) text = ""
                Text { visible: !searchIn.text; text: "Szukaj apek, ustawien, gier..."; color: "#5f8f7a"; font: searchIn.font; anchors.verticalCenter: parent.verticalCenter }
            }
            Text {
                anchors.right: parent.right; anchors.rightMargin: 46 * u; anchors.verticalCenter: parent.verticalCenter
                text: "✕"; color: root.cDim; font.pixelSize: 44 * u
                MouseArea { anchors.fill: parent; anchors.margins: -20 * u; onClicked: root.searchOpen = false }
            }
        }
        ListView {
            id: sres
            anchors.top: sbox.bottom; anchors.topMargin: 30 * u
            anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
            clip: true
            model: root.searchOpen ? root.searchResults() : []
            delegate: Item {
                width: sres.width; height: 130 * u
                Rectangle {
                    anchors.fill: parent; anchors.leftMargin: 40 * u; anchors.rightMargin: 40 * u; anchors.bottomMargin: 10 * u
                    radius: 24 * u; color: srm.pressed ? "#16473a" : "#0d2b20"; border.color: "#1d5a43"; border.width: 2 * u
                    Column {
                        x: 34 * u; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 260 * u
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.it.title; color: modelData.it.red ? root.cRed : root.cText; font.pixelSize: 38 * u; font.family: root.fontName }
                        Text { width: parent.width; elide: Text.ElideRight; text: modelData.it.sub || ""; visible: text !== ""; color: root.cDim; font.pixelSize: 26 * u; font.family: root.fontName }
                    }
                    Text { anchors.right: parent.right; anchors.rightMargin: 34 * u; anchors.verticalCenter: parent.verticalCenter; text: modelData.cat; color: root.accent; font.pixelSize: 26 * u; font.family: root.fontName }
                    MouseArea { id: srm; anchors.fill: parent; onClicked: { root.searchOpen = false; root.activate(modelData.it) } }
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter; y: 40 * u
                visible: root.query.trim() !== "" && !sres.count
                text: "Nic nie znalazlem"; color: root.cDim; font.pixelSize: 34 * u; font.family: root.fontName
            }
        }
    }

    // ---------- wybor tapety ----------
    Rectangle {
        anchors.fill: parent; z: 46
        color: "#f004140d"
        opacity: root.wallPicker ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: dur(220) } }
        MouseArea { anchors.fill: parent }
        FolderListModel { id: picsA; folder: "file:///home/phablet/Pictures"; nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.JPG"]; showDirs: false; sortField: FolderListModel.Time }
        FolderListModel { id: picsB; folder: "file:///home/phablet/Pictures/com.ubuntu.camera"; nameFilters: ["*.jpg", "*.jpeg", "*.png", "*.JPG"]; showDirs: false; sortField: FolderListModel.Time }
        Text { x: 40 * u; y: 50 * u; text: "Tapeta"; color: root.cText; font.pixelSize: 56 * u; font.bold: true; font.family: root.fontName }
        Text {
            anchors.right: parent.right; anchors.rightMargin: 50 * u; y: 50 * u
            text: "Gotowe"; color: root.accent; font.pixelSize: 40 * u; font.family: root.fontName
            MouseArea { anchors.fill: parent; anchors.margins: -20 * u; onClicked: root.wallPicker = false }
        }
        GridView {
            id: wgrid
            anchors.fill: parent; anchors.topMargin: 150 * u
            leftMargin: 24 * u; rightMargin: 24 * u
            cellWidth: (width - 48 * u) / 3; cellHeight: cellWidth * 1.55
            clip: true
            model: {
                var r = root.walls.map(function(w) { return { id: w.id, name: w.name, w: w } })
                var add = function(m) { for (var i = 0; i < m.count && r.length < 60; i++) r.push({ id: "" + m.get(i, "fileURL"), name: "" }) }
                if (root.wallPicker) { add(picsB); add(picsA) }
                return r
            }
            delegate: Item {
                width: wgrid.cellWidth; height: wgrid.cellHeight
                Rectangle {
                    anchors.fill: parent; anchors.margins: 14 * u; radius: 26 * u; clip: true
                    border.color: root.wall === modelData.id ? root.accent : "#1d5a43"; border.width: (root.wall === modelData.id ? 6 : 2) * u
                    color: modelData.w ? modelData.w.b : "#0d2b20"
                    Rectangle { visible: !!modelData.w; anchors.fill: parent; anchors.margins: parent.border.width; radius: parent.radius
                        gradient: Gradient { GradientStop { position: 0; color: modelData.w ? modelData.w.a : "black" } GradientStop { position: 1; color: modelData.w ? modelData.w.c : "black" } } }
                    Image { visible: !modelData.w; anchors.fill: parent; anchors.margins: parent.border.width; source: modelData.w ? "" : modelData.id; asynchronous: true; fillMode: Image.PreserveAspectCrop; sourceSize.width: 360 }
                    Text { anchors.centerIn: parent; text: modelData.name; color: root.cText; font.pixelSize: 36 * u; font.bold: true; font.family: root.fontName }
                    scale: wm.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: dur(140); easing.type: Easing.OutBack } }
                    MouseArea { id: wm; anchors.fill: parent; onClicked: { root.wall = modelData.id; root.save("wall", modelData.id); root.tick++ } }
                }
            }
        }
    }

    // ---------- powitanie + wycieczka ----------
    Loader {
        anchors.fill: parent; z: 60
        active: root.welcomeOpen
        source: "witaj.qml"
        onLoaded: {
            item.nick = root.me ? root.me.name : "graczu"
            item.accent = root.accent; item.fontName = root.fontName; item.fx = root.fx
            item.showCat = function(c) { root.setCat(c) }
            item.close = function() { root.welcomeOpen = false; newsTimer.restart() }
        }
    }
    // ---------- Co dodalismy ----------
    Loader {
        anchors.fill: parent; z: 61
        active: root.newsOpen
        source: "nowosci.qml"
        onLoaded: {
            item.version = root.version
            item.accent = root.accent; item.fontName = root.fontName; item.fx = root.fx
            item.close = function() { root.newsOpen = false }
        }
    }
}
