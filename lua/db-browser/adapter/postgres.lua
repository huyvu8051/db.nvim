local M = {}

M.get_metadata = function(conn_str, callback)
  local cmd = string.format("psql \"%s\" -Atc \"SELECT table_schema, table_name FROM information_schema.tables WHERE table_schema NOT IN ('information_schema', 'pg_catalog') ORDER BY table_schema, table_name;\"", conn_str)
  local handle = io.popen(cmd)
  if not handle then
    callback(nil, "Failed to run psql")
    return
  end
  local result = handle:read("*a")
  handle:close()

  local schemas = {}
  local schema_map = {}
  
  for line in result:gmatch("[^\n]+") do
    local s, t = line:match("([^|]+)|([^|]+)")
    if s and t then
      if not schema_map[s] then
        schema_map[s] = { name = s, tables = {} }
        table.insert(schemas, schema_map[s])
      end
      table.insert(schema_map[s].tables, t)
    end
  end
  
  callback({ name = "postgres_db", schemas = schemas })
end

M.get_rows = function(conn_str, table_name, callback)
  -- For postgres, we use the default psql table formatting
  local cmd = string.format("psql \"%s\" -c \"SELECT * FROM %s LIMIT 100;\"", conn_str, table_name)
  local handle = io.popen(cmd)
  if not handle then
    callback(nil, "Failed to run psql")
    return
  end
  local result = handle:read("*a")
  handle:close()
  callback(result)
end

M.query = function(conn_str, sql, callback)
  local cmd = string.format("psql \"%s\" -c \"%s\"", conn_str, sql)
  local handle = io.popen(cmd)
  if not handle then
    callback(nil, "Failed to run psql")
    return
  end
  local result = handle:read("*a")
  handle:close()
  callback(result)
end

return M
