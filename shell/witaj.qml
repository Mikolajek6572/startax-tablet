import QtQuick 2.9

// Startax OS - powitanie po kazdym zalogowaniu kontem Jajferkag i krotka wycieczka po systemie.
// Pulpit ustawia: nick, accent, fontName, fx, close(), showCat(c) (przelacza kategorie za plansza).
// Po 40 s bez odpowiedzi ekran sam wybiera "Jasne!".
Rectangle {
    id: w
    width: 1200; height: 1920
    color: mode === 0 ? "#f004140d" : "transparent"
    property string nick: "graczu"
    property color accent: "#7ff5c8"
    property string fontName: "Ubuntu"
    property bool fx: true
    property var close: null
    property var showCat: null
    readonly property color cText: "#e8fff6"
    readonly property color cDim: "#8fbfa9"
    readonly property color cRed: "#ff5a5a"
    readonly property color cGreen: "#2bb673"
    readonly property real u: Math.min(width, height) / 1200
    function dur(ms) { return fx ? ms : 0 }

    // 0 = powitanie, 1 = wycieczka
    property int mode: 0
    property int secs: 40
    property int step: 0
    readonly property var steps: [
        { cat: 1, t: "Menu krzyzowe", d: "Przesun palcem w lewo albo w prawo, zeby zmienic kategorie. W gore i w dol wybierasz pozycje, a stukniecie otwiera.", g: "lr" },
        { cat: 1, t: "Szukaj", d: "Przycisk Szukaj w prawym gornym rogu znajdzie kazda apke, ustawienie i gre. Wystarczy wpisac pare liter.", g: "tap" },
        { cat: 3, t: "Jajferkag", d: "Tu jest Gadajka (czat), Sklep Startax i wszystkie gry. Apki jak Notatnik czy Kalkulator siedza w folderze Aplikacje.", g: "tap" },
        { cat: 5, t: "Ustawienia", d: "Zmien tapete, kolor, uklad (krzyz albo kafelki), widgety i animacje. Wszystko zapisuje sie samo.", g: "ud" },
        { cat: 5, t: "Wychodzenie z apek", d: "Przesun palcem od lewej krawedzi albo od dolu do gory i jestes z powrotem na pulpicie. Mozesz tez wlaczyc plywajacy przycisk.", g: "edge" },
        { cat: 5, t: "Aktualizacje", d: "Startax aktualizuje sie sam przez internet. Co nowego w kazdej wersji zobaczysz w Ustawieniach > Co dodalismy.", g: "tap" },
        { cat: 1, t: "Gotowe!", d: "To tyle. Milej zabawy na Startaxie, " + nick + "!", g: "" }
    ]

    function accept() {
        if (mode !== 0) return
        countdown.stop()
        mode = 1; step = 0
        if (showCat) showCat(steps[0].cat)
    }
    function finish() { countdown.stop(); if (close) close() }
    function go(i) {
        if (i >= steps.length) { finish(); return }
        step = Math.max(0, i)
        if (showCat) showCat(steps[step].cat)
    }

    MouseArea { anchors.fill: parent }   // nic nie przechodzi pod spod
    Timer {
        id: countdown
        interval: 1000; repeat: true; running: w.mode === 0
        onTriggered: { w.secs--; if (w.secs <= 0) w.accept() }
    }

    // ================= POWITANIE =================
    Item {
        id: hello
        anchors.fill: parent
        opacity: w.mode === 0 ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: w.dur(350) } }

        // swiecace kola w tle (mieta, zielen, czerwien)
        Repeater {
            model: [ { c: "#7ff5c8", x: 0.15, y: 0.2, s: 0.55 }, { c: "#2bb673", x: 0.85, y: 0.35, s: 0.7 }, { c: "#ff5a5a", x: 0.3, y: 0.85, s: 0.45 } ]
            Rectangle {
                width: w.width * modelData.s; height: width; radius: width / 2
                x: w.width * modelData.x - width / 2; y: w.height * modelData.y - height / 2
                color: modelData.c; opacity: 0.08
                SequentialAnimation on scale {
                    running: w.fx && hello.visible; loops: Animation.Infinite
                    NumberAnimation { from: 0.9; to: 1.15; duration: 3000 + index * 700; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.15; to: 0.9; duration: 3000 + index * 700; easing.type: Easing.InOutSine }
                }
            }
        }

        Column {
            id: col
            anchors.centerIn: parent
            width: Math.min(parent.width - 120 * w.u, 1000 * w.u)
            spacing: 40 * w.u

            // logo: krzyz Startax w kole
            Item {
                id: logo
                width: 220 * w.u; height: width
                anchors.horizontalCenter: parent.horizontalCenter
                scale: 0; rotation: -90
                Rectangle { anchors.fill: parent; radius: width / 2; color: "#0f3326"; border.color: w.accent; border.width: 6 * w.u }
                Rectangle { anchors.centerIn: parent; width: parent.width * 0.6; height: 18 * w.u; radius: 9 * w.u; color: w.accent }
                Rectangle { anchors.centerIn: parent; width: 18 * w.u; height: parent.height * 0.6; radius: 9 * w.u; color: w.cGreen }
                Rectangle { anchors.centerIn: parent; width: 40 * w.u; height: width; radius: width / 2; color: w.cRed }
                Rectangle {   // pierscien, ktory sie rozchodzi
                    id: ring
                    anchors.centerIn: parent; width: parent.width; height: width; radius: width / 2
                    color: "transparent"; border.color: w.accent; border.width: 4 * w.u; opacity: 0
                }
            }

            // "Witaj nick!" - litery wskakuja po kolei
            Row {
                id: title
                anchors.horizontalCenter: parent.horizontalCenter
                scale: Math.min(1, col.width / Math.max(1, implicitWidth))
                readonly property string txt: "Witaj " + w.nick + "!"
                property int shown: 0
                Repeater {
                    model: title.txt.length
                    Text {
                        text: title.txt.charAt(index)
                        color: index >= 6 && index < title.txt.length - 1 ? w.accent : w.cText
                        font.pixelSize: 104 * w.u; font.bold: true; font.family: w.fontName
                        opacity: index < title.shown ? 1 : 0
                        y: index < title.shown ? 0 : 40 * w.u
                        Behavior on opacity { NumberAnimation { duration: w.dur(220) } }
                        Behavior on y { NumberAnimation { duration: w.dur(380); easing.type: Easing.OutBack } }
                    }
                }
            }

            Text {
                id: line2
                width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                text: "Serdecznie witamy cie na systemie Star<font color='" + w.cRed + "'>Tax</font>"
                textFormat: Text.StyledText
                color: w.cText; font.pixelSize: 50 * w.u; font.family: w.fontName
                opacity: 0
            }

            Text {   // pisane jak na maszynie
                id: line3
                width: parent.width; horizontalAlignment: Text.AlignHCenter
                readonly property string full: "Oprowadzimy cię tu trochę..."
                property int n: 0
                text: full.substring(0, n)
                color: w.cDim; font.pixelSize: 44 * w.u; font.family: w.fontName; font.italic: true
                height: 60 * w.u
            }

            Item { width: 1; height: 20 * w.u }

            Row {
                id: btns
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 36 * w.u
                opacity: 0
                // Jasne! - pasek w srodku pokazuje, ile zostalo do samego potwierdzenia
                Rectangle {
                    id: yes
                    width: 400 * w.u; height: 130 * w.u; radius: 65 * w.u; clip: true
                    color: Qt.darker(w.cGreen, 1.5)
                    scale: yma.pressed ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutBack } }
                    Rectangle {
                        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                        width: parent.width * (1 - w.secs / 40)
                        color: w.cGreen; radius: parent.radius
                        Behavior on width { NumberAnimation { duration: 1000 } }
                    }
                    Text { anchors.centerIn: parent; text: "Jasne! (" + w.secs + ")"; color: "#03140c"; font.pixelSize: 48 * w.u; font.bold: true; font.family: w.fontName }
                    MouseArea { id: yma; anchors.fill: parent; onClicked: w.accept() }
                }
                Rectangle {
                    width: 340 * w.u; height: 130 * w.u; radius: 65 * w.u
                    color: nma.pressed ? "#2b0d0d" : "transparent"; border.color: w.cRed; border.width: 4 * w.u
                    Text { anchors.centerIn: parent; text: "Nie teraz"; color: w.cRed; font.pixelSize: 44 * w.u; font.family: w.fontName }
                    MouseArea { id: nma; anchors.fill: parent; onClicked: w.finish() }
                }
            }
        }
    }

    // kolejnosc wejscia: logo -> litery -> druga linia -> pisanie -> przyciski
    SequentialAnimation {
        id: introAnim
        ParallelAnimation {
            NumberAnimation { target: logo; property: "scale"; to: 1; duration: w.dur(650); easing.type: Easing.OutBack }
            NumberAnimation { target: logo; property: "rotation"; to: 0; duration: w.dur(650); easing.type: Easing.OutCubic }
        }
        ParallelAnimation {
            NumberAnimation { target: ring; property: "scale"; from: 1; to: 1.8; duration: w.dur(700) }
            NumberAnimation { target: ring; property: "opacity"; from: 0.8; to: 0; duration: w.dur(700) }
            NumberAnimation { target: title; property: "shown"; from: 0; to: title.txt.length; duration: w.dur(60 * title.txt.length) }
        }
        NumberAnimation { target: line2; property: "opacity"; to: 1; duration: w.dur(500) }
        NumberAnimation { target: line3; property: "n"; from: 0; to: line3.full.length; duration: w.dur(45 * line3.full.length) }
        NumberAnimation { target: btns; property: "opacity"; to: 1; duration: w.dur(350) }
    }
    Component.onCompleted: introAnim.start()

    // ================= WYCIECZKA =================
    // plansza na dole, a nad nia widac pulpit z wlasciwa kategoria
    Rectangle {
        anchors.fill: parent
        color: "#04140d"
        opacity: w.mode === 1 ? 0.35 : 0
        Behavior on opacity { NumberAnimation { duration: w.dur(350) } }
    }
    Rectangle {
        id: card
        visible: w.mode === 1
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 60 * w.u, 1100 * w.u)
        height: tourCol.height + 90 * w.u
        y: w.mode === 1 ? parent.height - height - 50 * w.u : parent.height
        Behavior on y { NumberAnimation { duration: w.dur(450); easing.type: Easing.OutCubic } }
        radius: 40 * w.u
        color: "#0d2b20"; border.color: w.accent; border.width: 3 * w.u

        Column {
            id: tourCol
            x: 50 * w.u; y: 45 * w.u
            width: parent.width - 100 * w.u
            spacing: 26 * w.u

            Row {   // kropki postepu
                spacing: 14 * w.u
                Repeater {
                    model: w.steps.length
                    Rectangle {
                        width: index === w.step ? 50 * w.u : 18 * w.u; height: 18 * w.u; radius: 9 * w.u
                        color: index === w.step ? w.accent : (index < w.step ? w.cGreen : "#1d5a43")
                        Behavior on width { NumberAnimation { duration: w.dur(200) } }
                    }
                }
            }

            Item {
                width: parent.width; height: Math.max(stepText.height, hint.height)
                Column {
                    id: stepText
                    width: parent.width - hint.width - 30 * w.u
                    spacing: 14 * w.u
                    Text { width: parent.width; wrapMode: Text.Wrap; text: w.steps[w.step].t; color: w.cText; font.pixelSize: 58 * w.u; font.bold: true; font.family: w.fontName }
                    Text { width: parent.width; wrapMode: Text.Wrap; text: w.steps[w.step].d; color: w.cDim; font.pixelSize: 36 * w.u; font.family: w.fontName; lineHeight: 1.15 }
                }
                // podpowiedz gestu: kropka "palca", ktora sie przesuwa
                Rectangle {
                    id: hint
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    width: 200 * w.u; height: 200 * w.u; radius: 30 * w.u
                    color: "#0f3326"; border.color: "#1d5a43"; border.width: 2 * w.u
                    visible: w.steps[w.step].g !== ""
                    Rectangle {
                        id: finger
                        width: 50 * w.u; height: width; radius: width / 2
                        color: w.accent; opacity: 0.85
                        x: (hint.width - width) / 2; y: (hint.height - height) / 2
                    }
                    SequentialAnimation {
                        running: w.mode === 1 && w.fx && hint.visible; loops: Animation.Infinite
                        ScriptAction { script: {
                            var g = w.steps[w.step].g, c = (hint.width - finger.width) / 2
                            finger.x = g === "lr" ? 20 * w.u : (g === "edge" ? 4 * w.u : c)
                            finger.y = g === "ud" ? 20 * w.u : c
                            finger.scale = 1
                        } }
                        PauseAnimation { duration: 300 }
                        ParallelAnimation {
                            NumberAnimation { target: finger; property: "x"; duration: 700; easing.type: Easing.InOutQuad
                                to: w.steps[w.step].g === "lr" || w.steps[w.step].g === "edge" ? hint.width - finger.width - 20 * w.u : finger.x }
                            NumberAnimation { target: finger; property: "y"; duration: 700; easing.type: Easing.InOutQuad
                                to: w.steps[w.step].g === "ud" ? hint.height - finger.height - 20 * w.u : finger.y }
                            SequentialAnimation {
                                NumberAnimation { target: finger; property: "scale"; to: w.steps[w.step].g === "tap" ? 0.6 : 1; duration: 200 }
                                NumberAnimation { target: finger; property: "scale"; to: 1; duration: 200 }
                            }
                        }
                        PauseAnimation { duration: 500 }
                    }
                }
            }

            Row {
                anchors.right: parent.right
                spacing: 24 * w.u
                Text {
                    visible: w.step < w.steps.length - 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Pomin"; color: w.cDim; font.pixelSize: 36 * w.u; font.family: w.fontName
                    MouseArea { anchors.fill: parent; anchors.margins: -24 * w.u; onClicked: w.finish() }
                }
                Item { width: 20 * w.u; height: 1 }
                Rectangle {
                    visible: w.step > 0
                    width: 220 * w.u; height: 100 * w.u; radius: 50 * w.u
                    color: bma.pressed ? "#16473a" : "transparent"; border.color: w.accent; border.width: 3 * w.u
                    Text { anchors.centerIn: parent; text: "Wstecz"; color: w.accent; font.pixelSize: 36 * w.u; font.family: w.fontName }
                    MouseArea { id: bma; anchors.fill: parent; onClicked: w.go(w.step - 1) }
                }
                Rectangle {
                    width: 330 * w.u; height: 100 * w.u; radius: 50 * w.u
                    color: fma.pressed ? Qt.darker(w.cGreen, 1.3) : w.cGreen
                    Text { anchors.centerIn: parent; text: w.step < w.steps.length - 1 ? "Dalej" : "Zaczynamy!"; color: "#03140c"; font.pixelSize: 38 * w.u; font.bold: true; font.family: w.fontName }
                    MouseArea { id: fma; anchors.fill: parent; onClicked: w.go(w.step + 1) }
                }
            }
        }
    }
}
