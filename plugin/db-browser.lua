-- plugin/db-browser.lua
local handler = require("db-browser.handler")

-- Tự động kích hoạt khi mở file .db.md
handler.setup_autocmd()

-- Đăng ký lệnh thủ công nếu cần
vim.api.nvim_create_user_command("DBBrowserReload", function()
  local file = vim.api.nvim_buf_get_name(0)
  if file:match("%.db%.md$") then
    handler.handle_db_file(file)
  else
    vim.notify("Not a .db.md file", vim.log.levels.WARN)
  end
end, {})
