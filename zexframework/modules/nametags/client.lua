-- The names above the heads, in the game of this player. ZexM draws them; here we only say what changed.
--
-- The functions of ZexM, all in this place. names = false: a player without a text has no name, so the
-- name of an account is never shown while characters or numbers are.
local Engine = {
  ready = type(ZexM) == 'table' and ZexM.SetNameTags ~= nil and ZexM.SetNameTag ~= nil,
  on = function(s) ZexM.SetNameTags({ distance = s.distance, max = s.max, names = s.show == 'name' }) end,
  off = function() ZexM.SetNameTags(false) end,
  one = function(id, text, style) ZexM.SetNameTag(id, text, style) end,   -- nil: no text any more
}
local KEY = 'nametags'   -- what this player chose, kept between two sessions

local settings           -- nil: the module is off
local labels = {}        -- player → text
local shown = false
local waits = false        -- another script shows the names: server.lua

-- NameTags.Health: ZexM draws the bar. NameTags.Voice: the colour of the name while its player talks.
local WHITE = { 255, 255, 255 }
local talking, colour = {}, nil   -- colour: nil without NameTags.Voice
local function one(id)
  local text = labels[id]
  local style = text and (settings.health or talking[id]) and { color = talking[id] and colour or WHITE, bar = settings.health and WHITE or nil } or nil
  Engine.one(id, text, style)
end

local function show()
  shown = true
  Engine.on(settings)
  for id in pairs(labels) do one(id) end
end
-- Only a name whose player starts or stops talking is drawn again.
local listening = false
local function listen()
  if listening or not colour or not ZexM.IsPlayerTalking then return end
  listening = true
  CreateThread(function()
    while true do
      Wait(150)
      if shown then
        for id in pairs(labels) do
          local now = ZexM.IsPlayerTalking(id) == true or nil
          if now ~= talking[id] then talking[id] = now one(id) end
        end
      end
    end
  end)
end
-- Both: a text given to one player stays on the screen even when the names of all are off.
local function hide()
  shown = false
  Engine.off()
  for id in pairs(labels) do Engine.one(id, nil) end
end

-- Shown, unless this player hid them and may do so.
local function refresh()
  local wanted = settings ~= nil and not waits and not (settings.hide and GetResourceKvpString(KEY) == 'off')
  if wanted ~= shown then (wanted and show or hide)() end
end

RegisterNetEvent('zex:settings', function(s)
  local new = s.nametags
  if not new then return end
  if not Engine.ready then
    return print('^3zexframework: this version of ZexM has no names above the heads. Update ZexM, or write nametags = false in Config.Modules.^7')
  end
  settings, waits = new, new.wait
  for _, p in ipairs(new.list) do labels[p.id] = p.text end
  local n = new.voice and tonumber(new.voice:sub(2), 16)
  colour = n and { n >> 16, n >> 8 & 255, n & 255 } or nil
  listen()
  if shown then show() end   -- sent again: what changed
  refresh()
end)

RegisterNetEvent('zex:nametagsWait', function(on)
  waits = on
  refresh()
end)

RegisterNetEvent('zex:nametag', function(id, text)
  if not settings then return end
  labels[id] = text or nil
  if not text then talking[id] = nil end
  if shown then one(id) end
end)

RegisterNetEvent('zex:nametags', function()
  if not settings or waits then return end
  SetResourceKvp(KEY, shown and 'off' or 'on')
  refresh()
  ZEX.Notify(ZEX.Text(shown and 'nametags_on' or 'nametags_off'))
end)
