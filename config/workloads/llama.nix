{ config, lib, pkgs, ... }:

let
  modelPath = "/home/kaushik/Models/Qwen3.5-4B-UD-Q4_K_XL.gguf";
  llamaHost = "127.0.0.1";
  llamaPort = 8080;
  dgpuPath = "/sys/bus/pci/devices/0000:03:00.0";

  aiToggle = pkgs.writeShellScriptBin "ai" ''
    set -euo pipefail
    DGPU="${dgpuPath}"

    show_status() {
      local llama_state
      llama_state="$(systemctl is-active llama-cpp.service 2>/dev/null || true)"
      echo "llama-cpp    : ''${llama_state:-unknown}"
      if [ -d "$DGPU" ]; then
        echo "d3cold       : $(cat "$DGPU/d3cold_allowed" 2>/dev/null || echo n/a)"
        echo "power/control: $(cat "$DGPU/power/control" 2>/dev/null || echo n/a)"
        echo "runtime      : $(cat "$DGPU/power/runtime_status" 2>/dev/null || echo n/a) ($(cat "$DGPU/power_state" 2>/dev/null || echo n/a))"
        echo "VRAM / GTT   : $(( $(cat "$DGPU/mem_info_vram_used" 2>/dev/null || echo 0) / 1048576 )) MiB / $(( $(cat "$DGPU/mem_info_gtt_used" 2>/dev/null || echo 0) / 1048576 )) MiB"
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
        systemctl start llama-cpp.service
      "
      echo "Local AI enabled."
      show_status
    }

    turn_off() {
      sudo sh -c "
        systemctl stop llama-cpp.service
        if [ -d '$DGPU' ]; then
          echo auto > '$DGPU/power/control'
          echo 1 > '$DGPU/d3cold_allowed'
        fi
      "
      echo "Local AI disabled (dGPU returned to auto/d3cold)."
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
      toggle)
        if systemctl is-active --quiet llama-cpp.service; then
          turn_off
        else
          turn_on
        fi
        ;;
      *)
        echo "Usage: ai [on|off|toggle|status]" >&2
        exit 1
        ;;
    esac
  '';
in
{
  options.modules.llama.enable = lib.mkEnableOption "local llama.cpp (Vulkan) setup";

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
  };
}
