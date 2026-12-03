import QtQuick 2.9

// Startax OS - ladowarka pulpitu.
// Laduje najnowsza zainstalowana wersje z ~/startax/shell/<wersja>/startax.qml (z aktualizacji z GitHuba),
// a gdy jej nie ma albo sie nie laduje - wersje wbudowana (builtin.qml obok tego pliku).
Item {
    id: boot
    property bool embedded: false
    property var startApp: null
    property bool shown: true      // false = pulpit zasloniety przez apke (usypiamy animacje)
    readonly property string builtinUrl: Qt.resolvedUrl("builtin.qml")
    property string version: ""

    function load() {
        var x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE) return
            var v = (x.responseText || "").trim()
            if (/^[0-9]+(\.[0-9]+)*$/.test(v)) {
                version = v
                shell.source = "file:///home/phablet/startax/shell/" + v + "/startax.qml"
            } else {
                version = ""
                shell.source = builtinUrl
            }
        }
        x.open("GET", "file:///home/phablet/startax/shell/current?t=" + Date.now())
        x.send()
    }

    Loader {
        id: shell
        anchors.fill: parent
        onStatusChanged: {
            if (status === Loader.Error && source != boot.builtinUrl) {
                console.log("Startax: wersja " + boot.version + " sie nie laduje, wracam do wbudowanej")
                boot.version = ""
                source = boot.builtinUrl
            }
        }
        onLoaded: {
            item.embedded = Qt.binding(function() { return boot.embedded })
            item.startApp = Qt.binding(function() { return boot.startApp })
            if (item.hasOwnProperty("shown")) item.shown = Qt.binding(function() { return boot.shown })
            if (item.hasOwnProperty("shellReload")) item.shellReload = boot.load
        }
    }

    Component.onCompleted: load()
}
