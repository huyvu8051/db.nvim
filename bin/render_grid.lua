-- bin/render_grid.lua
local formatter = require("bin.json_to_grid")

local function write_file(path, content)
  local f = io.open(path, "w")
  if f then f:write(content) f:close() end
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
    print("Rendering grid for: " .. table_name)
    
    local f_d = io.open(d_path, "r")
    local content = f_d:read("*a")
    f_d:close()
    
    local grid = formatter.format(content)
    
    local v_path = d_path:gsub("/data/", "/tables/"):gsub("%.json$", ".db")
    write_file(v_path, "-- Table: " .. table_name .. "\n-- Rendered from JSON cache\n\n" .. grid)
  end
  p:close()
end

run_render()
