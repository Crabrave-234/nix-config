import QtQuick
import QtQuick.Layouts
import M3Shapes
import qs.services
import qs.components

Item {
    id: resultsStage

    required property var resultsModel
    required property var shapeQueue

    property alias currentIndex: resultsList.currentIndex
    readonly property alias count: resultsList.count
    readonly property var currentItemData: (resultsList.currentItem && resultsList.currentItem.itemData)
        ? resultsList.currentItem.itemData
        : null

    function moveSelection(delta) {
        var total = resultsList.count;
        if (total <= 0) return;
        var next = resultsList.currentIndex;
        if (next < 0) next = 0;
        else next = ((next + delta) % total + total) % total;
        resultsList.currentIndex = next;
        resultsList.positionViewAtIndex(next, ListView.Contain);
    }

    function selectIndex(idx) {
        resultsList.currentIndex = idx;
        resultsList.positionViewAtIndex(idx, ListView.Contain);
    }

    function resetSelection() {
        resultsList.currentIndex = 0;
        resultsList.positionViewAtBeginning();
    }

    function clearSelection() {
        resultsList.currentIndex = -1;
    }

    ListView {
        id: resultsList
        anchors.fill: parent
        clip: true
        spacing: 6
        cacheBuffer: 120
        visible: resultsList.count > 0
        boundsBehavior: Flickable.StopAtBounds
        model: resultsStage.resultsModel

        section.property: "category"
        section.criteria: ViewSection.FullString
        section.delegate: Item {
            required property string section
            width: resultsList.width
            height: section ? 28 : 0
            visible: section.length > 0

            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                spacing: 8

                Text {
                    text: section
                    font.family: Theme.fontDisplay
                    font.weight: Font.DemiBold
                    font.letterSpacing: 1.0
                    font.pixelSize: 10
                    color: Theme.overlay1
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.surface1
                }
            }
        }

        delegate: ResultItem {
            width: resultsList.width
            isCurrent: resultsList.currentIndex === index
            shapeQueue: resultsStage.shapeQueue
        }
    }

    Item {
        anchors.fill: parent
        visible: resultsList.count === 0

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 10

            Item {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 52
                Layout.preferredHeight: 52

                MaterialShape {
                    anchors.fill: parent
                    shape: MaterialShape.Cookie12Sided
                    color: Theme.surface2
                }

                MaterialIcon {
                    anchors.centerIn: parent
                    text: "search"
                    iconSize: 22
                    color: Theme.blue
                }
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: "No matching results"
                font.family: Theme.fontDisplay
                font.weight: Font.DemiBold
                font.pixelSize: 13
                color: Theme.subtext1
            }
        }
    }
}
