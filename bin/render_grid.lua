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
  if where or orderby then return { where = where or "", orderby = orderby or "" } end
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

  -- Quét các file data.json
  local p = io.popen("find " .. target_base .. " -name \"*.data.json\"")
  for d_path in p:lines() do
    local base_dir = d_path:match("(.*)/")
    local table_name = d_path:match(".*/(.*)%.data%.json$")
    local base_path = d_path:gsub("%.data%.json$", "")
    
    local raw_data_json = read_file(d_path)
    local query_json = read_file(base_path .. ".query.json")
    local struct_json = read_file(base_path .. ".struct.json")
    
    local query_config = parse_simple_json(query_json)
    local table_struct = parse_simple_json(struct_json)
    local rows = parse_data_rows(raw_data_json)

    -- QUÉT CÁC FILE MODIFY (File-per-cell)
    -- Format: table_name.modify.[index].[column]
    local mutations = {}
    local p_mod = io.popen("ls " .. base_dir .. "/" .. table_name .. ".modify.* 2>/dev/null")
    if p_mod then
      for m_file in p_mod:lines() do
        -- Lấy index và column từ filename
        local idx, col = m_file:match("%.modify%.(%d+)%.(.*)$")
        if idx and col then
          local val = read_file(m_file)
          if val then
            -- Bỏ qua ký tự xuống dòng ở cuối file nếu có (thường do editor thêm vào)
            val = val:gsub("[\r\n]+$", "")
            if not mutations[idx] then mutations[idx] = { _action = "U" } end
            mutations[idx][col] = val
          end
        end
      end
      p_mod:close()
    end

    -- APPLY MUTATIONS
    for i, row in ipairs(rows) do
      local idx_str = tostring(i - 1)
      local m = mutations[idx_str]
      row._action = ""
      if m then
        row._action = m._action or ""
        for k, v in pairs(m) do
          if k ~= "_action" then row[k] = v end
        end
      end
    end
    
    local grid = formatter.format_rows(rows, table_struct, query_config)
    local v_path = base_path .. ".db.md"
    write_file(v_path, "# Table: " .. table_name .. "\n\n" .. grid)
  end
  p:close()
end

run_render()
