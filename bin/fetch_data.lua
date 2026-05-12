-- bin/fetch_data.lua
-- Script này lấy dữ liệu THẬT từ Postgres bằng psql

local table_name_arg = arg[1]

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

local function log_debug(log_file, msg)
  local f = io.open(log_file, "a")
  if f then
    f:write(string.format("[%s] %s\n", os.date("%Y-%m-%d %H:%M:%S"), msg))
    f:close()
  end
end

local function run_fetch()
  local f_config = loadfile("db_config.lua")
  if not f_config then return end
  local config = f_config()
  local target_base = config.target_path or "./target"

  local p = io.popen("find " .. target_base .. " -name \"*.struct.json\"")
  for s_path in p:lines() do
    local t_name = s_path:match(".*/(.*)%.struct%.json$")
    local schema_name = s_path:match(".*/(.*)/.*%.struct%.json$")
    
    if not table_name_arg or table_name_arg == t_name then
      local base_path = s_path:gsub("%.struct%.json$", "")
      local table_log = base_path .. ".log" -- Ví dụ: target/Postgres_Main/public/users.log
      
      local query_content = read_file(base_path .. ".query.json") or "{}"
      local where_sql = read_file(base_path .. ".query.where.sql") or ""
      
      local limit = tonumber(query_content:match('"limit"%s*:%s*(%d+)') or "100")
      local offset = tonumber(query_content:match('"offset"%s*:%s*(%d+)') or "0")
      local orderby = query_content:match('"orderby"%s*:%s*"(.-)"') or ""

      local where_clause = ""
      if where_sql ~= "" then
        local clean_where = where_sql:gsub("%-%-.-[\r\n]+", " "):gsub("[\r\n]+", " "):gsub("^%s*", ""):gsub("%s*$", "")
        if clean_where ~= "" then where_clause = "WHERE " .. clean_where end
      end

      local order_clause = ""
      if orderby ~= "" then order_clause = "ORDER BY " .. orderby end

      local data_query = string.format([[
SELECT json_build_object('data', json_agg(t))
FROM (
  SELECT * FROM %s.%s
  %s
  %s
  LIMIT %d OFFSET %d
) t]], schema_name, t_name, where_clause, order_clause, limit, offset)

      log_debug(table_log, "--- NEW FETCH REQUEST ---")
      log_debug(table_log, "SQL Query:\n" .. data_query)
      
      local cmd = string.format('%s -t -c "%s" 2>&1', config.conn_cmd, data_query:gsub('"', '\\"'))
      
      local p_psql = io.popen(cmd)
      if p_psql then
        local res_json = p_psql:read("*a")
        p_psql:close()
        
        if res_json and res_json ~= "" and res_json:match("{") then
          write_file(base_path .. ".data.json", res_json)
          log_debug(table_log, "Status: Success. Data saved.")
        else
          log_debug(table_log, "Status: Error or Empty. Response: " .. (res_json or "nil"))
          write_file(base_path .. ".data.json", '{"data": []}')
        end
      end
    end
  end
  p:close()
end

run_fetch()
