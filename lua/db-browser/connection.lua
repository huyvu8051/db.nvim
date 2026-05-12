local M = {}

M.connections = {}

M.load = function(connections)
  M.connections = connections
end

M.get = function(name)
  for _, c in ipairs(M.connections) do
    if c.name == name then return c end
  end
end

return M
