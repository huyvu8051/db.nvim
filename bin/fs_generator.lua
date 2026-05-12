-- bin/fs_generator.lua
local function read_config()
  local f = loadfile("db_config.lua")
  if not f then return nil end
  return f()
end

local function exec_psql(conn_cmd, query)
  -- Chạy psql với mode output JSON hoặc CSV để dễ parse
  -- Ở đây tôi dùng json_agg để lấy kết quả chuẩn
  local full_query = string.format("SELECT json_agg(t) FROM (%s) t;", query)
  local cmd = string.format('%s -t -c "%s"', conn_cmd, full_query:gsub('"', '\\"'))
  local p = io.popen(cmd)
  if not p then return nil end
  local res = p:read("*a")
  p:close()
  return res
end

local function run_generator()
  local config = read_config()
  if not config then print("Error: config not found") return end

  local target_root = config.target_path .. "/" .. config.project_name
  os.execute("mkdir -p " .. target_root)

  for _, schema in ipairs(config.schemas) do
    local schema_path = target_root .. "/" .. schema
    os.execute("mkdir -p " .. schema_path)

    print("Scanning schema: " .. schema)
    
    -- QUERY LẤY DANH SÁCH BẢNG VÀ CỘT (Metadata)
    local metadata_query = [[
      SELECT 
        table_name,
        json_agg(json_build_object(
          'name', column_name,
          'type', data_type,
          'pk', (
            SELECT count(*) > 0 
            FROM information_schema.key_column_usage kcu
            JOIN information_schema.table_constraints tc ON kcu.constraint_name = tc.constraint_name
            WHERE tc.constraint_type = 'PRIMARY KEY' 
              AND kcu.table_name = c.table_name 
              AND kcu.column_name = c.column_name
          )
        )) as columns
      FROM information_schema.columns c
      WHERE table_schema = ']] .. schema .. [['
      GROUP BY table_name
    ]]

    local res_json = exec_psql(config.conn_cmd, metadata_query)
    if res_json and res_json ~= "" then
      -- Parse JSON đơn giản (vì cấu hình metadata thường không quá lớn)
      -- Lưu ý: Trong thực tế bạn có thể dùng cjson nếu có cài đặt
      for table_name, cols_json in res_json:gmatch('"table_name"%s*:%s*"(.-)"%s*,%s*"columns"%s*:%s*(%[.-%])') do
        print("  Generating files for table: " .. table_name)
        
        -- Viết file .struct.json
        local struct_file = io.open(schema_path .. "/" .. table_name .. ".struct.json", "w")
        if struct_file then
          struct_file:write('{\n  "columns": ' .. cols_json .. '\n}')
          struct_file:close()
        end

        -- Viết file .query.json mặc định
        local q_file_path = schema_path .. "/" .. table_name .. ".query.json"
        local f_q = io.open(q_file_path, "r")
        if not f_q then
          local f_w = io.open(q_file_path, "w")
          f_w:write('{\n  "query": {\n    "limit": 100,\n    "offset": 0,\n    "orderby": ""\n  }\n}')
          f_w:close()
        else f_q:close() end

        -- Tạo file .db.md trống để Neovim nhận diện
        local md_file = io.open(schema_path .. "/" .. table_name .. ".db.md", "a")
        if md_file then md_file:close() end
      end
    else
      print("  No tables found or connection error.")
    end
  end
  print("Done! FS structure generated from live database.")
end

run_generator()
