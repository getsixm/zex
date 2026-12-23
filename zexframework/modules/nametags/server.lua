-- The names above the heads. The server says which text each player has; their game draws it.
--   Config.NameTags.Show = 'character'   first name and last name (no character yet: no name)
--                          'id'          the number of the player
--                          'name'        the name of their SixM account
if not ZEX.Module('nametags') then return end
local KIND = Config.NameTags.Show
local labels = {}   -- player → text; nothing for a player without a name to show

local function labelOf(src)
  if KIND == 'id' then return tostring(src) end
  local p = KIND == 'character' and ZEX.GetPlayer(src)
  local i = p and p.getIdentity()
  local text = i and ('%s %s'):format(i.firstname or '', i.lastname or ''):match('^%s*(.-)%s*$') or ''
  return text ~= '' and text or nil
end

-- Sent only when it changes.
local function refresh(src)
  if KIND == 'name' or not DoesPlayerExist(src) then return end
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
  if KIND ~= 'name' then for _, id in ipairs(GetPlayers()) do refresh(tonumber(id)) end end
  local list = {}
  for id, text in pairs(labels) do list[#list + 1] = { id = id, text = text } end
  return { show = KIND, distance = Config.NameTags.Distance, max = Config.NameTags.Max, list = list }
end

ZEX.Command('nametag', function(src)
  if src == 0 then return ZEX.Answer(src, ZEX.Text('in_game_only'), 'error') end
  TriggerClientEvent('zex:nametags', src)
end)
