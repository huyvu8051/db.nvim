local M = {}
local sqlite = require("db-browser.adapter.sqlite")
local postgres = require("db-browser.adapter.postgres")
local conn_mgr = require("db-browser.connection")

M.setup = function(base_path)
  local cache_dir = vim.fn.expand(base_path)
  
  vim.api.nvim_create_autocmd("BufReadCmd", {
    pattern = cache_dir .. "/**/*.db",
    callback = function(ev)
      local path = ev.file
      -- Simple path parsing
      local relative = path:sub(#cache_dir + 2)
      local parts = {}
      for part in relative:gmatch("[^/]+") do
        table.insert(parts, part)
      end
      
      local conn_name = parts[1]
      local table_name = parts[#parts]:gsub("%.db$", "")
      
      local conn = conn_mgr.get(conn_name)
      if not conn then 
        vim.notify("Connection not found: " .. (conn_name or "nil"), vim.log.levels.ERROR)
        return 
      end
      
      local adapter = conn.type == "postgres" and postgres or sqlite
      local source = conn.type == "postgres" and conn.url or conn.path
      
      -- Trigger data load
      adapter.get_rows(source, table_name, function(content, err)
        if err then
          vim.notify("DB Error: " .. err, vim.log.levels.ERROR)
          return
        end
        
        vim.schedule(function()
          local buf = ev.buf
          vim.api.nvim_buf_set_option(buf, "buftype", "nofile")
          vim.api.nvim_buf_set_option(buf, "filetype", "sql")
          vim.api.nvim_buf_set_name(buf, "DB: " .. conn_name .. " [" .. table_name .. "]")
          
          local lines = {}
          for line in content:gmatch("([^\n]*)\n?") do
            table.insert(lines, line)
          end
          
          -- Set lines
          vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
          
          -- Apply highlighting
          local ns = vim.api.nvim_create_namespace("db-browser")
          if #lines >= 2 then
            vim.api.nvim_buf_add_highlight(buf, ns, "Title", 0, 0, -1) -- Header line
            vim.api.nvim_buf_add_highlight(buf, ns, "Comment", 1, 0, -1) -- Separator line
          end
          
          vim.api.nvim_buf_set_option(buf, "modifiable", false)
          vim.api.nvim_buf_set_option(buf, "readonly", true)
        end)
      end)
    end
  })
end

return M
