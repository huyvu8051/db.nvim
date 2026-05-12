-- lua/db-browser/handler.lua
local M = {}

function M.setup_autocmd()
  vim.api.nvim_create_autocmd({ "BufReadCmd" }, {
    pattern = "*.db.md",
    callback = function(ev) M.handle_db_file(ev.buf, ev.file) end,
  })

  vim.api.nvim_create_autocmd({ "BufWritePost" }, {
    pattern = { "*.modify.*", "*.query.where.sql", "*.query.json" },
    callback = function(ev)
      local dir = vim.fn.fnamemodify(ev.file, ":p:h")
      local filename = vim.fn.fnamemodify(ev.file, ":t")
      local table_name = filename:match("^(.-)%.query") or filename:match("^(.-)%.modify")
      if table_name then
        local db_md_file = dir .. "/" .. table_name .. ".db.md"
        local bufnr = vim.fn.bufnr(db_md_file)
        if bufnr ~= -1 then M.trigger_refresh(bufnr, db_md_file) end
      end
    end,
  })
end

function M.handle_db_file(bufnr, file_path)
  local lines = {}
  local f = io.open(file_path, "r")
  if f then for line in f:lines() do table.insert(lines, line) end f:close() end
  
  vim.api.nvim_buf_set_option(bufnr, "modifiable", true)
  vim.api.nvim_buf_set_option(bufnr, "readonly", false)
  if #lines > 0 then vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines) 
  else vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "# Loading...", "", "| # | A |", "|---|---|" }) end
  vim.api.nvim_buf_set_option(bufnr, "filetype", "markdown")
  vim.api.nvim_buf_set_option(bufnr, "modifiable", false)
  vim.api.nvim_buf_set_option(bufnr, "readonly", true)
  vim.api.nvim_buf_set_option(bufnr, "modified", false)

  local opts = { buffer = bufnr, noremap = true, silent = true, nowait = true }
  vim.keymap.set("n", "i", function() M.open_cell_editor() end, opts)
  vim.keymap.set("n", "<CR>", function() M.open_cell_editor() end, opts)
  
  local dir = vim.fn.fnamemodify(file_path, ":p:h")
  local table_name = vim.fn.fnamemodify(file_path, ":t"):gsub("%.db%.md$", "")

  -- KEYMAPS
  vim.keymap.set("n", "<leader>lf", function() M.confirm_and_fetch(bufnr, file_path) end, opts)
  vim.keymap.set("n", "<leader>lw", function()
    local where_file = dir .. "/" .. table_name .. ".query.where.sql"
    local f_check = io.open(where_file, "r")
    if not f_check then
      local f_init = io.open(where_file, "w")
      f_init:write("-- WHERE status = 'active'\n")
      f_init:close()
    else f_check:close() end
    vim.cmd("botright split " .. where_file)
    vim.cmd("resize 10")
  end, opts)

  -- PAGING KEYMAPS (Trigger Fetch thay vì chỉ Render)
  vim.keymap.set("n", "<leader>lh", function() M.update_paging_and_fetch(bufnr, file_path, "first") end, opts)
  vim.keymap.set("n", "<leader>lk", function() M.update_paging_and_fetch(bufnr, file_path, "prev") end, opts)
  vim.keymap.set("n", "<leader>lj", function() M.update_paging_and_fetch(bufnr, file_path, "next") end, opts)
  vim.keymap.set("n", "<leader>ll", function() M.update_paging_and_fetch(bufnr, file_path, "last") end, opts)
  vim.keymap.set("n", "<leader>lps", function() M.set_page_size(file_path) end, opts)
end

function M.update_paging_and_fetch(bufnr, file_path, action)
  local query_json_path = file_path:gsub("%.db%.md$", ".query.json")
  local f = io.open(query_json_path, "r")
  if not f then return end
  local content = f:read("*a")
  f:close()
  local limit = tonumber(content:match('"limit"%s*:%s*(%d+)') or "100")
  local offset = tonumber(content:match('"offset"%s*:%s*(%d+)') or "0")

  if action == "first" then offset = 0
  elseif action == "prev" then offset = math.max(0, offset - limit)
  elseif action == "next" then offset = offset + limit
  elseif action == "last" then offset = offset + (limit * 5) end

  local new_content = content:gsub('"limit"%s*:%s*%d+', '"limit": ' .. limit)
  new_content = new_content:gsub('"offset"%s*:%s*%d+', '"offset": ' .. offset)
  local f_w = io.open(query_json_path, "w")
  if f_w then f_w:write(new_content) f_w:close() end
  
  -- Sau khi cập nhật query.json, gọi Fetch ngay lập tức
  M.confirm_and_fetch(bufnr, file_path)
end

function M.set_page_size(file_path)
  local query_json_path = file_path:gsub("%.db%.md$", ".query.json")
  local f = io.open(query_json_path, "r")
  if not f then return end
  local content = f:read("*a")
  f:close()
  local current_limit = content:match('"limit"%s*:%s*(%d+)') or "100"
  vim.ui.input({ prompt = "New Page Size (Limit): ", default = current_limit }, function(input)
    if input and tonumber(input) then
      local new_limit = tonumber(input)
      local new_content = content:gsub('"limit"%s*:%s*%d+', '"limit": ' .. new_limit)
      local f_w = io.open(query_json_path, "w")
      if f_w then f_w:write(new_content) f_w:close() end
      -- Trigger fetch
      M.confirm_and_fetch(vim.fn.bufnr(file_path), file_path)
    end
  end)
end

function M.confirm_and_fetch(bufnr, file_path)
  local dir = vim.fn.fnamemodify(file_path, ":p:h")
  local table_name = vim.fn.fnamemodify(file_path, ":t"):gsub("%.db%.md$", "")
  local p = io.popen("ls " .. dir .. "/" .. table_name .. ".modify.* 2>/dev/null")
  local has_modifications = p:read("*a") ~= ""
  p:close()

  local perform_fetch = function()
    if has_modifications then os.execute("rm " .. dir .. "/" .. table_name .. ".modify.* 2>/dev/null") end
    local config_files = vim.fs.find({ "db_config.lua" }, { path = dir, upward = true })
    if #config_files > 0 then
      local project_root = vim.fn.fnamemodify(config_files[1], ":p:h")
      local cmd = string.format("cd %s && export LUA_PATH='./?.lua;;' && lua bin/fetch_data.lua %s", project_root, table_name)
      vim.fn.jobstart(cmd, {
        on_exit = function(_, exit_code)
          if exit_code == 0 then M.trigger_refresh(bufnr, file_path) end
        end
      })
    end
  end

  if has_modifications then
    local choice = vim.fn.confirm("Discard changes and fetch new page?", "&Yes\n&No", 2)
    if choice == 1 then perform_fetch() end
  else perform_fetch() end
end

function M.trigger_refresh(bufnr, file_path)
  local config_files = vim.fs.find({ "db_config.lua" }, { path = vim.fn.fnamemodify(file_path, ":p:h"), upward = true })
  if #config_files > 0 then
    local project_root = vim.fn.fnamemodify(config_files[1], ":p:h")
    local cmd = string.format("cd %s && export LUA_PATH='./?.lua;;' && lua bin/render_grid.lua", project_root)
    vim.fn.jobstart(cmd, {
      on_exit = function(_, exit_code)
        if exit_code == 0 and vim.api.nvim_buf_is_valid(bufnr) then
          vim.api.nvim_buf_call(bufnr, function() vim.cmd("checktime") end)
        end
      end
    })
  end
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
  local struct_content = io.open(base_dir .. "/" .. table_name .. ".struct.json", "r"):read("*a")
  local col_names = {}
  for col_name in struct_content:gmatch('"name"%s*:%s*"(.-)"') do table.insert(col_names, col_name) end
  local target_col_name = col_names[current_col_idx - 2]
  local current_val = columns[current_col_idx] or ""
  local modify_file_path = string.format("%s/%s.modify.%s.%s", base_dir, table_name, row_index, target_col_name)
  local f_check = io.open(modify_file_path, "r")
  if not f_check then
    local f_init = io.open(modify_file_path, "w")
    f_init:write(current_val)
    f_init:close()
  else f_check:close() end
  vim.cmd(string.format("split %s", modify_file_path))
  local edit_win = vim.api.nvim_get_current_win()
  vim.api.nvim_win_set_config(edit_win, {
    relative = "editor", row = math.floor((vim.opt.lines:get() - 8) / 2), col = math.floor((vim.opt.columns:get() - math.floor(vim.opt.columns:get() * 0.6)) / 2),
    width = math.floor(vim.opt.columns:get() * 0.6), height = 8, border = "double", 
    title = string.format(" Edit %s [#%s] Column [%s] ", table_name, row_index, target_col_name), title_pos = "center"
  })
end

return M
