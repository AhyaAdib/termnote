# termnote

A lightweight, terminal-native Markdown enhancement plugin for Neovim designed for technical documentation (DSP, VLSI, engineering notes).

## Features
- **Tree Visualization (` ```tree `):** Zero-pollution virtual box-drawing overlays (`├─`, `└─`, `│`) for indented outlines.
- **ASCII Diagrams (` ```mermaid ` / ` ```dot `):** Automatic ASCII flowchart rendering via `graph-easy` with toggle-on-hover editing.
- **Multi-Line Unicode Math (` $$ ... $$ `):** Pure-Lua formatter for stacked fractions, summations, Greek symbols, and subscripts/superscripts.
- **Smart Hierarchical Lists:** Auto-incrementing numbers (`23.` → `24.`), alphabets (`a.` → `b.`), Roman numerals, checkboxes (`<leader>x`), and `<Tab>` / `<S-Tab>` hierarchy cycling (`1.` ↔ `a.` ↔ `i.` and `-` ↔ `->` ↔ `=>`).
- **Auto-Aligning Tables:** Instant pipe-column alignment and `<Tab>` / `<S-Tab>` cell navigation inside Markdown tables.
- **Context-Aware Shorthand:** Expands `->`, `=>`, `!=`, `<=`, `>=`, `~=` into Unicode symbols in prose while keeping pure ASCII inside fenced code and math blocks.
- **Wiki-Link Navigation & Folding:** Press `gf` or `<CR>` on `[[note_name]]` to jump to or create linked notes, plus `zc` / `zo` heading folding.

## Installation (`lazy.nvim`)
```lua
{
  "AhyaAdib/termnote",
  ft = { "markdown" },
  opts = {
    lists = { enabled = true },
    tables = { enabled = true },
    shorthand = { enabled = true },
    navigation = { enabled = true, folding = true },
  },
}
