-- Handcuffed: no weapon, no blow, no jump, no vehicle, no sprint. Nothing runs when the player is free.
--   ZEX.IsCuffed()      event zex:onCuffed (on)
local cuffed = false
local OFF = { 21, 22, 23, 24, 25, 37, 45, 75, 140, 141, 142, 257, 263, 264 }

ZEX.Publish('IsCuffed', function() return cuffed end)

RegisterNetEvent('zex:cuffed', function(on)
  local was = cuffed
  cuffed = on == true
  if was == cuffed then return end
  TriggerEvent('zex:onCuffed', cuffed)
  if not cuffed then return end
  CreateThread(function()
    while cuffed do
      for _, control in ipairs(OFF) do DisableControlAction(0, control, true) end
      Wait(0)
    end
  end)
end)
