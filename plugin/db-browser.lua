if vim.fn.has("nvim-0.5") ~= 1 then
  return
end

vim.api.nvim_create_user_command("DBBrowserOpen", function(opts)
  require("db-browser").open_explorer(opts.args ~= "" and opts.args or nil)
end, { nargs = "?" })

vim.api.nvim_create_user_command("DBBrowserSync", function(opts)
  if opts.args ~= "" then
    require("db-browser").sync_connection(opts.args)
  else
    require("db-browser").sync_all()
  end
end, { nargs = "?" })
