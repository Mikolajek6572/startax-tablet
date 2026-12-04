import QtQuick 2.9

// Startax OS - ekran "Co dodaliśmy": nowosci z kazdej wersji (najnowsza na gorze).
// Pokazuje sie sam raz po aktualizacji, a zawsze jest w Ustawieniach > Co dodalismy.
Rectangle {
    id: n
    width: 1200; height: 1920
    color: "#f204140d"
    property string version: ""
    property color accent: "#7ff5c8"
    property string fontName: "Ubuntu"
    property bool fx: true
    property var close: null
    readonly property color cText: "#e8fff6"
    readonly property color cDim: "#8fbfa9"
    readonly property color cRed: "#ff5a5a"
    readonly property color cGreen: "#2bb673"
    readonly property real u: Math.min(width, height) / 1200
    function dur(ms) { return fx ? ms : 0 }

    readonly property var log: [
        { v: "0.5.6", d: "grudzien 2026", items: [
            "Sklep: przycisk Aktualizuj, gdy apka ma nowa wersje (i Aktualizuj wszystko)",
            "Znaczek Aktualizacja na kafelkach apek i na folderze Aplikacje" ] },
        { v: "0.5.5", d: "", items: [
            "Powitanie po kazdym zalogowaniu kontem Jajferkag i wycieczka po systemie",
            "Ten ekran: Co dodalismy",
            "Naprawione wychodzenie z apek gestem od lewej i od dolu",
            "MultiScrEEns: drugi tablet Startax pokazuje i steruje ekranem pierwszego (WiFi)",
            "Ustawienia > Informacje pokazuja stan warstwy wyjscia (pomaga szukac bledow)" ] },
        { v: "0.5.4", d: "", items: [
            "YouTube jako apka do pobrania ze Sklepu (tylko na Startax)" ] },
        { v: "0.5.3", d: "", items: [
            "Folder Aplikacje: Notatnik, Kalkulator, Stoper i minutnik, Lista zadan",
            "Gry HTML na tablet, np. Krypt0" ] },
        { v: "0.5.2", d: "", items: [
            "Aktualizacje bez kabla - program aktualizacji sam sie podmienia",
            "Poprawki systemu przychodza przez GitHub" ] },
        { v: "0.5.1", d: "", items: [
            "Adres IP w Informacjach",
            "Czytelny komunikat, gdy Sklep nie dziala" ] },
        { v: "0.5.0", d: "", items: [
            "Sklep Startax - apki i gry jednym stuknieciem",
            "Wyszukiwarka, widgety, tapety (tez z Twoich zdjec)",
            "Nowy pasek i ekran startowy Startax" ] },
        { v: "0.4.0", d: "", items: [
            "Gadajka - czat Jajferkag na tablecie",
            "Nowa nazwa: Startax" ] },
        { v: "0.3.0", d: "", items: [
            "Animacje i oszczedzanie baterii pod apkami",
            "Wychodzenie z apek: gesty albo plywajacy przycisk" ] }
    ]

    MouseArea { anchors.fill: parent }

    Text {
        id: head
        x: 50 * n.u; y: 50 * n.u
        text: "Co dodaliśmy"
        color: n.cText; font.pixelSize: 64 * n.u; font.bold: true; font.family: n.fontName
    }
    Text {
        anchors.left: head.left; anchors.top: head.bottom; anchors.topMargin: 6 * n.u
        text: "Masz Startax " + n.version
        color: n.accent; font.pixelSize: 32 * n.u; font.family: n.fontName
    }
    Text {
        anchors.right: parent.right; anchors.rightMargin: 50 * n.u; y: 64 * n.u
        text: "Gotowe"; color: n.accent; font.pixelSize: 42 * n.u; font.family: n.fontName
        MouseArea { anchors.fill: parent; anchors.margins: -24 * n.u; onClicked: if (n.close) n.close() }
    }

    ListView {
        id: list
        anchors.fill: parent; anchors.topMargin: 190 * n.u; anchors.bottomMargin: 30 * n.u
        clip: true
        spacing: 26 * n.u
        model: n.log
        delegate: Item {
            id: dl
            width: list.width; height: box.height
            opacity: 0; x: 60 * n.u
            Component.onCompleted: inAnim.start()
            SequentialAnimation {
                id: inAnim
                PauseAnimation { duration: n.dur(Math.min(index, 6) * 70) }
                ParallelAnimation {
                    NumberAnimation { target: dl; property: "opacity"; to: 1; duration: n.dur(300) }
                    NumberAnimation { target: dl; property: "x"; to: 0; duration: n.dur(380); easing.type: Easing.OutCubic }
                }
            }
            Rectangle {
                id: box
                x: 40 * n.u; width: parent.width - 80 * n.u
                height: inner.height + 60 * n.u
                radius: 30 * n.u
                color: index === 0 ? "#0f3326" : "#0b2219"
                border.color: index === 0 ? n.accent : "#1d5a43"; border.width: (index === 0 ? 3 : 2) * n.u
                Column {
                    id: inner
                    x: 40 * n.u; y: 30 * n.u; width: parent.width - 80 * n.u
                    spacing: 14 * n.u
                    Row {
                        spacing: 20 * n.u
                        Text { text: modelData.v; color: index === 0 ? n.accent : n.cText; font.pixelSize: 46 * n.u; font.bold: true; font.family: n.fontName }
                        Rectangle {
                            visible: modelData.v === n.version
                            anchors.verticalCenter: parent.verticalCenter
                            width: nowT.width + 30 * n.u; height: 44 * n.u; radius: 22 * n.u; color: n.cRed
                            Text { id: nowT; anchors.centerIn: parent; text: "NOWE"; color: "#1a0505"; font.pixelSize: 24 * n.u; font.bold: true; font.family: n.fontName }
                        }
                    }
                    Repeater {
                        model: modelData.items
                        Row {
                            spacing: 18 * n.u
                            width: inner.width
                            Rectangle { width: 14 * n.u; height: width; radius: width / 2; color: n.cGreen; anchors.top: parent.top; anchors.topMargin: 16 * n.u }
                            Text { width: parent.width - 40 * n.u; wrapMode: Text.Wrap; text: modelData; color: n.cDim; font.pixelSize: 34 * n.u; font.family: n.fontName }
                        }
                    }
                }
            }
        }
    }
}
