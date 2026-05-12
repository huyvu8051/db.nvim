-- db_config.example.lua
-- Copy this file to db_config.lua and update with your credentials
return {
  -- Your actual psql connection command
  conn_cmd = "psql 'postgresql://user:password@localhost:5432/dbname'",
  
  -- Where the virtual filesystem will be generated
  target_path = "./target",
  
  -- Display name for the project
  project_name = "My_Project",
  
  -- List of schemas to inspect
  schemas = { "public" } 
}
