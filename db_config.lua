-- db_config.lua
return {
  -- Lệnh kết nối psql thực tế của bạn
  conn_cmd = "psql 'postgresql://myuser:secret@localhost:5432/mydatabase'",
  
  target_path = "./target",
  project_name = "Postgres_Main",
  schemas = { "public" } 
}
