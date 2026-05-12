local M = {}

M.open_sidebar = function(tables, on_select)
  vim.cmd("vsplit")
  vim.cmd("vertical resize 30")
  local win = vim.api.nvim_get_current_win()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_win_set_buf(win, buf)
  vim.api.nvim_buf_set_name(buf, "DB Explorer")
  
  vim.api.nvim_buf_set_option(buf, "buftype", "nofile")
  vim.api.nvim_buf_set_option(buf, "swapfile", false)
  vim.api.nvim_buf_set_option(buf, "bufhidden", "wipe")
  vim.api.nvim_buf_set_option(buf, "filetype", "db-explorer")
  
  local lines = { " 󰆼 Database Explorer", " ───────────────────", "" }
  for _, t in ipairs(tables) do
    table.insert(lines, "  󰓫 " .. t)
  end
  
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(buf, "modifiable", false)

  -- Add keymap for selection
  vim.api.nvim_buf_set_keymap(buf, "n", "<CR>", "", {
    callback = function()
      local line = vim.api.nvim_get_current_line()
      local table_name = line:match("󰓫%s+(.+)")
      if table_name and on_select then
        on_select(table_name, "data")
      end
    end,
    noremap = true,
    silent = true,
  })

  vim.api.nvim_buf_set_keymap(buf, "n", "s", "", {
    callback = function()
      local line = vim.api.nvim_get_current_line()
      local table_name = line:match("󰓫%s+(.+)")
      if table_name and on_select then
        on_select(table_name, "schema")
      end
    end,
    noremap = true,
    silent = true,
  })
end

M.show_preview = function(table_name, content, filetype)
  -- Try to find a suitable window to the right, or create one
  vim.cmd("wincmd l")
  
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, "Preview: " .. table_name)
  vim.api.nvim_set_current_buf(buf)
  
  vim.api.nvim_buf_set_option(buf, "buftype", "nofile")
  vim.api.nvim_buf_set_option(buf, "filetype", filetype or "sql") 
  
  local lines = {}
  for line in content:gmatch("([^\n]*)\n?") do
    table.insert(lines, line)
  end
  
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(buf, "modifiable", false)
end

return M
