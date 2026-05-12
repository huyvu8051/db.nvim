# 🗄️ db.nvim (Virtual FS Edition)

> **The Database Browser that feels like a File System.**

`db.nvim` is a high-performance Neovim plugin that mirrors your live database structure directly into your local file system. It allows you to explore tables as files and schemas as folders using your favorite Neovim file explorers (like `neo-tree.nvim`, `oil.nvim`, or `telescope.nvim`).

---

## ✨ Key Features

- 🚀 **Virtual File System**: Mirrors DB metadata to local files for near-instant navigation.
- 📉 **Zero Memory Overhead**: Leverages the OS file system as a high-speed cache.
- 🛠️ **Native Explorer Integration**: Works out-of-the-box with `netrw`, `oil.nvim`, `nvim-tree`, etc.
- 🔍 **Live Previews**: Opening a table file (`.db`) triggers a live JSON-aggregated fetch from Postgres.
- ⚡ **Painless Workflow**: Schemas are directories, Tables are files. Simple.

## 📦 Installation

Using [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "huyvu8051/db.nvim",
  dependencies = { "nvim-lua/plenary.nvim" },
  config = function()
    require("db-browser").setup({
      -- Your configuration here
    })
  end
}
```

## ⚙️ Configuration

Create a `db_config.lua` in your project root (refer to `db_config.example.lua`):

```lua
return {
  conn_cmd = "psql 'postgresql://user:password@localhost:5432/dbname'",
  target_path = "./target",
  project_name = "My_Database",
  schemas = { "public", "auth" }
}
```

## 🚀 Usage

| Command | Description |
| --- | --- |
| `:DBBrowserOpen` | Open the file explorer at the mirrored DB path. |
| `:DBBrowserSync` | Force a refresh of the database metadata. |

## 🛠️ Requirements

- `psql` (PostgreSQL client)
- `neovim` 0.8+
- `plenary.nvim`

---

## 📄 License

MIT © [Huy Vu](https://github.com/huyvu8051)
