-- The licenses of a character: driving, weapon… Kept with the character (column licenses).
--
--   ZEX.RegisterLicense(name, label)     a new kind; driver, weapon, boat and pilot are already there
--   ZEX.AddLicense(id, name)             ZEX.RemoveLicense(id, name)
--   ZEX.HasLicense(id, name)             true or false
--   ZEX.GetLicenses(id)                  { { name, label, since } }
-- Add and Remove return true, or false and why: 'left', 'license' (not registered), 'already', 'missing', 'disabled'.
--   zex:licenseChanged (id, name, has)
local Players, T = ZEX.Players, ZEX.Text
local M = Players.Methods
local Licenses = {}
ZEX.Licenses = Licenses

-- The words of the licenses of ZEX, in the languages.
local BUILT_IN = { driver = 'license_driver', weapon = 'license_weapon', boat = 'license_boat', pilot = 'license_pilot' }
local kinds = {}   -- name → label given by a resource, or false

for name in pairs(BUILT_IN) do kinds[name] = false end

function Licenses.Label(name)
  if kinds[name] then return kinds[name] end
  return BUILT_IN[name] and T(BUILT_IN[name]) or name
end

if not ZEX.Module('licenses') then
  local function off() return false, 'disabled' end
  for _, name in ipairs({ 'RegisterLicense', 'AddLicense', 'RemoveLicense' }) do ZEX.Publish(name, off) end
  ZEX.Publish('HasLicense', function() return false end)
  ZEX.Publish('GetLicenses', function() return {} end)
  M.addLicense, M.removeLicense = off, off
  function M.hasLicense() return false end
  function M.getLicenses() return {} end
  return
end

ZEX.Publish('RegisterLicense', function(name, label)
  if type(name) ~= 'string' or ZEX.CleanName(name, 32) ~= name then
    print(('^1%s: the license "%s" is refused, its name must only have small letters, digits and _^7'):format(GetInvokingResource() or '?', tostring(name)))
    return false, 'license'
  end
  kinds[name] = label and ZEX.CleanText(label, 64) or kinds[name] or false
  return true
end)

local function held(s)
  s.record.licenses = s.record.licenses or {}
  return s.record.licenses
end

function M.hasLicense(s, name) return held(s)[name] ~= nil end
function M.getLicenses(s)
  local l = {}
  for name, since in pairs(held(s)) do l[#l + 1] = { name = name, label = Licenses.Label(name), since = since } end
  table.sort(l, function(a, b) return a.name < b.name end)
  return l
end
local function change(s, name, has)
  if not M.isOnline(s) then return false, 'left' end
  if kinds[name] == nil then return false, 'license' end
  local l = held(s)
  if has and l[name] then return false, 'already' end
  if not has and not l[name] then return false, 'missing' end
  l[name] = has and os.time() or nil
  ZEX.Saving.Change(s.record)
  TriggerClientEvent('zex:licenses', s.src, M.getLicenses(s))
  TriggerEvent('zex:licenseChanged', s.src, name, has)
  return true
end
function M.addLicense(s, name) return change(s, name, true) end
function M.removeLicense(s, name) return change(s, name, false) end

local function on(f, refused, why)
  return function(id, ...)
    local s = Players.Session(id)
    if not s or not s.record then return refused, why end
    return f(s, ...)
  end
end
ZEX.Publish('AddLicense', on(M.addLicense, false, 'left'))
ZEX.Publish('RemoveLicense', on(M.removeLicense, false, 'left'))
ZEX.Publish('HasLicense', on(M.hasLicense, false))
ZEX.Publish('GetLicenses', on(M.getLicenses, {}))

table.insert(Players.OnClient, function(s) TriggerClientEvent('zex:licenses', s.src, M.getLicenses(s)) end)

-- /givelicense and /removelicense.
if not ZEX.Module('commands') then return end
local answer, add = ZEX.Answer, ZEX.Command
local function command(has)
  return function(src, args)
    local p = ZEX.GetPlayer(args.player)
    if not p then return answer(src, ZEX.NotLoaded(src, args.player), 'error') end
    local name = tostring(args.license):lower()
    local ok, why = (has and p.addLicense or p.removeLicense)(name)
    local label = Licenses.Label(name)
    if why == 'license' then return answer(src, T('license_unknown', name), 'error') end
    if why == 'already' or why == 'missing' then
      return answer(src, T(why == 'already' and 'license_already' or 'license_missing', GetPlayerName(args.player), label), 'error')
    end
    if not ok then return answer(src, T('no_' .. tostring(why)), 'error') end
    answer(src, T(has and 'license_given' or 'license_taken', GetPlayerName(args.player), label), 'success')
    if args.player ~= src then ZEX.Notify(args.player, T(has and 'license_you_have' or 'license_you_lost', label), 'info') end
  end
end
local PARAMETERS = { { name = 'player', type = 'player', act = 'any', hint = 'player' }, { name = 'license', type = 'word', hint = 'kind' } }
add('givelicense', command(true), PARAMETERS)
add('removelicense', command(false), PARAMETERS)
