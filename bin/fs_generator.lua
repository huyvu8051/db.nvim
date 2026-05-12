-- bin/fs_generator.lua
local M = {}

local function mkdir_p(path)
  os.execute("mkdir -p " .. path)
end

local function write_file(path, content)
  local f = io.open(path, "w")
  if f then f:write(content) f:close() end
end

-- Simple JSON encoder for structured data
local function encode_json(obj, indent)
  indent = indent or ""
  local next_indent = indent .. "  "
  local t = type(obj)
  
  if t == "table" then
    local is_array = #obj > 0
    local parts = {}
    if is_array then
      for _, v in ipairs(obj) do
        table.insert(parts, next_indent .. encode_json(v, next_indent))
      end
      return "[\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "]"
    else
      for k, v in pairs(obj) do
        table.insert(parts, next_indent .. '"' .. k .. '": ' .. encode_json(v, next_indent))
      end
      return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
    end
  elseif t == "string" then
    return '"' .. obj:gsub('"', '\\"'):gsub('\n', '\\n') .. '"'
  elseif t == "boolean" or t == "number" then
    return tostring(obj)
  else
    return "null"
  end
end

M.generate = function(target_base, conn_name, conn_type, metadata)
  for _, schema in ipairs(metadata.schemas) do
    local base = target_base .. "/" .. conn_name .. "/" .. schema.name
    mkdir_p(base .. "/tables")
    mkdir_p(base .. "/query")
    mkdir_p(base .. "/data")
    mkdir_p(base .. "/table_struct")

    for _, t in ipairs(schema.tables) do
      -- 1. View file (Markdown)
      write_file(base .. "/tables/" .. t.name .. ".md", "# Table: " .. t.name .. "\n")
      
      -- 2. Query config
      write_file(base .. "/query/" .. t.name .. ".json", '{\n  "query": {\n    "where": "",\n    "orderby": ""\n  }\n}')
      
      -- 3. Raw Data placeholder
      write_file(base .. "/data/" .. t.name .. ".json", '{"data": []}')
      
      -- 3. Table Structure (Structured JSON)
      local struct_data = {
        name = t.name,
        type = conn_type,
        columns = t.columns
      }
      write_file(base .. "/table_struct/" .. t.name .. ".json", encode_json(struct_data))
    end
  end
end

return M
