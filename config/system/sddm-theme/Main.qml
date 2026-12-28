import QtQuick

Rectangle {
    id: root

    readonly property color colBg: config.bg ? config.bg : "#121317"
    readonly property color colFg: config.fg ? config.fg : "#e2e2e7"
    readonly property color colMuted: config.muted ? config.muted : "#b8c3c6d0"
    readonly property color colPrimary: config.primary ? config.primary : "#a7c8ff"
    readonly property color colWarn: config.warn ? config.warn : "#ebb4ef"
    readonly property color colError: config.error ? config.error : "#ffb4ab"
    readonly property color colOuter: config.outer ? config.outer : "#1fe2e2e7"
    readonly property string fontMain: config.fontFamily ? config.fontFamily : "Rubik"
    readonly property string fontIcon: config.iconFontFamily ? config.iconFontFamily : "CaskaydiaCove Nerd Font"
    readonly property int clockPx: config.clockSize ? parseInt(config.clockSize, 10) : 180
    readonly property int datePx: config.dateSize ? parseInt(config.dateSize, 10) : 48

    property int userIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    property string currentUser: userModel.lastUser ? userModel.lastUser : userModelNameAt(userIndex)
    property bool isChecking: false
    property bool isFailed: false
    property date now: new Date()

    color: colBg

    function userModelNameAt(idx) {
        if (userModel.count <= 0)
            return ""
        var safeIdx = ((idx % userModel.count) + userModel.count) % userModel.count
        var v = userModel.data(userModel.index(safeIdx, 0), Qt.UserRole + 1)
        return v ? v : ""
    }

    function submitLogin() {
        if (isChecking || passwordInput.text.length === 0)
            return
        isFailed = false
        isChecking = true
        sddm.login(currentUser, passwordInput.text, sessionIndex)
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Timer {
        id: failResetTimer
        interval: 1200
        repeat: false
        onTriggered: {
            root.isFailed = false
            passwordInput.forceActiveFocus()
        }
    }

    Connections {
        target: sddm

        function onLoginFailed() {
            root.isChecking = false
            root.isFailed = true
            passwordInput.text = ""
            failResetTimer.restart()
        }

        function onLoginSucceeded() {
            root.isChecking = false
            root.isFailed = false
        }
    }

    Component.onCompleted: {
        if (root.currentUser.length === 0 && userModel.count > 0)
            root.currentUser = root.userModelNameAt(0)
        passwordInput.forceActiveFocus()
    }

    // Keep cursor hidden like hyprlock
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.BlankCursor
        onClicked: passwordInput.forceActiveFocus()
    }

    // Date label — matches hyprlock position (0, 125) above center
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -125
        text: Qt.formatDateTime(root.now, "dddd • dd MMM").toUpperCase()
        color: root.colMuted
        font.family: root.fontMain
        font.pixelSize: root.datePx
        font.weight: Font.DemiBold
        renderType: Text.QtRendering
    }

    // Clock label — matches hyprlock position (0, -25) below center
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 25
        textFormat: Text.RichText
        text: "<span style=\"color:" + root.colFg + ";font-weight:700\">"
              + Qt.formatDateTime(root.now, "HH")
              + "</span><span style=\"color:" + root.colPrimary + ";font-weight:700\">:</span>"
              + "<span style=\"color:" + root.colFg + ";font-weight:700\">"
              + Qt.formatDateTime(root.now, "mm")
              + "</span>"
        font.family: root.fontMain
        font.pixelSize: root.clockPx
        font.weight: Font.Bold
        renderType: Text.QtRendering
    }

    // Password input field — matches hyprlock (400x100, rounding 15, position 0, -340)
    Rectangle {
        id: inputBox
        width: 400
        height: 100
        radius: 15
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: 340
        color: "transparent"
        border.width: root.isFailed || root.isChecking || keyboard.capsLock ? 2 : 0
        border.color: root.isFailed
            ? root.colError
            : (root.isChecking
                ? root.colPrimary
                : (keyboard.capsLock ? root.colWarn : root.colOuter))
        clip: true

        Behavior on border.color {
            ColorAnimation { duration: 150 }
        }

        // Subtle outer glow/fill tint matching outer_color = rgba(e2e2e71f)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: root.colOuter
            opacity: passwordInput.text.length > 0 || root.isFailed || root.isChecking ? 0.55 : 0.0

            Behavior on opacity {
                NumberAnimation { duration: 160 }
            }
        }

        // Lock icon placeholder (CaskaydiaCove Nerd Font, \uf456)
        Text {
            anchors.centerIn: parent
            visible: passwordInput.text.length === 0 && !root.isFailed && !root.isChecking
            text: "\uf456"
            color: "#ffffff"
            font.family: root.fontIcon
            font.pixelSize: 28
            renderType: Text.QtRendering
        }

        // Fail message matching hyprlock fail_text = <i>$FAIL</i>
        Text {
            anchors.centerIn: parent
            visible: root.isFailed && passwordInput.text.length === 0
            text: "Login failed"
            color: root.colError
            font.family: root.fontMain
            font.pixelSize: 20
            font.italic: true
            renderType: Text.QtRendering
        }

        // Checking state indicator dots
        Row {
            anchors.centerIn: parent
            spacing: 12
            visible: passwordInput.text.length > 0 || root.isChecking

            Repeater {
                model: Math.min(passwordInput.text.length, 16)
                delegate: Rectangle {
                    width: 15
                    height: 15
                    radius: 7.5
                    color: root.isFailed
                        ? root.colError
                        : (root.isChecking
                            ? root.colPrimary
                            : (keyboard.capsLock ? root.colWarn : root.colFg))

                    Behavior on color {
                        ColorAnimation { duration: 120 }
                    }
                }
            }
        }

        // Hidden actual text input capturing all keystrokes
        TextInput {
            id: passwordInput
            anchors.fill: parent
            opacity: 0
            echoMode: TextInput.Password
            focus: true
            enabled: !root.isChecking
            cursorVisible: false
            selectionColor: "transparent"
            selectedTextColor: "transparent"

            Keys.onReturnPressed: root.submitLogin()
            Keys.onEnterPressed: root.submitLogin()
            Keys.onEscapePressed: {
                passwordInput.text = ""
                root.isFailed = false
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.BlankCursor
            onClicked: passwordInput.forceActiveFocus()
        }
    }

    // Caps Lock indicator directly below the password field
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: inputBox.bottom
        anchors.topMargin: 8
        visible: keyboard.capsLock && !root.isFailed
        text: "CAPS LOCK"
        color: root.colWarn
        font.family: root.fontMain
        font.pixelSize: 12
        font.weight: Font.Medium
        font.letterSpacing: 1.4
        renderType: Text.QtRendering
    }
}
