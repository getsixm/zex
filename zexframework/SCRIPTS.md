# Write your scripts

Four complete resources to copy: a shop, a police, an estate agency and a private flat. None of them changes a file of zexframework.

1. Create a folder in `resources`, with the files below.
2. Add `ensure` and its name in `server.cfg`, after `zexframework`.
3. Restart the server.

The rule is always the same: **the player asks, the server decides**. The game of a player never sends a price, an amount or a rank; the server reads the position and the money itself.

Put your own places: `/coords` writes where you are.

## Your first script: a shop

A place where E (or aiming at it, with `zex_target`) buys a bread.

<!-- my_shop/fxmanifest.lua -->
```lua
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

dependency 'zexframework'
zex_version '0.9'                              -- the version of zexframework you wrote it with

shared_scripts { '@zexframework/import.lua', 'config.lua' }
server_script 'server.lua'
client_script 'client.lua'
```

<!-- my_shop/config.lua -->
```lua
Config = {
  Place = vector3(-2148.2, -5613.6, 4.8),
  Price = 5,
}
```

<!-- my_shop/client.lua -->
```lua
ZEX.AddPoint({
  coords = Config.Place,
  text = 'Buy a bread',
  icon = 'bag',
  action = function() TriggerServerEvent('my_shop:buy') end,
})
```

<!-- my_shop/server.lua -->
```lua
ZEX.RegisterItem('bread', { label = 'Bread', weight = 200, max = 10 })
ZEX.RegisterUsableItem('bread', function(source, item)
  if ZEX.GetPlayer(source).removeItem('bread', 1, item.slot) then ZEX.AddStatus(source, 'hunger', 20) end
end)

RegisterNetEvent('my_shop:buy', function()
  local player = ZEX.GetPlayer(source)
  if not player or player.isDead() then return end
  local here = ZEX.GetPlayerCoords(player.source)              -- read by the server
  if not here or #(here - Config.Place) > 4.0 then return end
  if not player.canCarryItem('bread', 1) then return player.notify('You carry too much.', 'error') end
  if not player.removeMoney(Config.Price, 'bread') then return player.notify('You do not have enough money.', 'error') end
  player.addItem('bread', 1)
  player.notify('You bought a bread.', 'success')
end, { debit = 2 })
```

## A police

A job with three grades, fines that go to the police account, handcuffs, an armory and the number of officers on duty.

The script creates its job alone: nothing to write in zexframework or in the database. To become chief, in the console of the server: `setjob 1 police 2`. After that, the chief uses the commands every job has: `/hire`, `/promote`, `/fire` and `/society`.

<!-- my_police/fxmanifest.lua -->
```lua
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

dependency 'zexframework'
zex_version '0.9'

shared_scripts { '@zexframework/import.lua', 'config.lua' }
server_script 'server.lua'
client_script 'client.lua'
```

<!-- my_police/config.lua -->
```lua
Config = {
  Armory = vector3(-2160.0, -5600.0, 4.8),
  MaxFine = 5000,
}
```

<!-- my_police/server.lua -->
```lua
ZEX.RegisterJob('police', { label = 'Police', grades = {
  [0] = { label = 'Cadet', salary = 40 },
  [1] = { label = 'Officer', salary = 70 },
  [2] = { label = 'Chief', salary = 120, boss = true },     -- boss: hires, promotes, fires, holds the account
} })
ZEX.RegisterStash('police', { label = 'Armory', slots = 50, weight = 200000 })

local function close(a, b)
  local here, there = ZEX.GetPlayerCoords(a), ZEX.GetPlayerCoords(b)
  return here and there and #(here - there) <= 4.0
end

-- An officer on duty, or nil. Asked at each action: never believe their game.
local function officer(id)
  local player = ZEX.GetPlayer(id)
  return player and player.hasJob('police') and player.job.duty and not player.isDead() and player or nil
end

local function cuff(id, target)
  if not officer(id) or id == target or not ZEX.GetPlayer(target) or not close(id, target) then return end
  ZEX.SetCuffed(target, not ZEX.IsCuffed(target))
end

ZEX.RegisterCommand('police_duty', { job = 'police' }, function(source)
  local player = ZEX.GetPlayer(source)
  if not player then return end                              -- typed in the console of the server
  player.setDuty(not player.job.duty)
  player.notify(('%s. Officers on duty: %d'):format(player.job.duty and 'On duty' or 'Off duty', (ZEX.GetOnDuty('police'))))
end, 'Start or end your service')

ZEX.RegisterCommand('cuff', { job = 'police' }, function(source, args) cuff(source, args.player) end,
  'Cuff or free someone near you', { { name = 'player', type = 'player' } })

-- A bill of the police: the player pays it with /paybill, and the money goes to the police account.
ZEX.RegisterCommand('fine', { job = 'police', grade = 1 }, function(source, args)
  local police = officer(source)
  if not police then return end
  if not close(source, args.player) then return police.notify('They are too far.', 'error') end
  local ok = ZEX.CreateBill(source, args.player, math.min(args.amount, Config.MaxFine), args.reason, 'police')
  police.notify(ok and 'Fine given.' or 'This fine could not be given.', ok and 'success' or 'error')
end, 'Give a fine', { { name = 'player', type = 'player' }, { name = 'amount', type = 'integer' }, { name = 'reason', type = 'text' } })

-- From the game: the same checks as the commands.
RegisterNetEvent('my_police:cuff', function(target) cuff(source, type(target) == 'table' and tonumber(target.player) or 0) end, { debit = 2 })
RegisterNetEvent('my_police:armory', function()
  local police = officer(source)
  if police then police.openStash('police', Config.Armory) end   -- openStash checks the distance
end, { debit = 2 })
```

<!-- my_police/client.lua -->
```lua
local function onDuty()
  local me = ZEX.GetPlayerData()
  return me and me.job.name == 'police' and me.job.duty
end

ZEX.AddPoint({ coords = Config.Armory, text = 'Armory', icon = 'lock', condition = onDuty,
  action = function() TriggerServerEvent('my_police:armory') end })

-- With zex_target: aim at a player. /cuff always does the same: some servers cannot aim at players.
ZEX.AddTarget({ type = 'player' }, { text = 'Handcuffs', icon = 'cuffs', condition = onDuty, serverEvent = 'my_police:cuff' })
```

## An estate agency

By another creator, beside the police: its own job, its own commands, its own table. The agent offers a house, the customer accepts, the money goes to the agency, the agent gets a commission, and the house has a safe.

<!-- my_agency/fxmanifest.lua -->
```lua
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

dependency 'zexframework'
zex_version '0.9'

shared_scripts { '@zexframework/import.lua', 'config.lua' }
server_scripts { '@zex_sql/lib/MySQL.lua', 'server.lua' }
client_script 'client.lua'
```

<!-- my_agency/config.lua -->
```lua
Config = {
  Commission = 5,     -- % of the price, for the agent
  Houses = {          -- add the new ones at the end: their place in the list is their number
    { label = 'Ocean View 1', price = 25000, door = vector3(-2080.0, -5540.0, 4.8) },
    { label = 'Ocean View 2', price = 40000, door = vector3(-2095.0, -5540.0, 4.8) },
  },
}
```

<!-- my_agency/server.lua -->
```lua
local owners        -- number of the house → number of the character; nil: not read yet
local offers = {}   -- customer → { house, agent, time }

ZEX.RegisterJob('estate', { label = 'Estate agency', grades = {
  [0] = { label = 'Agent', salary = 50 },
  [1] = { label = 'Director', salary = 90, boss = true },
} })
for number, house in ipairs(Config.Houses) do
  ZEX.RegisterStash('house_' .. number, { label = house.label, slots = 40, weight = 100000 })
end

CreateThread(function()
  MySQL.query.await('CREATE TABLE IF NOT EXISTS my_houses (house INT PRIMARY KEY, owner INT NOT NULL) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci')
  local read = {}
  for _, row in ipairs(MySQL.query.await('SELECT house, owner FROM my_houses')) do read[row.house] = row.owner end
  owners = read
end)

ZEX.RegisterCommand('sellhouse', { job = 'estate' }, function(source, args)
  local agent, customer, house = ZEX.GetPlayer(source), ZEX.GetPlayer(args.player), Config.Houses[args.house]
  if not agent or not customer or source == args.player then return end
  if not house or not owners or owners[args.house] then return agent.notify('This house is not for sale.', 'error') end
  offers[args.player] = { house = args.house, agent = source, time = GetGameTimer() }
  agent.notify('Offer sent.', 'success')
  customer.notify(('%s for %s: /buyhouse to accept.'):format(house.label, ZEX.FormatMoney(house.price)), 'info', 15)
end, 'Offer a house to a player', { { name = 'player', type = 'player' }, { name = 'house', type = 'integer' } })

ZEX.RegisterCommand('buyhouse', 'everyone', function(source)
  local player, offer = ZEX.GetPlayer(source), offers[source]
  offers[source] = nil
  if not player or not offer or GetGameTimer() - offer.time > 60000 or owners[offer.house] then return end
  local house = Config.Houses[offer.house]
  owners[offer.house] = player.characterId          -- theirs at once: nobody else can buy it meanwhile
  if not player.paySociety('estate', 'bank', house.price, house.label) then
    owners[offer.house] = nil
    return player.notify('You do not have enough money in the bank.', 'error')
  end
  player.save()                                     -- the payment is in the database before the house
  MySQL.insert.await('INSERT INTO my_houses (house, owner) VALUES (?, ?)', { offer.house, player.characterId })
  player.notify(house.label .. ' is yours.', 'success')
  local agent = ZEX.GetPlayer(offer.agent)
  if agent then agent.receiveFromSociety('estate', 'bank', math.floor(house.price * Config.Commission / 100), 'commission') end
end, 'Accept the house offered to you')

RegisterNetEvent('my_agency:safe', function(number)
  local player, house = ZEX.GetPlayer(source), Config.Houses[number]
  if not player or not house or not owners then return end
  if owners[number] ~= player.characterId then return player.notify('This is not your house.', 'error') end
  player.openStash('house_' .. number, house.door)
end, { debit = 2 })
AddEventHandler('playerDropped', function() offers[source] = nil end)
```

<!-- my_agency/client.lua -->
```lua
for number, house in ipairs(Config.Houses) do
  ZEX.AddPoint({ coords = house.door, text = house.label, icon = 'door',
    action = function() TriggerServerEvent('my_agency:safe', number) end })
  ZEX.CreateBlip({ name = house.label, coords = house.door, icon = 'blip_store_convenience', category = 'exploration' })
end
```

## A private flat

One inside for everyone, and each player is alone in it: an instance. Put your own places.

<!-- my_flat/fxmanifest.lua -->
```lua
fx_version 'cerulean'
game 'gta6'
lua54 'yes'

dependency 'zexframework'
zex_version '0.9'

shared_scripts { '@zexframework/import.lua', 'config.lua' }
server_script 'server.lua'
client_script 'client.lua'
```

<!-- my_flat/config.lua -->
```lua
Config = {
  Door = vector3(-2100.0, -5560.0, 4.8),
  Inside = vector3(-2300.0, -5700.0, 30.0),
}
```

<!-- my_flat/server.lua -->
```lua
local function near(id, place, distance)
  local here = ZEX.GetPlayerCoords(id)
  return here and #(here - place) < distance
end
local function go(id, place) ZEX.Teleport(id, place.x, place.y, place.z) end
-- A free instance for this player alone. ZEX gives it back when they leave it.
local function alone(id) return ZEX.EnterInstance(ZEX.CreateInstance(), id) end

RegisterNetEvent('my_flat:enter', function()
  local id = source
  if not near(id, Config.Door, 4.0) or ZEX.IsDead(id) then return end
  if not alone(id) then return ZEX.Notify(id, 'The flat is closed.', 'error') end
  go(id, Config.Inside)
end, { debit = 2 })

RegisterNetEvent('my_flat:leave', function()
  local id = source
  if not near(id, Config.Inside, 4.0) or ZEX.IsDead(id) then return end
  go(id, Config.Door)
  ZEX.LeaveInstance(id)
end, { debit = 2 })

-- Who left the server inside comes back inside: alone again.
AddEventHandler('zex:playerLoaded', function(id)
  CreateThread(function()
    for _ = 1, 120 do
      if near(id, Config.Inside, 30.0) then return ZEX.GetInstance(id) == 0 and alone(id) end
      Wait(1000)
    end
  end)
end)
```

<!-- my_flat/client.lua -->
```lua
ZEX.AddPoint({ coords = Config.Door, text = 'Go in', icon = 'door', action = function() TriggerServerEvent('my_flat:enter') end })
ZEX.AddPoint({ coords = Config.Inside, text = 'Go out', icon = 'door', action = function() TriggerServerEvent('my_flat:leave') end })
```

To invite a friend, put them with the owner, then move them: `ZEX.EnterInstance(ZEX.GetInstance(owner), friend)`.

## Scripts of several creators together

- **The jobs** are shared: `police` can be created by one script and used by ten others, with `hasJob('police')` and `GetOnDuty('police')`.
- **The commands** belong to their script. Two with the same name: the first keeps it, and the console names both. The owner of the server gives another word to one of them, in `config.commands.lua`: `cuff = { enabled = true, name = 'handcuff', access = { { job = 'police' } } },`. The same line changes who can use it, or turns it off.
- **Give your commands a precise name**: `police_duty`, not `duty`.
- **The events and the tables** start with the name of your resource: `my_police:cuff`, `my_houses`.
- **Every event a player sends has a limit**: `{ debit = 2 }` at the end of `RegisterNetEvent` is the most per second and per player, and SixM ignores the rest. Check every argument: it can be missing.
- **What is common to every job** is already in zexframework: hiring, grades, pay, company account, bills, licenses, owned vehicles. Do not write it again: the scripts then work together.
