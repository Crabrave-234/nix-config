import QtQuick
import Quickshell.Hyprland
import qs.services
import qs.components
import "widgets"

Item {
    id: verticalRail

    property bool railActive: true
    width: 56
    z: 5

    readonly property var workspaceMap: {
        if (!verticalRail.railActive) return ({});
        void Hypr.windowStateTick;
        var raw = Hyprland.workspaces?.values ?? [];
        var map = ({});
        for (var i = 0; i < raw.length; i++) {
            var ws = raw[i];
            if (ws && ws.id > 0 && (!ws.name || !ws.name.startsWith("special"))) {
                map[ws.id] = ws;
            }
        }
        return map;
    }

    readonly property int maxWorkspaceId: {
        if (!verticalRail.railActive) return 0;
        var maxId = 0;
        var map = workspaceMap;
        for (var k in map) {
            var idNum = parseInt(k, 10);
            if (!isNaN(idNum) && idNum > maxId) maxId = idNum;
        }
        var focusedId = Hypr.focusedWorkspace ? Hypr.focusedWorkspace.id : 0;
        if (focusedId > maxId) maxId = focusedId;
        return maxId;
    }

    Rectangle {
        id: workspacePill
        anchors.top: parent.top
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        width: 36
        height: wsCol.implicitHeight + 16
        radius: width / 2
        color: Theme.mantle

        Column {
            id: wsCol
            anchors.centerIn: parent
            spacing: 3

            Repeater {
                model: verticalRail.maxWorkspaceId

                delegate: Item {
                    id: wsItem
                    required property int index
                    readonly property int wsId: index + 1
                    readonly property var wsObj: verticalRail.workspaceMap[wsId] ?? null
                    readonly property bool isFocused: Boolean(
                        (wsObj && wsObj.focused) || (Hypr.focusedWorkspace && Hypr.focusedWorkspace.id === wsId)
                    )
                    readonly property bool isOccupied: {
                        void Hypr.windowStateTick;
                        if (!wsObj) return false;
                        if (wsObj.toplevels && wsObj.toplevels.values !== undefined) {
                            return wsObj.toplevels.values.length > 0;
                        }
                        if (wsObj.lastIpcObject && wsObj.lastIpcObject.windows !== undefined) {
                            return wsObj.lastIpcObject.windows > 0;
                        }
                        return true;
                    }
                    width: 24
                    height: 20

                    Rectangle {
                        anchors.centerIn: parent
                        width: wsItem.isFocused ? 14 : 5
                        height: width
                        radius: width / 2
                        color: {
                            if (wsItem.isFocused) return Theme.blue;
                            if (wsHover.containsMouse) return Theme.subtext1;
                            return wsItem.isOccupied ? Theme.overlay1 : Theme.surface1;
                        }

                        Behavior on width { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 150 } }
                    }

                    MouseArea {
                        id: wsHover
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Hypr.focusWorkspace(wsItem.wsObj ? wsItem.wsObj : wsItem.wsId)
                    }
                }
            }
        }
    }

    Item {
        id: middleArea
        anchors.top: workspacePill.bottom
        anchors.bottom: powerRailPill.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: 12
        anchors.bottomMargin: 10
        clip: true
        visible: height > 60

        readonly property var activeWindowInfo: {
            if (!verticalRail.railActive) return { title: "Desktop", icon: "desktop_windows" };
            void Hypr.windowStateTick;
            var tl = Hyprland.activeToplevel;
            if (!tl) return { title: "Desktop", icon: "desktop_windows" };
            var title = (tl.title || "").trim();
            var appId = (tl.wayland && tl.wayland.appId)
                ? tl.wayland.appId
                : ((tl.lastIpcObject && tl.lastIpcObject.class) ? tl.lastIpcObject.class : "");
            var low = (appId + " " + title).toLowerCase();
            var icon = "web_asset";
            if (/kitty|alacritty|foot|wezterm|konsole/.test(low)) icon = "terminal";
            else if (/chrom|firefox|zen|brave|vivaldi/.test(low)) icon = "public";
            else if (/yazi|thunar|nautilus|dolphin|nemo|file/.test(low)) icon = "folder";
            else if (/nvim|vim|code|zed|obsidian/.test(low)) icon = "code";
            else if (/spotify|mpv|vlc|music/.test(low)) icon = "music_note";
            else if (/discord|vesktop|telegram|slack/.test(low)) icon = "chat";
            return {
                title: title.length > 0 ? title : (appId.length > 0 ? appId : "Desktop"),
                icon: icon
            };
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: middleArea.height - (width / 2) - (height / 2)
            rotation: -90
            spacing: 6
            width: Math.max(0, Math.min(activeIconText.width + 6 + activeTitleText.implicitWidth + 2, middleArea.height - 8))
            height: 22

            MaterialIcon {
                id: activeIconText
                anchors.verticalCenter: parent.verticalCenter
                text: middleArea.activeWindowInfo.icon
                iconSize: 18
                opszValue: 24
                width: 22
                height: 22
                color: Theme.blue
            }

            Text {
                id: activeTitleText
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 0.5
                width: Math.max(0, parent.width - activeIconText.width - 6)
                height: 22
                horizontalAlignment: Text.AlignLeft
                verticalAlignment: Text.AlignVCenter
                text: middleArea.activeWindowInfo.title
                textFormat: Text.PlainText
                font.family: Theme.fontDisplay
                font.pixelSize: 13
                //font.weight: Font.Medium
                //font.letterSpacing: 0.3
                color: Theme.subtext1
                elide: Text.ElideRight
                //renderType: Text.NativeRendering
            }
        }
    }

    PowerDock {
        id: powerRailPill
        anchors.bottom: bottomGroup.top
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
    }

    Rectangle {
        id: bottomGroup
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        width: 36
        height: bottomCapsuleCol.implicitHeight + 12
        radius: width / 2
        color: Theme.mantle

        Column {
            id: bottomCapsuleCol
            anchors.centerIn: parent
            spacing: 4

            IconToggleButton {
                buttonSize: 24
                restRadius: 7
                iconSize: 16
                fillValue: activeState ? 1 : 0
                activeState: Power.caffeineActive
                iconText: Power.caffeineActive ? "coffee" : "local_cafe"
                accentColor: Theme.blue
                onTriggered: Power.toggleCaffeine()
            }

            IconToggleButton {
                buttonSize: 24
                restRadius: 7
                iconSize: 16
                fillValue: activeState ? 1 : 0
                activeState: Notifications.dndActive
                iconText: Notifications.dndActive ? "notifications_off" : "notifications"
                accentColor: Theme.red
                onTriggered: Notifications.toggleDnd()
            }
        }
    }
}
