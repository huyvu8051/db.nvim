-- lua/db-browser/handler.lua
local M = {}

function M.setup_autocmd()
  -- Trigger render khi mở file .db.md
  vim.api.nvim_create_autocmd({ "BufReadCmd" }, {
    pattern = "*.db.md",
    callback = function(ev) M.handle_db_file(ev.buf, ev.file) end,
  })

  -- TỰ ĐỘNG RERENDER khi bất kỳ file modify nào được lưu
  vim.api.nvim_create_autocmd({ "BufWritePost" }, {
    pattern = "*.modify.*",
    callback = function(ev)
      local dir = vim.fn.fnamemodify(ev.file, ":p:h")
      local table_name = vim.fn.fnamemodify(ev.file, ":t"):match("^(.-)%.modify")
      if table_name then
        local db_md_file = dir .. "/" .. table_name .. ".db.md"
        local bufnr = vim.fn.bufnr(db_md_file)
        if bufnr ~= -1 then
          M.trigger_refresh(bufnr, db_md_file)
        end
      end
    end,
  })
end

function M.handle_db_file(bufnr, file_path)
  local lines = {}
  local f = io.open(file_path, "r")
  if f then for line in f:lines() do table.insert(lines, line) end f:close() end
  if #lines > 0 then vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines) end

  vim.api.nvim_buf_set_option(bufnr, "filetype", "markdown")
  vim.api.nvim_buf_set_option(bufnr, "modifiable", false)
  vim.api.nvim_buf_set_option(bufnr, "readonly", true)

  local opts = { buffer = bufnr, noremap = true, silent = true, nowait = true }
  vim.keymap.set("n", "i", function() M.open_cell_editor() end, opts)
  vim.keymap.set("n", "<CR>", function() M.open_cell_editor() end, opts)
end

function M.trigger_refresh(bufnr, file_path)
  local config_files = vim.fs.find({ "db_config.lua" }, { path = vim.fn.fnamemodify(file_path, ":p:h"), upward = true })
  if #config_files > 0 then
    local project_root = vim.fn.fnamemodify(config_files[1], ":p:h")
    local cmd = string.format("cd %s && export LUA_PATH='./?.lua;;' && lua bin/render_grid.lua", project_root)
    vim.fn.jobstart(cmd, {
      on_exit = function(_, exit_code)
        if exit_code == 0 and vim.api.nvim_buf_is_valid(bufnr) then
          M.reload_buffer_from_file(bufnr, file_path)
        end
      end
    })
  end
end

function M.reload_buffer_from_file(bufnr, file_path)
  local lines = {}
  local f = io.open(file_path, "r")
  if f then for line in f:lines() do table.insert(lines, line) end f:close() end
  vim.api.nvim_buf_set_option(bufnr, "modifiable", true)
  vim.api.nvim_buf_set_option(bufnr, "readonly", false)
  vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
  vim.api.nvim_buf_set_option(bufnr, "modifiable", false)
  vim.api.nvim_buf_set_option(bufnr, "readonly", true)
end

function M.open_cell_editor()
  local file_path = vim.api.nvim_buf_get_name(0)
  local line_content = vim.api.nvim_get_current_line()
  local col_idx = vim.fn.col(".")
  
  if not line_content:match("^|%s*%d+") then return end

  local columns = vim.split(line_content, "|")
  for i, v in ipairs(columns) do columns[i] = vim.trim(v) end
  if columns[1] == "" then table.remove(columns, 1) end
  if columns[#columns] == "" then table.remove(columns, #columns) end

  local sub_line = line_content:sub(1, col_idx)
  local _, current_col_idx = sub_line:gsub("|", "|")
  if current_col_idx <= 2 then return end

  local row_index = columns[1]
  local base_dir = vim.fn.fnamemodify(file_path, ":p:h")
  local table_name = vim.fn.fnamemodify(file_path, ":t"):gsub("%.db%.md$", "")
  
  local struct_path = base_dir .. "/" .. table_name .. ".struct.json"
  local f_struct = io.open(struct_path, "r")
  if not f_struct then return end
  local struct_content = f_struct:read("*a")
  f_struct:close()

  local col_names = {}
  for col_name in struct_content:gmatch('"name"%s*:%s*"(.-)"') do table.insert(col_names, col_name) end
  local target_col_name = col_names[current_col_idx - 2]
  local current_val = columns[current_col_idx] or ""

  -- TẠO FILE MODIFY RIÊNG CHO Ô NÀY
  local modify_file_path = string.format("%s/%s.modify.%s.%s", base_dir, table_name, row_index, target_col_name)
  
  -- Nếu file chưa tồn tại, ghi giá trị hiện tại vào làm mặc định
  local f_check = io.open(modify_file_path, "r")
  if not f_check then
    local f_init = io.open(modify_file_path, "w")
    f_init:write(current_val)
    f_init:close()
  else
    f_check:close()
  end

  -- Mở file trong floating window
  vim.cmd(string.format("split %s", modify_file_path))
  local edit_buf = vim.api.nvim_get_current_buf()
  local edit_win = vim.api.nvim_get_current_win()

  local screen_w = vim.opt.columns:get()
  local screen_h = vim.opt.lines:get()
  local width = math.floor(screen_w * 0.6)
  local height = 8
  
  vim.api.nvim_win_set_config(edit_win, {
    relative = "editor", row = math.floor((screen_h - height) / 2), col = math.floor((screen_w - width) / 2),
    width = width, height = height, border = "double", 
    title = string.format(" Edit %s [#%s] Column [%s] ", table_name, row_index, target_col_name), title_pos = "center"
  })
end

return M
