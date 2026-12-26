-- /stopweapon: nobody can have a weapon in hand until it is typed again. on, off, or nothing: the other way round.
-- With zex_inventory the weapons go back in the inventory; without it, the one in hand is taken away. A restart of ZEX allows them again.
if not ZEX.Module('commands') then return end
local stopped = false
function ZEX.WeaponsStopped() return stopped end

ZEX.Command('stopweapon', function(_, args)
  local want = args.action and args.action:lower()
  if want and want ~= 'on' and want ~= 'off' then return false end
  if want then stopped = want == 'on' else stopped = not stopped end
  TriggerClientEvent('zex:noWeapons', -1, stopped)
  ZEX.Notify(-1, ZEX.Text(stopped and 'weapons_off' or 'weapons_on'), 'announce', 10, ZEX.Text('announce_title'))
end, { { name = 'action', optional = true, hint = 'stopweapon' } })

-- A game that keeps its weapon all the same: its shots take nothing.
AddEventHandler('sixm:playerShot', function() if stopped then CancelEvent() end end)
