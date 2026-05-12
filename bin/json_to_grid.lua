-- bin/json_to_grid.lua
local M = {}

-- Simple JSON string parser (handles basic flat objects in an array)
local function parse_simple_json(content)
  local data_part = content:match('"data"%s*:%s*(%[.*%])')
  if not data_part or data_part == "[]" then return {} end
  
  local rows = {}
  for row_str in data_part:gmatch("{[^{}]+}") do
    local row = {}
    for k, v in row_str:gmatch('"([^"]+)"%s*:%s*([^,}]+)') do
      -- Clean up value
      if v:match('^"(.*)"$') then v = v:sub(2, -2) end
      if v == "null" then v = "" end
      row[k] = v
    end
    table.insert(rows, row)
  end
  return rows
end

M.format = function(json_content)
  local rows = parse_simple_json(json_content)
  if #rows == 0 then return "No data found." end
  
  -- 1. Get all headers
  local headers = {}
  local header_map = {}
  for _, row in ipairs(rows) do
    for k, _ in pairs(row) do
      if not header_map[k] then
        header_map[k] = true
        table.insert(headers, k)
      end
    end
  end
  table.sort(headers)
  
  -- 2. Calculate column widths
  local widths = {}
  for _, h in ipairs(headers) do widths[h] = #h end
  for _, row in ipairs(rows) do
    for _, h in ipairs(headers) do
      local val = tostring(row[h] or "")
      if #val > (widths[h] or 0) then widths[h] = #val end
    end
  end
  
  -- 3. Build the table string
  local lines = {}
  
  -- Header row
  local h_line = "| "
  for _, h in ipairs(headers) do
    h_line = h_line .. h .. string.rep(" ", widths[h] - #h) .. " | "
  end
  table.insert(lines, h_line)
  
  -- Separator
  local sep = "|-"
  for _, h in ipairs(headers) do
    sep = sep .. string.rep("-", widths[h]) .. "-|-"
  end
  table.insert(lines, sep)
  
  -- Data rows
  for _, row in ipairs(rows) do
    local r_line = "| "
    for _, h in ipairs(headers) do
      local val = tostring(row[h] or "")
      r_line = r_line .. val .. string.rep(" ", widths[h] - #val) .. " | "
    end
    table.insert(lines, r_line)
  end
  
  return table.concat(lines, "\n")
end

return M
