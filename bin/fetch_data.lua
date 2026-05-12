-- bin/fetch_data.lua
local query_engine = require("bin.query")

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

local function run_fetch()
  local config_file = "db_config.lua"
  local f = loadfile(config_file)
  if not f then return end
  local config = f()

  -- Tìm tất cả các file .query.json trong target
  local p = io.popen("find " .. (config.target_path or "./target") .. " -name \"*.query.json\"")
  for q_path in p:lines() do
    local table_name = q_path:match(".*/(.*)%.query%.json$")
    local conn_name = q_path:match("target/([^/]+)")
    
    -- Tìm connection config tương ứng
    local conn
    for _, c in ipairs(config.connections) do
      if c.name == conn_name then conn = c break end
    end

    if conn then
      print("Fetching data for: " .. conn_name .. " -> " .. table_name)
      local content = read_file(q_path)
      local where = content:match('"where"%s*:%s*"(.-)"') or ""
      local orderby = content:match('"orderby"%s*:%s*"(.-)"') or ""
      
      local raw_json = query_engine.fetch_raw_json(conn, table_name, { where = where, orderby = orderby })
      
      -- Lưu vào file .data.json nằm cạnh file .query.json
      local d_path = q_path:gsub("%.query%.json$", ".data.json")
      write_file(d_path, '{\n  "data": ' .. raw_json .. '\n}')
    end
  end
  p:close()
end

run_fetch()
