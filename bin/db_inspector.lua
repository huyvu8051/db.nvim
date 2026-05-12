-- bin/db_inspector.lua
local M = {}

local function shell_exec(cmd)
  local handle = io.popen(cmd)
  local result = handle:read("*a")
  handle:close()
  return result
end

local function parse_psql_rows(raw)
  local rows = {}
  for line in raw:gmatch("[^\n]+") do
    local cols = {}
    for col in (line .. "|"):gmatch("(.-)|") do table.insert(cols, col) end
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
    for line in rows:gmatch("[^\n]+") do
      local cid, name, dtype, notnull, dflt, pk = line:match("([^,]+),([^,]+),([^,]+),([^,]+),([^,]+),([^,]+)")
      if name ~= "name" then
        table.insert(cols, { name = name, type = dtype, nullable = (notnull == "0"), pk = (pk == "1") })
      end
    end
    -- Get FKs
    local fk_raw = shell_exec("sqlite3 " .. conn.path .. " \"PRAGMA foreign_key_list(" .. t .. ");\"")
    for line in fk_raw:gmatch("[^\n]+") do
      local from_col = line:match("|([^|]+)|[^|]+|[^|]+$")
      if from_col then
        for _, c in ipairs(cols) do if c.name == from_col then c.fk = true end end
      end
    end
    table.insert(tables, { name = t, columns = cols })
  end
  return { schemas = { { name = "main", tables = tables } } }
end

M.inspect_postgres = function(conn)
  local cmd = string.format("psql \"%s\" -Atc \"SELECT table_schema, table_name FROM information_schema.tables WHERE table_schema NOT IN ('information_schema', 'pg_catalog') ORDER BY table_schema, table_name;\"", conn.url)
  local result = shell_exec(cmd)
  local schema_map = {}
  for line in result:gmatch("[^\n]+") do
    local s, t = line:match("([^|]+)|([^|]+)")
    if s and t then
      if not schema_map[s] then schema_map[s] = { name = s, tables = {} } end
      
      -- Query PKs
      local pk_query = string.format("SELECT kcu.column_name FROM information_schema.table_constraints tco JOIN information_schema.key_column_usage kcu ON kcu.constraint_name = tco.constraint_name AND kcu.table_schema = tco.table_schema AND kcu.table_name = tco.table_name WHERE tco.constraint_type = 'PRIMARY KEY' AND tco.table_schema = '%s' AND tco.table_name = '%s';", s, t)
      local pks_raw = shell_exec(string.format("psql \"%s\" -Atc \"%s\"", conn.url, pk_query))
      local pks = {}
      for p in pks_raw:gmatch("[^\n]+") do pks[p] = true end

      -- Query FKs
      local fk_query = string.format("SELECT kcu.column_name FROM information_schema.table_constraints tco JOIN information_schema.key_column_usage kcu ON kcu.constraint_name = tco.constraint_name AND kcu.table_schema = tco.table_schema AND kcu.table_name = tco.table_name WHERE tco.constraint_type = 'FOREIGN KEY' AND tco.table_schema = '%s' AND tco.table_name = '%s';", s, t)
      local fks_raw = shell_exec(string.format("psql \"%s\" -Atc \"%s\"", conn.url, fk_query))
      local fks = {}
      for f in fks_raw:gmatch("[^\n]+") do fks[f] = true end

      -- Query Columns
      local col_query = string.format("SELECT column_name, data_type, is_nullable FROM information_schema.columns WHERE table_schema = '%s' AND table_name = '%s' ORDER BY ordinal_position;", s, t)
      local col_raw = shell_exec(string.format("psql \"%s\" -Atc \"%s\"", conn.url, col_query))
      local cols = {}
      for _, r in ipairs(parse_psql_rows(col_raw)) do
        table.insert(cols, {
          name = r[1], type = r[2], nullable = (r[3] == "YES"),
          pk = pks[r[1]] or false, fk = fks[r[1]] or false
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
