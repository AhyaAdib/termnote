local M = {}

local ns_table = vim.api.nvim_create_namespace("termnote_connected_tables")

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

-- Convert row to separator if any cell has "---" while all other cells are empty
local function normalize_dash_separator_row(row)
  local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]
  if not is_table_line(line) then return false end

  local cells = split_cells(line)
  local has_dash = false
  for _, c in ipairs(cells) do
    local t = vim.trim(c)
    if t:match("^:?%-+:?$") and #t >= 3 then
      has_dash = true
    elseif t ~= "" then
      return false
    end
  end

  if not has_dash then return false end

  local indent = line:match("^([ \t]*)") or ""
  local sep_cells = {}
  for _ = 1, #cells do
    table.insert(sep_cells, "---")
  end
  vim.api.nvim_buf_set_lines(0, row - 1, row, false, { indent .. "|" .. table.concat(sep_cells, "|") .. "|" })
  return true
end

-- Expand Emmet syntax like Tab2x4 or tab3x5 into a Markdown table (Cols x DataRows)
function M.try_expand_emmet()
  local line = vim.api.nvim_get_current_line()
  local indent, cols_s, rows_s = line:match("^([ \t]*)[Tt]ab[lL]?[eE]?(%d+)[xX](%d+)%s*$")
  if not cols_s then return false end

  local cols = math.max(1, math.min(20, tonumber(cols_s)))
  local data_rows = math.max(1, math.min(50, tonumber(rows_s)))
  local row = vim.api.nvim_win_get_cursor(0)[1]

  local empty_cells = {}
  local sep_cells = {}
  for _ = 1, cols do
    table.insert(empty_cells, "   ")
    table.insert(sep_cells, "---")
  end

  local header = indent .. "|" .. table.concat(empty_cells, "|") .. "|"
  local sep = indent .. "|" .. table.concat(sep_cells, "|") .. "|"
  local out = { header, sep }
  for _ = 1, data_rows do
    table.insert(out, header)
  end

  vim.schedule(function()
    vim.api.nvim_buf_set_lines(0, row - 1, row, false, out)
    local first_pipe = header:find("|", 1, true) or 1
    vim.api.nvim_win_set_cursor(0, { row, first_pipe + 1 })
    M.render_all(0)
  end)
  return true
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

-- Connected box-drawing overlay renderer when cursor is outside the table
local function build_border_line(indent, widths, left, mid, right)
  local segs = {}
  for _, w in ipairs(widths) do
    table.insert(segs, string.rep("─", w + 2))
  end
  return indent .. left .. table.concat(segs, mid) .. right
end

function M.render_all(bufnr)
  bufnr = bufnr or vim.api.nvim_get_current_buf()
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].filetype ~= "markdown" then
    return
  end

  vim.api.nvim_buf_clear_namespace(bufnr, ns_table, 0, -1)

  local total = vim.api.nvim_buf_line_count(bufnr)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, total, false)
  local cursor_row = (bufnr == vim.api.nvim_get_current_buf()) and vim.api.nvim_win_get_cursor(0)[1] or -1

  local i = 1
  local in_fence = false
  while i <= total do
    local trimmed = vim.trim(lines[i])
    if trimmed:match("^```") then
      in_fence = not in_fence
      i = i + 1
    elseif not in_fence and is_table_line(lines[i]) then
      local top = i
      while i <= total and is_table_line(lines[i]) do
        i = i + 1
      end
      local bot = i - 1

      -- Show raw editable pipes when cursor is inside this table
      if cursor_row < top or cursor_row > bot then
        local rows = {}
        local col_count = 0
        for r = top, bot do
          local cells = split_cells(lines[r])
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

        local indent = lines[top]:match("^([ \t]*)") or ""
        local top_border = build_border_line(indent, widths, "┌", "┬", "┐")
        local mid_border = build_border_line(indent, widths, "├", "┼", "┤")
        local bot_border = build_border_line(indent, widths, "└", "┴", "┘")

        -- Top cap above first row
        vim.api.nvim_buf_set_extmark(bufnr, ns_table, top - 1, 0, {
          virt_lines = { { { top_border, "Comment" } } },
          virt_lines_above = true,
        })

        for idx, cells in ipairs(rows) do
          local row_num = top + idx - 1
          local line_len = #lines[row_num]
          if is_separator_row(cells) then
            vim.api.nvim_buf_set_extmark(bufnr, ns_table, row_num - 1, 0, {
              virt_text = { { mid_border, "Comment" } },
              virt_text_pos = "overlay",
              hl_mode = "combine",
            })
          else
            local chunks = { { indent .. "│", "Comment" } }
            for c = 1, col_count do
              local txt = vim.trim(cells[c] or "")
              local pad = widths[c] - vim.fn.strdisplaywidth(txt)
              local hl = (idx == 1) and "Title" or "Normal"
              table.insert(chunks, { " " .. txt .. string.rep(" ", pad + 1), hl })
              table.insert(chunks, { "│", "Comment" })
            end
            -- Pad overlay to cover any trailing characters on unaligned raw lines
            local extra_pad = math.max(0, line_len - vim.fn.strdisplaywidth(top_border))
            if extra_pad > 0 then
              table.insert(chunks, { string.rep(" ", extra_pad), "Normal" })
            end
            vim.api.nvim_buf_set_extmark(bufnr, ns_table, row_num - 1, 0, {
              virt_text = chunks,
              virt_text_pos = "overlay",
              hl_mode = "combine",
            })
          end
        end

        -- Bottom cap below last row
        vim.api.nvim_buf_set_extmark(bufnr, ns_table, bot - 1, 0, {
          virt_lines = { { { bot_border, "Comment" } } },
          virt_lines_above = false,
        })
      end
    else
      i = i + 1
    end
  end
end

function M.handle_tab(dir)
  if dir > 0 and M.try_expand_emmet() then
    return true
  end

  local line = vim.api.nvim_get_current_line()
  if not is_table_line(line) then return false end

  vim.schedule(function()
    local pos = vim.api.nvim_win_get_cursor(0)
    local row, col = pos[1], pos[2]

    local converted_sep = normalize_dash_separator_row(row)
    local top, bot = M.format_table_at(row)
    local cur_line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]

    if converted_sep then
      local target_row = row + 1
      if target_row > bot then
        local new_row = cur_line:gsub("[^|]", " ")
        vim.api.nvim_buf_set_lines(0, bot, bot, false, { new_row })
      end
      local next_line = vim.api.nvim_buf_get_lines(0, target_row - 1, target_row, false)[1]
      local first_pipe = next_line:find("|", 1, true) or 1
      vim.api.nvim_win_set_cursor(0, { target_row, first_pipe + 1 })
      return
    end

    local pipes = {}
    local idx = 1
    while true do
      local found = cur_line:find("|", idx, true)
      if not found then break end
      table.insert(pipes, found)
      idx = found + 1
    end
    if #pipes < 2 then return end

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
      if target_row < top then return end
      target_cell = #pipes - 1
    end

    local dest_line = vim.api.nvim_buf_get_lines(0, target_row - 1, target_row, false)[1]
    if is_separator_row(split_cells(dest_line)) then
      target_row = target_row + dir
      if target_row < top or target_row > bot then return end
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
  end)
  return true
end

function M.handle_cr()
  if M.try_expand_emmet() then
    return true
  end

  local line = vim.api.nvim_get_current_line()
  if not is_table_line(line) then return false end

  vim.schedule(function()
    local row = vim.api.nvim_win_get_cursor(0)[1]
    normalize_dash_separator_row(row)
    M.format_table_at(row)
    local aligned = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1]
    local empty_row = aligned:gsub("[^|]", " ")
    vim.api.nvim_buf_set_lines(0, row, row, false, { empty_row })
    local first_pipe = empty_row:find("|", 1, true) or 1
    vim.api.nvim_win_set_cursor(0, { row + 1, first_pipe + 1 })
  end)
  return true
end

function M.setup(bufnr)
  vim.api.nvim_create_user_command("TermnoteFormatTable", function()
    M.format_table_at(vim.api.nvim_win_get_cursor(0)[1])
    M.render_all(bufnr)
  end, { desc = "Align current Markdown table" })

  local group = vim.api.nvim_create_augroup("TermnoteTableRender_" .. bufnr, { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "CursorMoved", "CursorMovedI", "TextChanged", "TextChangedI" }, {
    group = group,
    buffer = bufnr,
    callback = function()
      M.render_all(bufnr)
    end,
  })

  M.render_all(bufnr)
end

return M
