-- Simple test for connection module
package.path = package.path .. ";./lua/?.lua"
local conn = require("db-browser.connection")

conn.load({
  { name = "TestDB", type = "sqlite", path = "dummy.db" }
})

local c = conn.get("TestDB")
if c and c.name == "TestDB" then
  print("✓ Connection retrieval passed")
else
  print("✗ Connection retrieval failed")
  os.exit(1)
end

local n = conn.get("NonExistent")
if n == nil then
  print("✓ Non-existent retrieval passed")
else
  print("✗ Non-existent retrieval failed")
  os.exit(1)
end

print("All tests passed!")
