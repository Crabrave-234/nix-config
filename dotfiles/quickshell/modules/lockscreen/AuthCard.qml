import QtQuick
import QtQuick.Layouts
import M3Shapes
import qs.services

Rectangle {
    id: authCard

    required property string loggedInUser
    required property string passwordBuffer
    required property bool isAuthenticating
    required property bool pamFailed
    required property bool capsLockOn

    signal submitRequested()
    signal interactionCompleted()

    readonly property string displayName: loggedInUser.length > 0
        ? (loggedInUser.charAt(0).toUpperCase() + loggedInUser.slice(1))
        : "User"

    function triggerShake() {
        passwordPill.triggerShake();
    }

    implicitWidth: 410
    implicitHeight: Math.ceil(cardCol.implicitHeight) + 44
    radius: 24
    color: Qt.rgba(Theme.surface0.r, Theme.surface0.g, Theme.surface0.b, 0.60)

    ColumnLayout {
        id: cardCol
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 22
        spacing: 16

        RowLayout {
            Layout.fillWidth: true
            spacing: 14

            Item {
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter

                MaterialShape {
                    id: avatarHalo
                    anchors.fill: parent
                    shape: MaterialShape.Cookie12Sided
                    animationDuration: 360
                    animationEasing.type: Easing.OutBack
                    color: authCard.pamFailed
                        ? Qt.rgba(Theme.red.r, Theme.red.g, Theme.red.b, 0.25)
                        : Qt.rgba(Theme.blue.r, Theme.blue.g, Theme.blue.b, 0.22)
                }

                MaterialShape {
                    anchors.centerIn: parent
                    width: 36
                    height: 36
                    shape: MaterialShape.Circle
                    color: authCard.pamFailed ? Theme.red : Theme.blue

                    Behavior on color { ColorAnimation { duration: 180 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: authCard.displayName.charAt(0).toUpperCase()
                    font.family: Theme.fontDisplay
                    font.pixelSize: 17
                    font.weight: Font.Bold
                    color: Theme.bg
                }
            }

            Text {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                text: authCard.displayName
                font.family: Theme.fontDisplay
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: Theme.subtext0
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Rectangle {
                id: stateBadge
                Layout.alignment: Qt.AlignVCenter
                implicitWidth: stateBadgeRow.implicitWidth + 18
                implicitHeight: 26
                radius: 8
                visible: authCard.pamFailed || authCard.isAuthenticating || authCard.capsLockOn

                readonly property color accentColor: {
                    if (authCard.pamFailed) return Theme.red;
                    if (authCard.isAuthenticating) return Theme.blue;
                    if (authCard.capsLockOn) return Theme.yellow;
                    return Theme.subtext1;
                }

                color: Qt.rgba(accentColor.r, accentColor.g, accentColor.b, 0.18)

                RowLayout {
                    id: stateBadgeRow
                    anchors.centerIn: parent
                    spacing: 5

                    Rectangle {
                        Layout.preferredWidth: 6
                        Layout.preferredHeight: 6
                        radius: 3
                        color: stateBadge.accentColor
                    }

                    Text {
                        text: {
                            if (authCard.pamFailed) return "Denied";
                            if (authCard.isAuthenticating) return "Checking";
                            if (authCard.capsLockOn) return "Caps Lock";
                            return "";
                        }
                        font.family: Theme.fontDisplay
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: stateBadge.accentColor
                    }
                }
            }
        }

        PasswordPill {
            id: passwordPill
            Layout.fillWidth: true
            passwordBuffer: authCard.passwordBuffer
            isAuthenticating: authCard.isAuthenticating
            pamFailed: authCard.pamFailed
            capsLockOn: authCard.capsLockOn
            placeholderLabel: "Enter password..."
            onSubmitRequested: authCard.submitRequested()
            onInteractionCompleted: authCard.interactionCompleted()
        }
    }
}
