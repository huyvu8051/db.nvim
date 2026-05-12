# db.nvim (Virtual FS Edition)

A Neovim Database Browser that mirrors your DB structure to the file system.

## Why Virtual FS?
- **Zero Memory Overhead**: Uses the file system as a cache for DB metadata.
- **Reuse Your Favorite Explorer**: Works with `netrw`, `neo-tree`, `oil.nvim`, etc.
- **Familiar Workflow**: Tables are files, Schemas are folders.

## Setup
```lua
require("db-browser").setup({
  connections = {
    { name = "MyProject", type = "sqlite", path = "path/to/db.sqlite" }
  }
})
```

## Usage
- `:DBBrowserOpen` - Opens the file explorer at the mirrored DB path.
- `:DBBrowserSync` - Force a refresh of the DB metadata.

When you open a `.db` file in the explorer, `db.nvim` intercepts the read and populates the buffer with a live preview of the table data.
