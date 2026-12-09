local M = {}

local function int_to_roman(num)
  local vals = { {1000,"m"},{900,"cm"},{500,"d"},{400,"cd"},{100,"c"},{90,"xc"},{50,"l"},{40,"xl"},{10,"x"},{9,"ix"},{5,"v"},{4,"iv"},{1,"i"} }
  local res = ""
  for _, pair in ipairs(vals) do
    while num >= pair[1] do res = res .. pair[2]; num = num - pair[1] end
  end
  return res
end

local function roman_to_int(str)
  local map = { i = 1, v = 5, x = 10, l = 50, c = 100, d = 500, m = 1000 }
  local total, prev = 0, 0
  for i = #str, 1, -1 do
    local v = map[str:sub(i, i):lower()]
    if not v then return nil end
    total = total + (v < prev and -v or v)
    prev = v
  end
  return total > 0 and total or nil
end

local function next_alpha(s)
  local b = string.byte(s:lower())
  if b >= 97 and b < 122 then
    local nxt = string.char(b + 1)
    return s:match("%u") and nxt:upper() or nxt
  end
  return "a"
end

local function parse_line(line)
  local indent, rest = line:match("^([ \t]*)(.*)$")
  -- Checkbox: - [ ] or - [x]
  local cb_bullet, cb_state, cb_text = rest:match("^([%-%*%+])%s+%[([ xX])%]%s*(.*)$")
  if cb_bullet then
    return { indent = indent, kind = "checkbox", marker = cb_bullet .. " [ ]", text = cb_text }
  end
  -- Pointers: -> or =>
  local ptr, ptr_text = rest:match("^([%-=]+>)%s+(.*)$")
  if ptr then
    return { indent = indent, kind = "pointer", marker = ptr, text = ptr_text }
  end
  -- Bullets: -, *, +
  local bul, bul_text = rest:match("^([%-%*%+])%s+(.*)$")
  if bul then
    return { indent = indent, kind = "bullet", marker = bul, text = bul_text }
  end
  -- Numbered: 23. or 23)
  local num, delim, num_text = rest:match("^(%d+)([%.%)])%s*(.*)$")
  if num then
    return { indent = indent, kind = "number", val = tonumber(num), delim = delim, text = num_text }
  end
  -- Roman numerals (i., ii., iii., iv., v.)
  local rom, r_delim, r_text = rest:match("^([ivxlcdmIVXLCDM]+)([%.%)])%s+(.*)$")
  if rom and (#rom > 1 or rom:lower() == "i" or rom:lower() == "v" or rom:lower() == "x") then
    local rval = roman_to_int(rom)
    if rval then
      return { indent = indent, kind = "roman", val = rval, upper = rom:match("%u") ~= nil, delim = r_delim, text = r_text }
    end
  end
  -- Single letter: a., b., A)
  local alpha, a_delim, a_text = rest:match("^([a-zA-Z])([%.%)])%s+(.*)$")
  if alpha then
    return { indent = indent, kind = "alpha", val = alpha, delim = a_delim, text = a_text }
  end
  return nil
end

function M.handle_cr()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  local item = parse_line(line)
  if not item then
    return vim.api.nvim_replace_termcodes("<CR>", true, false, true)
  end

  -- Exit list if the current item has empty text
  if vim.trim(item.text) == "" then
    vim.api.nvim_set_current_line("")
    return ""
  end

  local next_prefix = ""
  if item.kind == "number" then
    next_prefix = string.format("%s%d%s ", item.indent, item.val + 1, item.delim)
  elseif item.kind == "alpha" then
    next_prefix = string.format("%s%s%s ", item.indent, next_alpha(item.val), item.delim)
  elseif item.kind == "roman" then
    local nxt = int_to_roman(item.val + 1)
    if item.upper then nxt = nxt:upper() end
    next_prefix = string.format("%s%s%s ", item.indent, nxt, item.delim)
  else
    next_prefix = string.format("%s%s ", item.indent, item.marker)
  end

  vim.api.nvim_buf_set_lines(0, row, row, false, { next_prefix })
  vim.api.nvim_win_set_cursor(0, { row + 1, #next_prefix })
  return ""
end

function M.handle_tab(direction)
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  local item = parse_line(line)
  if not item then
    local key = direction > 0 and "<Tab>" or "<S-Tab>"
    return vim.api.nvim_replace_termcodes(key, true, false, true)
  end

  local sw = vim.bo.shiftwidth > 0 and vim.bo.shiftwidth or 2
  local unit = string.rep(" ", sw)
  local new_indent = direction > 0 and (item.indent .. unit) or item.indent:sub(sw + 1)
  local depth = math.floor(#new_indent / sw)

  local new_marker
  if item.kind == "number" or item.kind == "alpha" or item.kind == "roman" then
    local delim = item.delim or "."
    if depth == 0 then new_marker = "1" .. delim
    elseif depth == 1 then new_marker = "a" .. delim
    else new_marker = "i" .. delim end
  elseif item.kind == "bullet" or item.kind == "pointer" then
    if depth == 0 then new_marker = "-"
    elseif depth == 1 then new_marker = "->"
    else new_marker = "=>" end
  else
    new_marker = item.marker
  end

  local updated = string.format("%s%s %s", new_indent, new_marker, item.text)
  vim.api.nvim_set_current_line(updated)
  vim.api.nvim_win_set_cursor(0, { row, #updated })
  return ""
end

function M.toggle_checkbox()
  local line = vim.api.nvim_get_current_line()
  local updated, count = line:gsub("^(%s*[%-%*%+]%s+%[) (%])", "%1x%2", 1)
  if count == 0 then
    updated = line:gsub("^(%s*[%-%*%+]%s+%[)[xX](%])", "%1 %2", 1)
  end
  vim.api.nvim_set_current_line(updated)
end

function M.setup(bufnr)
  local opts = { buffer = bufnr, expr = true, silent = true }
  vim.keymap.set("i", "<CR>", M.handle_cr, opts)
  vim.keymap.set("i", "<Tab>", function() return M.handle_tab(1) end, opts)
  vim.keymap.set("i", "<S-Tab>", function() return M.handle_tab(-1) end, opts)
  vim.keymap.set("n", "<leader>x", M.toggle_checkbox, { buffer = bufnr, silent = true, desc = "Toggle Markdown checkbox" })
end

return M
