import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import M3Shapes
import qs.services
import qs.components

Rectangle {
    id: delegateRoot

    required property var modelData
    required property int index
    required property bool isCurrent
    required property var shapeQueue

    readonly property var itemData: modelData
    readonly property color activeColor: itemData.fixedIconColor ? itemData.fixedIconColor : Theme.colorForKey(itemData.colorKey, Theme.blue)

    height: (itemData.type === "calc" || itemData.type === "copy") ? 60 : 54
    radius: 8
    color: isCurrent ? Theme.mantle : "transparent"

    Behavior on color {
        ColorAnimation {
            duration: 120
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 14
        spacing: 12

        Item {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40

            MaterialShape {
                anchors.fill: parent
                shape: delegateRoot.isCurrent ? (delegateRoot.shapeQueue[delegateRoot.index % delegateRoot.shapeQueue.length] ?? MaterialShape.Cookie4Sided) : MaterialShape.Square
                animationDuration: 300
                animationEasing.type: Easing.Linear
                color: delegateRoot.isCurrent ? Theme.surface0 : Theme.mantle
            }

            IconImage {
                id: appIconImg
                anchors.centerIn: parent
                implicitSize: 20
                source: (itemData.type === "app") ? (itemData.iconSource || "") : ""
                visible: itemData.type === "app" && source !== "" && status === Image.Ready
                asynchronous: true
            }

            MaterialIcon {
                anchors.fill: parent
                readonly property bool isEmoji: Boolean(itemData && itemData.badge === "EMOJI")
                symbolEnabled: !isEmoji
                text: itemData.iconChar ? itemData.iconChar : "apps"
                iconSize: isEmoji ? 18 : 16
                color: delegateRoot.activeColor
                visible: !appIconImg.visible
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: itemData.title || ""
                textFormat: Text.PlainText
                color: (itemData.type === "calc" || itemData.type === "copy") ? Theme.mauve : (delegateRoot.isCurrent ? Theme.subtext0 : Theme.fg)
                font.family: Theme.fontDisplay
                font.weight: delegateRoot.isCurrent ? Font.DemiBold : Font.Medium
                font.pixelSize: 14
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: itemData.subtitle || ""
                textFormat: Text.PlainText
                color: delegateRoot.isCurrent ? Theme.subtext1 : Theme.subtext0
                font.family: Theme.fontDisplay
                font.pixelSize: 11
                font.weight: Font.Normal
                elide: Text.ElideRight
            }
        }
    }
}
