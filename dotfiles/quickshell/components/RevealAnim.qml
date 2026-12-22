import QtQuick

Item {
    id: choreo

    required property Item targetItem
    required property Translate targetSlide
    required property bool active

    property int delayMs: 0
    property real offsetX: 48
    property real offsetY: 0
    property int slideDuration: 420
    property int fadeDuration: 260
    property int closeDuration: 340
    property real slideOvershoot: 0.95
    property bool animateOpacity: true

    visible: false
    width: 0
    height: 0

    function resetToHidden() {
        exitAnim.stop();
        enterAnim.stop();
        targetItem.opacity = animateOpacity ? 0.0 : 1.0;
        targetSlide.x = offsetX;
        targetSlide.y = offsetY;
    }

    onActiveChanged: {
        if (active) {
            exitAnim.stop();
            if (!animateOpacity || targetItem.opacity <= 0.02) {
                targetSlide.x = offsetX;
                targetSlide.y = offsetY;
            }
            enterAnim.restart();
        } else {
            enterAnim.stop();
            exitAnim.restart();
        }
    }

    Component.onCompleted: {
        resetToHidden();
        if (active) enterAnim.restart();
    }

    SequentialAnimation {
        id: enterAnim

        PauseAnimation { duration: choreo.delayMs }

        ParallelAnimation {
            NumberAnimation {
                target: choreo.targetItem
                property: "opacity"
                to: 1.0
                duration: choreo.animateOpacity ? choreo.fadeDuration : 0
                easing.type: Easing.BezierSpline
                easing.bezierCurve: [0.22, 0.06, 0.22, 1.0, 1.0, 1.0]
            }
            NumberAnimation {
                target: choreo.targetSlide
                property: "x"
                to: 0
                duration: choreo.slideDuration
                easing.type: Easing.OutBack
                easing.overshoot: choreo.slideOvershoot
            }
            NumberAnimation {
                target: choreo.targetSlide
                property: "y"
                to: 0
                duration: choreo.slideDuration
                easing.type: Easing.OutBack
                easing.overshoot: choreo.slideOvershoot
            }
        }
    }

    ParallelAnimation {
        id: exitAnim

        NumberAnimation {
            target: choreo.targetItem
            property: "opacity"
            to: choreo.animateOpacity ? 0.0 : 1.0
            duration: choreo.animateOpacity ? choreo.fadeDuration : 0
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.22, 0.06, 0.22, 1.0, 1.0, 1.0]
        }
        NumberAnimation {
            target: choreo.targetSlide
            property: "x"
            to: choreo.offsetX * 0.75
            duration: choreo.closeDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.26, 0.08, 0.18, 1.0, 1.0, 1.0]
        }
        NumberAnimation {
            target: choreo.targetSlide
            property: "y"
            to: choreo.offsetY * 0.5
            duration: choreo.closeDuration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.26, 0.08, 0.18, 1.0, 1.0, 1.0]
        }
    }
}
