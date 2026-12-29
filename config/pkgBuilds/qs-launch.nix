{ writeShellScriptBin, }:

writeShellScriptBin "qs-launch" ''
  for var in QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE VK_DRIVER_FILES QSG_RHI_BACKEND MALLOC_CONF QML_IMPORT_PATH; do
    if [ "''${!var+x}" = "x" ]; then
      export "QS_ORIG_$var=''${!var}"
    else
      unset "QS_ORIG_$var"
    fi
  done

  export MALLOC_CONF='narenas:2,background_thread:true,dirty_decay_ms:250,muzzy_decay_ms:250'
  export QSG_RHI_BACKEND=vulkan
  if [ -r /run/opengl-driver/share/vulkan/icd.d/radeon_icd.x86_64.json ]; then
    export VK_DRIVER_FILES=/run/opengl-driver/share/vulkan/icd.d/radeon_icd.x86_64.json
  fi
  unset QT_QPA_PLATFORMTHEME QT_STYLE_OVERRIDE
  export QS_ICON_THEME=Papirus-Dark
  export QML_IMPORT_PATH="/home/kaushik/.config/quickshell:/run/current-system/sw/lib/qt-6/qml"
  exec quickshell -n -d "$@"
''
