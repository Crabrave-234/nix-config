import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import M3Shapes
import qs.services
import qs.components
import servicecore 1.0

Item {
    id: historyRoot

    readonly property bool hasNotifs: Notifications.historyCount > 0

    clip: true

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "NOTIFICATIONS"
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.4
                color: Theme.overlay1
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.surface1
            }

            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 20
                radius: 5
                color: clearHover.containsMouse && historyRoot.hasNotifs
                    ? Theme.red
                    : Theme.surface1

                Behavior on color { ColorAnimation { duration: 150 } }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "clear_all"
                    iconSize: 14
                    color: clearHover.containsMouse && historyRoot.hasNotifs
                        ? Theme.bg
                        : (historyRoot.hasNotifs ? Theme.blue : Theme.overlay1)

                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                MouseArea {
                    id: clearHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: historyRoot.hasNotifs ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (historyRoot.hasNotifs) Notifications.clearAllHistory();
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Column {
                anchors.centerIn: parent
                spacing: 10
                visible: !historyRoot.hasNotifs

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 64
                    height: 64

                    MaterialShape {
                        anchors.fill: parent
                        shape: MaterialShape.Cookie12Sided
                        color: Theme.surface0
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        text: "notifications"
                        iconSize: 32
                        color: Theme.blue
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "All caught up"
                    font.family: Theme.fontDisplay
                    font.weight: Font.DemiBold
                    font.pixelSize: 13
                    color: Theme.subtext1
                }
            }

            ListView {
                id: historyList
                anchors.fill: parent
                visible: historyRoot.hasNotifs
                clip: true
                spacing: 8
                model: Notifications.historyModel

            delegate: Rectangle {
                id: notifItem
                required property string uid
                required property string appName
                required property string appIcon
                required property string summary
                required property string body
                required property string time

                property bool expanded: false
                readonly property string resolvedIcon: appIcon ? Notifications.resolveIcon(appIcon) : ""

                width: historyList.width
                height: Math.max(54, itemRow.implicitHeight + 16)
                radius: 10
                color: (itemHover.containsMouse || dismissHover.containsMouse)
                    ? Theme.surface1
                    : Theme.mantle

                Behavior on height { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                Behavior on color { ColorAnimation { duration: 150 } }

                MouseArea {
                    id: itemHover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: (notifItem.summary && notifItem.body) ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (notifItem.summary && notifItem.body) notifItem.expanded = !notifItem.expanded;
                    }
                }

                RowLayout {
                    id: itemRow
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 10
                    anchors.rightMargin: 15
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        Layout.alignment: Qt.AlignTop
                        radius: 5
                        color: Theme.surface1

                        IconImage {
                            id: histIconImg
                            anchors.centerIn: parent
                            implicitSize: 16
                            source: notifItem.resolvedIcon
                            visible: notifItem.resolvedIcon !== "" && status === Image.Ready
                            asynchronous: true
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            visible: !notifItem.resolvedIcon || histIconImg.status !== Image.Ready
                            text: StatusIcons.appFallbackSymbol(notifItem.appName, "info")
                            iconSize: 16
                            color: Theme.blue
                        }

                        MouseArea {
                            id: dismissHover
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Notifications.removeHistoryItem(notifItem.uid)
                          }

                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        spacing: 3

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6

                            Text {
                                text: notifItem.appName ? notifItem.appName.toUpperCase() : "SYSTEM"
                                font.family: Theme.fontDisplay
                                font.weight: Font.DemiBold
                                font.letterSpacing: 0.6
                                font.pixelSize: 10
                                color: Theme.blue
                                textFormat: Text.PlainText
                            }

                            Item { Layout.fillWidth: true }

                            Text {
                                text: notifItem.time
                                font.family: Theme.fontNumber
                                font.pixelSize: 10
                                color: Theme.overlay1
                                visible: text.length > 0
                                textFormat: Text.PlainText
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: notifItem.summary ? notifItem.summary : notifItem.body
                            font.family: Theme.fontDisplay
                            font.weight: Font.DemiBold
                            font.pixelSize: 12
                            color: Theme.subtext0
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (notifItem.summary && notifItem.body) ? notifItem.body : ""
                            font.family: Theme.fontDisplay
                            font.pixelSize: 11
                            color: Theme.subtext1
                            elide: Text.ElideRight
                            maximumLineCount: notifItem.expanded ? 6 : 1
                            wrapMode: notifItem.expanded ? Text.WordWrap : Text.NoWrap
                            visible: text.length > 0
                            textFormat: Text.PlainText
                        }
                    }
                }
            }
            }
        }
    }
}
