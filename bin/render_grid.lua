-- bin/render_grid.lua
local formatter = require("bin.json_to_grid")

local function read_file(path)
  local f = io.open(path, "r")
  if not f then return nil end
  local content = f:read("*a")
  f:close()
  return content
end

local function write_file(path, content)
  local f = io.open(path, "w")
  if f then f:write(content) f:close() end
end

-- Simple JSON parser for objects/arrays
local function parse_simple_json(content)
  if not content then return {} end
  -- This is a very basic parser for our specific structure
  local obj = {}
  
  -- Parse query config
  local where = content:match('"where"%s*:%s*"(.-)"')
  local orderby = content:match('"orderby"%s*:%s*"(.-)"')
  if where or orderby then return { where = where or "", orderby = orderby or "" } end

  -- Parse table_struct columns
  local columns = {}
  for col_block in content:gmatch("{[^{}]+}") do
    local name = col_block:match('"name"%s*:%s*"(.-)"')
    local pk = col_block:match('"pk"%s*:%s*true') ~= nil
    local fk = col_block:match('"fk"%s*:%s*true') ~= nil
    if name then table.insert(columns, { name = name, pk = pk, fk = fk }) end
  end
  return { columns = columns }
end

local function run_render()
  local config_file = "db_config.lua"
  local f = loadfile(config_file)
  if not f then return end
  local config = f()
  local target_base = config.target_path or "./target"

  local p = io.popen("find " .. target_base .. " -path \"*/data/*.json\"")
  for d_path in p:lines() do
    local table_name = d_path:match(".*/(.*)%.json$")
    print("Rendering table: " .. table_name)
    
    local raw_data_json = read_file(d_path)
    local query_json = read_file(d_path:gsub("/data/", "/query/"))
    local struct_json = read_file(d_path:gsub("/data/", "/table_struct/"))
    
    local query_config = parse_simple_json(query_json)
    local table_struct = parse_simple_json(struct_json)
    
    local grid = formatter.format(raw_data_json, table_struct, query_config)
    
    local v_path = d_path:gsub("/data/", "/tables/"):gsub("%.json$", ".md")
    write_file(v_path, "# Table: " .. table_name .. "\n\n" .. grid)
  end
  p:close()
end

run_render()
