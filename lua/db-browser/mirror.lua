local M = {}

M.base_path = vim.fn.stdpath("cache") .. "/db-browser"

M.setup = function(path)
  if path then
    M.base_path = vim.fn.expand(path)
  end
end

M.sync = function(conn_name, metadata)
  local conn_path = M.base_path .. "/" .. conn_name
  
  -- Clean up old metadata if needed or just update
  if vim.fn.isdirectory(conn_path) == 0 then
    vim.fn.mkdir(conn_path, "p")
  end
  
  for _, schema in ipairs(metadata.schemas or {}) do
    local schema_path = conn_path .. "/" .. schema.name
    if vim.fn.isdirectory(schema_path) == 0 then
      vim.fn.mkdir(schema_path, "p")
    end
    
    for _, table_name in ipairs(schema.tables or {}) do
      local table_path = schema_path .. "/" .. table_name .. ".db"
      -- Create a virtual file that acts as a placeholder
      local f = io.open(table_path, "w")
      if f then
        f:write("-- Table: " .. table_name .. "\n-- Connection: " .. conn_name .. "\n")
        f:close()
      end
    end
  end
  
  return conn_path
end

return M
