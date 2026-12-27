-- The texts of every ZEX script, in the language of config.lua: locales/<language>.lua, one part per
-- script. Only this language and English are read; English fills what is missing.
--
-- Your words come first, and an update never erases them. In config.lua:
--   Config.Texts = {
--     refused = 'No.',                              -- a text of zexframework
--     zex_inventory = { window_title = 'Bag' },     -- a text of another script
--     items = { water = 'Spring water' },           -- the name of an item
--   }
local RES = GetCurrentResourceName()

-- The parts of one file, or {} and what is wrong.
function ZEX.ReadLanguage(language)
  local file = 'locales/' .. language .. '.lua'
  local f, err = load(LoadResourceFile(RES, file) or '', '@' .. file, 't', {})
  local ok, l = f ~= nil, nil
  if f then ok, l = pcall(f) end
  if ok and type(l) == 'table' then return l end
  return {}, f and (ok and 'it must start with "return {"' or l) or err
end

-- 'pt-PT' → 'pt': what is missing in the Portuguese of Portugal is read there before English.
local function base(language)
  local b = language:match('^(%l%l)%-%a+$')
  return b and LoadResourceFile(RES, 'locales/' .. b .. '.lua') and b or nil
end

local parts = ZEX.ReadLanguage('en')

-- The chosen language, over English.
if Config.Language ~= 'en' then
  local file = 'locales/' .. Config.Language .. '.lua'
  local l, problem = ZEX.ReadLanguage(Config.Language)
  local under = base(Config.Language)
  if under and not problem then
    local b = ZEX.ReadLanguage(under)
    for script, texts in pairs(b) do
      if type(texts) == 'table' then
        if type(l[script]) ~= 'table' then l[script] = {} end
        for name, text in pairs(texts) do if type(l[script][name]) ~= 'string' then l[script][name] = text end end
      end
    end
  end
  if problem then print(('^1%s cannot be read, English is used: %s^7'):format(file, tostring(problem))) end
  local missing = {}
  for script, texts in pairs(parts) do
    local own = type(l[script]) == 'table' and l[script] or {}
    for name in pairs(texts) do
      if type(own[name]) == 'string' then texts[name] = own[name] else missing[#missing + 1] = script .. '.' .. name end
    end
  end
  table.sort(missing)
  if #missing > 0 and not problem then
    print(('^3%s: %d text(s) missing, shown in English: %s%s^7'):format(file, #missing, table.concat(missing, ', ', 1, math.min(#missing, 5)), #missing > 5 and '…' or ''))
  end
end

-- Config.Texts. The items take any name: yours too.
local function replace(script, name, text, path)
  local part = parts[script]
  if script ~= 'items' and not part[name] then
    return ZEX.SayMistake('config.lua', path, ('%s does not exist.%s'):format(table.concat(path, '.'), ZEX.Closest(name, part)))
  end
  if type(text) ~= 'string' then
    return ZEX.SayMistake('config.lua', path, ('%s must be a text between quotes.'):format(table.concat(path, '.')))
  end
  part[name] = text
end
local others = {}   -- the scripts of other creators: their own file is not known here
for name, v in pairs(Config.Texts) do
  name = tostring(name)
  if type(v) ~= 'table' then replace('zexframework', name, v, { 'Texts', name })
  elseif parts[name] then
    for key, text in pairs(v) do replace(name, tostring(key), text, { 'Texts', name, tostring(key) }) end
  elseif GetResourceState(name) == 'missing' then
    ZEX.SayMistake('config.lua', { 'Texts', name }, ('Texts.%s: no resource has this name.%s'):format(name, ZEX.Closest(name, parts)))
  else
    others[name] = {}
    for key, text in pairs(v) do if type(text) == 'string' then others[name][key] = text end end
  end
end
for name, texts in pairs(others) do parts[name] = texts end
ZEX.SetTexts(Config.Language, parts)
-- One language for every ZEX script: those that keep their own words (zex_proximity, zex_phone…) read it here, on both sides.
SetConvarReplicated('zex_language', Config.Language)

-- The texts in another language than the one of the server, for the scripts of other creators (no ZEX script asks for
-- them: they all speak Config.Language): English, then locales/<language>.lua, then your words of Config.Texts. Read once per language.
-- The launcher writes 'fr', 'pt' (Brazil), 'pt-PT', 'zh-Hans' or 'zh-Hant'. Without its file, 'pt-PT' gets
-- 'pt'; a language without any file in locales/ gets the one of the server.
local byLanguage = { [Config.Language] = parts }
local function build(language)
  local p = ZEX.ReadLanguage('en')
  for _, from in ipairs({ base(language) or language, language }) do
    local l = ZEX.ReadLanguage(from)
    for script, texts in pairs(p) do
      local own = type(l[script]) == 'table' and l[script] or {}
      for name in pairs(texts) do if type(own[name]) == 'string' then texts[name] = own[name] end end
    end
  end
  for name, v in pairs(Config.Texts) do
    name = tostring(name)
    if type(v) ~= 'table' then
      if type(v) == 'string' and p.zexframework[name] then p.zexframework[name] = v end
    elseif p[name] then
      for key, text in pairs(v) do if type(text) == 'string' and (name == 'items' or p[name][tostring(key)]) then p[name][tostring(key)] = text end end
    end
  end
  for name, texts in pairs(others) do p[name] = texts end
  return p
end
-- The language of locales/ for a player: theirs, or 'pt' for 'pt-PT' without its file, or nil. The game of the
-- player sends it: only these forms are read.
local function find(language)
  if language == Config.Language then return language end
  if type(language) ~= 'string' or not (language:match('^%l%l$') or language:match('^%l%l%-%u%u$') or language:match('^%l%l%-%u%l%l%l$')) then return nil end
  if byLanguage[language] or LoadResourceFile(RES, 'locales/' .. language .. '.lua') then return language end
  return base(language)
end
function ZEX.TextsIn(language)
  local l = find(language)
  if not l then return parts end
  byLanguage[l] = byLanguage[l] or build(l)
  return byLanguage[l]
end
-- Every text of one script in a language ('fr', 'en'…): the one of the server if it is not one of ours.
ZEX.Publish('GetTextsIn', function(script, language) return ZEX.Copy(ZEX.TextsIn(language)[script] or {}) end)
-- The language of locales/ this player reads: 'fr' for 'fr', 'pt' for 'pt-PT' without its file. false: none, the
-- server speaks its own.
ZEX.Publish('HasLanguage', function(language) return find(language) or false end)

-- The name of an item, or nil: the word of the owner, the one of the language, an account.
function ZEX.ItemText(name) return parts.items[name] or parts.zexframework['account_' .. name] end
function ZEX.OwnerItemText(name)
  local own = Config.Texts.items
  return type(own) == 'table' and type(own[name]) == 'string' and own[name] or nil
end

-- What the games of the players show. The rest (commands, refusals, names of items) stays here: the
-- server writes it.
local SHOWN = {
  zexframework = { 'money_', 'decimal', 'death_', 'god_', 'noclip_', 'no_waypoint', 'no_ground', 'unknown_vehicle', 'vehicle_', 'no_vehicle', 'nametags_', 'elevator_', 'door_', 'garage_' },
  zex_actions = { '' },
  -- the rest comes with the character; these clothes are named in the inventory too
  zex_character = { 'arrival_no_answer', 'hat', 'glasses', 'mask', 'necklace', 'top', 'vest', 'backpack', 'gloves', 'watch', 'ring', 'pants', 'socks', 'shoes' },
  zex_fuel = { '' },
  zex_ipl = { '' },
  zex_inventory = { 'window_', 'verb_', 'why_', 'key_window', 'key_quick', 'not_now', 'no_phone', 'unavailable', 'hands_tied', 'open_trunk', 'take_back', 'search', 'using', 'note_empty', 'in_hand', 'put_first', 'away_', 'vest_on_' },
}
local shown = {}
for script, starts in pairs(SHOWN) do
  shown[script] = {}
  for name, text in pairs(parts[script] or {}) do
    for _, start in ipairs(starts) do if name:sub(1, #start) == start then shown[script][name] = text end end
  end
end
for script, texts in pairs(others) do shown[script] = texts end
function ZEX.PlayerTexts() return shown end
