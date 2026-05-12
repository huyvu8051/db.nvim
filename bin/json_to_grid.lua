-- bin/json_to_grid.lua
local M = {}

-- Helper: Pure Lua table map
local function tbl_map(f, t)
  local res = {}
  for i, v in ipairs(t) do res[i] = f(v) end
  return res
end

local function parse_simple_json(content)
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

M.format_rows = function(rows, table_struct, query_config)
  if #rows == 0 then return "*No data found.*" end
  
  local headers = {}
  local col_info = {}
  table.insert(headers, "#")
  table.insert(headers, "A")

  if table_struct and table_struct.columns then
    for _, col in ipairs(table_struct.columns) do
      table.insert(headers, col.name)
      col_info[col.name] = col
    end
  else
    local header_map = {}
    for _, row in ipairs(rows) do
      for k, _ in pairs(row) do
        if k ~= "_action" and not header_map[k] then header_map[k] = true table.insert(headers, k) end
      end
    end
    local data_headers = {}
    for i=3, #headers do table.insert(data_headers, headers[i]) end
    table.sort(data_headers)
    headers = { "#", "A" }
    for _, h in ipairs(data_headers) do table.insert(headers, h) end
  end
  
  local display_headers = {}
  for _, h in ipairs(headers) do
    local label = h
    if h ~= "#" and h ~= "A" then
      local info = col_info[h] or {}
      if info.pk then label = "[P] " .. label end
      if info.fk then label = "[F] " .. label end
      if query_config and query_config.orderby then
        local order = query_config.orderby:lower()
        if order:match("^" .. h:lower()) or order:match("[%s,]" .. h:lower()) then
          if order:match("desc") then label = label .. " (desc)" else label = label .. " (asc)" end
        end
      end
    end
    display_headers[h] = label
  end

  local widths = {}
  for _, h in ipairs(headers) do widths[h] = #display_headers[h] end
  if widths["A"] < 1 then widths["A"] = 1 end

  for i, row in ipairs(rows) do
    local idx_val = tostring(i - 1)
    if #idx_val > widths["#"] then widths["#"] = #idx_val end
    for _, h in ipairs(headers) do
      if h ~= "#" and h ~= "A" then
        local val = tostring(row[h] or "")
        if #val > (widths[h] or 0) then widths[h] = #val end
      end
    end
  end
  
  local lines = {}
  -- Dùng tbl_map nội bộ thay vì vim.tbl_map
  local header_line = "| " .. table.concat(tbl_map(function(h) 
    return display_headers[h] .. string.rep(" ", widths[h] - #display_headers[h]) 
  end, headers), " | ") .. " |"
  table.insert(lines, header_line)
  
  local sep_line = "| " .. table.concat(tbl_map(function(h) 
    return string.rep("-", widths[h]) 
  end, headers), " | ") .. " |"
  table.insert(lines, sep_line)
  
  for i, row in ipairs(rows) do
    local r_parts = {}
    local idx_val = tostring(i - 1)
    table.insert(r_parts, idx_val .. string.rep(" ", widths["#"] - #idx_val))
    local action = row._action or " "
    table.insert(r_parts, action .. string.rep(" ", widths["A"] - #action))
    for j=3, #headers do
      local h = headers[j]
      local val = tostring(row[h] or ""):gsub("|", "\\|")
      table.insert(r_parts, val .. string.rep(" ", widths[h] - #val))
    end
    table.insert(lines, "| " .. table.concat(r_parts, " | ") .. " |")
  end
  
  return table.concat(lines, "\n")
end

M.format = function(json_content, table_struct, query_config)
  local rows = parse_simple_json(json_content)
  return M.format_rows(rows, table_struct, query_config)
end

return M
