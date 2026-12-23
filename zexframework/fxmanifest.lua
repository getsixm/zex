-- zexframework: the SixM framework. Your settings: config.lua and config.commands.lua.
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

name 'zexframework'
description 'The SixM framework: players, money, ranks, bans, jobs, items, commands, notifications, spawn, death, hunger and thirst'
version '0.9.0'

dependency 'zex_sql'

shared_script 'shared/core.lua'

-- config.lua, config.commands.lua and locales are read by the server (server/settings.lua, server/texts.lua):
-- they stay there, and a mistake in them never stops it.
server_scripts {
  '@zex_sql/lib/MySQL.lua',
  'server/settings.lua',
  'server/texts.lua',
  'server/tools.lua',
  'server/database.lua',
  'server/saving.lua',
  'server/notify.lua',
  'server/callbacks.lua',
  'server/players.lua',
  'server/outage.lua',
  'server/history.lua',
  'server/access.lua',
  'modules/bans/server.lua',
  'modules/money/server.lua',
  'modules/jobs/server.lua',
  'modules/society/server.lua',
  'modules/vehicles/server.lua',
  'modules/vehicles/engine.lua',
  'modules/cuffs/server.lua',
  'modules/instances/server.lua',
  'modules/items/registry.lua',
  'modules/items/inventory.lua',
  'modules/items/server.lua',
  'modules/death/server.lua',
  'modules/spawn/server.lua',
  'modules/status/server.lua',
  'server/commands.lua',
  'modules/commands/vehicles.lua',
  'modules/commands/server.lua',
  'modules/commands/staff.lua',
  'modules/jobs/boss.lua',
  'modules/licenses/server.lua',
  'modules/bills/server.lua',
  'modules/characters/server.lua',
  'modules/nametags/server.lua',
  'modules/panel/server.lua',
  'server/start.lua',
  'server/versions.lua',
}

client_scripts {
  'client/resources.lua',
  'client/notify.lua',
  'client/interact.lua',
  'client/target.lua',
  'client/player.lua',
  'client/callbacks.lua',
  'client/blips.lua',
  'modules/items/client.lua',
  'modules/death/client.lua',
  'modules/spawn/client.lua',
  'modules/status/client.lua',
  'modules/licenses/client.lua',
  'modules/cuffs/client.lua',
  'modules/commands/client.lua',
  'modules/nametags/client.lua',
}

files { 'import.lua' }
