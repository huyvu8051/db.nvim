local M = {}
local conn_mgr = require("db-browser.connection")
local mirror = require("db-browser.mirror")
local handler = require("db-browser.handler")
local sqlite = require("db-browser.adapter.sqlite")
local postgres = require("db-browser.adapter.postgres")

M.setup = function(opts)
  opts = opts or {}
  if opts.connections then
    conn_mgr.load(opts.connections)
  end
  if opts.target_path then
    mirror.setup(opts.target_path)
  end
  handler.setup(mirror.base_path)
end

M.sync_all = function()
  for _, conn in ipairs(conn_mgr.connections) do
    M.sync_connection(conn.name)
  end
end

M.sync_connection = function(name)
  local conn = conn_mgr.get(name)
  if not conn then return end
  
  local adapter = conn.type == "postgres" and postgres or sqlite
  local source = conn.type == "postgres" and conn.url or conn.path
  
  adapter.get_metadata(source, function(metadata, err)
    if err then
      vim.notify("Sync Error: " .. err, vim.log.levels.ERROR)
      return
    end
    
    local path = mirror.sync(name, metadata)
    vim.notify("DB Browser: Synced " .. name .. " to " .. path)
  end)
end

M.open_explorer = function(name)
  local conn = conn_mgr.get(name or "Default")
  if not conn then return end
  
  local path = mirror.base_path .. "/" .. conn.name
  if vim.fn.isdirectory(path) == 0 then
    M.sync_connection(conn.name)
  end
  
  -- Open using the default explorer
  vim.cmd("edit " .. path)
end

M.run_query = function(sql)
  -- Uses the first connection for now, can be improved to track active context
  local conn = conn_mgr.connections[1] 
  if not conn then return end
  
  local adapter = conn.type == "postgres" and postgres or sqlite
  local source = conn.type == "postgres" and conn.url or conn.path
  
  adapter.query(source, sql, function(content, err)
    if err then
      vim.notify("DB Browser: " .. err, vim.log.levels.ERROR)
      return
    end
    vim.schedule(function()
      local ui = require("db-browser.ui")
      ui.show_preview("Query Result", content)
    end)
  end)
end

M.run_file = function()
  local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
  local sql = table.concat(lines, " ")
  if sql == "" then
    vim.notify("DB Browser: Buffer is empty", vim.log.levels.WARN)
    return
  end
  M.run_query(sql)
end

return M
