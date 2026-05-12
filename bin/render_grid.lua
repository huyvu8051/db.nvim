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

local function parse_data_rows(content)
  local data_part = content:match('"data"%s*:%s*(%[.*%])')
  if not data_part or data_part == "[]" then return {} end
  local rows = {}
  for row_str in data_part:gmatch("{[^{}]+}") do
    local row = {}
    for k, v in row_str:gmatch('"([^"]+)"%s*:%s*([^,}]+)') do
      if v:match('^"(.*)"$') then v = v:sub(2, -2) end
      if v == "null" then v = "" end
      row[k] = v
    end
    table.insert(rows, row)
  end
  return rows
end

local function parse_simple_json(content)
  if not content or content == "" then return {} end
  local where = content:match('"where"%s*:%s*"(.-)"')
  local orderby = content:match('"orderby"%s*:%s*"(.-)"')
  local limit = content:match('"limit"%s*:%s*(%d+)')
  local offset = content:match('"offset"%s*:%s*(%d+)')
  
  local config = { 
    where = where or "", 
    orderby = orderby or "",
    limit = tonumber(limit or "100"),
    offset = tonumber(offset or "0")
  }
  
  local columns = {}
  for col_block in content:gmatch("{[^{}]+}") do
    local name = col_block:match('"name"%s*:%s*"(.-)"')
    local pk = col_block:match('"pk"%s*:%s*true') ~= nil
    local fk = col_block:match('"fk"%s*:%s*true') ~= nil
    if name then table.insert(columns, { name = name, pk = pk, fk = fk }) end
  end
  config.columns = columns
  return config
end

local function run_render()
  local config_file = "db_config.lua"
  local f = loadfile(config_file)
  if not f then return end
  local config = f()
  local target_base = config.target_path or "./target"

  local p = io.popen("find " .. target_base .. " -name \"*.data.json\"")
  for d_path in p:lines() do
    local base_dir = d_path:match("(.*)/")
    local table_name = d_path:match(".*/(.*)%.data%.json$")
    local base_path = d_path:gsub("%.data%.json$", "")
    
    local raw_data_json = read_file(d_path)
    local query_json = read_file(base_path .. ".query.json")
    local struct_json = read_file(base_path .. ".struct.json")
    local where_sql = read_file(base_path .. ".query.where.sql")
    
    local query_config = parse_simple_json(query_json)
    local table_struct = parse_simple_json(struct_json)
    local rows = parse_data_rows(raw_data_json)

    if where_sql then
      query_config.where = where_sql:gsub("[\r\n]+$", ""):gsub("^%-%-.-[\r\n]+", "")
    end

    -- MUTATIONS (Dựa trên index của tập dữ liệu hiện tại)
    local mutations = {}
    local p_mod = io.popen("ls " .. base_dir .. "/" .. table_name .. ".modify.* 2>/dev/null")
    if p_mod then
      for m_file in p_mod:lines() do
        local idx, col = m_file:match("%.modify%.(%d+)%.(.*)$")
        if idx and col then
          local val = read_file(m_file)
          if val then
            val = val:gsub("[\r\n]+$", "")
            if not mutations[idx] then mutations[idx] = { _action = "U" } end
            mutations[idx][col] = val
          end
        end
      end
      p_mod:close()
    end

    for i, row in ipairs(rows) do
      local idx_str = tostring(i - 1)
      local m = mutations[idx_str]
      row._action = ""
      if m then
        row._action = m._action or ""
        for k, v in pairs(m) do if k ~= "_action" then row[k] = v end end
      end
    end
    
    local grid = formatter.format_rows(rows, table_struct, query_config)
    local v_path = base_path .. ".db.md"
    
    local content = "# Table: " .. table_name .. "\n\n"
    if where_sql then
      content = content .. "### Filter (WHERE)\n```sql\n" .. where_sql:gsub("[\r\n]+$", "") .. "\n```\n\n"
    end
    
    local limit = query_config.limit or 100
    local offset = query_config.offset or 0
    content = content .. "### Navigation\n"
    content = content .. string.format("> **Page %d** | Offset: `%d` | Limit: `%d` | Showing records from `%d`\n", 
      math.floor(offset / limit) + 1, offset, limit, offset)
    content = content .. "> Keys: `First:<leader>lh` | `Prev:<leader>lk` | `Next:<leader>lj` | `Last:<leader>ll` | `Fetch:<leader>lf` \n\n"
    
    content = content .. "### Data Grid\n" .. grid
    write_file(v_path, content)
  end
  p:close()
end

run_render()
