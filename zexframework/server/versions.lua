-- Which resources use zexframework, and whether they go together. Nothing is ever stopped: the console
-- says what to do. A resource that is not there is never a problem.
--
-- In the fxmanifest.lua of a resource:
--   zex_version '0.9'      -- made with zexframework 0.9: this one or a later 0.x is fine
local RES = GetCurrentResourceName()
local VERSION = GetResourceMetadata(RES, 'version', 0) or '0'

-- '0.7.2' → 0, 7, 2. nil if it is not a version.
local function numbers(text)
  local a, b, c = tostring(text):match('^%s*v?(%d+)%.?(%d*)%.?(%d*)%s*$')
  if a then return tonumber(a), tonumber(b) or 0, tonumber(c) or 0 end
end

local function has(resource, key, test)
  for i = 0, (GetNumResourceMetadata(resource, key) or 0) - 1 do
    if test(GetResourceMetadata(resource, key, i) or '') then return true end
  end
  return false
end
local function uses(resource)
  if resource == RES then return false end
  if GetResourceMetadata(resource, 'zex_version', 0) or has(resource, 'dependency', function(v) return v == RES end) then return true end
  for _, key in ipairs({ 'shared_script', 'server_script', 'client_script' }) do
    if has(resource, key, function(v) return v:find('@' .. RES .. '/', 1, true) == 1 end) then return true end
  end
  return false
end

-- 'ok', 'unknown' (no zex_version), or 'wrong' and the line to show.
local function check(resource)
  local wanted = GetResourceMetadata(resource, 'zex_version', 0)
  if not wanted then return 'unknown' end
  local a, b, c = numbers(wanted)
  if not a then return 'wrong', ('%s: zex_version \'%s\' is not a version. In its fxmanifest.lua, write zex_version \'%s\'.'):format(resource, wanted, VERSION:match('^%d+%.%d+') or VERSION) end
  local x, y, z = numbers(VERSION)
  if a < x then return 'wrong', ('%s was made for zexframework %s, you have %s: it may not work. Update %s.'):format(resource, wanted, VERSION, resource) end
  if a > x or b > y or b == y and c > z then
    return 'wrong', ('%s needs zexframework %s, you have %s. Update zexframework.'):format(resource, wanted, VERSION)
  end
  return 'ok'
end

local function unknown(l)
  print(('^3%s: no zex_version, ZEX cannot tell if %s. In fxmanifest.lua: zex_version \'%s\'^7')
    :format(table.concat(l, ', '), #l > 1 and 'they are compatible' or 'it is compatible', VERSION:match('^%d+%.%d+') or VERSION))
end

-- The summary, once the resources of server.cfg have had the time to start; then one by one.
local told = false
CreateThread(function()
  Wait(3000)
  local good, without = {}, {}
  for i = 0, GetNumResources() - 1 do
    local resource = GetResourceByFindIndex(i)
    if resource and GetResourceState(resource) == 'started' and uses(resource) then
      local state, text = check(resource)
      if state == 'ok' then good[#good + 1] = resource
      elseif state == 'unknown' then without[#without + 1] = resource
      else print('^3' .. text .. '^7') end
    end
  end
  table.sort(good)
  table.sort(without)
  if #without > 0 then unknown(without) end
  print(('zexframework %s: language %s%s'):format(VERSION, Config.Language, #good > 0 and (', %d compatible resource(s): %s'):format(#good, table.concat(good, ', ')) or ''))
  told = true
end)
AddEventHandler('onResourceStart', function(resource)
  if not told or not uses(resource) then return end
  local state, text = check(resource)
  if state == 'wrong' then print('^3' .. text .. '^7') elseif state == 'unknown' then unknown({ resource }) end
end)
