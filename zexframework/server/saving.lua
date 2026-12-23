-- Writing to the database, by unit: a player, a stash, a bag.
--
-- Each change gives the unit one more number. The database keeps the last number and refuses an older
-- one: two writings that cross never bring back an old balance or an old item.
-- Two linked units (an item that went from one to the other) are written in the same transaction:
-- after a failure, the item is in one or in the other, never in both, never lost.
--
-- unit: { key, rev, written, queries = function(u, list), after = function(u), keep = function(u), forgotten = function(u) }
local Database = ZEX.Database
local S = { units = {} }
ZEX.Saving = S

-- The number of this run of the server: the same after "restart zexframework", another after a restart of the server.
ZEX.ServerStart = GetConvar('zex_run', '') == ''   -- false: only ZEX starts again
if ZEX.ServerStart then SetConvar('zex_run', ('%x-%x'):format(os.time(), math.random(0, 0x7fffffff))) end
ZEX.Run = GetConvar('zex_run', '')

function S.Plan(u, delay)
  local at = GetGameTimer() + (delay or Config.SaveDelay)
  if not u.at or at < u.at then u.at = at end
end
function S.Change(u, delay)
  u.rev = u.rev + 1
  S.Plan(u, delay)
  return u.rev
end

function S.Link(a, b)
  if a == b then return end
  a.links, b.links = a.links or {}, b.links or {}
  a.links[b], b.links[a] = true, true
end

-- One more query, written in the same transaction as the changes of this unit: a paid bill with the money that paid it.
-- It may be sent twice (the answer was lost): written so that the second time changes nothing.
function S.Also(u, query, values)
  u.also = u.also or {}
  u.also[#u.also + 1] = { rev = S.Change(u, 0), query = { query, values } }
end

-- The unit and all those linked to it, step by step.
local function groupOf(u)
  local l, seen = { u }, { [u] = true }
  for _, v in ipairs(l) do
    for other in pairs(v.links or {}) do
      if not seen[other] then seen[other] = true; l[#l + 1] = other end
    end
  end
  return l
end

-- Removes from memory a written unit that nobody uses.
function S.Forget(u)
  if u.at or u.busy or (u.keep and u.keep(u)) then return end
  if S.units[u.key] ~= u then return end
  S.units[u.key] = nil
  if u.forgotten then u.forgotten(u) end
end

-- Runs f(u, …). An error is said once in the console, with the name of the unit, and returns false.
local function try(u, what, f, ...)
  local ok, err = pcall(f, u, ...)
  if not ok and u.failure ~= what .. tostring(err) then
    u.failure = what .. tostring(err)
    print(('^1%s: %s. Error: %s^7'):format(u.key, what, tostring(err)))
  end
  return ok
end

-- The queries of the group, or nil if one unit could not give its own: nothing is then written for
-- any of them, or a given item could be lost or doubled.
local function prepare(g)
  local l = {}
  for _, v in ipairs(g) do
    if not try(v, 'cannot be saved, kept in memory and tried again every 5 seconds', v.queries, l) then return nil end
    for _, q in ipairs(v.also or {}) do l[#l + 1] = q.query end
  end
  return l
end

local cut = false
-- Returns false if it is not written; true if it is, or if another writing is going on.
function S.Write(u)
  if u.busy then return true end
  local g = groupOf(u)
  for _, v in ipairs(g) do
    if v.busy then S.Plan(u, 50) return true end
  end
  local revs, links = {}, {}
  for _, v in ipairs(g) do
    v.busy, v.at = true, nil
    revs[v], links[v], v.links = v.rev, v.links, nil
  end
  local l = prepare(g)
  local ok = l ~= nil and (#l == 0 or Database.Transaction(l))
  for _, v in ipairs(g) do
    v.busy = false
    if ok then
      v.written = revs[v]
      while v.also and v.also[1] and v.also[1].rev <= v.written do table.remove(v.also, 1) end
      -- It is in the database: the links are done. A failed "after" is tried again, with the same
      -- queries: the database ignores those it already has.
      if v.after and not try(v, 'saved, but the next step failed and will be tried again in 5 seconds', v.after) then
        S.Plan(v, 5000)
      elseif v.failure then
        v.failure = nil
        print(('^2%s: saved normally again^7'):format(v.key))
      end
    else
      for other in pairs(links[v] or {}) do S.Link(v, other) end
      S.Plan(v, 5000)
    end
  end
  if not l then
    -- The error is in a script, not in the database: already said.
  elseif ok and cut then
    cut = false
    print('^2the database answers again: everything is being saved^7')
  elseif not ok and not cut then
    cut = true
    print('^1the database does not answer any more: changes stay in memory and will be written when it is back. Do not stop the server before.^7')
  end
  for _, v in ipairs(g) do S.Forget(v) end
  return ok
end

-- Writes now. Returns true when it is in the database. To call in a thread.
function S.WriteNow(u)
  local wanted = u.rev
  while S.Write(u) do
    if u.written >= wanted then return true end
    Wait(0)
  end
  return u.written >= wanted
end

CreateThread(function()
  while true do
    Wait(250)
    local t = GetGameTimer()
    for _, u in pairs(ZEX.List(S.units)) do
      if u.at and u.at <= t and not u.busy then CreateThread(function() S.Write(u) end) end
    end
  end
end)

-- When ZEX (or the server) stops, everything that is not written is written here, without pausing.
S.BeforeStop = {}
AddEventHandler('onResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() then return end
  local saved, lost = 0, 0
  Database.InPlace(function()
    for _, f in ipairs(S.BeforeStop) do
      local ok, err = pcall(f)
      if not ok then print(('^1before stopping: %s^7'):format(tostring(err))) end
    end
    local seen = {}
    for _, u in pairs(S.units) do
      if not seen[u] and (u.at or u.busy) then
        local g = groupOf(u)
        for _, v in ipairs(g) do seen[v] = true end
        local l = prepare(g)
        if l and (#l == 0 or Database.Transaction(l)) then saved = saved + #g else lost = lost + #g end
      end
    end
  end)
  if saved > 0 then print(('%d saved before stopping'):format(saved)) end
  if lost > 0 then print(('^1%d lost: the database does not answer, or an error is written above^7'):format(lost)) end
end)
