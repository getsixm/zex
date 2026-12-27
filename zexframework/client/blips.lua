-- The markers of the map (blips), sorted in the 9 categories on the left.
--
--   local blip = ZEX.CreateBlip({
--     name = 'Supermarket',
--     style = 'blip_style_store',          -- a name of the blip catalogue (optional)
--     coords = vector3(x, y, z),
--     category = 'exploration',            -- a name or a number of the list below (optional)
--   })
--
-- Also optional, all from the blip catalogue:
--   icon      the name of the icon ('blip_store_gun') or its ZexM number (161)
--   color     the number of the colour, from 1 to 82
--   modifier  a setting of the game, by its name
--   shortRange  true: a far blip does not stay on the edge of the minimap, it comes back when it is near enough to be drawn there.
--               A number: the same, at this distance in metres. The large map always shows it. For a shop or a garage, not for a destination.
-- A blip goes away when the resource that created it stops.

-- In the order of the screen, from top to bottom: the number is the one ZexM uses.
local CATEGORIES = {
  { name = 'Personal' },
  { name = 'Story', others = { 'mission' } },            -- shows all the blips
  { name = 'Heists', others = { 'bank', 'money' } },
  { name = 'Activities', others = { 'activity', 'sport', 'leisure' } },
  { name = 'Exploration', others = { 'explore' } },
  { name = 'Vehicles' },
  { name = 'Ammu-Nation', others = { 'weapon' } },
  { name = 'Style', others = { 'clothes' } },
  { name = 'Food and drinks', others = { 'food', 'drink', 'restaurant' } },
}

local function simple(name)
  return (tostring(name):lower():gsub('[^%w]', ''):gsub('s$', ''))
end

local known = {}
for i, c in ipairs(CATEGORIES) do
  known[simple(c.name)] = i
  for _, a in ipairs(c.others or {}) do known[simple(a)] = i end
end

-- { { number = 1, name = 'Personal' }, … }
ZEX.Publish('GetBlipCategories', function()
  local l = {}
  for i, c in ipairs(CATEGORIES) do l[i] = { number = i, name = c.name } end
  return l
end)

local COLOURS = 82   -- numbered by ZexM; a number never changes
local function whole(v) return math.tointeger(tonumber(v)) end

local function numberOf(category)
  local n = whole(category)
  return n and CATEGORIES[n] and n or known[simple(category)]
end

local created = {}   -- blip → the resource that created it

-- Returns the blip, or nil if `coords` is missing.
ZEX.Publish('CreateBlip', function(d)
  local who = GetInvokingResource() or GetCurrentResourceName()
  local at = type(d) == 'table' and d.coords
  local x, y, z
  if ({ table = 1, vector3 = 1, vector4 = 1, userdata = 1 })[type(at)] then x, y, z = tonumber(at.x), tonumber(at.y), tonumber(at.z) end
  if not (x and y and z) then
    print(('^1%s: CreateBlip needs coords = vector3(x, y, z)^7'):format(who))
    return nil
  end
  -- An icon without a style: this style shows it alone, without circle or dot (seen in the game).
  local style = d.style or d.icon and 'blip_style_center'
  local blip = style and BlipAddForCoords(style, x, y, z) or AddBlipForCoord(x, y, z)
  created[blip] = who
  if d.icon then SetBlipSprite(blip, whole(d.icon) or d.icon) end
  if d.modifier then BlipAddModifier(blip, d.modifier) end
  if d.color ~= nil then
    local n = whole(d.color)
    if n and n >= 1 and n <= COLOURS then
      SetBlipColour(blip, n)
    else
      print(('^3%s: CreateBlip: the colour "%s" does not exist. Write a number from 1 to %d, from the catalogue^7'):format(who, tostring(d.color), COLOURS))
    end
  end
  if d.shortRange then
    local m = d.shortRange ~= true and tonumber(d.shortRange) or nil
    if d.shortRange == true or m and m > 0 then
      SetBlipAsShortRange(blip, true, m)
    else
      print(('^3%s: CreateBlip: shortRange = %s is wrong. Write true, or a distance in metres^7'):format(who, tostring(d.shortRange)))
    end
  end
  if d.name then
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(tostring(d.name))
    EndTextCommandSetBlipName(blip)
  end
  if d.category ~= nil then
    local n = numberOf(d.category)
    if n then
      SetBlipCategory(blip, n)
    else
      local names = {}
      for i, c in ipairs(CATEGORIES) do names[i] = i .. ' ' .. c.name end
      print(('^3%s: CreateBlip: the category "%s" does not exist. The categories: %s^7'):format(who, tostring(d.category), table.concat(names, ', ')))
    end
  end
  return blip
end)

ZEX.Publish('RemoveBlip', function(blip)
  if not created[blip] then return false end
  created[blip] = nil
  RemoveBlip(blip)
  return true
end)

AddEventHandler('onResourceStop', function(resource)
  for blip, who in pairs(created) do
    if who == resource or resource == GetCurrentResourceName() then created[blip] = nil; RemoveBlip(blip) end
  end
end)
