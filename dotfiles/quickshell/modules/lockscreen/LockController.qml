import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.services
import servicecore 1.0

Scope {
    id: lockRoot

    readonly property string loggedInUser: Quickshell.env("USER") || "kaushik"
    readonly property bool hasActiveLock: sessionLock.locked

    property string passwordBuffer: ""
    property bool isAuthenticating: false
    property bool pamFailed: false
    property bool capsLockOn: false
    property bool _capsToggledByUser: false
    property bool _erroredThisAttempt: false
    property bool _lockInitialized: false
    property bool _clockResetting: false
    property date currentTime: new Date()

    function syncClock() {
        currentTime = new Date();
        _clockResetting = true;
        Qt.callLater(() => { _clockResetting = false; });
    }

    signal shakeRequested()
    signal unlockAnimationRequested()

    function _syncLockState(isLocked) {
        unlockFinalizeTimer.stop();
        pamRestartTimer.stop();
        lockRoot.passwordBuffer = "";
        lockRoot.pamFailed = false;
        lockRoot.isAuthenticating = false;
        lockRoot.capsLockOn = false;
        lockRoot._capsToggledByUser = false;
        lockRoot._erroredThisAttempt = false;
        if (isLocked) {
            syncClock();
            if (_lockInitialized) return;
            _lockInitialized = true;
            if (!pam.active) pam.start();
            var caps = HyprIpcBackend.queryCapsLockState();
            if (caps >= 0 && !lockRoot._capsToggledByUser) {
                lockRoot.capsLockOn = (caps === 1);
            }
            NetworkBackend.refresh();
        } else {
            _lockInitialized = false;
            if (pam.active) pam.abort();
        }
    }

    Component.onCompleted: {
        if (sessionLock.locked) {
            lockRoot._syncLockState(true);
        }
    }

    SystemClock {
        id: lockClock
        precision: SystemClock.Minutes
        enabled: sessionLock.locked && !lockRoot._clockResetting
        onDateChanged: lockRoot.currentTime = date
    }

    Connections {
        target: Power
        function onWokeFromSleep() {
            if (sessionLock.locked) lockRoot.syncClock();
        }
    }

    PamContext {
        id: pam
        user: lockRoot.loggedInUser

        onResponseRequiredChanged: {
            if (responseRequired && lockRoot.isAuthenticating && lockRoot.passwordBuffer.length > 0) {
                pam.respond(lockRoot.passwordBuffer);
            }
        }

        onError: () => {
            lockRoot.isAuthenticating = false;
            lockRoot.pamFailed = true;
            lockRoot._erroredThisAttempt = true;
            lockRoot.passwordBuffer = "";
            lockRoot.shakeRequested();
            pamRestartTimer.restart();
        }

        onCompleted: result => {
            lockRoot.isAuthenticating = false;
            if (result === PamResult.Success) {
                lockRoot._erroredThisAttempt = false;
                lockRoot.pamFailed = false;
                lockRoot.unlockAnimationRequested();
                unlockFinalizeTimer.restart();
                return;
            }

            if (lockRoot._erroredThisAttempt) {
                lockRoot._erroredThisAttempt = false;
                return;
            }

            lockRoot.pamFailed = true;
            lockRoot.passwordBuffer = "";
            lockRoot.shakeRequested();
            if (sessionLock.locked && !pam.active) {
                if (!pam.start()) pamRestartTimer.restart();
            }
        }
    }

    Timer {
        id: pamRestartTimer
        interval: 1200
        repeat: false
        onTriggered: {
            if (sessionLock.locked && !pam.active) pam.start();
        }
    }

    Timer {
        id: unlockFinalizeTimer
        interval: 430
        repeat: false
        onTriggered: ShellState.unlock()
    }

    function submitPassword() {
        if (passwordBuffer.length === 0 || isAuthenticating) return;
        pamFailed = false;
        _erroredThisAttempt = false;

        if (pam.active && pam.responseRequired) {
            isAuthenticating = true;
            pam.respond(passwordBuffer);
        } else if (!pam.active) {
            if (pam.start()) {
                isAuthenticating = true;
            } else {
                pamFailed = true;
                shakeRequested();
                pamRestartTimer.restart();
            }
        } else {
            isAuthenticating = true;
        }
    }

    function handleKey(event) {
        if (isAuthenticating) return;

        if (event.key === Qt.Key_CapsLock) {
            if (!event.isAutoRepeat) {
                capsLockOn = !capsLockOn;
                _capsToggledByUser = true;
            }
            event.accepted = true;
            return;
        }

        if (event.key === Qt.Key_Enter || event.key === Qt.Key_Return) {
            submitPassword();
            event.accepted = true;
        } else if (event.key === Qt.Key_Backspace) {
            if (event.modifiers & Qt.ControlModifier) {
                passwordBuffer = "";
            } else {
                passwordBuffer = passwordBuffer.slice(0, -1);
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            passwordBuffer = "";
            pamFailed = false;
            event.accepted = true;
        } else if (event.text && /^[^\x00-\x1F\x7F-\x9F]+$/.test(event.text)) {
            passwordBuffer += event.text;
            if (pamFailed) pamFailed = false;
            event.accepted = true;
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: ShellState.locked

        onLockedChanged: lockRoot._syncLockState(locked)

        surface: Component {
            WlSessionLockSurface {
                id: hostSurface
                color: Theme.bg

                readonly property date currentTime: lockRoot.currentTime
                readonly property string loggedInUser: lockRoot.loggedInUser
                readonly property string passwordBuffer: lockRoot.passwordBuffer
                readonly property bool isAuthenticating: lockRoot.isAuthenticating
                readonly property bool pamFailed: lockRoot.pamFailed
                readonly property bool capsLockOn: lockRoot.capsLockOn
                function forwardKey(event) { lockRoot.handleKey(event); }
                function forwardSubmit() { lockRoot.submitPassword(); }

                LockView {
                    id: lockSurface
                    anchors.fill: parent
                    focus: true
                    lockBridge: hostSurface
                }

                Connections {
                    target: lockRoot
                    function onShakeRequested() {
                        lockSurface.playShake();
                    }
                    function onUnlockAnimationRequested() {
                        lockSurface.playUnlock();
                    }
                }
            }
        }
    }
}
