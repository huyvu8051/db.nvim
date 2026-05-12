-- bin/reload.lua
-- Life cycle: Clear -> Load Config -> Inspect -> Generate

local inspector = require("bin.db_inspector")
local generator = require("bin.fs_generator")

local function reload()
  -- 1. Load Config
  local config_file = "db_config.lua"
  local f = loadfile(config_file)
  if not f then print("Error: Config not found") return end
  local config = f()
  
  local target_path = config.target_path or "./target"
  
  -- 2. Clear old target folder
  print("Clearing target: " .. target_path)
  os.execute("rm -rf " .. target_path)
  
  -- 3. Process each connection
  for _, conn in ipairs(config.connections) do
    print("Reloading connection: " .. conn.name)
    
    local metadata
    if conn.type == "sqlite" then
      metadata = inspector.inspect_sqlite(conn)
    elseif conn.type == "postgres" then
      metadata = inspector.inspect_postgres(conn)
    end
    
    if metadata then
      generator.generate(target_path, conn.name, conn.type, metadata)
      print("  ✓ Metadata and FS generated")
    end
  end
  
  print("\nReload complete! All connections are up to date.")
end

reload()
