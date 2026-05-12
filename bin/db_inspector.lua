-- bin/db_inspector.lua
local M = {}

local function shell_exec(cmd)
  local handle = io.popen(cmd)
  local result = handle:read("*a")
  handle:close()
  return result
end

-- Helper to parse pipe-separated values from psql
local function parse_psql_rows(raw)
  local rows = {}
  for line in raw:gmatch("[^\n]+") do
    local cols = {}
    for col in (line .. "|"):gmatch("(.-)|") do
      table.insert(cols, col)
    end
    table.insert(rows, cols)
  end
  return rows
end

M.inspect_sqlite = function(conn)
  local tables = {}
  local result = shell_exec("sqlite3 " .. conn.path .. " .tables")
  for t in result:gmatch("%S+") do
    local rows = shell_exec("sqlite3 -header -csv " .. conn.path .. " \"PRAGMA table_info(" .. t .. ");\"")
    local cols = {}
    -- Skip header and parse basic sqlite column info
    for line in rows:gmatch("[^\n]+") do
      local cid, name, dtype, notnull, dflt, pk = line:match("([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)")
      if name ~= "name" then -- skip header
        table.insert(cols, { name = name, type = dtype, nullable = (notnull == "0"), default = dflt, pk = (pk == "1") })
      end
    end
    table.insert(tables, { name = t, columns = cols })
  end
  return { schemas = { { name = "main", tables = tables } } }
end

M.inspect_postgres = function(conn)
  -- Lấy danh sách schema/table
  local cmd = string.format("psql \"%s\" -Atc \"SELECT table_schema, table_name FROM information_schema.tables WHERE table_schema NOT IN ('information_schema', 'pg_catalog') ORDER BY table_schema, table_name;\"", conn.url)
  local result = shell_exec(cmd)
  local schema_map = {}
  
  for line in result:gmatch("[^\n]+") do
    local s, t = line:match("([^|]+)|([^|]+)")
    if s and t then
      if not schema_map[s] then schema_map[s] = { name = s, tables = {} } end
      
      -- Truy vấn thông tin chi tiết các cột
      local col_query = string.format([[
        SELECT column_name, data_type, is_nullable, column_default, character_maximum_length 
        FROM information_schema.columns 
        WHERE table_schema = '%s' AND table_name = '%s'
        ORDER BY ordinal_position;
      ]], s, t)
      
      local col_raw = shell_exec(string.format("psql \"%s\" -Atc \"%s\"", conn.url, col_query))
      local col_rows = parse_psql_rows(col_raw)
      local cols = {}
      
      for _, r in ipairs(col_rows) do
        table.insert(cols, {
          name = r[1],
          type = r[2],
          nullable = (r[3] == "YES"),
          default = r[4] ~= "" and r[4] or nil,
          max_length = r[5] ~= "" and tonumber(r[5]) or nil
        })
      end
      
      table.insert(schema_map[s].tables, { name = t, columns = cols })
    end
  end
  
  local schemas = {}
  for _, s in pairs(schema_map) do table.insert(schemas, s) end
  return { schemas = schemas }
end

return M
