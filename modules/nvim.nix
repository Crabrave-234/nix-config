{ pkgs, ... }:

{
  programs.nixvim = {
    enable = true;
    nixpkgs.source = pkgs.path;
    defaultEditor = true;
    viAlias = true;
    vimAlias = true;

    globals = {
      mapleader = " ";
      maplocalleader = " ";
      autoformat = false;
    };

    opts = {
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
      smartindent = true;
      wrap = false;
      scrolloff = 6;
      splitbelow = true;
      splitright = true;
      showmode = false;
      cmdheight = 0;
    };
    autoCmd = [
      {
        event = [ "ColorScheme" "VimEnter" ];
        callback.__raw = ''
          function()
            local hl = vim.api.nvim_get_hl(0, { name = "CursorLineNr", link = false })
            hl.bold = true
            vim.api.nvim_set_hl(0, "CursorLineNr", hl)
          end
        '';
      }
    ];

    performance = {
      byteCompileLua = {
        enable = true;
        nvimRuntime = true;
        plugins = true;
      };
    };

    extraConfigLuaPre = ''
      for _, plugin in ipairs({ "gzip", "tarPlugin", "tohtml", "tutor", "zipPlugin" }) do
        vim.g["loaded_" .. plugin] = 1
      end
    '';

    colorschemes.tokyonight = {
      enable = true;
      settings = {
        style = "night";
        transparent = true;
        styles = {
          sidebars = "transparent";
          floats = "transparent";
        };
      };
    };

    plugins = {
      web-devicons.enable = true;

      noice = {
        enable = true;
        settings = {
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
            command_palette = true;
            long_message_to_split = true;
            lsp_doc_border = true;
          };
        };
      };

      lualine = {
        enable = true;
        settings = {
          options = {
            theme = "tokyonight";
            globalstatus = true;
          };
          sections.lualine_z = [
            {
              __raw = ''
                function()
                  return " " .. os.date("%R")
                end
              '';
            }
          ];
        };
      };

      friendly-snippets.enable = true;

      blink-cmp = {
        enable = true;
        settings = {
          keymap.preset = "super-tab";
          completion = {
            list.selection = {
              preselect = false;
              auto_insert = false;
            };
            documentation = {
              auto_show = true;
              auto_show_delay_ms = 200;
            };
          };
          sources = {
            default = [ "lsp" "path" "snippets" "buffer" ];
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

      snacks = {
        enable = true;
        settings = {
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

      treesitter = {
        enable = true;
        settings = {
          highlight.enable = true;
          indent.enable = true;
        };
        grammarPackages = with pkgs.vimPlugins.nvim-treesitter.builtGrammars; [
          bash
          css
          html
          java
          json
          lua
          markdown
          nix
          qmljs
          rust
          toml
          yaml
        ];
      };

      lsp = {
        enable = true;
        servers = {
          rust_analyzer = {
            enable = true;
            installCargo = false;
            installRustc = false;
            package = null;
          };
        };
        keymaps = {
          lspBuf = {
            gd = "definition";
            gr = "references";
            K = "hover";
            "<leader>rn" = "rename";
            "<leader>ca" = "code_action";
          };
        };
      };
    };

    keymaps = [
      {
        mode = "n";
        key = "<leader><space>";
        action = "<cmd>lua Snacks.picker.files()<cr>";
        options.desc = "Find files";
      }
      {
        mode = "n";
        key = "<leader>ff";
        action = "<cmd>lua Snacks.picker.files()<cr>";
        options.desc = "Find files";
      }
      {
        mode = "n";
        key = "<leader>fg";
        action = "<cmd>lua Snacks.picker.grep()<cr>";
        options.desc = "Live grep (hidden)";
      }
      {
        mode = "n";
        key = "<leader>fb";
        action = "<cmd>lua Snacks.picker.buffers()<cr>";
        options.desc = "Buffers";
      }
      {
        mode = "n";
        key = "<leader>e";
        action = "<cmd>lua Snacks.explorer()<cr>";
        options.desc = "File explorer";
      }
      {
        mode = "n";
        key = "<Esc>";
        action = "<cmd>nohlsearch<cr>";
        options.desc = "Clear search highlight";
      }
    ];
  };
}
