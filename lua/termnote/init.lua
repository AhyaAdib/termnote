local M = {}

function M.setup(opts)
  opts = opts or {}
  -- Load visual block renderer (tree, ASCII Mermaid, multi-line math)
  require("termnote.visuals")

  -- Attach list automation to every Markdown buffer
  local group = vim.api.nvim_create_augroup("TermnoteMarkdownLists", { clear = true })
  vim.api.nvim_create_autocmd("FileType", {
    group = group,
    pattern = "markdown",
    callback = function(ev)
      if opts.lists == nil or opts.lists.enabled ~= false then
        require("termnote.lists").setup(ev.buf)
      end
    end,
  })
end

return M
