-- The name of a player on the map: Config.MapName.
--   'character'   first name and last name (no character yet: their ZexM name)
--   'account'     their ZexM name: ZexM writes it by itself, nothing is sent
-- A name with a link (config.lua of chat: LinksElsewhere) is replaced by the number of the player.
-- A player always receives their own name. The names of the others only leave when their points are shown (6m_mp_reperes).
local names = {}   -- player → the name of their character
local told = {}    -- player → true: the others have a name for them, to take back even once the points are hidden

local YES = { ['1'] = true, on = true, oui = true, ['true'] = true }   -- as ZexM reads it
local function shown() return YES[GetConvar('6m_mp_reperes', '0'):gsub('[%s"]', ''):lower()] == true end

local function nameOf(src)
  local p = Config.MapName == 'character' and ZEX.GetPlayer(src)
  local i = p and p.getIdentity()
  local text = i and ('%s %s'):format(i.firstname or '', i.lastname or ''):gsub('~', ''):match('^%s*(.-)%s*$') or ''
  if text ~= '' then return ZEX.ShownName(src, text) end
  local account = GetPlayerName(src)   -- ZexM writes it by itself, except a link
  local shown = ZEX.ShownName(src, account)
  return shown ~= account and shown or nil
end

local function tell(src)
  local all = names[src] and shown() or not names[src] and told[src]
  told[src] = names[src] and (all or told[src]) or nil
  TriggerClientEvent('zex:mapname', all and -1 or src, src, names[src] or false)
end

local function refresh(src)
  local now = DoesPlayerExist(src) and nameOf(src) or nil
  if names[src] == now then return end
  names[src] = now
  tell(src)
end
AddEventHandler('playerJoining', function() refresh(tonumber(source)) end)
AddEventHandler('zex:playerLoaded', refresh)
AddEventHandler('zex:characterSwitched', refresh)
AddEventHandler('zex:identityChanged', refresh)
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  if told[src] then TriggerClientEvent('zex:mapname', -1, src, false) end
  names[src], told[src] = nil, nil
end)

-- The accounts whose name is a link: the games of the others write the number (ZEX.ShownName there).
local links = {}
local function mark(src)
  local name = GetPlayerName(src)
  local now = name and ZEX.ShownName(src, name) ~= name or nil
  if links[src] == now then return end
  links[src] = now
  TriggerClientEvent('zex:linkName', -1, src, now or false)
end
AddEventHandler('playerJoining', function() mark(tonumber(source)) end)
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  if links[src] then links[src] = nil TriggerClientEvent('zex:linkName', -1, src, false) end
end)
function ZEX.LinkNames()
  for _, id in ipairs(GetPlayers()) do mark(tonumber(id)) end
  return ZEX.Keys(links)
end

-- The scripts of a player are there: what they need to start.
function ZEX.MapNames(src)
  local list, all = {}, shown()
  for id, text in pairs(names) do
    if all or id == src then list[#list + 1] = { id = id, text = text } end
    told[id] = told[id] or all or nil
  end
  return list
end

-- The points of the others, turned on while they play.
AddConvarChangeListener('6m_mp_reperes', function()
  if shown() then for src in pairs(names) do tell(src) end end
end)
