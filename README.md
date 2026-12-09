# termnote.nvim

A lightweight, terminal-native Markdown enhancement plugin for Neovim designed for technical documentation (DSP, VLSI, engineering notes).

## Features
- **Tree Visualization (` ```tree `):** Zero-pollution virtual box-drawing overlays (`├─`, `└─`, `│`) for indented outlines.
- **ASCII Diagrams (` ```mermaid ` / ` ```dot `):** Automatic ASCII flowchart rendering via `graph-easy` with toggle-on-hover editing.
- **Multi-Line Unicode Math (` $$ ... $$ `):** Pure-Lua formatter for stacked fractions, summations, Greek symbols, and subscripts/superscripts.
- **Smart Hierarchical Lists:** Auto-incrementing numbers (`23.` → `24.`), alphabets (`a.` → `b.`), Roman numerals, and `<Tab>` / `<S-Tab>` hierarchy cycling (`1.` ↔ `a.` ↔ `i.` and `-` ↔ `->` ↔ `=>`).

## Installation (`lazy.nvim`)
```lua
{
  "AhyaAdib/termnote",
  ft = { "markdown" },
  opts = {
    lists = { enabled = true },
  },
}
