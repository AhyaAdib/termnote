local M = {}

function M.setup(opts)
  opts = opts or {}

  -- 1. Load visual block renderer (tree, ASCII Mermaid, multi-line math)
  require("termnote.visuals")

  local lists = require("termnote.lists")
  local tables = require("termnote.tables")
  local shorthand = require("termnote.shorthand")
  local navigation = require("termnote.navigation")

  local group = vim.api.nvim_create_augroup("TermnoteMarkdownSuite", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "markdown",
    callback = function(ev)
      local b = ev.buf
      local lists_on = (opts.lists == nil or opts.lists.enabled ~= false)
      local tables_on = (opts.tables == nil or opts.tables.enabled ~= false)
      local short_on = (opts.shorthand == nil or opts.shorthand.enabled ~= false)
      local nav_on = (opts.navigation == nil or opts.navigation.enabled ~= false)

      if tables_on then tables.setup(b) end
      if short_on then shorthand.setup(b) end
      if nav_on then navigation.setup(b, opts.navigation) end

      if lists_on then
        vim.keymap.set("n", "<leader>x", lists.toggle_checkbox, {
          buffer = b,
          silent = true,
          desc = "Toggle Markdown checkbox",
        })
      end

      -- Unified Insert-mode <CR> dispatcher: Table row -> List continuation -> Normal <CR>
      vim.keymap.set("i", "<CR>", function()
        if tables_on and tables.handle_cr() then
          return ""
        end
        if lists_on then
          return lists.handle_cr()
        end
        return vim.api.nvim_replace_termcodes("<CR>", true, false, true)
      end, { buffer = b, expr = true, silent = true })

      -- Unified Insert-mode <Tab> dispatcher: Table next cell -> List indent cycle -> Normal <Tab>
      vim.keymap.set("i", "<Tab>", function()
        if tables_on and tables.handle_tab(1) then
          return ""
        end
        if lists_on then
          return lists.handle_tab(1)
        end
        return vim.api.nvim_replace_termcodes("<Tab>", true, false, true)
      end, { buffer = b, expr = true, silent = true })

      -- Unified Insert-mode <S-Tab> dispatcher: Table prev cell -> List outdent cycle -> Normal <S-Tab>
      vim.keymap.set("i", "<S-Tab>", function()
        if tables_on and tables.handle_tab(-1) then
          return ""
        end
        if lists_on then
          return lists.handle_tab(-1)
        end
        return vim.api.nvim_replace_termcodes("<S-Tab>", true, false, true)
      end, { buffer = b, expr = true, silent = true })
    end,
  })
end

return M
