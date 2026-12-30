{ config, lib, pkgs, ... }:

let
  modelPath = "/home/kaushik/Models/Qwen3.5-4B-UD-Q4_K_XL.gguf";
  llamaHost = "127.0.0.1";
  llamaPort = 8080;
  openWebuiPort = 3000;
  dgpuPath = "/sys/bus/pci/devices/0000:03:00.0";

  aiToggle = pkgs.writeShellScriptBin "ai" ''
    set -euo pipefail
    DGPU="${dgpuPath}"

    show_status() {
      local llama_state webui_state
      llama_state="$(systemctl is-active llama-cpp.service 2>/dev/null || true)"
      webui_state="$(systemctl is-active open-webui.service 2>/dev/null || true)"
      echo "llama-cpp    : ''${llama_state:-unknown}"
      echo "open-webui   : ''${webui_state:-unknown}"
      if [ -d "$DGPU" ]; then
        echo "d3cold       : $(cat "$DGPU/d3cold_allowed" 2>/dev/null || echo n/a)"
        echo "power/control: $(cat "$DGPU/power/control" 2>/dev/null || echo n/a)"
        echo "runtime      : $(cat "$DGPU/power/runtime_status" 2>/dev/null || echo n/a) ($(cat "$DGPU/power_state" 2>/dev/null || echo n/a))"
        echo "VRAM / GTT   : $(( $(cat "$DGPU/mem_info_vram_used" 2>/dev/null || echo 0) / 1048576 )) MiB / $(( $(cat "$DGPU/mem_info_gtt_used" 2>/dev/null || echo 0) / 1048576 )) MiB"
      fi
      if [ "$webui_state" = "active" ]; then
        echo "Open WebUI   : http://127.0.0.1:${toString openWebuiPort}"
      fi
      if [ "$llama_state" = "active" ]; then
        echo "llama-server : http://${llamaHost}:${toString llamaPort}"
      fi
    }

    turn_on() {
      sudo sh -c "
        if [ -d '$DGPU' ]; then
          echo 0 > '$DGPU/d3cold_allowed'
          echo on > '$DGPU/power/control'
        fi
        systemctl start llama-cpp.service open-webui.service
      "
      echo "Local AI enabled."
      show_status
    }

    turn_off() {
      sudo sh -c "
        systemctl stop open-webui.service llama-cpp.service
        if [ -d '$DGPU' ]; then
          echo auto > '$DGPU/power/control'
          echo 1 > '$DGPU/d3cold_allowed'
        fi
      "
      echo "Local AI disabled (dGPU returned to auto/d3cold)."
      show_status
    }

    webui_on() {
      sudo sh -c "
        if ! systemctl is-active --quiet llama-cpp.service && [ -d '$DGPU' ]; then
          echo 0 > '$DGPU/d3cold_allowed'
          echo on > '$DGPU/power/control'
        fi
        systemctl start open-webui.service
      "
      echo "Open WebUI enabled."
      show_status
    }

    webui_off() {
      sudo systemctl stop open-webui.service
      echo "Open WebUI disabled."
      show_status
    }

    case "''${1:-toggle}" in
      on|start|enable)
        turn_on
        ;;
      off|stop|disable)
        turn_off
        ;;
      status)
        show_status
        ;;
      webui)
        case "''${2:-toggle}" in
          on|start|enable)
            webui_on
            ;;
          off|stop|disable)
            webui_off
            ;;
          toggle)
            if systemctl is-active --quiet open-webui.service; then
              webui_off
            else
              webui_on
            fi
            ;;
          *)
            echo "Usage: ai webui [on|off|toggle]" >&2
            exit 1
            ;;
        esac
        ;;
      toggle)
        if systemctl is-active --quiet llama-cpp.service || systemctl is-active --quiet open-webui.service; then
          turn_off
        else
          turn_on
        fi
        ;;
      *)
        echo "Usage: ai [on|off|toggle|status|webui [on|off|toggle]]" >&2
        exit 1
        ;;
    esac
  '';
in
{
  options.modules.llama.enable = lib.mkEnableOption "local llama.cpp (Vulkan) and Open WebUI setup";

  config = lib.mkIf config.modules.llama.enable {
    hardware.graphics.enable = true;

    environment.systemPackages = with pkgs; [
      llama-cpp-vulkan
      vulkan-tools
      aiToggle
      amdtop
    ];

    services.llama-cpp = {
      enable = true;
      package = pkgs.llama-cpp-vulkan;
      settings = {
        host = llamaHost;
        port = llamaPort;
        model = modelPath;
        alias = "qwen3.5-4b";
        device = "Vulkan0";
        n-gpu-layers = 99;
        load-mode = "auto";
        cache-ram = 0;
        ctx-checkpoints = 0;
        no-host = true;
        fit = "off";
        ctx-size = 32768;
        parallel = 1;
        flash-attn = "on";
        cache-type-k = "q8_0";
        cache-type-v = "q8_0";
        spec-type = "none";
        jinja = true;
      };
    };

    # Do not auto-start at boot; managed via the `ai` command.
    # Pin llama-cpp to the RX 5500M dGPU and allow reading models from /home/kaushik/Models.
    systemd.services.llama-cpp = {
      wantedBy = lib.mkForce [ ];
      environment.GGML_VK_VISIBLE_DEVICES = "1";
      serviceConfig = {
        User = lib.mkForce "kaushik";
        Group = lib.mkForce "users";
        DynamicUser = lib.mkForce false;
        ProtectHome = lib.mkForce "read-only";
      };
    };

    services.open-webui = {
      enable = true;
      host = "127.0.0.1";
      port = openWebuiPort;
      environment = {
        SCARF_NO_ANALYTICS = "True";
        DO_NOT_TRACK = "True";
        ANONYMIZED_TELEMETRY = "False";
        ENABLE_OLLAMA_API = "False";
        OPENAI_API_BASE_URL = "http://${llamaHost}:${toString llamaPort}/v1";
        OPENAI_API_KEY = "sk-local";
        WEBUI_AUTH = "False";
        ENABLE_TITLE_GENERATION = "False";
        ENABLE_TAGS_GENERATION = "False";
        ENABLE_FOLLOW_UP_GENERATION = "False";
      };
    };

    systemd.services.open-webui = {
      wantedBy = lib.mkForce [ ];
      after = [ "llama-cpp.service" ];
      wants = [ "llama-cpp.service" ];
    };
  };
}
