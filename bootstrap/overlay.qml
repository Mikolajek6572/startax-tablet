import QtQuick 2.9

// Startax OS - ladowarka warstwy nad aplikacjami (gesty/przycisk wyjscia).
// Laduje ~/startax/shell/<wersja>/overlay.qml z aktualizacji albo builtin-overlay.qml.
Item {
    id: boot
    property bool appOpen: false
    property real edgeSize: 24
    property var goHome: null
    readonly property string builtinUrl: Qt.resolvedUrl("builtin-overlay.qml")
    property string version: ""

    function load() {
        var x = new XMLHttpRequest()
        x.onreadystatechange = function() {
            if (x.readyState !== XMLHttpRequest.DONE) return
            var v = (x.responseText || "").trim()
            if (!/^[0-9]+(\.[0-9]+)*$/.test(v)) v = ""
            if (v === version && ov.status === Loader.Ready) return
            version = v
            ov.source = v ? "file:///home/phablet/startax/shell/" + v + "/overlay.qml" : builtinUrl
        }
        x.open("GET", "file:///home/phablet/startax/shell/current?t=" + Date.now())
        x.send()
    }
    // po aktualizacji pulpitu wersja moze sie zmienic - sprawdzane przy otwarciu apki
    onAppOpenChanged: if (appOpen) load()

    Loader {
        id: ov
        anchors.fill: parent
        onStatusChanged: if (status === Loader.Error && source != boot.builtinUrl) source = boot.builtinUrl
        onLoaded: {
            item.appOpen = Qt.binding(function() { return boot.appOpen })
            item.edgeSize = Qt.binding(function() { return boot.edgeSize })
            item.goHome = Qt.binding(function() { return boot.goHome })
        }
    }
    Component.onCompleted: load()
}
