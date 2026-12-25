-- Loaded last.
if ZEX.Mistakes() > 0 then
  print(('^3%d setting(s) to fix (lines above). ZEX runs anyway.^7'):format(ZEX.Mistakes()))
end

-- config.cfg sets the world and ZexM, config.lua sets the roleplay. They meet in two places: ZEX says
-- it, and never changes config.cfg. (6m_apparition and 6m_mort_par_le_serveur are names of SixM.)
if ZEX.Module('spawn') and GetConvar('6m_apparition', '') ~= '' then
  print('^3config.cfg: 6m_apparition is not used here, ZEX places the player (config.lua, Config.Start). Keep only one of them.^7')
end
if ZEX.Module('death') and GetConvar('6m_mort_par_le_serveur', '1') == '0' then
  print('^3config.cfg: 6m_mort_par_le_serveur is 0: the game gets the player up, and ZEX too. Write 1, or turn Config.Modules.death off in config.lua.^7')
end

-- The other players on the map: Config.PlayerBlips. A 6m_mp_reperes written in config.cfg wins; the one
-- ZEX wrote itself, before "restart zexframework", does not (zex_player_blips remembers it).
do
  local now, wanted = GetConvar('6m_mp_reperes', ''), Config.PlayerBlips and '1' or '0'
  if now == '' or now == GetConvar('zex_player_blips', '') then
    SetConvar('6m_mp_reperes', wanted)
    SetConvar('zex_player_blips', wanted)
  elseif now ~= wanted then
    print(('^3config.cfg: 6m_mp_reperes is %s, it is used in place of Config.PlayerBlips (config.lua). Keep only one of them.^7'):format(now))
  end
end

-- The ranks, the jobs, the items and the bans first; then the players.
ZEX.Database.Start(function()
  while not (ZEX.Bans.Reload() and ZEX.Ranks.Reload() and ZEX.Jobs.Reload() and ZEX.Items.Reload() and ZEX.Society.Reload()
    and (not ZEX.Items.Restore or ZEX.Items.Restore())) do Wait(2000) end
  ZEX.History.Clean()
  ZEX.Database.ready = true
  ZEX.Bans.Announce()
  ZEX.Players.LoadPresent()
  Wait(3000)   -- the other resources have added their jobs and their commands
  ZEX.Ranks.Check()
end)

-- The resources that these ones replace: both together would disturb each other.
local REPLACED = {
  ['6m-base'] = 'zexframework', zex_core = 'zexframework', zex = 'zexframework', zex_mysql = 'zex_sql',
  zex_personnage = 'zex_character', zex_mort = 'zex_death', zex_notif = 'zex_notify',
}
-- A real folder: this list never has a name that a resource only answers to (provide).
local function installed(name)
  for i = 0, GetNumResources() - 1 do
    if GetResourceByFindIndex(i) == name then return true end
  end
  return false
end
local function warn(resource)
  local by = REPLACED[resource]
  if by and installed(resource) then
    print(('^3the resource %s is replaced by %s: remove it from server.cfg^7'):format(resource, by))
  end
end
AddEventHandler('onResourceStart', warn)
for resource in pairs(REPLACED) do
  if GetResourceState(resource) == 'started' then warn(resource) end
end
