import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Widgets
import qs.services
import qs.components
import servicecore 1.0

Rectangle {
    id: sysCard

    property int selectedMetric: 0

    readonly property string metricTitle: selectedMetric === 1 ? "GPU" : (selectedMetric === 2 ? "Memory" : (selectedMetric === 3 ? "Wi-Fi" : "CPU"))
    readonly property color metricColor: selectedMetric === 1 ? Theme.peach : (selectedMetric === 2 ? Theme.mauve : (selectedMetric === 3 ? Theme.green : Theme.blue))
    readonly property color metricSecColor: selectedMetric === 3 ? Theme.teal : metricColor

    readonly property string metricHeadline: {
        void SystemMonitorBackend.sampleTick;
        if (selectedMetric === 1)
            return SystemMonitorBackend.gpuPct + "%";
        if (selectedMetric === 2)
            return SystemMonitorBackend.memPct + "%";
        if (selectedMetric === 3)
            return "↓ " + SystemMonitorBackend.netDlText;
        return SystemMonitorBackend.cpuPct + "%";
    }

    readonly property var metricSamples: {
        void SystemMonitorBackend.sampleTick;
        if (selectedMetric === 1)
            return SystemMonitorBackend.gpuHist;
        if (selectedMetric === 2)
            return SystemMonitorBackend.memHist;
        if (selectedMetric === 3)
            return SystemMonitorBackend.netDlHist;
        return SystemMonitorBackend.cpuHist;
    }

    readonly property var metricSecondarySamples: {
        void SystemMonitorBackend.sampleTick;
        return selectedMetric === 3 ? SystemMonitorBackend.netUlHist : null;
    }

    implicitHeight: 200
    radius: 12
    color: Theme.mantle

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Text {
                text: "SYSTEM"
                textFormat: Text.PlainText
                font.family: Theme.fontDisplay
                font.pixelSize: 10
                font.weight: Font.Bold
                font.letterSpacing: 1.4
                color: Theme.overlay1
            }

            Text {
                text: SystemMonitorBackend.batPowerText + (SystemMonitorBackend.batEtaText ? (" · " + SystemMonitorBackend.batEtaText) : "")
                textFormat: Text.PlainText
                font.family: Theme.fontNumber
                font.pixelSize: 10
                font.weight: Font.DemiBold
                color: Power.isPluggedIn || Power.isCharging ? Theme.green : Theme.peach
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                color: Theme.surface1
            }

            Text {
                text: sysCard.metricTitle + " · " + sysCard.metricHeadline
                textFormat: Text.PlainText
                font.family: Theme.fontNumber
                font.pixelSize: 11
                font.weight: Font.DemiBold
                color: sysCard.metricColor
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 8

            ColumnLayout {
                Layout.preferredWidth: 108
                Layout.fillHeight: true
                spacing: 4

                Repeater {
                    model: 4

                    delegate: Rectangle {
                        id: metricRow
                        required property int index
                        readonly property bool selected: sysCard.selectedMetric === index
                        readonly property string metricIcon: index === 1 ? "developer_board" : (index === 2 ? "memory_alt" : (index === 3 ? "wifi" : "memory"))
                        readonly property string metricName: index === 1 ? "GPU" : (index === 2 ? "Memory" : (index === 3 ? "Wi-Fi" : "CPU"))
                        readonly property color metricColor: index === 1 ? Theme.peach : (index === 2 ? Theme.mauve : (index === 3 ? Theme.green : Theme.blue))
                        readonly property string metricBadge: {
                            if (index === 1)
                                return SystemMonitorBackend.gpuPct + "%";
                            if (index === 2)
                                return SystemMonitorBackend.memPct + "%";
                            if (index === 3)
                                return SystemMonitorBackend.netIface;
                            return SystemMonitorBackend.cpuPct + "%";
                        }
                        readonly property string metricSub: {
                            if (index === 1) {
                                return SystemMonitorBackend.gpuName + (SystemMonitorBackend.gpuTempC > 0 ? (" · " + SystemMonitorBackend.gpuTempC + "°C") : "");
                            }
                            if (index === 2) {
                                return SystemMonitorBackend.memUsedGb + " / " + SystemMonitorBackend.memTotalGb + " GB";
                            }
                            if (index === 3) {
                                return "↓" + SystemMonitorBackend.formatCompactRate(SystemMonitorBackend.netDlMbps) + " ↑" + SystemMonitorBackend.formatCompactRate(SystemMonitorBackend.netUlMbps);
                            }
                            return SystemMonitorBackend.cpuClockGhz + "G · " + (SystemMonitorBackend.cpuTempC > 0 ? (SystemMonitorBackend.cpuTempC + "°C") : (SystemMonitorBackend.cpuPowerW + "W"));
                        }

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: 8
                        color: metricMouse.containsMouse ? Theme.surface1 : Theme.transparent

                        Behavior on color {
                            ColorAnimation {
                                duration: 140
                            }
                        }

                        Rectangle {
                            visible: metricRow.selected
                            width: 3
                            height: parent.height - 10
                            radius: 1.5
                            anchors.left: parent.left
                            anchors.leftMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            color: metricRow.metricColor
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 4
                            anchors.topMargin: 3
                            anchors.bottomMargin: 3
                            spacing: 1

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                MaterialIcon {
                                    text: metricRow.metricIcon
                                    iconSize: 13
                                    color: metricRow.metricColor
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: metricRow.metricName
                                    textFormat: Text.PlainText
                                    font.family: Theme.fontDisplay
                                    font.pixelSize: 11
                                    font.weight: metricRow.selected ? Font.DemiBold : Font.Medium
                                    color: metricRow.selected ? Theme.subtext0 : Theme.subtext1
                                    elide: Text.ElideRight
                                }

                                Text {
                                    text: metricRow.metricBadge
                                    textFormat: Text.PlainText
                                    font.family: Theme.fontNumber
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                    color: metricRow.metricColor
                                }
                            }

                            Text {
                                Layout.fillWidth: true
                                text: metricRow.metricSub
                                textFormat: Text.PlainText
                                font.family: Theme.fontNumber
                                font.pixelSize: 9
                                color: metricRow.selected ? Theme.subtext1 : Theme.subtext0
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            id: metricMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: sysCard.selectedMetric = metricRow.index
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 6

                ClippingRectangle {
                    id: graphBox
                    Layout.preferredWidth: 180
                    Layout.fillHeight: true
                    radius: 8
                    color: Theme.mantle
                    border.width: 1
                    border.color: sysCard.metricColor

                    function buildStrokeSvg(pts, w, h) {
                        if (!pts || pts.length < 2 || w <= 2 || h <= 2)
                            return "";
                        var padTop = 6;
                        var usableH = Math.max(4, h - padTop - 3);
                        var n = pts.length - 1;
                        var px = 0;
                        var py = padTop + (1.0 - Math.max(0.0, Math.min(1.0, pts[0]))) * usableH;
                        var out = "M 0 " + py.toFixed(1);
                        for (var i = 1; i < pts.length; i++) {
                            var x = (i / n) * w;
                            var y = padTop + (1.0 - Math.max(0.0, Math.min(1.0, pts[i]))) * usableH;
                            var mx = ((px + x) * 0.5).toFixed(1);
                            out += " C " + mx + " " + py.toFixed(1) + " " + mx + " " + y.toFixed(1) + " " + x.toFixed(1) + " " + y.toFixed(1);
                            px = x;
                            py = y;
                        }
                        return out;
                    }

                    readonly property string primaryStrokeSvg: sysCard.visible ? buildStrokeSvg(sysCard.metricSamples, width, height) : ""
                    readonly property string secondaryStrokeSvg: (sysCard.visible && sysCard.metricSecondarySamples) ? buildStrokeSvg(sysCard.metricSecondarySamples, width, height) : ""

                    Repeater {
                        model: 4
                        Rectangle {
                            required property int index
                            x: Math.round(((index + 1) / 5) * graphBox.width)
                            width: 1
                            height: graphBox.height
                            color: Theme.surface1
                            opacity: 0.35
                        }
                    }

                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            y: Math.round(((index + 1) / 4) * graphBox.height)
                            width: graphBox.width
                            height: 1
                            color: Theme.surface1
                            opacity: 0.35
                        }
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer
                        visible: graphBox.primaryStrokeSvg.length > 0

                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillColor: (graphBox.secondaryStrokeSvg.length > 0) ? sysCard.metricSecColor : "transparent"
                            fillGradient: LinearGradient {
                                x1: 0
                                y1: 6
                                x2: 0
                                y2: graphBox.height
                                GradientStop {
                                    position: 0.0
                                    color: (graphBox.secondaryStrokeSvg.length > 0) ? sysCard.metricSecColor : "transparent"
                                }
                                GradientStop {
                                    position: 1.0
                                    color: (graphBox.secondaryStrokeSvg.length > 0) ? sysCard.metricSecColor : "transparent"
                                }
                            }
                            PathSvg {
                                path: graphBox.secondaryStrokeSvg.length > 0 ? (graphBox.secondaryStrokeSvg + " L " + graphBox.width.toFixed(1) + " " + graphBox.height.toFixed(1) + " L 0 " + graphBox.height.toFixed(1) + " Z") : ""
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeWidth: (graphBox.secondaryStrokeSvg.length > 0) ? 1.5 : 0
                            strokeColor: (graphBox.secondaryStrokeSvg.length > 0) ? sysCard.metricSecColor : "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg {
                                path: graphBox.secondaryStrokeSvg
                            }
                        }

                        ShapePath {
                            strokeWidth: 0
                            strokeColor: "transparent"
                            fillGradient: LinearGradient {
                                x1: 0
                                y1: 6
                                x2: 0
                                y2: graphBox.height
                                GradientStop {
                                    position: 0.0
                                    color: sysCard.metricColor
                                }
                                GradientStop {
                                    position: 1.0
                                    color: sysCard.metricColor
                                }
                            }
                            PathSvg {
                                path: graphBox.primaryStrokeSvg.length > 0 ? (graphBox.primaryStrokeSvg + " L " + graphBox.width.toFixed(1) + " " + graphBox.height.toFixed(1) + " L 0 " + graphBox.height.toFixed(1) + " Z") : ""
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeWidth: 2.0
                            strokeColor: sysCard.metricColor
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg {
                                path: graphBox.primaryStrokeSvg
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Repeater {
                        model: 3

                        delegate: Column {
                            id: statCol
                            required property int index
                            readonly property int metric: sysCard.selectedMetric
                            readonly property string statLabel: {
                                if (metric === 1)
                                    return index === 0 ? "Load" : (index === 1 ? "Temp" : "Driver");
                                if (metric === 2)
                                    return index === 0 ? "In use" : (index === 1 ? "Avail" : "Total");
                                if (metric === 3)
                                    return index === 0 ? "Down" : (index === 1 ? "Up" : "Link");
                                return index === 0 ? "Clock" : (index === 1 ? "Power" : "Temp");
                            }
                            readonly property string statVal: {
                                if (metric === 1) {
                                    if (index === 0)
                                        return SystemMonitorBackend.gpuPct + "%";
                                    if (index === 1)
                                        return SystemMonitorBackend.gpuTempC > 0 ? (SystemMonitorBackend.gpuTempC + "°C") : "--";
                                    return SystemMonitorBackend.gpuName;
                                }
                                if (metric === 2) {
                                    if (index === 0)
                                        return SystemMonitorBackend.memUsedGb + " GB";
                                    if (index === 1)
                                        return SystemMonitorBackend.memAvailGb + " GB";
                                    return SystemMonitorBackend.memTotalGb + " GB";
                                }
                                if (metric === 3) {
                                    if (index === 0)
                                        return SystemMonitorBackend.netDlText;
                                    if (index === 1)
                                        return SystemMonitorBackend.netUlText;
                                    return SystemMonitorBackend.netIface;
                                }
                                if (index === 0)
                                    return SystemMonitorBackend.cpuClockGhz + " GHz";
                                if (index === 1)
                                    return SystemMonitorBackend.cpuPowerW + " W";
                                return SystemMonitorBackend.cpuTempC > 0 ? (SystemMonitorBackend.cpuTempC + "°C") : "--";
                            }
                            Layout.fillWidth: true

                            Text {
                                text: statCol.statLabel
                                textFormat: Text.PlainText
                                font.family: Theme.fontDisplay
                                font.pixelSize: 9
                                color: Theme.overlay1
                            }

                            Text {
                                text: statCol.statVal
                                textFormat: Text.PlainText
                                font.family: Theme.fontNumber
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: Theme.fg
                            }
                        }
                    }
                }
            }
        }
    }
}
