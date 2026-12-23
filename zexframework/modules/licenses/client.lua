-- The licenses of the player, as the server says them. Nothing here can change them.
--   ZEX.GetLicenses()  ZEX.HasLicense(name)      event zex:onLicenses (list)
local held = {}

ZEX.Publish('GetLicenses', function() return ZEX.Copy(held) end)
ZEX.Publish('HasLicense', function(name)
  for _, l in ipairs(held) do if l.name == name then return true end end
  return false
end)

RegisterNetEvent('zex:licenses', function(l)
  if type(l) ~= 'table' then return end
  held = l
  TriggerEvent('zex:onLicenses', ZEX.Copy(l))
end)
