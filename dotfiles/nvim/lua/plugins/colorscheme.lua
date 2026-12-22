return {
  {
    "folke/tokyonight.nvim",
    lazy = true,
    opts = {
      style = "night", -- "night", "storm", "moon", or "day"
      transparent = true,
      styles = {
        sidebars = "transparent",
        floats = "transparent",
      },
    },
  },
  {
    "LazyVim/LazyVim",
    opts = {
      colorscheme = "tokyonight",
    },
  },
}
