-- /stopweapon, in the game of this player: a weapon in hand is put away at once. Nothing runs while weapons are allowed.
local stopped, told = false, -1000

local function set(on)
  if on == stopped then return end
  stopped = on
  if not on then return end
  CreateThread(function()
    while stopped do
      if GetCurrentPedWeapon(PlayerPedId(), true) then
        local now = GetGameTimer()
        if now - told >= 1000 and GetResourceState('zex_inventory') == 'started' then
          told = now
          TriggerServerEvent('zex_inventory:fell')   -- back in the inventory, with its rounds: nothing is lost
        end
        RemoveAllPedWeapons(PlayerPedId(), true)
      end
      Wait(100)
    end
  end)
end

RegisterNetEvent('zex:noWeapons', function(on) set(on == true) end)
RegisterNetEvent('zex:settings', function(s) set(s.noWeapons == true) end)
