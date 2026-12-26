-- The names above the heads. The server says which text each player has; their game draws it.
--   Config.NameTags.Show = 'character'   first name and last name (no character yet: no name)
--                          'id'          the number of the player
--                          'name'        the name of their ZexM account
--   Config.NameTags.Number, Health, Voice   the number before it, a health bar, another colour while they talk
--   Config.NameTags.CanHide      /nametag, for the player who types it
if not ZEX.Module('nametags') then return end
local KIND = Config.NameTags.Show
local MORE = Config.NameTags.Number or Config.NameTags.Health or Config.NameTags.Voice
local PLAIN = KIND == 'name' and not MORE   -- the name of the account alone: ZexM knows it already
local labels = {}   -- player → text; nothing for a player without a name to show

-- The script that wrote the names before this part. While it runs, it alone shows them: never two names on one head.
local OLD = 'zex_nametags'
local waits = false
local function hold(on)
  if on == waits then return end
  waits = on
  if on then print(('^3%s runs: ZEX shows no name, to never have two. Remove it from server.cfg.^7'):format(OLD)) end
  TriggerClientEvent('zex:nametagsWait', -1, on)
end
-- 'error': one of its scripts is wrong, but its names may still be there.
local runs = GetResourceState(OLD) == 'started' or GetResourceState(OLD) == 'error'
local function starts(name)
  if name ~= OLD then return end
  runs = true
  hold(true)
end
AddEventHandler('onResourceStarting', starts)   -- before its first name
AddEventHandler('onResourceStart', starts)
AddEventHandler('onResourceStop', function(name)
  if name ~= OLD then return end
  runs = false
  SetTimeout(1000, function() hold(runs) end)   -- once its own names are gone
end)
hold(runs)

local function nameOf(src)
  if KIND == 'name' then return GetPlayerName(src) end
  local p = KIND == 'character' and ZEX.GetPlayer(src)
  local i = p and p.getIdentity()
  local text = i and ('%s %s'):format(i.firstname or '', i.lastname or ''):match('^%s*(.-)%s*$') or ''
  return text ~= '' and text or nil
end
local function labelOf(src)
  if KIND == 'id' then return tostring(src) end
  local name = nameOf(src)
  local shown = ZEX.ShownName(src, name)
  if shown ~= name then return shown end   -- a link: only the number
  if PLAIN then return nil end               -- ZexM writes it
  if not Config.NameTags.Number then return name end
  return name and ('[%d] %s'):format(src, name) or ('[%d]'):format(src)
end

-- Sent only when it changes.
local function refresh(src)
  if not DoesPlayerExist(src) then return end
  local now = labelOf(src)
  if labels[src] == now then return end
  labels[src] = now
  TriggerClientEvent('zex:nametag', -1, src, now or false)
end
AddEventHandler('playerJoining', function() refresh(tonumber(source)) end)   -- their number is known at once
AddEventHandler('zex:playerLoaded', refresh)
AddEventHandler('zex:characterSwitched', refresh)
AddEventHandler('zex:identityChanged', refresh)
AddEventHandler('playerDropped', function()
  local src = tonumber(source)
  if labels[src] then TriggerClientEvent('zex:nametag', -1, src, false) end
  labels[src] = nil
end)

-- The scripts of a player are there: what they need to start.
function ZEX.NameTags()
  for _, id in ipairs(GetPlayers()) do refresh(tonumber(id)) end
  local list = {}
  for id, text in pairs(labels) do list[#list + 1] = { id = id, text = text } end
  local more = Config.NameTags
  return { show = PLAIN and 'name' or KIND == 'name' and 'account' or KIND, health = more.Health, voice = more.Voice and more.VoiceColor or nil, distance = Config.NameTags.Distance, max = Config.NameTags.Max, hide = Config.NameTags.CanHide, wait = waits, list = list }
end

if not Config.NameTags.CanHide then return end
ZEX.Command('nametag', function(src)
  if src == 0 then return ZEX.Answer(src, ZEX.Text('in_game_only'), 'error') end
  TriggerClientEvent('zex:nametags', src)
end)
