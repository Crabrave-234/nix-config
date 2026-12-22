import QtQuick
import qs.services

Text {
    property int iconSize: 16
    property real fillValue: 0
    property int weightValue: 400
    property int gradeValue: 0
    property bool symbolEnabled: true
    property int opszValue: Math.max(20, Math.min(48, iconSize))

    textFormat: Text.PlainText
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.family: symbolEnabled ? Theme.fontSymbol : Theme.fontEmoji
    font.pixelSize: iconSize
    font.variableAxes: symbolEnabled
        ? ({ "FILL": fillValue, "GRAD": gradeValue, "opsz": opszValue, "wght": weightValue })
        : ({})
    renderType: symbolEnabled ? Text.NativeRendering : Text.QtRendering
}
