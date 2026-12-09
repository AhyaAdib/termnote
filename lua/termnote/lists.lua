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
  local cb_bullet, _, cb_text = rest:match("^([%-%*%+])%s+%[([ xX])%]%s*(.*)$")
  if cb_bullet then
    return { indent = indent, kind = "checkbox", marker = cb_bullet .. " [ ]", text = cb_text }
  end
  local ptr, ptr_text = rest:match("^([%-=]+>)%s*(.*)$")
  if ptr then
    return { indent = indent, kind = "pointer", marker = ptr, text = ptr_text }
  end
  local bul, bul_text = rest:match("^([%-%*%+])%s*(.*)$")
  if bul then
    return { indent = indent, kind = "bullet", marker = bul, text = bul_text }
  end
  local num, delim, num_text = rest:match("^(%d+)([%.%)])%s*(.*)$")
  if num then
    return { indent = indent, kind = "number", val = tonumber(num), delim = delim, text = num_text }
  end
  local rom, r_delim, r_text = rest:match("^([ivxlcdmIVXLCDM]+)([%.%)])%s+(.*)$")
  if rom and (#rom > 1 or rom:lower() == "i" or rom:lower() == "v" or rom:lower() == "x") then
    local rval = roman_to_int(rom)
    if rval then
      return { indent = indent, kind = "roman", val = rval, upper = rom:match("%u") ~= nil, delim = r_delim, text = r_text }
    end
  end
  local alpha, a_delim, a_text = rest:match("^([a-zA-Z])([%.%)])%s*(.*)$")
  if alpha then
    return { indent = indent, kind = "alpha", val = alpha, delim = a_delim, text = a_text }
  end
  return nil
end

function M.handle_cr()
  local pos = vim.api.nvim_win_get_cursor(0)
  local row, col = pos[1], pos[2]
  local line = vim.api.nvim_get_current_line()
  local item = parse_line(line)

  if not item then
    local keys = vim.api.nvim_replace_termcodes("<CR>", true, false, true)
    vim.api.nvim_feedkeys(keys, "n", false)
    return
  end

  -- Only exit list if the previous line was ALREADY an empty list marker (double-Enter)
  local prev_line = row > 1 and vim.api.nvim_buf_get_lines(0, row - 2, row - 1, false)[1] or ""
  local prev_item = parse_line(prev_line)
  if vim.trim(item.text) == "" and prev_item and vim.trim(prev_item.text) == "" then
    vim.api.nvim_set_current_line("")
    vim.api.nvim_win_set_cursor(0, { row, 0 })
    return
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

  -- Split text at cursor position cleanly
  local before_cursor = line:sub(1, col)
  local after_cursor = vim.trim(line:sub(col + 1))
  local next_line = next_prefix .. after_cursor

  vim.api.nvim_buf_set_lines(0, row - 1, row, false, { before_cursor, next_line })
  vim.api.nvim_win_set_cursor(0, { row + 1, #next_prefix })
end

function M.handle_tab(direction)
  local pos = vim.api.nvim_win_get_cursor(0)
  local row = pos[1]
  local line = vim.api.nvim_get_current_line()
  local item = parse_line(line)

  if not item then
    local key = direction > 0 and "<Tab>" or "<S-Tab>"
    local keys = vim.api.nvim_replace_termcodes(key, true, false, true)
    vim.api.nvim_feedkeys(keys, "n", false)
    return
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
end

function M.toggle_checkbox()
  local line = vim.api.nvim_get_current_line()
  local updated, count = line:gsub("^(%s*[%-%*%+]%s+%[) (%])", "%1x%2", 1)
  if count == 0 then
    updated = line:gsub("^(%s*[%-%*%+]%s+%[)[xX](%])", "%1 %2", 1)
  end
  vim.api.nvim_set_current_line(updated)
end

return M
