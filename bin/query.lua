-- bin/query.lua
local M = {}

local function shell_exec(cmd)
  local handle = io.popen(cmd)
  local result = handle:read("*a")
  handle:close()
  return result
end

M.fetch_data = function(conn, table_name, query_config)
  local where = (query_config.where and query_config.where ~= "") and (" WHERE " .. query_config.where) or ""
  local orderby = (query_config.orderby and query_config.orderby ~= "") and (" ORDER BY " .. query_config.orderby) or ""
  
  local sql = string.format("SELECT * FROM %s%s%s LIMIT 100;", table_name, where, orderby)
  
  if conn.type == "sqlite" then
    return shell_exec(string.format("sqlite3 -header -table %s %q", conn.path, sql))
  elseif conn.type == "postgres" then
    return shell_exec(string.format("psql %q -c %q", conn.url, sql))
  end
  return "Unsupported DB type"
end

M.fetch_raw_json = function(conn, table_name, query_config)
  local where = (query_config.where and query_config.where ~= "") and (" WHERE " .. query_config.where) or ""
  local orderby = (query_config.orderby and query_config.orderby ~= "") and (" ORDER BY " .. query_config.orderby) or ""
  
  if conn.type == "sqlite" then
    local sql = string.format("SELECT * FROM %s%s%s LIMIT 100;", table_name, where, orderby)
    return shell_exec(string.format("sqlite3 -json %s %q", conn.path, sql))
  elseif conn.type == "postgres" then
    -- Postgres JSON aggregation
    local sql = string.format("SELECT coalesce(json_agg(t), '[]') FROM (SELECT * FROM %s%s%s LIMIT 100) t;", table_name, where, orderby)
    return shell_exec(string.format("psql %q -Atc %q", conn.url, sql))
  end
  return "[]"
end

return M
