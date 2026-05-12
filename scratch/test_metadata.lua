-- Integration test for Metadata + Mirror
package.path = package.path .. ";./lua/?.lua"
local sqlite = require("db-browser.adapter.sqlite")
local mirror = require("db-browser.mirror")

local db_path = "test.db"

sqlite.get_metadata(db_path, function(metadata, err)
  if err then
    print("✗ Metadata fetch failed: " .. err)
    os.exit(1)
  end
  
  print("✓ Metadata fetch passed")
  print("  Tables found: " .. #metadata.schemas[1].tables)
  
  local path = mirror.sync("TestSync", metadata)
  if vim.fn.isdirectory(path) == 1 then
    print("✓ Mirror sync directory created")
  else
    print("✗ Mirror sync directory missing")
    os.exit(1)
  end
  
  local table_file = path .. "/main/users.db"
  if vim.fn.filereadable(table_file) == 1 then
    print("✓ Table file created: " .. table_file)
  else
    print("✗ Table file missing: " .. table_file)
    os.exit(1)
  end
  
  print("All integration tests passed!")
end)
