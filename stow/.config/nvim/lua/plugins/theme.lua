-- Adwaita Code: libadwaita greys and a blue accent, with VS Code's default syntax highlighting
-- Matching DMS and VS Code themes: ~/fedora-dotfiles/themes/adwaita-code

local function lualine_theme()
  local dark = vim.o.background == "dark"
  local fg = dark and "#ececee" or "#333338"
  local muted = dark and "#9d9d9d" or "#616161"
  local section = { fg = fg, bg = dark and "#3e3e43" or "#ebebed" }
  local bar = { fg = fg, bg = dark and "#28282c" or "#fafafb" }

  local function mode(dark_color, light_color, dark_fg)
    return {
      a = { fg = dark and (dark_fg or "#1d1d20") or "#ffffff", bg = dark and dark_color or light_color, gui = "bold" },
      b = section,
      c = bar,
    }
  end

  return {
    normal = mode("#3584e4", "#356aab", "#ffffff"),
    insert = mode("#93b693", "#496e4a"),
    visual = mode("#b4a1cb", "#6c5984"),
    replace = mode("#cf9c9b", "#875353"),
    command = mode("#bda87e", "#766032"),
    terminal = mode("#7cb8b3", "#29706c"),
    inactive = {
      a = { fg = muted, bg = bar.bg },
      b = { fg = muted, bg = bar.bg },
      c = { fg = muted, bg = bar.bg },
    },
  }
end

return {
  {
    "Mofiqul/vscode.nvim",
    -- Pinned: updates can renumber the palette keys used in color_overrides
    commit = "a2aee499c7276228956eee6313b60639ea37a741",
    lazy = false,
    priority = 1000,
    opts = {
      transparent = true, -- use the terminal's background
      color_overrides = {
        -- Dark (d_*)
        d_black_10 = "#1d1d20",
        d_black_20 = "#323236",
        d_black_30 = "#28282c",
        d_black_40 = "#28282c",
        d_gray_10 = "#323236",
        d_gray_20 = "#3e3e43",
        d_gray_40 = "#3a3a3e",
        d_gray_50 = "#4a4a4f",
        d_blue_20 = "#334b6a", -- selected completion item
        d_blue_40 = "#243c5b", -- selection
        d_blue_90 = "#81d0ff", -- completion match
        -- Light (l_*)
        l_white_10 = "#fafafb",
        l_white_20 = "#fafafb",
        l_gray_80 = "#ebebed",
        l_gray_110 = "#d8d8db",
        l_gray_120 = "#ebebed",
        l_gray_130 = "#e0e0e3",
        l_gray_140 = "#f3f3f5",
        l_blue_80 = "#356aab", -- completion match
        l_blue_120 = "#ccdaea", -- selection
        -- Light+ colours that the plugin deviates from
        l_green_40 = "#267f99", -- types
        l_blue_70 = "#0070c1", -- constants
      },
      group_overrides = {
        LineNr = { fg = "#6e7681" },
        FloatBorder = { fg = "#77777c", bg = "NONE" },
        -- As in VS Code, variables are light blue (dark blue in light mode) and constructors look like types
        ["@variable"] = { link = "@variable.member" },
        ["@constructor"] = { link = "@type" },
        ["@constructor.lua"] = { link = "@punctuation.bracket" }, -- table braces
      },
    },
  },

  {
    "LazyVim/LazyVim",
    opts = { colorscheme = "vscode" },
  },

  {
    "nvim-lualine/lualine.nvim",
    opts = { options = { theme = lualine_theme } },
  },
}
