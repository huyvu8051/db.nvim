-- bin/generate_fs.lua
local function shell_exec(cmd)
  local handle = io.popen(cmd)
  local result = handle:read("*a")
  handle:close()
  return result
end

local function mkdir_p(path)
  os.execute("mkdir -p " .. path)
end

local function write_file(path, content)
  local f = io.open(path, "w")
  if f then f:write(content) f:close() end
end

local function generate()
  local config_file = "db_config.lua"
  local f = loadfile(config_file)
  if not f then return end
  local config = f()
  local target_base = config.target_path or "./db_explorer"

  for _, conn in ipairs(config.connections) do
    local schemas = {}
    if conn.type == "sqlite" then
      local result = shell_exec("sqlite3 " .. conn.path .. " .tables")
      local tables = {}
      for t in result:gmatch("%S+") do table.insert(tables, t) end
      table.insert(schemas, { name = "main", tables = tables })
    elseif conn.type == "postgres" then
      local cmd = string.format("psql \"%s\" -Atc \"SELECT table_schema, table_name FROM information_schema.tables WHERE table_schema NOT IN ('information_schema', 'pg_catalog') ORDER BY table_schema, table_name;\"", conn.url)
      local result = shell_exec(cmd)
      local schema_map = {}
      for line in result:gmatch("[^\n]+") do
        local s, t = line:match("([^|]+)|([^|]+)")
        if s and t then
          if not schema_map[s] then schema_map[s] = { name = s, tables = {} } table.insert(schemas, schema_map[s]) end
          table.insert(schema_map[s].tables, t)
        end
      end
    end

    for _, schema in ipairs(schemas) do
      local base = target_base .. "/" .. conn.name .. "/" .. schema.name
      mkdir_p(base .. "/tables")
      mkdir_p(base .. "/data")
      mkdir_p(base .. "/table_struct")

      for _, t in ipairs(schema.tables) do
        -- 1. View file (.db)
        write_file(base .. "/tables/" .. t .. ".db", "-- Table: " .. t .. "\n-- View grid here\n")
        
        -- 2. Data & Query config (.json)
        local initial_data = string.format([[
{
  "query": {
    "where": "",
    "orderby": ""
  },
  "data": []
}
]], t)
        write_file(base .. "/data/" .. t .. ".json", initial_data)
        
        -- 3. Structure placeholder
        write_file(base .. "/table_struct/" .. t .. ".json", '{"name": "' .. t .. '", "columns": []}')
        
        print("  + Generated " .. schema.name .. "/" .. t)
      end
    end
  end
end

generate()
