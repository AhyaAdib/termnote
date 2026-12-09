# termnote.nvim

A lightweight, zero-bloat, terminal-native Markdown enhancement plugin for Neovim. Built for fast engineering, DSP/VLSI, and study notes directly inside your terminal—no heavy external apps or required LSP servers.

---

## Features

- **Tree Outlines (` ```tree `)**  
  Renders clean box-drawing hierarchy guides (`├─`, `└─`, `│`) over indented lines using virtual text overlays.

- **ASCII Diagrams (` ```mermaid ` / ` ```dot `)**  
  Converts flowcharts and graphs into crisp ASCII art via `graph-easy` when your cursor is outside the block, revealing raw code the moment you edit it.

- **Multi-Line Unicode Math (` \[...\] `)**  
  Pure-Lua formatter for stacked fractions, summations, Greek letters, and subscripts/superscripts that works over plain SSH or tmux.

- **Smart Hierarchical Lists**
  - Auto-increments numbers (`23.` → `24.`), letters (`a.` → `b.`), Roman numerals (`i.` → `ii.`), bullets (`-`, `*`, `+`), pointers (`->`, `=>`), and checkboxes (`- [ ]`).
  - Cycles list depth & style on `<Tab>` / `<S-Tab>` (`1.` ↔ `a.` ↔ `i.` and `-` ↔ `->` ↔ `=>`).
  - Double-`<CR>` on an empty marker exits list mode cleanly.

- **Emmet-Style Connected Tables**
  - Type `Tab2x4` (or `tab3x5`) and press `<Tab>` or `<CR>` to generate a formatted table on the fly.
  - Type `---` in any cell of an empty row and press `<Tab>` / `<CR>` to auto-fill `|---|---|---|`.
  - Renders connected box-drawing borders (`┌───┬───┐`, `│   │   │`, `└───┴───┘`) when your cursor leaves the table, and snaps back to raw aligned pipes when you step inside.

- **Context-Aware Shorthand**  
  Expands `->`, `=>`, `!=`, `<=`, `>=`, `~=` into Unicode symbols in prose while keeping pure ASCII inside fenced code and math blocks.

- **Wiki-Links & Heading Folding**
  - Type `[[` in Insert mode for a live popup of `.md` files in your workspace.
  - Press `<CR>`, `gd`, or `gf` on `[[note_name]]` (or `[[note_name|Alias]]`) to jump to or auto-create that note.
  - Press `gr` to find all backlinks referencing a note.

---

## Requirements

- **Neovim >= 0.9**
- *(Optional)* **`graph-easy`** (`sudo apt install libgraph-easy-perl` or `cpanm Graph::Easy`) for ```` ```mermaid ```` / ```` ```dot ```` ASCII diagram rendering. Everything else runs in pure Lua.

---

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
```

---

## Quick Usage & Keymaps

| Context | Key / Trigger | Action |
| :--- | :--- | :--- |
| **Lists** *(Insert)* | `<CR>` | Continue & auto-increment list item (`23.` → `24.`, `a.` → `b.`) |
| **Lists** *(Insert)* | `<Tab>` / `<S-Tab>` | Indent / outdent and cycle marker style (`1.` ↔ `a.` ↔ `i.`) |
| **Checkboxes** *(Normal)* | `<leader>x` | Toggle `- [ ]` ↔ `- [x]` |
| **Tables** *(Insert)* | `Tab<C>x<R>` + `<Tab>` | Expand Emmet table (e.g., `Tab2x4` → 2 columns, 4 rows) |
| **Tables** *(Insert)* | `<Tab>` / `<S-Tab>` | Auto-align columns & jump to next / previous cell |
| **Tables** *(Insert)* | `<CR>` | Align table & insert a new row below |
| **Shorthand** *(Insert)* | `->`, `=>`, `!=`, `<=`, `>=` | Expand to Unicode in prose (ignored inside code/math blocks) |
| **Wiki-Links** *(Insert)* | `[[` | Open autocomplete popup of `.md` files in your project |
| **Wiki-Links** *(Normal)* | `<CR>` / `gd` / `gf` | Open or auto-create `[[target_note]]` |
| **Backlinks** *(Normal)* | `gr` | Open quickfix list of all notes linking to target/current note |
| **Headings** *(Normal)* | `zc` / `zo` / `za` | Fold / unfold Markdown heading sections |

---

## Project Layout

```text
termnote/
├── plugin/
│   └── termnote.lua        # Entry-point guard
└── lua/
    └── termnote/
        ├── init.lua        # Setup & unified keymap dispatcher
        ├── visuals.lua     # Tree, ASCII Mermaid, and Unicode math overlays
        ├── lists.lua       # Auto-numbering, Tab hierarchy cycling, checkboxes
        ├── tables.lua      # Emmet expansion, pipe alignment, box-drawing overlay
        ├── shorthand.lua   # Prose-only Unicode operator expansion
        └── navigation.lua  # [[wiki-link]] popup, jump/create, gr backlinks, folding
```

---

## Contributing

Contributions, bug reports, and ideas are very welcome! Please keep things simple, modular, and dependency-light:

1. **Fork & Clone the repository:**
   ```bash
   git clone https://github.com<your-username>/termnote.git
   cd termnote
   ```

2. **Test locally with `lazy.nvim`:**
   Point `dir` to your local clone:
   ```lua
   {
     dir = "~/path/to/termnote",
     ft = { "markdown" },
     opts = {},
   }
   ```

3. **Create a feature branch:**
   Run `git checkout -b feat/your-feature` and keep new features scoped to their submodule under `lua/termnote/`.

4. **Sanity-check syntax before opening a PR:**
   Run `nvim -l lua/termnote/init.lua` and verify `<CR>` / `<Tab>` behavior in a sample `.md` file without `E565` errors.

5. **Open a Pull Request:**
   Submit your PR with a short note on what you added or fixed.

---

## License

MIT
