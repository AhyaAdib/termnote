local M = {}

local function is_table_line(line)
  return line and line:match("^%s*|.*|%s*$") ~= nil
end

local function is_separator_row(cells)
  for _, c in ipairs(cells) do
    local t = vim.trim(c)
    if t == "" or not t:match("^:?-+:?$") then
      return false
    end
  end
  return true
end

local function split_cells(line)
  local inner = line:gsub("^%s*|", ""):gsub("|%s*$", "")
  return vim.split(inner, "|", { plain = true })
end

function M.format_table_at(row)
  local total = vim.api.nvim_buf_line_count(0)
  local top, bot = row, row
  while top > 1 and is_table_line(vim.api.nvim_buf_get_lines(0, top - 2, top - 1, false)[1]) do
    top = top - 1
  end
  while bot < total and is_table_line(vim.api.nvim_buf_get_lines(0, bot, bot + 1, false)[1]) do
    bot = bot + 1
  end

  local raw_lines = vim.api.nvim_buf_get_lines(0, top - 1, bot, false)
  if #raw_lines < 1 then return end

  local rows = {}
  local col_count = 0
  for _, l in ipairs(raw_lines) do
    local cells = split_cells(l)
    col_count = math.max(col_count, #cells)
    table.insert(rows, cells)
  end

  local widths = {}
  for c = 1, col_count do widths[c] = 3 end

  for _, cells in ipairs(rows) do
    if not is_separator_row(cells) then
      for c = 1, col_count do
        local txt = vim.trim(cells[c] or "")
        widths[c] = math.max(widths[c], vim.fn.strdisplaywidth(txt))
      end
    end
  end

  local indent = raw_lines[1]:match("^([ \t]*)") or ""
  local formatted = {}
  for _, cells in ipairs(rows) do
    local sep = is_separator_row(cells)
    local out_cells = {}
    for c = 1, col_count do
      local txt = vim.trim(cells[c] or "")
      if sep then
        local left_c = txt:sub(1, 1) == ":"
        local right_c = #txt > 1 and txt:sub(-1) == ":"
        local dashes = string.rep("-", widths[c] - (left_c and 1 or 0) - (right_c and 1 or 0))
        table.insert(out_cells, (left_c and ":" or "") .. dashes .. (right_c and ":" or ""))
      else
        local pad = widths[c] - vim.fn.strdisplaywidth(txt)
        table.insert(out_cells, " " .. txt .. string.rep(" ", pad + 1))
      end
    end
    table.insert(formatted, indent .. "|" .. table.concat(out_cells, "|") .. "|")
  end

  vim.api.nvim_buf_set_lines(0, top - 1, bot, false, formatted)
  return top, bot, col_count
end

function M.handle_tab(dir)
  local pos = vim.api.nvim_win_get_cursor(0)
  local row, col = pos[1], pos[2]
  local line = vim.api.nvim_get_current_line()
  if not is_table_line(line) then return false end

  local top, bot = M.format_table_at(row)
  local cur_line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]

  -- Find pipe byte offsets on the aligned line
  local pipes = {}
  local idx = 1
  while true do
    local found = cur_line:find("|", idx, true)
    if not found then break end
    table.insert(pipes, found)
    idx = found + 1
  end
  if #pipes < 2 then return true end

  -- Determine current cell index (1-based)
  local cell_idx = 1
  for i = 1, #pipes - 1 do
    if col + 1 >= pipes[i] and col + 1 < pipes[i + 1] then
      cell_idx = i
      break
    end
  end

  local target_cell = cell_idx + dir
  local target_row = row

  if target_cell > #pipes - 1 then
    target_row = row + 1
    target_cell = 1
    if target_row > bot then
      local new_row = cur_line:gsub("[^|]", " ")
      vim.api.nvim_buf_set_lines(0, bot, bot, false, { new_row })
      bot = bot + 1
    end
  elseif target_cell < 1 then
    target_row = row - 1
    if target_row < top then return true end
    target_cell = #pipes - 1
  end

  -- Skip separator row (|---|---|) automatically
  local dest_line = vim.api.nvim_buf_get_lines(0, target_row - 1, target_row, false)[1]
  if is_separator_row(split_cells(dest_line)) then
    target_row = target_row + dir
    if target_row < top or target_row > bot then return true end
    dest_line = vim.api.nvim_buf_get_lines(0, target_row - 1, target_row, false)[1]
  end

  local d_pipes = {}
  local d_idx = 1
  while true do
    local f = dest_line:find("|", d_idx, true)
    if not f then break end
    table.insert(d_pipes, f)
    d_idx = f + 1
  end

  if d_pipes[target_cell] then
    local dest_col = math.min(#dest_line, d_pipes[target_cell] + 1)
    vim.api.nvim_win_set_cursor(0, { target_row, dest_col })
  end
  return true
end

function M.handle_cr()
  local row = vim.api.nvim_win_get_cursor(0)[1]
  local line = vim.api.nvim_get_current_line()
  if not is_table_line(line) then return false end

  local _, bot = M.format_table_at(row)
  local aligned = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]
  local empty_row = aligned:gsub("[^|]", " ")
  vim.api.nvim_buf_set_lines(0, row, row, false, { empty_row })
  local first_pipe = empty_row:find("|", 1, true) or 1
  vim.api.nvim_win_set_cursor(0, { row + 1, first_pipe + 1 })
  return true
end

function M.setup(bufnr)
  vim.api.nvim_create_user_command("TermnoteFormatTable", function()
    M.format_table_at(vim.api.nvim_win_get_cursor(0)[1])
  end, { desc = "Align current Markdown table" })
end

return M
