import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import Quickshell.Services.Notifications
import qs.services
import qs.components
import servicecore 1.0

Item {
    id: toastContent
    anchors.fill: parent
    readonly property real notifContentHeight: notifContentCol.implicitHeight
    // Status Toast
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 20
        spacing: 8
        opacity: Toast.toastKind !== "notification" ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        // Toast Icon Properties
        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            Layout.alignment: Qt.AlignVCenter
            radius: 7
            color: Toast.accentColor

            MaterialIcon {
                fillValue: 1
                anchors.centerIn: parent
                text: Toast.iconGlyph
                iconSize: 16
                color: Theme.bg
            }
        }
        // Toast Details Properties
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            // Big white Text
            Text {
                Layout.fillWidth: true
                text: Toast.title
                textFormat: Text.PlainText
                color: Theme.subtext0
                font.family: Theme.fontNumber
                font.pixelSize: 11
                font.bold: true
                elide: Text.ElideRight
            }

            // Colored Status Text
            Text {
                text: Toast.resolvedBadgeLabel
                color: Toast.accentColor
                font.family: Theme.fontDisplay
                font.pixelSize: 10
            }
        }
    }

    // Notification Alert
    ColumnLayout {
        id: notifContentCol
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.leftMargin: 12
        anchors.rightMargin: 22
        anchors.topMargin: 8
        width: 350 - 12 - 22
        spacing: 6
        opacity: Toast.toastKind === "notification" ? 1.0 : 0.0
        visible: opacity > 0.01

        Behavior on opacity {
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutCubic
            }
        }

        // Header Row (Icon,App,Header,Time)
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Rectangle {
                Layout.preferredWidth: 20
                Layout.preferredHeight: 20
                Layout.alignment: Qt.AlignVCenter
                radius: 6
                color: (Toast.currentNotif?.urgency === NotificationUrgency.Critical) ? Theme.red : Theme.blue
                readonly property string resolvedIcon: Toast.currentNotif?.appIcon ? Notifications.resolveIcon(Toast.currentNotif.appIcon) : ""

                IconImage {
                    id: notifIconImg
                    anchors.centerIn: parent
                    implicitSize: 16
                    source: parent.resolvedIcon
                    visible: parent.resolvedIcon !== "" && status === Image.Ready
                    asynchronous: true
                }

                MaterialIcon {
                    anchors.fill: parent
                    visible: !parent.resolvedIcon || notifIconImg.status !== Image.Ready
                    text: StatusIcons.appFallbackSymbol(Toast.currentNotif?.appName, "notifications")
                    iconSize: 16
                    fillValue: 1
                    color: Theme.bg
                }
            }

            Text {
                Layout.maximumWidth: 110
                text: Toast.currentNotif?.appName ? Toast.currentNotif.appName.toUpperCase() : "SYSTEM"
                textFormat: Text.PlainText
                color: (Toast.currentNotif?.urgency === NotificationUrgency.Critical) ? Theme.red : Theme.subtext0
                font.family: Theme.fontNumber
                font.pixelSize: 9
                font.bold: true
                elide: Text.ElideRight
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                id: summaryLabel
                Layout.fillWidth: true
                text: Toast.currentNotif?.summary ? Toast.currentNotif.summary.toUpperCase() : ""
                textFormat: Text.PlainText
                color: (Toast.currentNotif?.urgency === NotificationUrgency.Critical) ? Theme.red : Theme.blue
                font.family: Theme.fontNumber
                font.bold: true
                font.pixelSize: 9
                elide: Text.ElideRight
                visible: text.length > 0
                Layout.alignment: Qt.AlignVCenter
            }

            Text {
                text: Toast.currentNotif?.time ?? ""
                color: Theme.overlay1
                font.family: Theme.fontNumber
                font.pixelSize: 9
                Layout.alignment: Qt.AlignVCenter
            }

            Rectangle {
                visible: Notifications.activePopups.length > 1
                Layout.preferredHeight: 16
                Layout.preferredWidth: queueCountLabel.implicitWidth + 8
                Layout.alignment: Qt.AlignVCenter
                radius: 5
                color: Theme.blue

                Text {
                    id: queueCountLabel
                    anchors.centerIn: parent
                    text: "+" + Math.max(0, Notifications.activePopups.length - 1)
                    color: Theme.bg
                    font.family: Theme.fontNumber
                    font.bold: true
                    font.pixelSize: 8
                }
            }
        }

        // Notiication Body
        Text {
            Layout.fillWidth: true
            text: Toast.currentNotif?.body ?? ""
            textFormat: Text.PlainText
            color: Theme.subtext0
            font.family: Theme.fontDisplay
            font.pixelSize: 11
            wrapMode: Text.WordWrap
            maximumLineCount: 3
            elide: Text.ElideRight
            visible: text.length > 0
        }
    }
}
