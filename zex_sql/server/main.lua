-- zex_sql: each query leaves on a separate thread of ZexM; the script that waits pauses, the server
-- keeps running.
--
-- Settings (server.cfg, before `ensure zex_sql`):
--   set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database"
--   set mysql_slow_query_warning 200     a longer query (ms) is pointed out; 0: never
--   set mysql_debug true                 writes each query in the console

local CONNECTED = __6m.sql_on()
local SLOW = GetConvarInt('mysql_slow_query_warning', 200)
local STARTED = GetGameTimer()   -- the first queries also wait for the other scripts to load: they are not slow
local DEBUG = GetConvarBool('mysql_debug', false)
local NO_DATABASE = 'no database: mysql_connection_string is not set in server.cfg'

local function short(query)
  return (tostring(query):gsub('%s+', ' '):sub(1, 300))
end

-- In a thread, we pause while waiting. Elsewhere (a resource that stops), we cannot: the query is done
-- right away and the server waits.
local function wait(id)
  local canPause = coroutine.isyieldable()
  while true do
    local ok, result, names, kind = __6m.sql_take(id)
    if ok ~= nil then return ok, result, names, kind end
    if canPause then Wait(0) end
  end
end

-- Returns (rows, names of the columns, kind) or (nil, nil, nil, error).
local function send(query, values, quiet)
  if not CONNECTED then
    if not quiet then print(('^1%s^7\n  %s'):format(NO_DATABASE, short(query))) end
    return nil, nil, nil, NO_DATABASE
  end
  if type(query) ~= 'string' then error('zex_sql: the query must be a text', 0) end
  local start = GetGameTimer()
  local ok, result, names, kind = wait(__6m.sql_send(query, values or {}))
  local time = GetGameTimer() - start
  if not ok then
    if not quiet then print(('^1%s^7\n  %s'):format(tostring(result), short(query))) end
    return nil, nil, nil, tostring(result)
  end
  if DEBUG then print(('%d ms: %s'):format(time, short(query)))
  elseif SLOW > 0 and time >= SLOW and start - STARTED > 10000 then print(('^3slow query, %d ms: %s^7'):format(time, short(query))) end
  return result, names, kind
end

local API = {}

function API.query(query, values)
  local r, _, _, err = send(query, values)
  return r, err
end

function API.single(query, values)
  local r, _, _, err = send(query, values)
  return type(r) == 'table' and r[1] or nil, err
end

function API.scalar(query, values)
  local r, names, _, err = send(query, values)
  local row = type(r) == 'table' and r[1]
  if not row then return nil, err end
  return row[names[1]]
end

function API.insert(query, values)
  local r, _, _, err = send(query, values)
  return type(r) == 'table' and r.insertId or nil, err
end

function API.update(query, values)
  local r, _, _, err = send(query, values)
  return type(r) == 'table' and r.affectedRows or nil, err
end

-- A list of lists of values: the query is done once per list.
local function each(query, values, read)
  if type(values) == 'table' and type(values[1]) == 'table' then
    local all = {}
    for i, v in ipairs(values) do
      local r, names, kind, err = send(query, v)
      if err then return nil, err end
      all[i] = read(r, names, kind)
    end
    return all
  end
  local r, names, kind, err = send(query, values)
  if err then return nil, err end
  return read(r, names, kind)
end

-- One row with one column: the value; one row: the row; else all the rows.
function API.prepare(query, values)
  return each(query, values, function(r, names, kind)
    if kind == 'INSERT' then return r.insertId end
    if kind ~= 'SELECT' then return r.affectedRows end
    if #r == 1 and #names == 1 then return r[1][names[1]] end
    if #r <= 1 then return r[1] end
    return r
  end)
end

function API.rawExecute(query, values)
  return each(query, values, function(r) return r end)
end

-- All the queries pass, or none. Returns true or false, like oxmysql.
--   { 'query', 'query' }, { { 'query', { values } } } or { { query = , values = } }
function API.transaction(queries, values)
  if not CONNECTED then print('^1' .. NO_DATABASE .. '^7'); return false end
  if type(queries) ~= 'table' or #queries == 0 then return false end
  local ok, result = wait(__6m.sql_send_tx(queries, values))
  if ok and result == true then return true end
  print(('^1transaction cancelled, nothing is written: %s^7'):format(tostring(result)))
  return false
end
API.execute = API.query

-- A call from lib/MySQL.lua: returns the result, and the error if there is one.
local function run(name, query, values)
  local f = API[name]
  if not f then return nil, ('zex_sql: unknown call "%s"'):format(tostring(name)) end
  return f(query, values)
end

-- 'ok', 'no_database' (nothing is set) or 'unreachable'. Does not fill the console.
local function state()
  if not CONNECTED then return 'no_database', NO_DATABASE end
  local _, _, _, err = send('SELECT 1', nil, true)
  if err then return 'unreachable', err end
  return 'ok'
end

-- exports.oxmysql:… and exports.zex_sql:…
local function publish(name, f)
  exports(name, f)
  AddEventHandler('__cfx_export_oxmysql_' .. name, function(give) give(f) end)
end

for name, f in pairs(API) do
  publish(name, function(query, values, callback)
    if type(values) == 'function' then values, callback = nil, values end
    CreateThread(function()
      local result, err = f(query, values)
      if not err and callback then callback(result) end
    end)
  end)
  local function await(query, values)
    local result, err = f(query, values)
    if err then error(err, 0) end
    return result
  end
  publish(name .. '_async', await)
  publish(name .. 'Sync', await)
end
publish('isReady', function() return (state()) == 'ok' end)
publish('awaitConnection', function() while (state()) ~= 'ok' do Wait(500) end return true end)
exports('Run', run)
exports('GetState', state)

CreateThread(function()
  local s, why = state()
  if s == 'ok' then
    print('connected to the database')
  elseif s == 'no_database' then
    print('^3' .. why .. '. The resources that keep data will not be able to save anything.^7')
  else
    print(('^1the database cannot be reached: %s^7'):format(why))
  end
end)
