-- Hunger and thirst, as the server says them. Nothing here can change them.
--   ZEX.GetStatus(name)  ZEX.GetStatuses()      event zex:onStatus (name, value, change)
-- At 0, the character loses health: Config.Status, Damage in % of the full health, every DamageEvery seconds.
-- Every status above RegenAbove: the health comes back, Regen % every RegenEvery seconds, up to full.
local values, rules = {}, nil

ZEX.Publish('GetStatus', function(name) return values[name] end)
ZEX.Publish('GetStatuses', function() return ZEX.Copy(values) end)

RegisterNetEvent('zex:status', function(l)
  if type(l) ~= 'table' then return end
  local before = values
  values = l
  for name, v in pairs(l) do
    if before[name] ~= v then TriggerEvent('zex:onStatus', name, v, before[name] and v - before[name] or 0) end
  end
end)
RegisterNetEvent('zex:statusRules', function(r) rules = r end)

-- What the game did not take off: SixM may only know "full" and "none". Once it is more than what is left, it ends there.
local owed = 0
local function hurt(percent)
  local ped = PlayerPedId()
  local health, max = GetEntityHealth(ped), GetEntityMaxHealth(ped)
  if health <= 0 or max <= 0 then return end
  local lost = math.max(1, math.floor(max * percent / 100 + 0.5))
  local wanted = health - lost
  if wanted <= 0 or health - owed - lost <= 0 then owed = 0 return SetEntityHealth(ped, 0) end
  SetEntityHealth(ped, wanted)
  if GetEntityHealth(ped) > wanted then owed = owed + lost else owed = 0 end
end

CreateThread(function()
  while true do
    Wait(rules and math.floor(rules.every * 1000) or 5000)
    if rules then
      local percent = 0
      for name, v in pairs(values) do
        if v <= 0 then percent = percent + (rules.damage[name] or 0) end
      end
      if percent > 0 and not ZEX.IsDead() and ZEX.HasArrived() then hurt(percent) else owed = 0 end
    end
  end
end)

-- Fed and not thirsty: the health comes back slowly, up to full. Nothing at all while one is low.
CreateThread(function()
  while true do
    Wait(rules and rules.regenEvery and math.floor(rules.regenEvery * 1000) or 10000)
    if rules and (rules.regen or 0) > 0 and next(values) and not ZEX.IsDead() and ZEX.HasArrived() then
      local fed = true
      for _, v in pairs(values) do if v <= (rules.regenAbove or 50) then fed = false end end
      local ped = PlayerPedId()
      local health, max = GetEntityHealth(ped), GetEntityMaxHealth(ped)
      if fed and health > 0 and max > 0 and health < max then
        SetEntityHealth(ped, math.min(max, health + math.max(1, math.floor(max * rules.regen / 100 + 0.5))))
      end
    end
  end
end)
