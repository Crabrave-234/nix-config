pragma Singleton

import QtQuick
import Quickshell
import servicecore 1.0

Singleton {
  id: root

  property bool launcherOpen: false

  function openLauncher() {
    launcherOpen = true;
    NetworkBackend.refresh();
  }

  function closeLauncher() {
    launcherOpen = false;
  }

  function toggleLauncher() {
    if (launcherOpen) closeLauncher();
    else openLauncher();
  }

  function lock() {
    launcherOpen = false;
    Quickshell.execDetached(["hyprlock"]);
  }

  function execClean(argv, workDir) {
    if (!argv || argv.length === 0) return;
    const vars = [
      "QT_QPA_PLATFORMTHEME",
      "QT_STYLE_OVERRIDE",
      "VK_DRIVER_FILES",
      "QSG_RHI_BACKEND",
      "MALLOC_CONF",
      "QML_IMPORT_PATH"
    ];
    const cmd = ["env", "-u", "QS_ICON_THEME"];
    const restore = [];
    for (let i = 0; i < vars.length; i++) {
      const name = vars[i];
      const origKey = "QS_ORIG_" + name;
      cmd.push("-u", name, "-u", origKey);
      const origVal = Quickshell.env(origKey);
      if (origVal !== null && origVal !== undefined && origVal !== "") {
        restore.push(name + "=" + origVal);
      }
    }
    if (workDir && workDir.length > 0) {
      cmd.push("-C", workDir);
    }
    for (let k = 0; k < restore.length; k++) {
      cmd.push(restore[k]);
    }
    for (let j = 0; j < argv.length; j++) {
      cmd.push(String(argv[j]));
    }
    Quickshell.execDetached(cmd);
  }
}
