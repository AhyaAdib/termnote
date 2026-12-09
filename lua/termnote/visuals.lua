local ns_tree = vim.api.nvim_create_namespace("md_tree_blocks")
local ns_diag = vim.api.nvim_create_namespace("md_diagram_blocks")
local ns_math = vim.api.nvim_create_namespace("md_math_blocks")

local diag_cache = {}
local buf_state = {}

-- 1. Tree block helper
local function get_indent_level(line, sw)
  local indent_str = line:match("^([ \t]*)") or ""
  local width = 0
  for i = 1, #indent_str do
    width = width + (indent_str:sub(i, i) == "\t" and sw or 1)
  end
  return math.floor(width / sw)
end

local function render_tree_slice(bufnr, start_line, end_line, sw)
  local lines = vim.api.nvim_buf_get_lines(bufnr, start_line, end_line + 1, false)
  local levels = {}
  for i, line in ipairs(lines) do
    levels[i] = line:match("^%s*$") and -1 or get_indent_level(line, sw)
  end
  local unit_pad = string.rep(" ", math.max(0, sw - 2))
  for i, lvl in ipairs(levels) do
    if lvl > 0 then
      local virt = ""
      for d = 1, lvl do
        local has_next = false
        for j = i + 1, #levels do
          if levels[j] ~= -1 then
            if levels[j] < d then break
            elseif levels[j] == d then has_next = true; break end
          end
        end
        if d == lvl then
          virt = virt .. (has_next and "├─" or "└─") .. unit_pad
        else
          virt = virt .. (has_next and "│ " or "  ") .. unit_pad
        end
      end
      vim.api.nvim_buf_set_extmark(bufnr, ns_tree, start_line + i - 1, 0, {
        virt_text = { { virt, "Comment" } },
        virt_text_pos = "overlay",
        hl_mode = "combine",
      })
    end
  end
end

-- 2. Mermaid -> ASCII graph-easy converter
local function parse_mermaid_node(raw, node_defs)
  raw = vim.trim(raw)
  local id, label
  id, label = raw:match("^([%w_]+)%[/(.+)/%]$")
  if id then
    node_defs[id] = "/ " .. label
    return "[" .. node_defs[id] .. "]"
  end
  id, label = raw:match("^([%w_]+)%{(.-)%}$")
  if id then
    node_defs[id] = "<> " .. label
    return "[" .. node_defs[id] .. "]"
  end
  id, label = raw:match("^([%w_]+)%(%[(.-)%]%)$")
  if not id then id, label = raw:match("^([%w_]+)%((.-)%)$") end
  if not id then id, label = raw:match("^([%w_]+)%[(.-)%]$") end
  if id then
    node_defs[id] = label
    return "[" .. label .. "]"
  end
  if node_defs[raw] then
    return "[" .. node_defs[raw] .. "]"
  end
  return "[" .. raw .. "]"
end

local function to_graph_easy_input(lang, raw_lines)
  if lang == "dot" or lang == "graphviz" then
    return table.concat(raw_lines, "\n")
  end
  local out, node_defs = {}, {}
  for _, l in ipairs(raw_lines) do
    local dir = l:match("^%s*flowchart%s+(%a+)") or l:match("^%s*graph%s+(%a+)")
    if dir then
      table.insert(out, (dir == "LR" or dir == "RL") and "graph { flow: east; }" or "graph { flow: south; }")
    elseif not l:match("^%s*$") then
      local line = l:gsub("⟶", "-->"):gsub("→", "-->")
      local edge_label = line:match("%-%-%>|(.-)|") or line:match("%-%->%s*|([^|]+)|")
      if edge_label then
        line = line:gsub("%-%->%s*|[^|]+|", "-->")
      end
      local parts = vim.split(line, "-->", { plain = true })
      if #parts >= 2 then
        local mapped = {}
        for _, p in ipairs(parts) do
          table.insert(mapped, parse_mermaid_node(p, node_defs))
        end
        if edge_label and #mapped == 2 then
          table.insert(out, mapped[1] .. " -- " .. edge_label .. " --> " .. mapped[2])
        else
          table.insert(out, table.concat(mapped, " -> "))
        end
      end
    end
  end
  return table.concat(out, "\n")
end

-- 3. Pure-Lua Multi-Line & Multi-Equation Unicode Math Formatter
local subs = {
  ["0"]="₀",["1"]="₁",["2"]="₂",["3"]="₃",["4"]="₄",["5"]="₅",["6"]="₆",["7"]="₇",["8"]="₈",["9"]="₉",
  ["+"]="₊",["-"]="₋",["="]="₌",["("]="₍",[")"]="₎",
  ["a"]="ₐ",["e"]="ₑ",["h"]="ₕ",["i"]="ᵢ",["j"]="ⱼ",["k"]="ₖ",["l"]="ₗ",["m"]="ₘ",["n"]="ₙ",
  ["o"]="ₒ",["p"]="ₚ",["r"]="ᵣ",["s"]="ₛ",["t"]="ₜ",["u"]="ᵤ",["v"]="ᵥ",["x"]="ₓ",
  ["c"]="꜀",["q"]="ᵩ",["d"]="d",["B"]="b",["L"]="ₗ",["R"]="ᵣ",["C"]="꜀"
}
local sups = {
  ["0"]="⁰",["1"]="¹",["2"]="²",["3"]="³",["4"]="⁴",["5"]="⁵",["6"]="⁶",["7"]="⁷",["8"]="⁸",["9"]="⁹",
  ["+"]="⁺",["-"]="⁻",["="]="⁼",["("]="⁽",[")"]="⁾",
  ["a"]="ᵃ",["b"]="ᵇ",["c"]="ᶜ",["d"]="ᵈ",["e"]="ᵉ",["f"]="ᶠ",["g"]="ᵍ",["h"]="ʰ",["i"]="ⁱ",
  ["j"]="ʲ",["k"]="ᵏ",["l"]="ˡ",["m"]="ᵐ",["n"]="ⁿ",["o"]="ᵒ",["p"]="ᵖ",["r"]="ʳ",["s"]="ˢ",
  ["t"]="ᵗ",["u"]="ᵘ",["v"]="ᵛ",["w"]="ʷ",["x"]="ˣ",["y"]="ʸ",["z"]="ᶻ",
  ["A"]="ᴬ",["B"]="ᴮ",["D"]="ᴰ",["E"]="ᴱ",["G"]="ᴳ",["H"]="ᴴ",["I"]="ᴵ",["J"]="ᴶ",["K"]="ᴷ",
  ["L"]="ᴸ",["M"]="ᴹ",["N"]="ᴺ",["O"]="ᴼ",["P"]="ᴾ",["R"]="ᴿ",["T"]="ᵀ",["U"]="ᵁ",["V"]="ⱽ",["W"]="ᵂ",
  ["ω"]="ᵚ",["π"]="ᵖ",["θ"]="ᶿ",["φ"]="ᵠ",[" "]=""
}

local function map_chars(str, tbl)
  return (str:gsub(".", function(c) return tbl[c] or c end))
end

local function clean_math_inline(s)
  s = s:gsub("\\text%{(.-)%}", "%1")
  s = s:gsub("\\mathrm%{(.-)%}", "%1")
  s = s:gsub("\\mathbf%{(.-)%}", "%1")
  s = s:gsub("\\hat%{(.-)%}", "%1̂")
  s = s:gsub("\\bar%{(.-)%}", "%1̄")
  s = s:gsub("\\tilde%{(.-)%}", "%1̃")
  s = s:gsub("\\sqrt%{(.-)%}", "√(%1)")
  s = s:gsub("\\sum", "∑"):gsub("\\int", "∫"):gsub("\\prod", "∏")
  s = s:gsub("\\approx", "≈"):gsub("\\neq", "≠"):gsub("\\leq", "≤"):gsub("\\geq", "≥"):gsub("\\equiv", "≡")
  s = s:gsub("\\alpha", "α"):gsub("\\beta", "β"):gsub("\\gamma", "γ"):gsub("\\delta", "δ"):gsub("\\Delta", "Δ")
  s = s:gsub("\\theta", "θ"):gsub("\\lambda", "λ"):gsub("\\mu", "μ"):gsub("\\sigma", "σ"):gsub("\\tau", "τ")
  s = s:gsub("\\pi", "π"):gsub("\\omega", "ω"):gsub("\\Omega", "Ω"):gsub("\\phi", "φ"):gsub("\\infty", "∞")
  s = s:gsub("\\qquad", "    "):gsub("\\quad", "  "):gsub("\\cdot", "·"):gsub("\\times", "×"):gsub("\\pm", "±"):gsub("\\nabla", "∇"):gsub("\\partial", "∂")
  s = s:gsub("\\forall", "∀"):gsub("\\in", "∈"):gsub("\\to", "→"):gsub("\\Rightarrow", "⇒")
  s = s:gsub("\\left%(", "("):gsub("\\right%)", ")"):gsub("\\left%[", "["):gsub("\\right%]", "]")
  s = s:gsub("\\left|", "|"):gsub("\\right|", "|")
  s = s:gsub("\\log", "log"):gsub("\\ln", "ln"):gsub("\\sin", "sin"):gsub("\\cos", "cos"):gsub("\\tan", "tan"):gsub("\\exp", "exp")
  s = s:gsub("_%{(.-)%}", function(m)
    if #m <= 2 or m:match("^[0-9%+%-=]+$") then return map_chars(m, subs) end
    return "_" .. m
  end)
  s = s:gsub("%^%{(.-)%}", function(m) return map_chars(m, sups) end)
  s = s:gsub("_([%w])", function(m) return map_chars(m, subs) end)
  s = s:gsub("%^([%w])", function(m) return map_chars(m, sups) end)
  s = s:gsub("\\\\", "")
  return vim.trim(s:gsub("%s+", " "))
end

local function format_single_equation(tex)
  local s_idx = tex:find("\\frac{", 1, true)
  if not s_idx then
    return { clean_math_inline(tex) }
  end

  local function read_brace(pos)
    local depth = 0
    for i = pos, #tex do
      local ch = tex:sub(i, i)
      if ch == "{" then depth = depth + 1
      elseif ch == "}" then
        depth = depth - 1
        if depth == 0 then return tex:sub(pos + 1, i - 1), i + 1 end
      end
    end
    return nil, pos
  end

  local num, next_pos = read_brace(s_idx + 5)
  if not num or tex:sub(next_pos, next_pos) ~= "{" then
    return { clean_math_inline(tex) }
  end
  local den, end_pos = read_brace(next_pos)
  if not den then
    return { clean_math_inline(tex) }
  end

  local pre_c = clean_math_inline(tex:sub(1, s_idx - 1))
  if pre_c ~= "" then pre_c = pre_c .. " " end
  local num_c = clean_math_inline(num)
  local den_c = clean_math_inline(den)
  local post_c = clean_math_inline(tex:sub(end_pos))
  if post_c ~= "" then post_c = " " .. post_c end

  local w = math.max(vim.fn.strdisplaywidth(num_c), vim.fn.strdisplaywidth(den_c))
  local pad_l = string.rep(" ", vim.fn.strdisplaywidth(pre_c))

  local function center_str(str, width)
    local sw = vim.fn.strdisplaywidth(str)
    local left = math.floor((width - sw) / 2)
    return string.rep(" ", left) .. str .. string.rep(" ", width - sw - left)
  end

  -- Convert any additional \frac inside post_c recursively
  if post_c:find("\\frac{", 1, true) then
    local sub_eq = format_single_equation(tex:sub(end_pos))
    if #sub_eq == 1 then
      post_c = " " .. sub_eq[1]
    end
  end
  if vim.fn.strdisplaywidth(num_c) <= 3 and vim.fn.strdisplaywidth(den_c) <= 3 then
    if post_c:find("\\frac{", 1, true) then
      return format_single_equation(tex:sub(1, s_idx - 1) .. num_c .. " ⁄ " .. den_c .. tex:sub(end_pos))
    end
    return { pre_c .. num_c .. " ⁄ " .. den_c .. post_c }
  end
  local bar = string.rep("─", w)
  return {
    pad_l .. center_str(num_c, w),
    pre_c .. bar .. post_c,
    pad_l .. center_str(den_c, w),
  }
end

local function format_math_block(lines_list)
  local out = {}
  for _, raw_line in ipairs(lines_list) do
    local cleaned = vim.trim(raw_line:gsub("[$][$]", ""))
    if cleaned ~= "" and cleaned ~= "\\begin{aligned}" and cleaned ~= "\\end{aligned}" then
      local eq_lines = format_single_equation(cleaned)
      for _, el in ipairs(eq_lines) do
        table.insert(out, el)
      end
    end
  end
  return out
end

-- 4. State tracking & O(1) cursor toggle
local function find_active_block(blocks, cursor_row)
  for idx, b in ipairs(blocks) do
    if cursor_row >= b.start_row and cursor_row <= b.end_row then
      return idx
    end
  end
  return nil
end

local function redraw_blocks(bufnr)
  local state = buf_state[bufnr]
  if not state then return end

  vim.api.nvim_buf_clear_namespace(bufnr, ns_diag, 0, -1)
  vim.api.nvim_buf_clear_namespace(bufnr, ns_math, 0, -1)

  for idx, b in ipairs(state.blocks) do
    if idx ~= state.active_idx and b.rendered and #b.rendered > 0 then
      local virt_lines = {}
      for _, rline in ipairs(b.rendered) do
        if rline:match("%S") then
          table.insert(virt_lines, { { "  " .. rline, b.hl } })
        end
      end
      if #virt_lines > 0 then
        vim.api.nvim_buf_set_extmark(bufnr, b.ns, b.start_row, 0, {
          virt_lines = virt_lines,
          virt_lines_above = false,
        })
      end
    end
  end
end

local function rebuild_buffer(bufnr)
  if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].filetype ~= "markdown" then
    return
  end

  vim.api.nvim_buf_clear_namespace(bufnr, ns_tree, 0, -1)

  local total = vim.api.nvim_buf_line_count(bufnr)
  local lines = vim.api.nvim_buf_get_lines(bufnr, 0, total, false)
  local sw = vim.bo[bufnr].shiftwidth
  if sw == 0 then sw = vim.bo[bufnr].tabstop end
  if sw == 0 then sw = 2 end

  local blocks = {}
  local block_start, block_lang = nil, nil

  for i, line in ipairs(lines) do
    local row = i - 1
    local trimmed = vim.trim(line)
    if not block_start then
      local lang = trimmed:match("^```%s*([%w_-]+)$")
      if lang == "tree" or lang == "mermaid" or lang == "dot" or lang == "graphviz" then
        block_start = row
        block_lang = lang
      elseif trimmed:sub(1, 2) == "$$" then
        block_start = row
        block_lang = "math"
      end
    else
      local is_close = (block_lang == "math" and trimmed:sub(-2) == "$$")
        or (block_lang ~= "math" and trimmed == "```")

      if is_close then
        local block_end = row
        if block_lang == "tree" then
          if block_end - 1 >= block_start + 1 then
            render_tree_slice(bufnr, block_start + 1, block_end - 1, sw)
          end
        else
          -- Include block_end when math closing $$ is attached to the last equation line
          local end_slice = (block_lang == "math" and trimmed ~= "$$") and (block_end + 1) or block_end
          local content = vim.api.nvim_buf_get_lines(bufnr, block_start + 1, end_slice, false)
          local raw_text = table.concat(content, "\n")
          local key = block_lang .. ":" .. raw_text

          if not diag_cache[key] then
            if block_lang == "math" then
              diag_cache[key] = format_math_block(content)
            else
              local ge_input = to_graph_easy_input(block_lang, content)
              local res = vim.fn.systemlist("graph-easy --as=ascii", ge_input)
              if vim.v.shell_error == 0 and #res > 0 then
                diag_cache[key] = res
              end
            end
          end

          table.insert(blocks, {
            start_row = block_start,
            end_row = block_end,
            rendered = diag_cache[key],
            ns = (block_lang == "math") and ns_math or ns_diag,
            hl = (block_lang == "math") and "String" or "Special",
          })
        end
        block_start, block_lang = nil, nil
      end
    end
  end

  if block_start and block_lang == "tree" and total - 1 >= block_start + 1 then
    render_tree_slice(bufnr, block_start + 1, total - 1, sw)
  end

  local cursor_row = vim.api.nvim_win_get_cursor(0)[1] - 1
  buf_state[bufnr] = {
    blocks = blocks,
    active_idx = find_active_block(blocks, cursor_row),
  }
  redraw_blocks(bufnr)
end

local debounce_timer = nil
local function schedule_rebuild(bufnr)
  if debounce_timer then
    debounce_timer:stop()
  else
    debounce_timer = vim.uv.new_timer()
  end
  debounce_timer:start(120, 0, vim.schedule_wrap(function()
    rebuild_buffer(bufnr)
  end))
end

local group = vim.api.nvim_create_augroup("MarkdownVisualBlocks", { clear = true })

vim.api.nvim_create_autocmd({ "FileType", "BufEnter" }, {
  group = group,
  callback = function(ev)
    if vim.api.nvim_buf_is_valid(ev.buf) and vim.bo[ev.buf].filetype == "markdown" then
      rebuild_buffer(ev.buf)
    end
  end,
})

vim.api.nvim_create_autocmd({ "TextChanged", "TextChangedI" }, {
  group = group,
  callback = function(ev)
    if vim.api.nvim_buf_is_valid(ev.buf) and vim.bo[ev.buf].filetype == "markdown" then
      schedule_rebuild(ev.buf)
    end
  end,
})

vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
  group = group,
  callback = function(ev)
    local state = buf_state[ev.buf]
    if not state then return end
    local cursor_row = vim.api.nvim_win_get_cursor(0)[1] - 1
    local new_idx = find_active_block(state.blocks, cursor_row)
    if new_idx ~= state.active_idx then
      state.active_idx = new_idx
      redraw_blocks(ev.buf)
    end
  end,
})

return {}
