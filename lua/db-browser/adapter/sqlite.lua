local M = {}

M.get_metadata = function(db_path, callback)
  M.get_tables(db_path, function(tables, err)
    if err then
      callback(nil, err)
      return
    end
    callback({
      name = "sqlite_db",
      schemas = {
        { name = "main", tables = tables }
      }
    })
  end)
end

M.get_tables = function(db_path, callback)
  local handle = io.popen("sqlite3 " .. db_path .. " .tables")
  if not handle then
    callback(nil, "Failed to run sqlite3")
    return
  end
  local result = handle:read("*a")
  handle:close()

  local tables = {}
  for table_name in result:gmatch("%S+") do
    table.insert(tables, table_name)
  end
  callback(tables)
end

M.get_rows = function(db_path, table_name, callback)
  -- Use -header and -csv for better formatting
  local handle = io.popen("sqlite3 -header -table " .. db_path .. " \"SELECT * FROM " .. table_name .. " LIMIT 100;\"")
  if not handle then
    callback(nil, "Failed to run sqlite3")
    return
  end
  local result = handle:read("*a")
  handle:close()
  callback(result)
end

M.get_columns = function(db_path, table_name, callback)
  local handle = io.popen("sqlite3 -header -table " .. db_path .. " \"PRAGMA table_info(" .. table_name .. ");\"")
  if not handle then
    callback(nil, "Failed to run sqlite3")
    return
  end
  local result = handle:read("*a")
  handle:close()
  callback(result)
end

M.query = function(db_path, sql, callback)
  local handle = io.popen("sqlite3 -header -table " .. db_path .. " \"" .. sql .. "\"")
  if not handle then
    callback(nil, "Failed to run sqlite3")
    return
  end
  local result = handle:read("*a")
  handle:close()
  callback(result)
end

return M
