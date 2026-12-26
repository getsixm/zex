-- Small tools of the server.

-- The values of a table, as a list: the table can then change while we go through it.
function ZEX.List(t)
  local l = {}
  for _, v in pairs(t) do l[#l + 1] = v end
  return l
end

function ZEX.Keys(t)
  local l = {}
  for k in pairs(t) do l[#l + 1] = k end
  return l
end

-- The object given to other resources. They all share the same Lua, so it holds no data, only
-- functions, and what they return is a copy: a resource cannot change a balance by writing in it.
-- object.f() and object:f() both work.
function ZEX.Protect(inner, fields, methods)
  local object, bound = {}, {}
  return setmetatable(object, {
    __metatable = false,
    __newindex = function(_, name)
      error(('"%s" cannot be changed directly: use the functions of the object'):format(tostring(name)), 2)
    end,
    __index = function(_, name)
      if fields[name] then return fields[name](inner) end
      if not bound[name] and methods[name] then
        local f = methods[name]
        bound[name] = function(first, ...)
          if first == object then return f(inner, ...) end
          return f(inner, first, ...)
        end
      end
      return bound[name]
    end,
  })
end

-- n when it is a whole number from low (0) to high, else nil: an amount, a count, a grade.
function ZEX.Whole(n, low, high)
  n = type(n) == 'number' and math.tointeger(n)
  return n and n >= (low or 0) and n <= (high or 1000000000) and n or nil
end

-- A safe name for the database and the commands: small letters, digits, _. nil if nothing is left.
local PLAIN = { ['à'] = 'a', ['â'] = 'a', ['ä'] = 'a', ['é'] = 'e', ['è'] = 'e', ['ê'] = 'e', ['ë'] = 'e', ['î'] = 'i', ['ï'] = 'i',
  ['ô'] = 'o', ['ö'] = 'o', ['ù'] = 'u', ['û'] = 'u', ['ü'] = 'u', ['ç'] = 'c', ['É'] = 'e', ['È'] = 'e', ['À'] = 'a', ['Ç'] = 'c' }
function ZEX.CleanName(name, length)
  if type(name) ~= 'string' then return nil end
  name = name:gsub('[\195][\128-\191]', PLAIN):lower():gsub('[%s%-]+', '_'):gsub('[^%l%d_]', ''):gsub('^_+', ''):sub(1, length or 32):gsub('_+$', '')
  return name ~= '' and name or nil
end

-- A text that comes from a player: no control character, no colour code, cut cleanly.
function ZEX.CleanText(text, length)
  text = tostring(text)
  if #text > length * 8 then text = text:sub(1, length * 8):gsub('[\192-\255][\128-\191]*$', '') end   -- never the time of the server for an endless text
  text = text:gsub('[\0-\31\127]', ' '):gsub('\194[\128-\159]', ' '):gsub('\226\128[\168-\174]', ' '):gsub('\226\129[\166-\169]', ' ')
  local n
  repeat   -- again: '^^11' without its '^1' is another '^1'
    text, n = text:gsub('%^%d', '')
    local more
    text, more = text:gsub('~%a~', '')
  until n + more == 0
  if not utf8.len(text) then text = text:gsub('[\128-\255]', '?') end
  local after = utf8.offset(text, length + 1)
  return after and text:sub(1, after - 1) or text
end

-- A text of a player that others will read: true if it has a link that is refused (config.lua of chat: LinksElsewhere). They are told why.
ZEX.Publish('RefusesLink', function(src, text)
  if type(text) ~= 'string' or GetResourceState('chat') ~= 'started' then return false end
  local ok, link, why = pcall(function() return exports.chat:hasLink(text) end)   -- another chat has no hasLink
  if not ok or link ~= true then return false end
  if src then ZEX.Notify(src, why, 'error') end
  return true
end)

-- The name of a player, as the others read it: their number in place of a link.
function ZEX.ShownName(src, name) return name and ZEX.RefusesLink(nil, name) and ('[%d]'):format(src) or name end

-- A value the database can keep: no function, not too deep. Returns its copy, or nil.
function ZEX.Storable(v, depth)
  depth = depth or 0
  local t = type(v)
  if t == 'string' or t == 'boolean' then return v end
  if t == 'number' then return v == v and math.abs(v) ~= math.huge and v or nil end
  if t ~= 'table' or depth > 8 then return nil end
  local c = {}
  for k, x in pairs(v) do
    if type(k) ~= 'string' and math.type(k) ~= 'integer' then return nil end
    local y = ZEX.Storable(x, depth + 1)
    if y == nil then return nil end
    c[k] = y
  end
  return c
end

function ZEX.ReadJson(text)
  local v = type(text) == 'string' and text ~= '' and json.decode(text)
  return type(v) == 'table' and v or nil
end

-- { x, y, z, h } with numbers, from a table or a vector. nil if it is not a place.
function ZEX.Place(p)
  if not ({ table = 1, vector3 = 1, vector4 = 1, userdata = 1 })[type(p)] then return nil end
  local ok, x, y, z, h = pcall(function()
    return tonumber(p.x), tonumber(p.y), tonumber(p.z), type(p) == 'table' and tonumber(p.h) or tonumber(p.w)
  end)
  if not ok then
    ok, x, y, z = pcall(function() return tonumber(p.x), tonumber(p.y), tonumber(p.z) end)
  end
  if not (ok and x and y and z) or x ~= x or y ~= y or z ~= z or math.max(math.abs(x), math.abs(y), math.abs(z)) > 1000000 then return nil end
  return { x = x + 0.0, y = y + 0.0, z = z + 0.0, h = h and h == h and h + 0.0 or nil }
end

-- The names of a list, in order.
function ZEX.Sorted(l)
  local names = ZEX.Keys(l)
  table.sort(names)
  return names
end
