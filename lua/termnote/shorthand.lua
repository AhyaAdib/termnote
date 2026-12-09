local M = {}

local rules = {
  { trigger = "-->", out = "⟶" },
  { trigger = "->",  out = "→" },
  { trigger = "==>", out = "⟹" },
  { trigger = "=>",  out = "⇒" },
  { trigger = "!=",  out = "≠" },
  { trigger = "<=",  out = "≤" },
  { trigger = ">=",  out = "≥" },
  { trigger = "~=",  out = "≈" },
  { trigger = "+-",  out = "±" },
}

local function inside_code_or_math(bufnr, row)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, row, false)
  local in_fence = false
  local in_math = false
  for _, l in ipairs(lines) do
    local t = vim.trim(l)
    if t:match("^```") then
      in_fence = not in_fence
    elseif not in_fence and t:sub(1, 2) == "$$" then
      if #t == 2 or t:sub(-2) ~= "$$" then
        in_math = not in_math
      end
    end
  end
  return in_fence or in_math
end

function M.setup(bufnr)
  local group = vim.api.nvim_create_augroup("TermnoteShorthand_" .. bufnr, { clear = true })
  vim.api.nvim_create_autocmd("TextChangedI", {
    group = group,
    buffer = bufnr,
    callback = function()
      local pos = vim.api.nvim_win_get_cursor(0)
      local row, col = pos[1], pos[2]
      local line = vim.api.nvim_get_current_line()

      -- Only expand right after typing a space
      if col == 0 or line:sub(col, col) ~= " " then return end
      if inside_code_or_math(bufnr, row) then return end

      -- Skip list pointer prefixes at the start of a line (e.g., "  -> item")
      local before_space = line:sub(1, col - 1)
      if before_space:match("^%s*[%-=]+>$") then return end

      for _, r in ipairs(rules) do
        local tlen = #r.trigger
        if #before_space >= tlen and before_space:sub(-tlen) == r.trigger then
          -- Ensure trigger is preceded by whitespace or start of line
          local prev_char = #before_space > tlen and before_space:sub(-tlen - 1, -tlen - 1) or " "
          if prev_char:match("%s") then
            local new_line = before_space:sub(1, -tlen - 1) .. r.out .. line:sub(col)
            local delta = #r.out - tlen
            vim.api.nvim_set_current_line(new_line)
            vim.api.nvim_win_set_cursor(0, { row, col + delta })
            return
          end
        end
      end
    end,
  })
end

return M
