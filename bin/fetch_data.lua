-- bin/fetch_data.lua
local query_engine = require("bin.query")

local function parse_query_json(content)
  local where = content:match('"where"%s*:%s*"(.-)"') or ""
  local orderby = content:match('"orderby"%s*:%s*"(.-)"') or ""
  return { where = where, orderby = orderby }
end

local function run_fetch()
  local config_file = "db_config.lua"
  local f = loadfile(config_file)
  if not f then return end
  local config = f()
  local target_base = config.target_path or "./target"

  for _, conn in ipairs(config.connections) do
    print("Fetching raw data for: " .. conn.name)
    
    local p = io.popen("find " .. target_base .. "/" .. conn.name .. " -path \"*/query/*.json\"")
    for q_path in p:lines() do
      local table_name = q_path:match(".*/(.*)%.json$")
      
      -- 1. Read query config
      local f_q = io.open(q_path, "r")
      local q_content = f_q:read("*a")
      f_q:close()
      local q_config = parse_query_json(q_content)
      
      -- 2. Fetch raw JSON from DB
      local raw_json = query_engine.fetch_raw_json(conn, table_name, q_config)
      
      -- 3. Save to data/*.json
      local d_path = q_path:gsub("/query/", "/data/")
      local f_d = io.open(d_path, "w")
      if f_d then
        f_d:write('{\n  "data": ' .. raw_json .. '\n}')
        f_d:close()
        print("  ✓ Saved raw data for " .. table_name)
      end
    end
    p:close()
  end
end

run_fetch()
