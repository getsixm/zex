-- The players: their record (what the database keeps) and the object given to other resources.
local Database, T, S = ZEX.Database, ZEX.Text, ZEX.Saving

-- OnLoad: f(record) reads its part in the database; returns false if it did not answer, or a
-- function to run once everything is read.
-- OnSave: f(record, list) adds its queries. OnClient: f(session), when the player gets their data.
local Players = { Methods = {}, Fields = {}, OnLoad = {}, OnSave = {}, OnClient = {} }
ZEX.Players = Players

local sessions = {}      -- player id → { src, identifier, name, object, record, inGame, late }
local records = S.units  -- identifier → record; kept after leaving as long as it is not written
local newcomers = {}     -- player id → true: they just joined, they must be placed
local ready = {}         -- player id → since when their scripts run
local left = {}          -- identifier → when they left the world: after a cut, their game joins again by itself
local CUT = 600000       -- milliseconds: after that, who comes back is placed like anyone who joins
Players.inGame = {}      -- player id → true: their character is in the world
local LONGEST = 300      -- seconds: after that, the server no longer waits for their game to say it

-- The license comes from the ZexM account of the player.
function Players.Identifier(src)
  for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
    if id:sub(1, 8) == 'license:' then return id end
  end
end

-- The player object ---------------------------------------------------------------------------------

local Methods, Fields = Players.Methods, Players.Fields

function Fields.source(s) return s.src end
function Fields.identifier(s) return s.identifier end
function Fields.name(s) return s.name end
function Fields.characterId(s) return s.record.id end

-- True as long as the player is here. An object kept after they leave changes nothing any more.
function Methods.isOnline(s) return sessions[s.src] == s end
function Methods.notify(s, ...) ZEX.Notify(s.src, ...) end
function Methods.triggerEvent(s, name, ...) TriggerClientEvent(name, s.src, ...) end
function Methods.kick(s, reason) DropPlayer(s.src, tostring(reason or '')) end
function Methods.getCoords(s) return ZEX.GetPlayerCoords(s.src) end
function Methods.setCoords(s, x, y, z, h)
  if type(x) ~= 'number' then x, y, z, h = x.x, x.y, x.z, x.h or x.w end
  ZEX.Teleport(s.src, x, y, z, h)
end

-- Free data of other resources, kept with the player: number, text, true/false or table.
function Methods.getMeta(s, name) return ZEX.Copy(s.record.meta[name]) end
function Methods.setMeta(s, name, value)
  if not Methods.isOnline(s) or type(name) ~= 'string' then return false end
  local clean = ZEX.Storable(value)
  if value ~= nil and clean == nil then return false end
  s.record.meta[name] = clean
  S.Change(s.record)
  return true
end

-- Writes now. Returns true when it is in the database. To call in a thread.
function Methods.save(s) return S.WriteNow(s.record) end

-- The identity of the character: { firstname, lastname, dateofbirth, sex }, or nil while it is not created.
local IDENTITY = { firstname = 32, lastname = 32, dateofbirth = 10, sex = 1 }
function Methods.getIdentity(s)
  local i = s.record.identity
  return i.dateofbirth ~= '' and ZEX.Copy(i) or nil
end
-- Changes what is given. The resource that calls has already checked the name and the date.
function Methods.setIdentity(s, new)
  if not Methods.isOnline(s) or type(new) ~= 'table' then return false end
  for name, v in pairs(new) do
    if not IDENTITY[name] or type(v) ~= 'string' or not utf8.len(v) or utf8.len(v) > IDENTITY[name] then return false, name end
  end
  for name, v in pairs(new) do s.record.identity[name] = v end
  S.Change(s.record)
  TriggerClientEvent('zex:identity', s.src, Methods.getIdentity(s))
  TriggerEvent('zex:identityChanged', s.src, Methods.getIdentity(s))
  return true
end

-- The look: a free table, written and read by the resource that draws the character.
function Methods.getSkin(s) return ZEX.Copy(s.record.skin) end
function Methods.setSkin(s, skin)
  local c = Methods.isOnline(s) and type(skin) == 'table' and ZEX.Storable(skin)
  if not c or #json.encode(c) > 60000 then return false end
  s.record.skin = c
  S.Change(s.record)
  return true
end

-- Loading -------------------------------------------------------------------------------------------

-- Everything that changes for this player, in one transaction: all, or nothing.
local function queries(r, l)
  local i = r.identity
  l[#l + 1] = { [[UPDATE zex_characters SET firstname = ?, lastname = ?, dateofbirth = ?, sex = ?, job = ?, job_grade = ?, on_duty = ?,
    skin = ?, metadata = ?, position = ?, death = ?, status = ?, licenses = ?, last_seen = ?, rev = ? WHERE id = ? AND rev <= ?]],
    { i.firstname, i.lastname, i.dateofbirth, i.sex, r.job.name, r.job.grade, r.job.duty and 1 or 0,
      r.skin and json.encode(r.skin) or '', json.encode(r.meta), r.position and json.encode(r.position) or '',
      r.death and json.encode(r.death) or '', r.status and json.encode(r.status) or '', r.licenses and json.encode(r.licenses) or '', os.time(), r.rev, r.id, r.rev } }
  for _, add in ipairs(Players.OnSave) do add(r, l) end
end

-- Under the level of the sea: a metro, a basement, or under the map. The height alone never says which one.
local SEA = -3.0
function Players.IsLow(p) return p ~= nil and p.z < SEA end

-- Records of before: some were kept under the map, and came back there each time. No ground was marked there: the last ground
-- known takes its place, or the arrival point, for the death too. Nothing else of the record changes.
function Players.Mend(r)
  local at = ZEX.Place(r.position)
  if not at or not r.position.air or r.position.water or not Players.IsLow(at) then return end
  local to = ZEX.Place(r.position.ground) or ZEX.StartPoint()
  r.position, r.mended = { x = to.x, y = to.y, z = to.z, h = to.h }, true   -- mended: written soon, even if they do not move
  if type(r.death) == 'table' and Players.IsLow(ZEX.Place(r.death)) then r.death.x, r.death.y, r.death.z, r.death.h = to.x, to.y, to.z, to.h end
  print(('^3Character %s was kept under the map (%.1f, %.1f, %.1f): put back at %.1f, %.1f, %.1f^7'):format(r.id, at.x, at.y, at.z, to.x, to.y, to.z))
end

-- The record of the account, created the first time. nil if the database did not answer.
-- name: nil if the player is away. wanted: the number of the character; nil: the last one they played.
local function readRecord(id, name, wanted)
  local l = Database.Read('SELECT user_group, last_character FROM zex_users WHERE identifier = ?', { id })
  if not l then return nil end
  local user = l[1]
  if not user then
    user = { user_group = 'user', last_character = 0 }
    if not Database.Read('INSERT IGNORE INTO zex_users (identifier, user_group, name, last_seen) VALUES (?, ?, ?, ?)',
      { id, user.user_group, name, os.time() }) then return nil end
  elseif name then
    Database.Read('UPDATE zex_users SET name = ?, last_seen = ? WHERE identifier = ?', { name, os.time(), id })
  end

  l = Database.Read([[SELECT id, firstname, lastname, dateofbirth, sex, accounts, job, job_grade, on_duty, position, metadata, skin, death, status, licenses, rev
    FROM zex_characters WHERE identifier = ? ORDER BY id = ? DESC, id LIMIT 1]], { id, wanted or user.last_character })
  if not l then return nil end
  local row, isNew = l[1], false
  if not row then
    isNew = true
    local number = Database.Insert("INSERT INTO zex_characters (identifier, firstname, lastname, dateofbirth, created_at) VALUES (?, ?, '', '', ?)",
      { id, name, os.time() })
    if not number then return nil end
    row = { id = number, rev = 0 }
  end

  local r = {
    key = id, queries = queries, keep = function(r) return r.session ~= nil end,
    identifier = id, id = row.id, rev = row.rev, written = row.rev, group = user.user_group,
    identity = { firstname = row.firstname or name, lastname = row.lastname or '', dateofbirth = row.dateofbirth or '', sex = row.sex or 'm' },
    job = { name = row.job or 'unemployed', grade = row.job_grade or 0, duty = row.on_duty ~= 0 },
    meta = ZEX.ReadJson(row.metadata) or {}, position = ZEX.ReadJson(row.position), skin = ZEX.ReadJson(row.skin),
    death = ZEX.ReadJson(row.death), status = ZEX.ReadJson(row.status), licenses = ZEX.ReadJson(row.licenses), oldAccounts = ZEX.ReadJson(row.accounts),
    isNew = isNew,   -- the first time this account joins
  }
  Players.Mend(r)
  local after = {}
  for _, load in ipairs(Players.OnLoad) do
    local f = load(r)
    if f == false then return nil end
    after[#after + 1] = f
  end
  r.written = r.rev   -- all is read: what changes after this line must be written
  for _, f in ipairs(after) do f() end
  return r
end

-- One reading at a time per account: a player who leaves and comes back while it loads finds the
-- same record, never a second one.
local readings = {}   -- identifier → promise of the reading
local function recordOf(id, name)
  if records[id] then return records[id] end
  if readings[id] then
    if not Citizen.Await(readings[id]) then return nil end
    return recordOf(id, name)   -- it may have left the memory meanwhile: ask again
  end
  local p = promise.new()
  readings[id] = p
  local ok, r = pcall(readRecord, id, name)
  if not ok then print(('^1%s^7'):format(tostring(r))); r = nil end
  records[id], readings[id] = r, nil
  p:resolve(r or false)
  return r
end

-- The record of an account that is away, read for one change; nil and why: 'account', 'database'. The change writes it
-- and it leaves the memory; without a change: ZEX.Saving.Forget. In a thread.
function Players.Fetch(id)
  local l = Database.Read('SELECT c.id FROM zex_characters c JOIN zex_users u ON u.identifier = c.identifier WHERE c.identifier = ? LIMIT 1', { id })
  if not l or not l[1] then return nil, l and 'account' or 'database' end
  local r = recordOf(id)
  return r, not r and 'database' or nil
end

-- The record of an account if it is in memory, after the reading going on if there is one. In a thread.
function Players.Record(id)
  while readings[id] do Citizen.Await(readings[id]) end
  return records[id]
end

local function shortName(src)
  local name = tostring(GetPlayerName(src) or ('Player ' .. src)):gsub('[\0-\31\127~^<>]', '')
  local after = utf8.len(name) and utf8.offset(name, 33)   -- 32 letters at most, like the column
  return after and name:sub(1, after - 1) or name:sub(1, 128)
end

-- Death first: a dead player must not look alive, even for an instant.
local function sendAll(s)
  ZEX.Death.Tell(s.src)
  TriggerClientEvent('zex:loaded', s.src, s.object.toData())
  for _, f in ipairs(Players.OnClient) do f(s) end
end

-- Their record, once nobody plays it any more. Someone cut off who comes back at once: the engine closes their old connection
-- when their new game arrives, and that leaving is written in the record first. Usually there is nothing to wait for.
-- nil if the database did not answer; nil and true if the other one is still there.
local LEAVING = 20000   -- ms: more than the silence after which the engine counts a player as gone (15 s)
local function freeRecord(s)
  local limit = GetGameTimer() + LEAVING
  while true do
    local r = recordOf(s.identifier, s.name)   -- asked again each time: once written, it may have left the memory
    if not r or not r.session or sessions[s.src] ~= s then return r end
    if GetGameTimer() > limit then return nil, true end
    Wait(100)
  end
end

local waits = {}   -- player id → true: their record is asked for again in a moment
-- Opens the session of a player who is here. Nothing if it is already loaded or without a database.
local function load(src)
  if not Database.ready or sessions[src] or not DoesPlayerExist(src) then return end
  local id = Players.Identifier(src)
  if not id then return DropPlayer(src, T('no_identity')) end
  -- They connected while the database did not answer: their character is not read.
  local refusal = ZEX.Bans.Refusal(src, id)
  if refusal then return DropPlayer(src, refusal) end
  local s = { src = src, identifier = id, name = shortName(src) }
  sessions[src] = s   -- taken before waiting for the database: two requests do not make two sessions

  local r, taken = freeRecord(s)
  if sessions[src] ~= s then   -- left while it was loading
    if r then S.Forget(r) end
    return
  end
  if taken then   -- two at once on the same record: never
    sessions[src] = nil
    return DropPlayer(src, T('already_here'))
  end
  if not r then
    sessions[src] = nil
    if waits[src] then return end
    waits[src] = true
    return SetTimeout(5000, function() waits[src] = nil load(src) end)
  end
  r.session, s.record = s, r
  s.object = ZEX.Protect(s, Fields, Methods)
  s.inGame = Players.inGame[src]
  s.late = newcomers[src] == false   -- already placed, while the database did not answer
  ZEX.Ranks.Seed(s)
  print(('%s (%d): %s, rank %s'):format(s.name, src, id, s.object.group))
  ZEX.Ranks.SayOwner(src)
  ZEX.Death.Restore(s)
  sendAll(s)
  TriggerEvent('zex:playerLoaded', src, s.object)
  ZEX.WhenReady(src)
end

-- Another character of the same account (modules/characters). In a thread. The new record is read first, and the
-- change is done in one go: at any moment the session has one whole record, and nothing given meanwhile is lost.
-- Returns true, or false and why: 'left', 'database'. Refused: the player keeps the character they have.
function Players.Switch(s, wanted)
  local old = s.record
  local ok, r = pcall(readRecord, s.identifier, s.name, wanted)
  if not ok then print(('^1%s^7'):format(tostring(r))) end
  if not ok or not r then return false, 'database' end
  local I = ZEX.Inventories
  local function no(why)
    if I and r.inventory then I.Release(r.inventory) end
    return false, why
  end
  if r.id ~= wanted then return no('database') end
  -- Everything of the old one is in the database, its bags too: true, or false if it is not yet.
  local function written()
    local l = { old }
    if I and old.inventory then
      for _, bag in pairs(I.all) do if bag.parent == old.inventory then l[#l + 1] = bag.unit end end
    end
    for _, u in ipairs(l) do if u.written < u.rev then return false, u end end
    return true
  end
  local function write()
    local limit = GetGameTimer() + 15000
    while true do
      local all, u = written()
      if all then return true end
      if GetGameTimer() > limit or not S.WriteNow(u) then return false end
    end
  end
  Players.ReadPosition(s)
  if not write() then return no('database') end
  TriggerEvent('zex:characterLeaving', s.src, old.id)   -- what they hold and what is open: it can change the record
  if not write() then return no('database') end
  local function choose(id) return Database.Update('UPDATE zex_users SET last_character = ? WHERE identifier = ?', { id, s.identifier }) end
  if not choose(wanted) then return no('database') end
  if not write() then   -- something was given to them in that instant, and the database stopped answering
    choose(old.id)
    return no('database')
  end
  if sessions[s.src] ~= s then return no('left') end
  -- From here to the end, no pause.
  if I and old.inventory then I.Release(old.inventory) end
  old.session, old.at = nil, nil
  records[s.identifier] = r
  r.session, s.record = s, r
  r.isNew = r.position == nil
  s.late = false
  -- Their place is read again once their game has moved them.
  s.inGame, s.height, s.fresh, s.solid, s.doubt = nil, nil, nil, nil, nil
  SetTimeout(8000, function() if sessions[s.src] == s then s.inGame = Players.inGame[s.src] end end)
  ZEX.Death.Forget(s.src)
  ZEX.Death.Restore(s)
  sendAll(s)
  if ZEX.SendCommands then ZEX.SendCommands(s.src) end
  if ZEX.PlaceArrival then ZEX.PlaceArrival(s.src, r) end
  return true
end

-- Someone in the world without their data: after a cut, a game joins again by itself under another number, and its first
-- message can be lost. The server does not wait for it. Also asked by the first command that needs the data (outage.lua).
function Players.LoadMissing(src)
  if Database.ready and not sessions[src] and not waits[src] and DoesPlayerExist(src) then CreateThread(function() load(src) end) end
end
CreateThread(function()
  local since = {}
  while true do
    Wait(3000)
    local now, seen = GetGameTimer(), {}
    if Database.ready then
      for _, id in ipairs(GetPlayers()) do
        local src = tonumber(id)
        if src and not sessions[src] and not waits[src] and (ready[src] or ZEX.GetPlayerCoords(src)) then
          seen[src] = since[src] or now
          if now - seen[src] >= 5000 then
            seen[src] = now
            print(('^3%s (%d): in the world without their data, it is read now^7'):format(GetPlayerName(src) or '?', src))
            Players.LoadMissing(src)
          end
        end
      end
    end
    since = seen
  end
end)

-- What the game of the player receives.
function Methods.toData(s)
  local labels = {}
  for name in pairs(Config.Accounts) do labels[name] = ZEX.AccountLabel(name) end
  return {
    source = s.src, name = s.name, characterId = s.record.id, group = s.object.group,
    identity = s.object.getIdentity(), job = s.object.job, accounts = s.object.getAccounts(), accountLabels = labels,
  }
end

-- Joining and leaving -------------------------------------------------------------------------------

AddEventHandler('playerConnecting', function(name, refuse)
  local src = source
  if not Config.JoinWithoutDatabase and not Database.ready then refuse(Database.Refusal(name)); return CancelEvent() end
  local id = Players.Identifier(src)
  if not id then refuse(T('no_identity')); return CancelEvent() end
  -- The same player who comes back before the server saw them leave: let in, their old connection closes when their game
  -- arrives. Another name on the same license (a server without accounts): two players, and only one can have the record.
  local r = records[id]
  local other = r and r.session and r.session.src
  if other and other ~= src and DoesPlayerExist(other) and GetPlayerName(other) ~= name then
    refuse(T('already_here'))
    CancelEvent()
  end
end)

AddEventHandler('playerJoining', function()
  newcomers[tonumber(source)] = true
end)

-- Called when the scripts of the player run, then when their record is here. While the database has not
-- said yes or no (the start of the server), they wait: their last place is in it.
function ZEX.WhenReady(src)
  if not ready[src] then return end
  if newcomers[src] and (sessions[src] and sessions[src].record or Database.silent) then
    newcomers[src] = false
    if ZEX.PlaceArrival then ZEX.PlaceArrival(src, sessions[src] and sessions[src].record) end
  end
  if ZEX.SendCommands then ZEX.SendCommands(src) end
end

RegisterNetEvent('zex:ready', function(here)
  local src = source
  -- Back from a cut: their character never left the world, it stays where it is. Their game says it, and it counts only if the
  -- server saw this account play here a moment ago.
  if here == true and newcomers[src] and not ready[src] then
    local id = Players.Identifier(src)
    if id and left[id] and GetGameTimer() - left[id] < CUT then newcomers[src] = nil end
  end
  ready[src] = ready[src] or GetGameTimer()
  TriggerClientEvent('zex:settings', src, {
    language = Config.Language, texts = ZEX.PlayerTexts(),
    notify = Config.Notify, resources = ZEX.Resources(), accent = Config.Notify.Accent,
    waypoint = ZEX.Module('waypoint') == true,
    nametags = ZEX.NameTags and ZEX.NameTags() or nil,
    elevators = ZEX.Elevators and ZEX.Elevators(src) or nil,
    mapnames = ZEX.MapNames(src), linkNames = ZEX.LinkNames(),
    noWeapons = ZEX.WeaponsStopped and ZEX.WeaponsStopped() or nil,
    -- Nothing will place them: ZEX does not do it, or they were playing before this start of ZEX.
    arrived = not ZEX.Module('spawn') or newcomers[src] == nil,
  })
  local s = sessions[src]
  if s and s.record then sendAll(s) else load(src) end
  ZEX.WhenReady(src)
end, { debit = 1 })

local function enter(src)
  Players.inGame[src] = true
  if sessions[src] then sessions[src].inGame = true end
end
RegisterNetEvent('zex:inGame', function() enter(source) end, { debit = 1 })

-- A game that never says it would never be hungry and never die. After LONGEST, the server only trusts what it reads: a
-- living character, somewhere in the world. Who is still loading has none.
CreateThread(function()
  while true do
    Wait(5000)
    for src, since in pairs(ready) do
      if not Players.inGame[src] and GetGameTimer() - since >= LONGEST * 1000 and ZEX.GetPlayerCoords(src) and GetEntityHealth(GetPlayerPed(src)) > 0 then
        enter(src)
        print(('^3%s (%d): their game never said they are in the world. It has been %d s: ZEX counts them in.^7'):format(GetPlayerName(src), src, LONGEST))
      end
    end
  end
end)

AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  local s = sessions[src]
  local now, id = GetGameTimer(), s and s.identifier or Players.Identifier(src)
  for k, at in pairs(left) do if now - at >= CUT then left[k] = nil end end
  if id and Players.inGame[src] then left[id] = now end
  if s and s.record then
    Players.ReadPosition(s)
    ZEX.Death.Leaving(s)
    TriggerEvent('zex:playerDropped', src, s.object)
  end
  ZEX.Death.Forget(src)
  sessions[src], newcomers[src], ready[src], Players.inGame[src] = nil, nil, nil, nil
  local r = s and s.record
  if not r then return end
  r.session = nil
  if r.at then r.at = 0 else S.Forget(r) end
end)

table.insert(S.BeforeStop, function()
  for _, s in pairs(sessions) do if s.record then Players.ReadPosition(s); ZEX.Death.Leaving(s) end end
end)

-- The position --------------------------------------------------------------------------------------

-- Read by the server, never received from the player. nil if it is not known.
ZEX.Publish('GetPlayerCoords', function(src)
  local ped = GetPlayerPed(src)
  if not ped or ped == 0 then return nil end
  local p = GetEntityCoords(ped)
  if math.abs(p.x) < 1.0 and math.abs(p.y) < 1.0 then return nil end
  return p, GetEntityHeading(ped)
end)

-- Hidden from the others by /watch or /noclip: a script must not pick them as the closest player.
ZEX.Publish('IsUnseen', function(src) return ZEX.HasUnseen ~= nil and ZEX.HasUnseen(tonumber(src)) end)

-- The server orders the move: it is not taken for cheating.
ZEX.Publish('Teleport', function(src, x, y, z, h)
  SixM.TeleportPlayer(src, x + 0.0, y + 0.0, z + 0.0)
  if h then TriggerClientEvent('zex:heading', src, h + 0.0) end
end)

local function round(n) return math.floor(n * 100 + 0.5) / 100 end
-- { x, y, z, h } of a player, rounded for the database, or nil.
function Players.Where(src)
  local p, h = ZEX.GetPlayerCoords(src)
  return p and { x = round(p.x), y = round(p.y), z = round(p.z), h = round(h or 0.0) } or nil
end

-- The last place that had a ground, for who falls under the map or dies in the water. nil: none is known.
-- s.fresh: the last reading on a ground; s.solid: the one before; s.doubt: the place in the record may have no ground.
local function clean(p) return p and { x = p.x, y = p.y, z = p.z, h = p.h } or nil end
function Players.Ground(s)
  local old = s.record.position
  if s.fresh or s.solid then return clean(s.fresh or s.solid) end
  if not old or s.doubt then return nil end
  if old.air or old.water then return clean(old.ground) end
  return clean(old)
end

-- The game of the player says if there is ground just below; the place itself is always read here.
-- lost: 'under' the map, or in the 'water' (client/player.lua). It can only send them back to their own last ground.
local STALE = 1500   -- milliseconds: read just before their game said that they fell, it may be under the map already
RegisterNetEvent('zex:air', function(yes, lost)
  local s = sessions[source]
  if not s then return end
  s.air, s.lost = yes == true, (lost == 'under' or lost == 'water') and lost or nil
  if s.lost == 'under' and s.fresh and GetGameTimer() - s.freshAt < STALE then
    s.fresh = nil
    s.doubt = not s.solid or nil
  end
  if s.lost and s.record then ZEX.Death.Lost(s) end
end, { debit = 5 })

-- Without an answer: more than 5 m up or down since the last reading is not walking. The reading when they
-- leave comes soon after another: it can only add to it.
local function inAir(s, z)
  if s.air ~= nil then return s.air end
  local now, last = GetGameTimer(), s.height
  local moved = last ~= nil and math.abs(z - last.z) > 5.0
  if last and now - last.at < Config.PositionEvery * 900 then return moved or last.air end
  s.height = { z = z, at = now, air = moved }
  return s.height.air
end

-- air: they were flying or falling, there is no ground there; water: they swam. ground is then the last place that had some.
-- Under the map: that last ground is kept, never where they fell.
function Players.ReadPosition(s)
  if not s.inGame then return end
  local from = ZEX.WatchedFrom and ZEX.WatchedFrom(s.src)   -- /watch: where they really are, not on the player they watch
  local p, old = from and { x = from.x, y = from.y, z = from.z, h = from.h } or Players.Where(s.src), s.record.position
  if not p then return end
  p.air, p.water = inAir(s, p.z) or nil, s.lost == 'water' or nil
  local ground = Players.Ground(s)
  if s.lost == 'under' and ground then p = ground
  elseif p.air or p.water then p.ground = ground
  else
    s.solid, s.fresh, s.freshAt, s.doubt = s.fresh or s.solid, clean(p), GetGameTimer(), nil
    if s.air == false then ZEX.Death.OnGround(s, p) end
  end
  if old and old.air == p.air and old.water == p.water and #(vector3(old.x, old.y, old.z) - vector3(p.x, p.y, p.z)) < 1.0 then return end
  s.record.position = p
  S.Change(s.record, 60000)
end

CreateThread(function()
  while true do
    Wait(math.floor(Config.PositionEvery * 1000))
    for _, s in pairs(sessions) do if s.record then Players.ReadPosition(s) end end
  end
end)

-- For the other resources ---------------------------------------------------------------------------

function Players.Session(src)
  local s = sessions[tonumber(src)]
  return s and s.record and s or nil
end

function Players.Sessions()
  local l = {}
  for _, s in pairs(sessions) do if s.record then l[#l + 1] = s end end
  return l
end

-- The player object, or nil if their data is not loaded (yet).
ZEX.Publish('GetPlayer', function(src)
  local s = Players.Session(src)
  return s and s.object
end)

ZEX.Publish('GetPlayers', function()
  local l = {}
  for _, s in pairs(sessions) do if s.record then l[#l + 1] = s.object end end
  return l
end)

ZEX.Publish('GetPlayerByIdentifier', function(id)
  local r = records[id]
  return r and r.session and r.session.object or nil
end)

ZEX.Publish('GetPlayerByCharacterId', function(id)
  for _, s in pairs(sessions) do if s.record and s.record.id == id then return s.object end end
end)

-- 'ok' or 'no_database'.
-- The database does not answer: the players who wait are placed without it.
function Players.PlaceAll()
  for _, src in ipairs(GetPlayers()) do ZEX.WhenReady(tonumber(src)) end
end

function Players.LoadPresent()
  for _, src in ipairs(GetPlayers()) do
    local id = tonumber(src)
    CreateThread(function() load(id) end)
  end
end
