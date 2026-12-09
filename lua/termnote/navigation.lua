local M = {}

local function get_notes_root()
  local cur_dir = vim.fn.expand("%:p:h")
  if cur_dir == "" then cur_dir = vim.fn.getcwd() end
  local git_root = vim.fs.find(".git", { path = cur_dir, upward = true })[1]
  return git_root and vim.fn.fnamemodify(git_root, ":h") or cur_dir
end

local function list_markdown_notes()
  local root = get_notes_root()
  local cur_dir = vim.fn.expand("%:p:h")
  local files = vim.fs.find(function(name)
    return name:match("%.md$") ~= nil
  end, { path = root, type = "file", limit = 200 })

  local items = {}
  local seen = {}
  for _, f in ipairs(files) do
    local rel_cur = vim.fs.relpath(cur_dir, f)
    local rel_root = vim.fs.relpath(root, f)
    local choice = (rel_cur and not rel_cur:match("^%.%.")) and rel_cur or rel_root or vim.fn.fnamemodify(f, ":t")
    choice = choice:gsub("%.md$", "")
    if not seen[choice] then
      seen[choice] = true
      table.insert(items, {
        word = choice .. "]]",
        abbr = choice,
        menu = "[note]",
      })
    end
  end
  table.sort(items, function(a, b) return a.abbr < b.abbr end)
  return items
end

local function extract_wikilink(line, col)
  local idx = 1
  while true do
    local s, e, target = line:find("%[%[([^%]]+)%]%]", idx)
    if not s then break end
    if col + 1 >= s and col + 1 <= e then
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
  local root = get_notes_root()
  local dest_cur = cur_dir .. "/" .. target
  local dest_root = root .. "/" .. target

  local dest = dest_cur
  if vim.fn.filereadable(dest_cur) == 0 and vim.fn.filereadable(dest_root) == 1 then
    dest = dest_root
  end

  vim.fn.mkdir(vim.fn.fnamemodify(dest, ":h"), "p")
  vim.cmd("edit " .. vim.fn.fnameescape(dest))
  return true
end

function M.find_references()
  local pos = vim.api.nvim_win_get_cursor(0)
  local line = vim.api.nvim_get_current_line()
  local target = extract_wikilink(line, pos[2]) or vim.fn.expand("%:t:r")
  if not target or target == "" then return end

  local stem = vim.fn.fnamemodify(target, ":t:r")
  local root = get_notes_root()
  local files = vim.fs.find(function(name)
    return name:match("%.md$") ~= nil
  end, { path = root, type = "file", limit = 300 })

  local qf = {}
  local pat = "%[%[[^%]]*" .. vim.pesc(stem) .. "[^%]]*%]%]"
  for _, f in ipairs(files) do
    local lines = vim.fn.readfile(f)
    for lnum, ltext in ipairs(lines) do
      if ltext:match(pat) then
        table.insert(qf, {
          filename = f,
          lnum = lnum,
          col = 1,
          text = vim.trim(ltext),
        })
      end
    end
  end

  if #qf == 0 then
    vim.notify("No backlinks found for [[" .. stem .. "]]", vim.log.levels.INFO)
    return
  end

  vim.fn.setqflist(qf, "r")
  vim.cmd("copen")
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

  -- Safe gf / gd: jump to [[wiki-link]] or fallback without E446 crash
  local function jump_or_fallback(fallback_cmd)
    if not M.follow_link() then
      pcall(vim.cmd, "normal! " .. fallback_cmd)
    end
  end

  vim.keymap.set("n", "gf", function() jump_or_fallback("gf") end, {
    buffer = bufnr, silent = true, desc = "Follow [[wiki-link]] or file under cursor"
  })
  vim.keymap.set("n", "gd", function() jump_or_fallback("gd") end, {
    buffer = bufnr, silent = true, desc = "Go to [[wiki-link]] definition"
  })
  vim.keymap.set("n", "gr", M.find_references, {
    buffer = bufnr, silent = true, desc = "Find backlinks to [[wiki-link]] or current note"
  })

  vim.keymap.set("n", "<CR>", function()
    if not M.follow_link() then
      local keys = vim.api.nvim_replace_termcodes("<CR>", true, false, true)
      vim.api.nvim_feedkeys(keys, "n", false)
    end
  end, { buffer = bufnr, silent = true, desc = "Open [[wiki-link]] under cursor" })

  -- Auto-popup Markdown file list when typing [[ in Insert mode
  local group = vim.api.nvim_create_augroup("TermnoteWikiComplete_" .. bufnr, { clear = true })
  vim.api.nvim_create_autocmd("TextChangedI", {
    group = group,
    buffer = bufnr,
    callback = function()
      local pos = vim.api.nvim_win_get_cursor(0)
      local col = pos[2]
      if col < 2 then return end
      local line = vim.api.nvim_get_current_line()
      if line:sub(col - 1, col) == "[[" then
        local items = list_markdown_notes()
        if #items > 0 then
          vim.fn.complete(col + 1, items)
        end
      end
    end,
  })

  if opts.folding ~= false then
    vim.wo.foldmethod = "expr"
    vim.wo.foldexpr = "v:lua.require'termnote.navigation'.foldexpr(v:lnum)"
    vim.wo.foldlevel = 99
  end
end

return M
