{ lib, pkgs, ... }:

let
  inherit (lib.generators) mkLuaInline;
in
{
  programs.nvf = {
    enable = true;
    defaultEditor = true;

    settings.vim = {
      viAlias = true;
      vimAlias = true;
      enableLuaLoader = true;

      globals = {
        mapleader = " ";
        maplocalleader = " ";
        autoformat = false;
      };

      options = {
        number = true;
        relativenumber = true;
        cursorlineopt = "number";
        statuscolumn = "%s%=%{v:relnum ? v:relnum : v:lnum} ";
        mouse = "a";
        clipboard = "unnamedplus";
        termguicolors = true;
        signcolumn = "yes";
        ignorecase = true;
        smartcase = true;
        updatetime = 250;
        undofile = true;
        tabstop = 2;
        shiftwidth = 2;
        expandtab = true;
        autoindent = true;
        smartindent = false;
        wrap = false;
        scrolloff = 6;
        splitbelow = true;
        splitright = true;
        showmode = false;
        cmdheight = 0;
      };

      autocmds = [
        {
          event = [ "ColorScheme" "VimEnter" ];
          callback = mkLuaInline ''
            function()
              local hl = vim.api.nvim_get_hl(0, { name = "CursorLineNr", link = false })
              hl.bold = true
              vim.api.nvim_set_hl(0, "CursorLineNr", hl)
            end
          '';
        }
      ];

      luaConfigPre = ''
        for _, plugin in ipairs({ "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" }) do
          vim.g["loaded_" .. plugin] = 1
        end
      '';

      theme = {
        enable = true;
        default = "tokyonight";
        themes.tokyonight = {
          enable = true;
          setupOpts = {
            style = "night";
            transparent = true;
            styles = {
              sidebars = "transparent";
              floats = "transparent";
            };
          };
        };
        tokyonight.integrations = {
          blink.enable = true;
          lualine.enable = true;
          noice.enable = true;
          snacks.enable = true;
        };
      };

      visuals.nvim-web-devicons.enable = true;

      ui.noice = {
        enable = true;
        setupOpts = {
          cmdline = {
            enabled = true;
            view = "cmdline_popup";
          };
          lsp = {
            override = {
              "vim.lsp.util.convert_input_to_markdown_lines" = true;
              "vim.lsp.util.stylize_markdown" = true;
            };
          };
          presets = {
            bottom_search = false;
            command_palette = true;
            long_message_to_split = true;
            lsp_doc_border = true;
          };
        };
      };

      statusline.lualine = {
        enable = true;
        setupOpts = {
          options = {
            theme = "tokyonight";
            globalstatus = true;
          };
          sections = {
            lualine_a = lib.mkForce [ "mode" ];
            lualine_b = lib.mkForce [ "branch" "diff" "diagnostics" ];
            lualine_c = lib.mkForce [ "filename" ];
            lualine_x = lib.mkForce [ "encoding" "fileformat" "filetype" ];
            lualine_y = lib.mkForce [ "progress" ];
            lualine_z = lib.mkForce [
              (mkLuaInline ''
                function()
                  return " " .. os.date("%R")
                end
              '')
            ];
          };
        };
      };

      autocomplete.blink-cmp = {
        enable = true;
        friendly-snippets.enable = true;
        setupOpts = {
          keymap = lib.mkForce {
            preset = "super-tab";
          };
          signature.enabled = true;
          completion = {
            accept.auto_brackets.enabled = true;
            list.selection = {
              preselect = true;
              auto_insert = false;
            };
            menu.draw = {
              treesitter = [ "lsp" ];
            };
            documentation = {
              auto_show = true;
              auto_show_delay_ms = 200;
            };
          };
          sources = {
            default = lib.mkForce [ "lsp" "path" "snippets" "buffer" ];
            providers = {
              lsp.score_offset = 100;
              buffer = {
                min_keyword_length = 4;
                score_offset = -50;
              };
            };
          };
        };
      };

      autopairs.nvim-autopairs = {
        enable = true;
        setupOpts = {
          check_ts = true;
        };
      };

      utility.snacks-nvim = {
        enable = true;
        setupOpts = {
          indent = {
            enabled = true;
            indent = {
              enabled = true;
            };
            scope = {
              enabled = true;
              treesitter = {
                enabled = false;
              };
            };
          };
          dashboard = {
            enabled = true;
            preset = {
              header = ''
                ███╗   ██╗███████╗ ██████╗ ██╗   ██╗██╗███╗   ███╗
                ████╗  ██║██╔════╝██╔═══██╗██║   ██║██║████╗ ████║
                ██╔██╗ ██║█████╗  ██║   ██║██║   ██║██║██╔████╔██║
                ██║╚██╗██║██╔══╝  ██║   ██║╚██╗ ██╔╝██║██║╚██╔╝██║
                ██║ ╚████║███████╗╚██████╔╝ ╚████╔╝ ██║██║ ╚═╝ ██║
                ╚═╝  ╚═══╝╚══════╝ ╚═════╝   ╚═══╝  ╚═╝╚═╝     ╚═╝'';
              keys = [
                { icon = " "; key = "f"; desc = "Find File"; action = ":lua Snacks.dashboard.pick('files')"; }
                { icon = " "; key = "n"; desc = "New File"; action = ":ene | startinsert"; }
                { icon = " "; key = "g"; desc = "Find Text"; action = ":lua Snacks.dashboard.pick('live_grep')"; }
                { icon = " "; key = "r"; desc = "Recent Files"; action = ":lua Snacks.dashboard.pick('oldfiles')"; }
                { icon = " "; key = "q"; desc = "Quit"; action = ":qa"; }
              ];
            };
            sections = [
              { section = "header"; }
              { section = "keys"; gap = 1; padding = 1; }
            ];
          };
          picker = {
            enabled = true;
            sources.grep.hidden = true;
          };
          explorer.enabled = true;
        };
      };

      lsp = {
        enable = true;
        formatOnSave = false;
      };

      languages = {
        enableTreesitter = true;
        enableFormat = false;
        enableExtraDiagnostics = false;
        enableDAP = false;

        nix.enable = true;
        rust.enable = true;
        qml.enable = true;
        clang.enable = true;
        lua.enable = true;
        bash.enable = true;
      };

      treesitter = {
        enable = true;
        indent.enable = true;
        grammars = with pkgs.vimPlugins.nvim-treesitter.builtGrammars; [
          css
          html
          java
          json
          markdown
          toml
          yaml
        ];
      };

      keymaps = [
        {
          mode = "n";
          key = "<leader><space>";
          action = "<cmd>lua Snacks.picker.files()<cr>";
          desc = "Find files";
        }
        {
          mode = "n";
          key = "<leader>ff";
          action = "<cmd>lua Snacks.picker.files()<cr>";
          desc = "Find files";
        }
        {
          mode = "n";
          key = "<leader>fg";
          action = "<cmd>lua Snacks.picker.grep()<cr>";
          desc = "Live grep (hidden)";
        }
        {
          mode = "n";
          key = "<leader>fb";
          action = "<cmd>lua Snacks.picker.buffers()<cr>";
          desc = "Buffers";
        }
        {
          mode = "n";
          key = "<leader>e";
          action = "<cmd>lua Snacks.explorer()<cr>";
          desc = "File explorer";
        }
        {
          mode = "n";
          key = "<Esc>";
          action = "<cmd>nohlsearch<cr>";
          desc = "Clear search highlight";
        }
      ];
    };
  };
}
