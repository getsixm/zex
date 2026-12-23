-- The database is off, at the start or in the middle of the game. The players see it, nobody believes that their
-- character is lost, and everything goes on by itself when it answers.
--   ZEX.GetState()                      'ok' or 'no_database'
--   TriggerEvent('zex:database', yes)   true: it answers again, false: it does not any more
local Players, Database, T = ZEX.Players, ZEX.Database, ZEX.Text
local AGAIN = 30000      -- the message comes back as long as the database is off
local told = {}          -- player id → when they were told

-- why: 'unreachable', 'tables', or 'no_database': no database is written in server.cfg, so it is said only once.
function Database.SetDown(why)
  local was = Database.down
  Database.down = why
  if (was ~= nil) == (why ~= nil) then return end
  TriggerEvent('zex:database', why == nil)
  if why then return end
  for src in pairs(told) do ZEX.Notify(src, T('database_back'), 'success', 10, T('database')) end
  told = {}
end

ZEX.Publish('GetState', function() return Database.ready and not Database.down and 'ok' or 'no_database' end)

function Database.Ask()
  if not MySQL or GetResourceState('zex_sql') ~= 'started' then return 'no_database', 'the resource zex_sql is missing' end
  return exports.zex_sql:GetState()
end

-- With the bans on, nobody joins before they are read. A server with no database set has no ban.
function Database.IsNeededToJoin() return ZEX.Module('bans') and GetConvar('mysql_connection_string', '') ~= '' end

-- What a player reads when they cannot join yet. The owner reads why in the console, every 30 seconds at most.
local said = -AGAIN
function Database.Refusal(name)
  if not Database.down then return T('not_ready') end
  if GetGameTimer() - said >= AGAIN then
    said = GetGameTimer()
    print(('^1%s could not join: the database does not answer.^7 Start it: players can join by themselves as soon as it answers.'):format(ZEX.CleanText(name or '?', 64)))
  end
  return ZEX.PickText('zex_character', nil, 'arrival_database')
end

AddEventHandler('playerDropped', function() told[tonumber(source)] = nil end)

CreateThread(function()
  while true do
    Wait(1000)
    if Database.down then
      for _, id in ipairs(GetPlayers()) do
        local src, now = tonumber(id), GetGameTimer()
        if Players.inGame[src] and (not told[src] or Database.down ~= 'no_database' and now - told[src] >= AGAIN) then
          told[src] = now
          -- Already loaded: what they do stays in the memory of the server. Else their character waits in the database.
          ZEX.Notify(src, Players.Session(src) and T('database_cut') or T('database_off'), 'error', 12, T('database'))
        end
      end
    end
  end
end)

-- Once it has started: one tiny question from time to time.
CreateThread(function()
  while true do
    Wait(Database.down and 3000 or 10000)
    if Database.ready then Database.SetDown(Database.Ask() ~= 'ok' and 'unreachable' or nil) end
  end
end)
