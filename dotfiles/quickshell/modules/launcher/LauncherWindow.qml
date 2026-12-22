import QtQuick
import QtQuick.Layouts
import Quickshell
import M3Shapes
import qs.services
import qs.components
import "widgets"

DrawerShell {
    id: launcherWindow

    side: "left"
    drawerWidth: 770
    drawerRadius: 14
    edgeMargin: 4
    drawerColor: Theme.bg
    clipPanel: true
    layerNamespace: "quickshell:launcher"
    isOpen: ShellState.launcherOpen
    onCloseRequested: ShellState.closeLauncher()

    readonly property var iconShapeQueue: [MaterialShape.Cookie4Sided, MaterialShape.Clover4Leaf, MaterialShape.Ghostish, MaterialShape.Slanted]

    LauncherEngine {
        id: engine
        currentIndex: resultsStage.currentIndex
        onClearSelection: resultsStage.clearSelection()
        onSelectIndex: idx => resultsStage.selectIndex(idx)
        onResetSelection: resultsStage.resetSelection()
    }

    function openSession() {
        searchInput.text = "";
        engine.beginSession();
        Qt.callLater(() => searchInput.forceActiveFocus());
    }

    Connections {
        target: ShellState
        function onLauncherOpenChanged() {
            if (ShellState.launcherOpen) {
                launcherWindow.openSession();
            }
        }
    }

    Component.onCompleted: {
        if (ShellState.launcherOpen) {
            openSession();
        }
    }

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(() => searchInput.forceActiveFocus());
        } else {
            searchInput.text = "";
            engine.clearSession();
        }
    }

    SystemClock {
        id: headerClock
        precision: SystemClock.Minutes
        enabled: launcherWindow.visible
    }

    SideRail {
        id: verticalRail
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        width: 56
        railActive: launcherWindow.visible
    }

    Rectangle {
        id: railDivider
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: verticalRail.right
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        width: 1
        color: Theme.surface0
    }

    Item {
        id: launcherSection
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: railDivider.right
        width: 356
        clip: true

        ColumnLayout {
            id: launcherCol
            anchors.fill: parent
            anchors.topMargin: 16
            anchors.bottomMargin: 16
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            spacing: 14

            RowLayout {
                id: headerRow
                Layout.fillWidth: true
                Layout.leftMargin: 2
                spacing: 10
                transformOrigin: Item.Left
                transform: Translate {
                    id: headerSlide
                }

                Item {
                    width: 40
                    height: 40

                    MaterialShape {
                        anchors.fill: parent
                        shape: MaterialShape.Slanted
                        color: Theme.mantle
                    }

                    MaterialIcon {
                        anchors.centerIn: parent
                        color: Theme.blue
                        text: "calendar_month"
                        iconSize: 20
                    }
                }

                Column {
                    Layout.fillWidth: true
                    spacing: 1

                    Row {
                        spacing: 6

                        MaterialIcon {
                            text: "schedule" // Or "access_time" depending on your icon font
                            iconSize: 20
                            color: Theme.subtext0
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            text: Qt.formatDateTime(headerClock.date || new Date(), "hh:mm")
                            font.family: Theme.fontDisplay
                            font.weight: Font.DemiBold
                            font.pixelSize: 18
                            color: Theme.subtext0
                        }
                    }
                    Text {
                        text: Qt.formatDateTime(headerClock.date || new Date(), "dddd, MMM d, yyyy")
                        font.family: Theme.fontOsd
                        font.pixelSize: 13
                        color: Theme.subtext0
                    }
                }
            }

            Rectangle {
                id: searchWell
                Layout.fillWidth: true
                Layout.preferredHeight: 52
                radius: 10
                color: Theme.mantle
                transformOrigin: Item.Left
                transform: Translate {
                    id: searchSlide
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 9
                    anchors.rightMargin: 10
                    spacing: 10

                    Item {
                        Layout.preferredWidth: 34
                        Layout.preferredHeight: 34
                        Layout.alignment: Qt.AlignVCenter

                        MaterialShape {
                            anchors.fill: parent
                            shape: {
                                var b = engine.currentSearchState.badge || "APPS";
                                if (b === "CALC")
                                    return MaterialShape.Cookie4Sided;
                                if (b === "FILES" || b === "POWER")
                                    return MaterialShape.Slanted;
                                if (b === "EMOJI")
                                    return MaterialShape.Ghostish;
                                if (b === "CLIPBOARD")
                                    return MaterialShape.Cookie6Sided;
                                return MaterialShape.Square;
                            }
                            animationDuration: 280
                            animationEasing.type: Easing.OutBack
                            animationEasing.overshoot: 1.2
                            color: Theme.colorForKey(engine.currentSearchState.iconColorKey, Theme.blue)

                            Behavior on color {
                                ColorAnimation {
                                    duration: 180
                                }
                            }
                        }

                        MaterialIcon {
                            anchors.centerIn: parent
                            text: (engine.currentSearchState.icon || "").trim()
                            color: Theme.bg
                            iconSize: 16
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.fillHeight: true

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            text: "Search anything..."
                            font.family: Theme.fontDisplay
                            font.pixelSize: 14
                            color: Theme.overlay1
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            visible: searchInput.text.length === 0
                        }

                        TextInput {
                            id: searchInput
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.right: parent.right
                            color: Theme.subtext0
                            font.family: Theme.fontDisplay
                            font.pixelSize: 15
                            font.weight: Font.Medium
                            clip: true
                            focus: ShellState.launcherOpen

                            Keys.onEscapePressed: ShellState.closeLauncher()
                            Keys.onDownPressed: resultsStage.moveSelection(1)
                            Keys.onUpPressed: resultsStage.moveSelection(-1)
                            Keys.onTabPressed: event => {
                                resultsStage.moveSelection(1);
                                event.accepted = true;
                            }
                            Keys.onBacktabPressed: event => {
                                resultsStage.moveSelection(-1);
                                event.accepted = true;
                            }

                            Keys.onPressed: event => {
                                var ctrl = Boolean(event.modifiers & Qt.ControlModifier);
                                if (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J)) {
                                    resultsStage.moveSelection(1);
                                    event.accepted = true;
                                } else if (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K)) {
                                    resultsStage.moveSelection(-1);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_PageDown) {
                                    resultsStage.moveSelection(5);
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_PageUp) {
                                    resultsStage.moveSelection(-5);
                                    event.accepted = true;
                                }
                            }

                            Keys.onReturnPressed: {
                                if (resultsStage.currentItemData) {
                                    engine.executeItem(resultsStage.currentItemData);
                                }
                            }

                            Keys.onEnterPressed: {
                                if (resultsStage.currentItemData) {
                                    engine.executeItem(resultsStage.currentItemData);
                                }
                            }

                            onTextChanged: engine.onQueryInput(searchInput.text)
                        }
                    }
                }
            }

            ResultsList {
                id: resultsStage
                Layout.fillWidth: true
                Layout.fillHeight: true
                resultsModel: engine.currentSearchState.results
                shapeQueue: launcherWindow.iconShapeQueue
                transformOrigin: Item.Left
                transform: Translate {
                    id: resultsSlide
                }
            }

            QuickControls {
                id: quickControls
                Layout.fillWidth: true
                transformOrigin: Item.Left
                transform: Translate {
                    id: quickSlide
                }
            }
        }
    }

    Rectangle {
        id: dashDivider
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: launcherSection.right
        anchors.topMargin: 14
        anchors.bottomMargin: 14
        width: 1
        color: Theme.surface0
    }

    Item {
        id: dashSection
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: dashDivider.right
        anchors.right: parent.right
        clip: true

        DashboardColumn {
            anchors.fill: parent
            anchors.topMargin: 16
            anchors.bottomMargin: 16
            anchors.leftMargin: 14
            anchors.rightMargin: 14
            panelOpen: launcherWindow.panelOpen
            windowVisible: launcherWindow.visible
        }
    }

    RevealAnim {
        targetItem: headerRow
        targetSlide: headerSlide
        active: launcherWindow.panelOpen
        delayMs: 30
        offsetX: -36
        slideDuration: 360
        fadeDuration: 220
        slideOvershoot: 0.85
    }
    RevealAnim {
        targetItem: searchWell
        targetSlide: searchSlide
        active: launcherWindow.panelOpen
        delayMs: 65
        offsetX: -48
        slideDuration: 380
        fadeDuration: 230
        slideOvershoot: 0.85
    }
    RevealAnim {
        targetItem: resultsStage
        targetSlide: resultsSlide
        active: launcherWindow.panelOpen
        delayMs: 100
        offsetX: -60
        slideDuration: 400
        fadeDuration: 240
        slideOvershoot: 0.85
    }
    RevealAnim {
        targetItem: quickControls
        targetSlide: quickSlide
        active: launcherWindow.panelOpen
        delayMs: 135
        offsetX: -68
        slideDuration: 410
        fadeDuration: 240
        slideOvershoot: 0.85
    }
}
