import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.services
import qs.components

Rectangle {
    id: wallCard

    readonly property string wallpaperName: {
        var p = Theme.currentWallpaper || "";
        if (!p) return "No wallpaper";
        var base = p.substring(p.lastIndexOf("/") + 1);
        var dot = base.lastIndexOf(".");
        return dot > 0 ? base.substring(0, dot) : base;
    }

    implicitHeight: 104
    radius: 12
    color: Theme.mantle

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 8
        spacing: 6

        ClippingRectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 8
            color: Theme.surface1

            Image {
                anchors.fill: parent
                source: wallCard.visible ? Theme.currentWallpaperUrl : ""
                sourceSize.width: 240
                sourceSize.height: 120
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Row {
                    spacing: 6
                    Repeater {
                        model: [Theme.blue, Theme.mauve, Theme.teal, Theme.peach, Theme.green, Theme.lavender, Theme.yellow, Theme.red]
                        delegate: Rectangle {
                            required property color modelData
                            width: 8
                            height: 8
                            radius: 4
                            color: modelData
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: wallCard.wallpaperName
                    textFormat: Text.PlainText
                    font.family: Theme.fontDisplay
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Theme.subtext0
                    elide: Text.ElideRight
                }
            }

            IconToggleButton {
                Layout.alignment: Qt.AlignVCenter
                iconSize: 14
                restColor: Theme.surface1
                iconText: "shuffle"
                accentColor: Theme.blue
                onTriggered: Theme.nextWallpaper()
            }
        }
    }
}
