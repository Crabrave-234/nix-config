{ writeShellScriptBin, }:

writeShellScriptBin "qs-launch" ''
  export MALLOC_CONF='narenas:2,background_thread:true,dirty_decay_ms:250,muzzy_decay_ms:250'
  export QSG_RHI_BACKEND=vulkan
  export QML_IMPORT_PATH="/home/kaushik/.config/quickshell:/run/current-system/sw/lib/qt-6/qml"
  exec quickshell -n -d "$@"
''
