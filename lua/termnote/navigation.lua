local M = {}

local function extract_wikilink(line, col)
  local idx = 1
  while true do
    local s, e, target = line:find("%[%[([^%]]+)%]%]", idx)
    if not s then break end
    if col + 1 >= s and col + 1 <= e then
      -- Strip optional |alias label (e.g. [[d2|Day 2 Notes]] -> d2)
      local path = target:match("^([^|]+)") or target
      return vim.trim(path)
    end
    idx = e + 1
  end
  return nil
end

function M.follow_link()
  local pos = vim.api.nvim_win_get_cursor(0)
  local line = vim.api.nvim_get_current_line()
  local target = extract_wikilink(line, pos[2])
  if not target then
    return false
  end

  if not target:match("%.md$") then
    target = target .. ".md"
  end

  local cur_dir = vim.fn.expand("%:p:h")
  local dest = cur_dir .. "/" .. target
  vim.fn.mkdir(vim.fn.fnamemodify(dest, ":h"), "p")
  vim.cmd("edit " .. vim.fn.fnameescape(dest))
  return true
end

function M.foldexpr(lnum)
  local line = vim.fn.getline(lnum)
  local hashes = line:match("^(#+)%s+")
  if hashes then
    return ">" .. #hashes
  end
  return "="
end

function M.setup(bufnr, opts)
  opts = opts or {}
  vim.keymap.set("n", "gf", function()
    if not M.follow_link() then
      vim.cmd("normal! gf")
    end
  end, { buffer = bufnr, silent = true, desc = "Follow [[wiki-link]] or file under cursor" })

  vim.keymap.set("n", "<CR>", function()
    if not M.follow_link() then
      return "<CR>"
    end
  end, { buffer = bufnr, expr = true, silent = true, desc = "Open [[wiki-link]] under cursor" })

  if opts.folding ~= false then
    vim.wo.foldmethod = "expr"
    vim.wo.foldexpr = "v:lua.require'termnote.navigation'.foldexpr(v:lnum)"
    vim.wo.foldlevel = 99
  end
end

return M
