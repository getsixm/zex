-- The library of the resources. In their fxmanifest.lua, before their server scripts:
--   server_script '@zex_sql/lib/MySQL.lua'      (or '@oxmysql/lib/MySQL.lua')
--
--   MySQL.query(query, values, function(rows) end)   the answer comes later
--   local rows = MySQL.query.await(query, values)    waits for the answer, in a thread
--
-- Like oxmysql: a failed query raises an error with .await; with a callback, it is written in the
-- console and the callback is not called.

local function run(name, query, values)
  return exports.zex_sql:Run(name, query, values)
end

local function method(name)
  return setmetatable({
    await = function(query, values)
      local result, err = run(name, query, values)
      if err then error(err, 2) end
      return result
    end,
  }, {
    __call = function(_, query, values, callback)
      if type(values) == 'function' then values, callback = nil, values end
      CreateThread(function()
        local result, err = run(name, query, values)
        if not err and callback then callback(result) end
      end)
    end,
  })
end

MySQL = {}
for _, name in ipairs({ 'query', 'single', 'scalar', 'insert', 'update', 'prepare', 'rawExecute', 'transaction' }) do
  MySQL[name] = method(name)
end
MySQL.execute = MySQL.query

-- MySQL.ready(function() end): once the database can be reached. MySQL.ready.await(): waits.
local function wait()
  while GetResourceState('zex_sql') ~= 'started' or not exports.zex_sql:isReady() do Wait(500) end
end
MySQL.ready = setmetatable({ await = wait }, {
  __call = function(_, next) CreateThread(function() wait(); next() end) end,
})

-- For the scripts of ZEX, in a thread. Gives these tables the charset and the collation of ZEX when they have others.
-- The rows stay; a table the database refuses to change is left as it is.
function MySQL.align(tables)
  local ok, others = pcall(MySQL.query.await, [[SELECT TABLE_NAME AS name FROM information_schema.TABLES
    WHERE TABLE_SCHEMA = DATABASE() AND TABLE_COLLATION <> 'utf8mb4_unicode_ci']])
  local found = {}
  for _, row in ipairs(ok and others or {}) do found[row.name] = true end
  for _, name in ipairs(tables) do
    if found[name] then
      pcall(MySQL.query.await, ('ALTER TABLE %s CONVERT TO CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci'):format(name))
    end
  end
end

-- The old names of mysql-async.
MySQL.Async, MySQL.Sync = {}, {}
for old, name in pairs({
  fetchAll = 'query', fetchSingle = 'single', fetchScalar = 'scalar',
  insert = 'insert', execute = 'update', transaction = 'transaction', prepare = 'prepare',
}) do
  MySQL.Async[old] = function(...) return MySQL[name](...) end
  MySQL.Sync[old] = MySQL[name].await
end
