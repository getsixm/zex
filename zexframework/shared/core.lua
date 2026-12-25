-- Loaded first, on the server and in the game of each player.
ZEX = {}

-- A function given to the other resources.
function ZEX.Publish(name, f)
  ZEX[name] = f
  exports(name, f)
end

function ZEX.Copy(v)
  if type(v) ~= 'table' then return v end
  local c = {}
  for k, x in pairs(v) do c[k] = ZEX.Copy(x) end
  return c
end

-- How many letters to change, add or remove to go from one name to the other.
function ZEX.LettersApart(a, b)
  local row = {}
  for j = 0, #b do row[j] = j end
  for i = 1, #a do
    local corner = row[0]
    row[0] = i
    for j = 1, #b do
      local same = a:byte(i) == b:byte(j) and 0 or 1
      corner, row[j] = row[j], math.min(row[j] + 1, row[j - 1] + 1, corner + same)
    end
  end
  return row[#b]
end

-- The texts ---------------------------------------------------------------------------------------
--
-- locales/<language>.lua holds the texts of every ZEX script, one part per script. The server reads the
-- chosen language (server/texts.lua) and gives each player only the words their game shows.
local language, parts = 'en', nil
function ZEX.SetTexts(name, l) language, parts = name, l end
ZEX.Publish('GetLanguage', function() return language end)

-- Client: false until the server has given the words.
ZEX.Publish('HasTexts', function() return parts ~= nil end)

-- Every text of one script: { name = 'text' }.
ZEX.Publish('GetTexts', function(script) return ZEX.Copy(parts and parts[script] or {}) end)

local function fill(text, ...)
  if select('#', ...) == 0 then return text end
  local ok, r = pcall(string.format, text, ...)
  return ok and r or text
end

-- The text `name` of a script. First the texts given to ZEX (its locales, Config.Texts), then `own`: the
-- Locales of the script, in the language of the server, else in English. Else the name.
ZEX.Publish('PickText', function(script, own, name, ...)
  local part = parts and parts[script]
  local text = part and part[name]
    or own and (own[language] and own[language][name] or own.en and own.en[name])
  return fill(text or tostring(name), ...)
end)

-- A text of ZEX.
function ZEX.Text(name, ...) return ZEX.PickText('zexframework', nil, name, ...) end
function ZEX.HasText(name) return parts ~= nil and parts.zexframework ~= nil and parts.zexframework[name] ~= nil end

-- 12.5 → "12,5" in French.
function ZEX.Decimal(n) return (('%.1f'):format(n):gsub('%.', ZEX.Text('decimal'))) end

-- 1234567 → "$1,234,567" in English.
ZEX.Publish('FormatMoney', function(n)
  local sign, digits = tostring(math.tointeger(n) or 0):match('^(%-?)(%d+)$')
  local separator = ZEX.Text('money_separator')
  local grouped = digits:reverse():gsub('(%d%d%d)', '%1 '):reverse():gsub('^ ', ''):gsub(' ', function() return separator end)
  return sign .. ZEX.Text('money_format', grouped)
end)
