return {
  {
    "saghen/blink.cmp",
    version = "1.*", -- Pins to stable v1 and downloads the pre-built binary
    dependencies = {
      "rafamadriz/friendly-snippets",
      "saghen/blink.lib",
    },
    opts = {
      keymap = {
        preset = "super-tab", -- Tab accepts, Shift-Tab goes back
      },
      completion = {
        list = {
          selection = {
            preselect = false, -- Prevents Enter from accidentally accepting completions
            auto_insert = false,
          },
        },
        documentation = {
          auto_show = true, -- Shows IDE type signatures & docs next to the menu
          auto_show_delay_ms = 200,
        },
      },
      sources = {
        default = { "lsp", "path", "snippets", "buffer" },
        providers = {
          lsp = { score_offset = 100 }, -- Always put real IDE suggestions on top
          buffer = { min_keyword_length = 4, score_offset = -50 },
        },
      },
    },
  },
}
