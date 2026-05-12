-- db_config.lua
return {
  target_path = "./target",
  connections = {
    { name = "Project_Alpha", type = "sqlite", path = "test.db" },
    { 
      name = "Postgres_Main", 
      type = "postgres", 
      url = "postgresql://myuser:secret@localhost:5432/mydatabase" 
    }
  }
}
