# zexframework

The ZexM framework. It keeps what several resources share: players, ranks, jobs, money, items, commands, spawn and death. It holds the truth and tells the others when it changes; each resource does the rest.

It forces no content: no ready job, no ready item, no window. Each part can be turned off, and a server can also start without it.

## Install

In `server.cfg`:

```cfg
set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database"

ensure chat
ensure zex_sql
ensure zexframework

# All optional: take out the ones you do not want.
ensure zex_notify       # the notifications
ensure zex_interact     # the key to press
ensure zex_target       # hold Alt, aim, choose
ensure zex_actions      # what Alt can do: doors, keys, searches, cash machines
ensure zex_character    # creating the character
ensure zex_inventory    # the window of the inventory
ensure zex_fuel         # the fuel of the vehicles
ensure zex_speedo       # speed, fuel and engine, at the wheel
ensure zex_hud          # the money, the hunger and the thirst on the screen
ensure zex_death        # the death screen, and E to get up
```

1. Create an empty database. The tables are created and updated alone, nothing is erased. The console says `database ready`.
2. Become owner, just below.

### Become owner

1. Join your server.
2. In the **console of the server** (not in the game), write the line it shows you: `setgroup 1 owner`, where `1` is your number. You also see it with `/id`.

That is all: no file to change, no restart, and it is kept in the database, the only truth for ranks. Then the console or an owner can give any rank to any player, owner too, with `setgroup`. To remove it: `setgroup 1 user`.

Another way, for several servers: write the license shown when you join in `config.lua`, `Config.Owners = { 'license:…' }`, then restart. It only starts things: the first time this license joins, it becomes owner in the database, once; after that `setgroup` changes it like any other rank. A local server made by the launcher already has your license there.

**Without a database**, it starts and says so. Still working: joining, the start point, death, notifications, and the commands for the owners of `config.lua` (only while there is no database) and the console. The players see it: a message says that their character is not lost, and comes back every 30 seconds. When the database answers, the players already here are loaded, without a restart.

### What each script needs

Each one works alone, with only what is in the second column. Nothing is asked for, and no warning is written, when the others are not there.

| Script | Needs | Uses if it is there |
|---|---|---|
| `zex_sql` | a MariaDB or MySQL database | |
| `zexframework` | `zex_sql` | `chat`, `zex_notify`, `zex_interact`, `zex_target`, `zex_death`, `zex_character`, `zex_inventory` |
| `zex_notify` | nothing | `zexframework`: its settings, colour and language |
| `zex_interact` | nothing | `zexframework`: the same colour and language |
| `zex_target` | nothing | `zexframework`: the same colour and language |
| `zex_actions` | `zexframework` | `zex_target`, which shows its choices: without it, nothing. `zex_inventory`: its items, and the choice Give |
| `zex_death` | `zexframework` | |
| `zex_hud` | `zexframework` | `zex_proximity`: the microphone. `zex_phone`: hidden while the phone is out |
| `zex_fuel` | `zex_sql`, `zexframework` | `zex_target`: the pumps; `zex_inventory`: the fuel can |
| `zex_speedo` | nothing | `zex_fuel`: the level. `zex_hud`: its place next to the rounds |
| `zex_character` | `zex_sql` | `zexframework`: the character is kept with the player, and the language is the same. `zex_inventory`: a vest that is worn is not kept with the clothes |
| `zex_inventory` | `zexframework` | `zex_target` or `zex_interact`: the items on the ground and the trunk |
| `zex_proximity` | nothing | `zex_hud`: its microphone. `zex_notify`, else `chat`: its messages |
| `zex_phone` | nothing | |
| `zex_ipl` | `zexframework` | off: it also needs `set 6m_interieurs 1` in config.cfg |

### Use your own system

Two lines of `config.lua`. `Config.Resources` gives a part to another resource: see "The resources around ZEX". `Config.Modules` turns a part off: no command, no key and nothing on the screen is left from it.

| Instead of | Write | Then |
|---|---|---|
| the notifications, the prompts, the aim, the death screen, the character, the items | `Config.Resources = { … }` | see "The resources around ZEX" |
| no notification on the screen | `notify = false` | the texts are in the console of the player (F8), never in the chat |
| no prompt | `interact = false` | `ZEX.ShowPrompt` returns `false` |
| the names above the heads | `nametags = false` (already so) | call `ZexM.SetNameTags` yourself |
| the window of the inventory | do not install `zex_inventory` | ZEX still keeps the items: `GetInventory`, `zex:onInventory` and `zex:onSlots` (see "Client") |
| the items | `items = false`, without `zex_inventory` | ZEX keeps no item, the cash is a simple account |
| death | `death = false`, or `Config.Death.Mode = 'script'` | see "A hospital" |
| the bans | `bans = false` | no command, and nobody is refused; the table stays |
| hunger and thirst | `status = false` | nothing goes down; `GetStatus` gives `nil`. Or keep them and give them back from your own inventory with `AddStatus` |
| the bills | `bills = false` | no table read, no command; `CreateBill` answers `false, 'disabled'` |
| the licenses | `licenses = false` | `HasLicense` gives `false`, no command |
| the owned vehicles | `vehicles = false` | your garage keeps its own table; the functions answer `false, 'disabled'` |
| the point on the map of a vehicle: everyone aboard has it, and it stays with the vehicle when they get out | `waypoint = false` | each player keeps their own point |
| the elevators | no `set 6m_ascenseurs 1` in `config.cfg`: off without the line | the game keeps its own. Your script can use `ZexM.GetElevator` and the others |
| the commands | `commands = false` | `/nametag` only depends on `nametags`; turn its line off in `config.commands.lua` to remove it |

## Settings

Two files:

- `config.lua`: your server.
- `config.commands.lua`: every command, one line each: on or off, the word to type, and who can use it.

After a change, restart the server. `restart zexframework` also stops the resources that depend on it (`zex_character`, your jobs…) and does not start them again: you must `ensure` each one.

A mistake never stops the server: the console gives the file, the line and what to write, and the normal value is used. `config.cfg` sets the world and ZexM itself; nothing is in both.

### Language

`Config.Language = 'fr'` changes everything the players read, in every ZEX script: notifications, inventory, names of the items, creation of the character.

| | | | | |
|---|---|---|---|---|
| `ar` Arabic | `cs` Czech | `da` Danish | `de` German | `en` English |
| `es` Spanish | `fi` Finnish | `fr` French | `he` Hebrew | `hu` Hungarian |
| `id` Indonesian | `it` Italian | `nl` Dutch | `no` Norwegian | `pl` Polish |
| `pt` Portuguese (Brazil) | `pt-PT` Portuguese (Portugal) | `ro` Romanian | `ru` Russian | `sv` Swedish |
| `tr` Turkish | `uk` Ukrainian | `zh-Hans` Chinese (simplified) | `zh-Hant` Chinese (traditional) | |

This one line is the language of every ZEX script: screens, commands, refusals, names of items, notifications, chat, voice, phone. The language chosen in the launcher of a player changes none of them. A script used without zexframework keeps the `Language` of its own `config.lua`. A script of yours reads it with `GetLanguage()`, or `GetConvar('zex_language', 'en')`.

These are the 24 languages of the launcher, with the same codes. A text missing in `pt-PT` is read in `pt`, then in English.

**Change some words.** They come before the files of ZEX, and an update never erases them:

```lua
Config.Texts = {
  refused = 'No.',                            -- a text of zexframework
  zex_inventory = { window_title = 'Bag' },   -- a text of another script
  items = { water = 'Spring water' },         -- the name of an item
}
```

**Add a language.** Copy `locales/en.lua`, for example to `locales/ja.lua`, translate it, then write `Config.Language = 'ja'`. Keep each `%s`, `%d` and `{1}`, in the same order. A missing text is shown in English, and the console names it.

Each resource with a page has its own letters: Barlow Condensed, and in `page/fonts` Fira Sans Extra Condensed for Russian and Ukrainian, Noto Sans Arabic for Arabic (350 KB, licenses beside them). A page only reads them when such a letter is shown. Copy this folder in your resource to use them. Hebrew and Chinese use the fonts of Windows. Arabic and Hebrew are read from the right.

### Every other setting

They all have a good value. To change one, add a line in `config.lua`.

| Line | What it does |
|---|---|
| `Config.Starts = { }` | several arrival points, `{ x = 0.0, y = 0.0, z = 0.0, h = 0.0 }` on each line: each new player starts at one of them, drawn at random, never the same twice in a row. They then replace `Config.Start` everywhere. Empty: `Config.Start` |
| `Config.LastPosition = true` | players come back where they left; who left in the air, on the ground below (with a ZexM that cannot look for it: the last ground they had). No ground there: `Config.Start`, and the console says it. `false`: always `Config.Start` |
| `Config.Notify = { Position = 'minimap', Max = 5, Accent = '#cf1236' }` | where the notifications are (`'minimap'`, `'top-right'`, `'top-left'`, `'bottom-right'` or `'bottom-left'`) the most at the same time, and the colour of the announcements |
| `Config.PlayerBlips = false` | `true`: a point for each other player, on the map and the minimap. The blips of your scripts do not change. A line `set 6m_mp_reperes` in `config.cfg` wins over it: 1 shown, 0 hidden |
| `Config.MapName = 'character'` | the name of a player on the map, on their own point and on the points of the others when they are shown: `'character'`, first and last name, or `'account'`, their ZexM name. No character yet: their ZexM name |
| `Config.Camera = 'always'` | the arrival camera, from the sky: `'always'`, `'new'` players or `'never'`. Never shown before `zex_character`, which has its own |
| `Config.CameraSteps = { 1400, 400, 120 }` | its views, in metres above the player, from the highest |
| `Config.CameraSeconds = 3.0` | how long they take together |
| `Config.Death.Key = 38` | the key to get up (38: E) |
| `Config.Death.WarnAfter = 120` | mode `'script'`: seconds before the console warns that nobody got a player up |
| `Config.MaxMoney = 1000000000000` | the most one account can hold |
| `Config.PayEvery = 30` | minutes on duty between two pays; `0`: no pay |
| `Config.PayAccount = 'bank'` | the account that receives the pay |
| `Config.ItemWeight = 30000` | what a player can carry, in grams; `0`: no limit |
| `Config.ItemSlots = 40` | number of slots |
| `Config.ItemDistance = 3.0` | metres, to give, pick up or use a stash |
| `Config.RenameItems = true` | players can give another name to what they carry |
| `Config.VehicleTrunk = { slots = 30, weight = 60000 }` | the trunk of each vehicle; `slots = 0`: no trunk |
| `Config.VehicleGlovebox = { slots = 5, weight = 5000 }` | its glovebox; `slots = 0`: no glovebox |
| `Config.Vehicles = { Speed = 1.0, EngineDamage = 1.0, Models = {} }` | the top speed, from 0.1 to 2 (`0.7`: slower, `2`: twice as fast; the acceleration can change too), and how fast the engine breaks, from 0 (never) to 10. `Models`: other values for some models, `{ models = { 'ambulance' }, Speed = 1.2 }`. Set again on every vehicle that appears; at `1.0`, ZEX touches nothing and another script can set it. Needs a ZexM that can: else the console says so |
| `Config.Vehicles.Banned = {}` | vehicles nobody can have, by the name of `/car`: `{ 'rhino', 'lazer' }`. `/car` refuses them; made by another script, they are removed at once, and the people inside get out |
| `Config.Vehicles.PerPlayer = 0` | the most vehicles each player can have out: above, their oldest empty one goes, never with somebody less than 40 m away. `0`: no limit |
| `Config.Vehicles.CleanEvery = 0` | minutes between two removals of the empty vehicles, announced 1 minute before, then 10 seconds before. `0`: never. Like `PerPlayer`, it never takes a vehicle linked in `zex_vehicles`, nor one made by a script of the server |
| `Config.Vehicles.Keep = {}` | vehicles that `PerPlayer` and `CleanEvery` never remove nor count, by the name of `/car`, with their ready looks: `{ 'seashark', 'sedna', 'azure' }` for the jet skis. `/dv`, `/dvall` and `Banned` take them as any other |
| `Config.Vehicles.KeepMax = 60` | above this number of vehicles of `Keep` on the server, the oldest empty ones go, never with somebody less than 40 m away. `0`: no limit |
| `Config.BringPerSecond = 2` | how many players `/bringall` moves each second (off on a new server) |
| `Config.VehicleDays = 30` | at the start of the server, the trunk and the glovebox of a vehicle ZEX does not know are erased if nobody opened them for this number of days; `0`: never. The vehicles of `zex_vehicles` always keep theirs (see "Owned vehicles") |
| `Config.GroundMinutes = 15` | how long a dropped item stays; `0`: until the server restarts |
| `Config.GroundMax = 1000` | the most items on the ground at the same time; `0`: no limit |
| `Config.GroundMaxPlayer = 30` | the same for one player. Above, nothing is lost: the item stays in their inventory |
| `Config.OwnerCanDoAll = false` | `true`: the owner has every command, even without being written |
| `Config.RankOrder = { 'owner', 'superadmin', 'admin' }` | you only kick and ban players below you |
| `Config.StrictRanks = false` | `true`: every staff command only works on players below you, not just `/kick` and `/ban` |
| `Config.WeatherSeconds = 30` | how long the sky takes to change with `/weather` |
| `Config.CommandsPer10s = 10` | per player; the next ones are ignored |
| `Config.StaffHistory = true` | keeps staff commands and refusals (`zex_admin_log`) |
| `Config.StaffHistoryDays = 0` | `0`: for ever |
| `Config.MoneyHistory = true` | keeps every money move (`zex_money_log`) |
| `Config.JoinWithoutDatabase = true` | `false`: nobody joins while the database does not answer |
| `Config.SaveDelay = 1000` | milliseconds between a change and its writing |
| `Config.PositionEvery = 15` | seconds between two readings of each position |
| `Config.PayFromSociety = false` | `true`: the pay comes out of the account of the job |
| `Config.BillAccount = 'bank'` | the account that pays the bills, and receives the bills of players |
| `Config.MaxCharacters = 1` | characters per account, see "Several characters" |
| `Config.Status = { … }` | hunger and thirst: see "Hunger and thirst" |

Another account: `Config.StartMoney = { money = 500, bank = 5000, dirty = { label = 'Dirty money', start = 0 } }`.

The cash is an item: the player sees it in the inventory, gives it, drops it or puts it in a trunk. There is only one balance, so `addMoney(50)` and `addItem('money', 50)` do the same thing. `item = true` does the same for another account, and `money = { start = 500, item = false }` takes the cash out of the inventory. Cash is never refused for lack of room: what has no slot is counted, and shown as soon as one is free.

## Death

With the `server.cfg` of ZexM, a dead player sees how long to wait, then presses `E` to get up where they are (`Config.Death.KeyAfter`: 3 seconds). No doctor is needed. Who leaves dead comes back dead, with the same key. `/revive` and `ZEX.Revive(id)` work at any time.

Without a death screen, they stay on the ground: no screen, no sound, no effect, no key. After 30 seconds they get up alone at `Config.Start`, and who leaves dead comes back alive there (`Config.Death.NoScreenAfter`; `0`: only `/revive` or a script gets them up). Two choices:

- **the death screen of ZexM**: keep `ensure zex_death` in `server.cfg`. It shows how long to wait, and `E` gets the player up. Its effects (camera, slow motion, screen) are off in its `config.lua`;
- **your own script**: write `Mode = 'script'` in `Config.Death`, or ZEX gets the player up before your script. It listens to `zex:playerDied` and calls `ZEX.Revive`, like "A hospital" below. A resource named in `Config.Resources.Death` does not need it while it runs: ZEX sees a death screen.

`KeyAfter` and `AutoAfter` only count while a death screen runs. Without one, `'spot'` means `Config.Start`; `'location'` and `'nearest'` keep their place of `Places`, also for who left dead.

`Config.Death.Mode` chooses where a dead player gets up:

| | |
|---|---|
| `'spot'` | where they died |
| `'location'` | the first place of `Places` |
| `'nearest'` | the closest place of `Places` |
| `'script'` | another resource decides when and where; ZEX only keeps the state |

`KeyAfter = 3`: after 3 seconds, the player can press E to get up. `AutoAfter = 0`: they never get up alone; with `10`, they get up after 10 seconds even without pressing E. Mode `'script'` uses neither. `Black = 2.5`: when they get up more than 100 metres away, the screen stays black until the ground is there, then 2.5 seconds more, so that the place can load.

The server holds the state, and the database keeps it: with a death screen or `Mode = 'script'`, who leaves dead comes back dead, at the same place. `/revive`, `/heal` and the key all go through the server.

### Functions (server)

| | |
|---|---|
| `ZEX.IsDead(id)` | `true` or `false` |
| `ZEX.GetDeath(id)` | `{ since, seconds, x, y, z, h, cause, killer, killerName, killerId, weapon, part, distance, back }`, or `nil`. See "Who killed them" |
| `ZEX.KnockDown(id, { cause = , killer = })` | puts a player down, on the ground like any dead player; both are optional |
| `ZEX.Revive(id, { x, y, z, h }, health)` | gets them up there; no place: where they are. `health` goes from 1 to 200, where 200 is full health and 100 is half; nothing: full |
| `ZEX.AllowRevive(id)` | your script already gets players up in their own game: ZEX follows it, for 15 seconds. See "A script that gets players up by itself" |
| `ZEX.HoldDeath(id, seconds)` | someone helps them: they do not get up alone before the end, nor with the key, and they see it. Call it when the help is on its way: without it, `NoScreenAfter` gives a doctor 30 seconds. 120 seconds at most; `0`: it is over. `false, 'held'`: someone helps them already, or did a second ago |

`KnockDown`, `Revive`, `AllowRevive` and `HoldDeath` return `true`, or `false` and why: `left`, `alive`, `dead`, `point`, `disabled`, `held`. On the player object: `isDead()`, `getDeath()`, `knockDown(…)`, `revive(place, health)`.

### Events

| | |
|---|---|
| server: `zex:playerDied` (id, death) | `death.back` is `true` when they left dead and just came back |
| server: `zex:playerRevived` (id, place) | |
| client: `zex:onDeath` ({ mode, key, keyAfter, autoAfter, back }) | |
| client: `zex:onDeathText` (text, title, parts, key) | what to show; `CancelEvent()`: you show it. `parts`: the same sentence with `\1` where the key goes, `key`: its name; both `nil` while there is no key |
| client: `zex:onRespawn` ({ x, y, z, h }) | |

### Who killed them

When the bullet of another player kills (`set 6m_synchro_degats 1`, already in the `config.cfg` of a new server), the server knows it, and `zex:playerDied` and `ZEX.GetDeath` give:

| | |
|---|---|
| `cause` | `'shot'` |
| `killer`, `killerName`, `killerId` | their identifier, their name, and the number they had at that moment: they can have left since. `killerId` is `nil` when the dead player left and came back |
| `weapon` | the name of the weapon in the game |
| `part` | `'head'`, `'body'` or `'legs'`, as the game of the shooter says it: a changed game can lie, do not pay for it |
| `distance` | in metres |

```lua
-- server.lua of your resource
AddEventHandler('zex:playerDied', function(id, death)
  if death.back or death.cause ~= 'shot' then return end
  print(('%s killed %s from %.0f m'):format(death.killerName or '?', GetPlayerName(id), death.distance or 0))
end)
```

Fists, blades, cars, falls, drowning and explosions: ZexM does not say it yet, and all these fields are empty. What a script gives to `KnockDown` comes first.

### A hospital

Two things are ready already: the items of `zex_inventory` that give health or get someone up, and the gesture of `zex_actions` to help a player on the ground.

With `Mode = 'script'`, this is a whole hospital: 20 seconds after the death, the player wakes up in the closest free bed.

<!-- hospital -->
```lua
-- server.lua of your resource. Put your own beds.
local WAIT = 20
local BEDS = {
  vector4(-2160.0, -5600.0, 4.84, 90.0),
  vector4(-2160.0, -5603.0, 4.84, 90.0),
}
local used = {}   -- bed number → time when it is free again

AddEventHandler('zex:playerDied', function(id, death)
  SetTimeout(WAIT * 1000, function()
    local now = ZEX.GetDeath(id)
    if not now or now.since ~= death.since then return end   -- up already, or another death since
    local best, closest = 1, math.huge
    for i, bed in ipairs(BEDS) do
      local away = #(vector3(bed.x, bed.y, bed.z) - vector3(death.x or 0.0, death.y or 0.0, death.z or 0.0))
      if (used[i] or 0) < GetGameTimer() and away < closest then best, closest = i, away end
    end
    if ZEX.Revive(id, BEDS[best]) then used[best] = GetGameTimer() + 30000 end
  end)
end)
```

If no resource gets a player up, they stay down and the console says it. `revive 12` in the console always works.

### A script that gets players up by itself

A script made for another server often gets the player up in their own game, with `NetworkResurrectLocalPlayer`. Keep it as it is, and add one line in its server side, just before the event it sends:

```lua
-- server.lua of that script
exports.zexframework:AllowRevive(id)
TriggerClientEvent('hospital:revive', id)
```

ZEX then counts the player as alive, where your script put them, and `zex:playerRevived` is sent. ZEX gets nobody up alone during these 15 seconds. Without this line the player goes back to the ground: only the server can say that someone gets up. The console says which line is missing.

A player who gets up, by ZEX or by your script, and dies again has the whole wait again.

### What ZexM cannot do yet

- The game of the player says that they died. Check `ZEX.IsDead(id)` before each action that counts.
- Only the bullets of another player have a cause and a killer ("Who killed them"). For the rest they are empty, unless your script gives them to `KnockDown`.

## Ranks and commands

The whole list, with who has each one: [COMMANDS.md](COMMANDS.md). In the game, `/help` shows the commands you can use, and `/help car` how to write one.

Every command has one line in `config.commands.lua`:

```lua
car = { enabled = true, name = 'car', access = { 'admin', 'superadmin', 'owner' } },
```

| | |
|---|---|
| `enabled` | `false`: nobody has it, and its name is free. Only the command goes: `ZEX.CreateBill` still works without `/bills` |
| `name` | what players type. The word on the left never changes |
| `access` | `'everyone'`, or a list of ranks and jobs: `{ 'admin', { job = 'mechanic', grade = 1 } }`. Only those written |

- Someone who is not in the list is refused by the server, and does not see the command in the chat.
- Two commands with the same name: the first keeps it, and the console names both.
- A mistake (a rank that does not exist, a forgotten comma) is written in the console with its line. That command stays closed, the others work.
- The old short form still works: `car = { 'admin' }`, or `car = false`.

### Add a rank

A rank is only a name. It only opens the commands where it is written.

Example: a rank "helper" that can only bring a player.

1. In the console: `createrank helper`
2. In `config.commands.lua`, on the line `bring`: `access = { 'helper', 'admin', 'superadmin', 'owner' }`, then restart the server.
3. `setgroup 12 helper`: player 12 has `/bring` right away, and nothing else.

- **Refused by default**: a command without a line, an unknown rank or a silent database give nothing.
- **Removing a rank** works right away, even in the middle of a game. Deleting a rank makes its players `user`.
- **owner** is given like any rank: with `setgroup` in the server console, or in the game by an owner. `Config.Owners` in `config.lua` only makes the first owners: each license there becomes owner once, at its first connection; after that, only the database counts. An owner follows the same rule: only the commands where `owner` is written.
- **A created rank** (`createrank`) is placed among the others by `Config.RankOrder` (`config.lua`): write the whole list there, from the highest to the lowest, starting with `owner`: `Config.RankOrder = { 'owner', 'superadmin', 'admin', 'helper' }`. A rank that is not in the list is just above `user`, below all the others.
- You only kick and ban a player below you (`Config.RankOrder`), and nobody bans an owner. Every other staff command works on any player, whatever their rank: only the right to the command counts. `Config.StrictRanks = true` keeps all of them for players below you.
- A rank added by hand in the table `zex_ranks` is read with `/zexreload`.

A website or a control panel reads and changes the bans, the ranks and the jobs through the console of the server, also for players who are away: the command `zexpanel`, refused to every player.

To choose a player: `12` (their number in the session), `#45` (the number of their character, which never changes) or `me`. Each player sees theirs with `/id`.

**A player who is away**: `setgroup`, `setjob`, `givemoney`, `removemoney` and `setmoney` also take `#45` or `license:…`. The change is on the character they play. Your rank must be above theirs, as if they were here.

`/car` takes the name of a vehicle (`thrax`), a ready look of a notable one (`cheetah2_excon_artpuzzle_preset1`) or the name shown in the game (`grotti cheetah`). The words of `/weather` are in `config.lua`, `Config.Weathers`. `/return` goes back to where you were before `/tp`, `/tpm`, `/goto`, `/bring` or `/return`.

## Bans

| Command | Example |
|---|---|
| `/ban <player> <duration> <reason>` | `/ban 12 7d Insults` |
| `/banoffline <license> <duration> <reason>` | `/banoffline license:1a2b 12h Left to avoid the staff` |
| `/unban <number>` | `/unban 3` |
| `/bans` | the current ones, the latest first |

A duration is `30m`, `12h`, `7d` (3650 days at most) or `perm`. In `config.commands.lua`, admins can ban, and only superadmins and owners can lift a ban.

- A ban is on the license of the ZexM account: it follows the player on every computer, and never touches someone else on the same connection.
- A banned player is refused before their character is read. They see the reason, the end and the number of the ban, in the language of the server. Dates are in the time zone of the server.
- You only ban a player below you, here or not. Nobody bans themselves, and an owner is never banned: first give them another rank with `setgroup`.
- A ban ends alone. One ban at a time per account: lift it to change it.
- **One list for the whole server**: this table. The panel, `/ban`, the server console and `BanPlayer` in a script all write here, and each sees and lifts the bans of the others. If the server already had a `bans.json` (bans made before ZEX), its current bans are copied here once, with the author `bans.json`, and the file becomes `bans.json.importe`.
- **While ZEX is stopped** (an update, `restart`), ZexM refuses the banned players itself, with the last list it read. It keeps that list in memory only: if the whole server restarts without ZEX, only `bans.json` counts.
- **Without a database**: if it stops during the game, the bans already read still work. When the server starts, nobody joins until the bans are read. If the database does not answer, the player and the console both say so. Only a server with no database at all lets everyone in.

Table `zex_bans`: `license`, `name`, `reason`, `author`, `created_at`, `ends_at` (0: for good), `lifted_by`, `lifted_at` (0: not lifted). Nothing is ever erased from it. A line changed by hand is read at the next try of the player, or with `/zexreload`.

From your resource (server, in a thread):

```lua
local ok, number = ZEX.Ban(source, '7d', 'Cheating')          -- a player, or 'license:…'; else false and why
ZEX.Unban(number)
local ban = ZEX.IsBanned('license:1a2b')                       -- false, or { id, name, reason, author, created, ends }

AddEventHandler('zex:banned', function(ban) end)               -- for example to write it on your Discord
AddEventHandler('zex:unbanned', function(ban) end)             -- ban.liftedBy
```

Add the number of a staff player at the end of `Ban` or `Unban` to act in their name: `Ban` then checks their rank. Check yourself who can ask, with `HasAccess`.

## Write a resource

```lua
-- fxmanifest.lua
fx_version 'cerulean'
game 'gta6'

dependency 'zexframework'
zex_version '0.9'                          -- the version of zexframework you wrote it with
shared_script '@zexframework/import.lua'
server_script 'server.lua'
```

```lua
-- server.lua
local PRICE = 5

RegisterNetEvent('shop:bread', function()
  local player = ZEX.GetPlayer(source)
  if not player then return end                          -- their data is not loaded yet
  if not player.canCarryItem('bread', 1) then return player.notify('You carry too much.', 'error') end
  if not player.removeMoney(PRICE, 'bread') then return player.notify('You need $5.', 'error') end
  player.addItem('bread', 1)
end)
```

The player asks, the server decides. Never receive a price, an amount or a rank from the player.

Three complete examples to copy, a shop, a police and an estate agency: [SCRIPTS.md](SCRIPTS.md).

**Your texts in several languages.** The scripts of ZEX have no language file: all their words are in `zexframework/locales`. Yours stay in your resource, one file per language, with `server_scripts { 'locales/*.lua', 'server.lua' }`:

```lua
-- locales/en.lua
Locales['en'] = { hello = 'Hello %s' }
```

```lua
-- locales/fr.lua
Locales['fr'] = { hello = 'Salut %s' }
```

Then `ZEX.Text('hello', name)`. Your script follows `Config.Language`, in English if it does not have this language. The owner of the server can change your words: `Config.Texts = { your_resource = { hello = 'Hey' } }`.

### Say that it is compatible

`zex_version '0.9'` in `fxmanifest.lua` is the oldest version of zexframework your resource works with. A few seconds after the start, the console of the server says:

```
zexframework 0.10.0: language en, 3 compatible resource(s): zex_character, zex_inventory, my_shop
```

| The console says | What to do |
|---|---|
| `my_shop needs zexframework 0.11, you have 0.10.0` | update zexframework |
| `my_shop: no zex_version` | add the line to its `fxmanifest.lua` |

A resource started later is checked too. ZEX never stops a resource: it only says it. A resource that is not installed is never asked for.

### Add a command

```lua
ZEX.RegisterCommand('cuff', { 'admin', { job = 'police', grade = 1 } }, function(source, args)
  TriggerClientEvent('police:cuff', args.player)
end, 'Cuff a player', { { name = 'player', type = 'player' } })
```

- The access: `'everyone'`, a rank, a job with its lowest grade, or a list of them.
- The parameters are checked before your function. Types: `player`, `integer`, `number`, `word`, `text`, `rank`, `job`, `item`, `account`, `who` (a player, or the identifier of one who is away: `args.away` is then `{ name, group }`). `optional = true`: can be missing. `act = true`: only a player whose rank is lower, or themselves; for staff commands only, two players with the rank `user` cannot act on each other. `act = 'any'`: any player, except with `Config.StrictRanks`.
- The owner of the server can add a line for it in `config.commands.lua`: `cuff = { enabled = true, name = 'handcuff', access = { 'admin' } },`. It comes before what the script says: who can use it, the word to type, or `enabled = false`.
- The console of the server can use every command, with `source` = 0: there is no player then.
- Two resources, one name: the second is refused, and the console names both.

Elsewhere than in a command, check on the server, every time:

```lua
if not ZEX.HasAccess(source, { 'estate_agent', { job = 'agency', grade = 1 } }, 'sell a house') then return end
```

### Add a job, an item, a stash

```lua
ZEX.RegisterJob('agency', { label = 'Agency', grades = {
  [0] = { label = 'Trainee', salary = 20 },
  [1] = { label = 'Agent', salary = 50 },
  [2] = { label = 'Director', salary = 90, boss = true },   -- boss: hires, promotes, fires
} })
ZEX.RegisterItem('water', { label = 'Water', weight = 500, max = 10, stack = 5 })              -- grams
ZEX.RegisterItem('backpack', { label = 'Backpack', weight = 800, bag = { slots = 10, weight = 10000 } })
ZEX.RegisterUsableItem('water', function(source, item)
  ZEX.GetPlayer(source).removeItem('water', 1, item.slot)
end)
ZEX.RegisterStash('agency', { label = 'Safe', slots = 50, weight = 100000 })
ZEX.RegisterStash('bin', { label = 'Bin', slots = 20, temporary = true, minutes = 60, refused = { 'id_card' } })
```

`temporary = true`: this stash is never written in the database, and a restart empties it. It takes no bag. Also, only with it: `minutes`, how long an item stays (`0`: until the stash is closed); `refused`, the items it does not take; `put = false` or `take = false`.

`max`: the most a player can carry in all. `stack`: the most in one slot. Without them, or `0`: no limit.

No job is ready, `police` included: the script that needs one creates it. `zex_inventory` brings its items (`water`, `bread`, the weapons…); without it, there is none: `if not ZEX.GetItems().water then … end`.

`gameName = 'weaponspec_…'`, also optional: its name in the game. The commands and the functions accept both: `/giveitem me weapon_knife` and `/giveitem me weaponspec_melee_knife_default`, `player.addItem('weapon_knife')` and `player.addItem('weaponspec_melee_knife_default')`.

The label of an item is optional: without it, its name is read in `Config.Texts.items`, then in the language of the server.

The same name registered twice, by you or by another resource, is not an error: it returns `true`. The first time, jobs and items are written in the database. Then **the database wins**: change a salary or a weight in `zex_job_grades` or `zex_items`, then `/zexreload`. If the resource is removed, players keep their job and their items.

### Put a blip on the map

In a **client** script:

```lua
for _, at in ipairs({ vector3(-2152.2, -5613.6, 4.8), vector3(-2080.0, -5540.0, 4.8) }) do
  ZEX.CreateBlip({ name = 'Supermarket', coords = at, icon = 'blip_store_convenience', color = 3, category = 'exploration', shortRange = true })
end
```

| No. | Name | No. | Name | No. | Name |
|---|---|---|---|---|---|
| 1 | Personal | 4 | Activities | 7 | Ammu-Nation |
| 2 | Story (shows all) | 5 | Exploration | 8 | Style |
| 3 | Heists | 6 | Vehicles | 9 | Food and drinks |

`category` takes the number or the name, `icon` the name of the icon or its number, `color` a number from 1 to 82. These are the numbers of ZexM, not those of other platforms. Also optional: `style` and `modifier`, by name.

`shortRange = true` is for the places that never move, like shops: far away, the blip leaves the edge of the minimap, and comes back when the place is near. `shortRange = 500` does the same at 500 metres. The large map always shows it. Leave it out for a destination or a mission, the player must see where to go.

The blips go away when your resource stops; `ZEX.RemoveBlip(blip)` removes one before.

## Company accounts

Each job has an account: the money of the company (tables `zex_society` and `zex_society_log`). It is created at 0 the first time it is used. `unemployed` has none.

| Function (server) | Returns |
|---|---|
| `ZEX.GetSocietyMoney(job)` | the balance, or `nil` if the job does not exist. `ZEX.GetSocietyMoney('police')` → `12500` |
| `ZEX.AddSocietyMoney(job, amount, reason)` | `true, balance`. `ZEX.AddSocietyMoney('police', 500, 'fine')` |
| `ZEX.RemoveSocietyMoney(job, amount, reason)` | `true, balance`, or `false, 'money'` if the company does not have it |
| `player.paySociety(job, account, amount, reason)` | from the player to the company, written in one go. `player.paySociety('mechanic', 'bank', 250, 'repair')` |
| `player.receiveFromSociety(job, account, amount, reason)` | from the company to the player, in one go |

A refusal is `false` and why: `job`, `amount` (a whole number above 0), `money`, `maximum`, `account`, `left`, `loading` (the database is not read yet), `disabled` (`money` or `jobs` off).

Event (server): `zex:societyChanged` (job, balance, change, reason).

`Config.PayFromSociety = true`: the pay of each job comes out of its account. When it is empty, nobody is paid and the player is told.

## Bosses

A grade written `boss = true` runs the job (column `boss` of `zex_job_grades`). If no grade of a job has it, the highest grade is the boss. A boss only acts on grades below their own, and only in their job. There is no menu: the commands are enough, and a resource can build its own menu with the functions.

| Function (server) | Returns |
|---|---|
| `ZEX.IsBoss(id)` | `true` if the player has a boss grade. `if ZEX.IsBoss(source) then … end` |
| `player.isBoss()` | the same, on the player object |
| `player.hire(id, grade)` | `true`: the player `id` joins the job of the boss, at `grade` (0 if `nil`). `boss.hire(3, 1)` |
| `player.promote(id, grade)` | `true`: someone of the job gets another grade, below the boss. `boss.promote(3, 2)` |
| `player.fire(id)` | `true`: someone of the job becomes `unemployed`. `boss.fire(3)` |
| `player.resign()` | `true`: the player leaves their own job; `false, 'job'` if they have none |

A refusal is `false` and why: `boss` (not a boss), `grade` (missing, or not below the boss), `already` (already in the job), `employed` (they have another job: they resign first), `job` (not in the job), `higher` (their grade is not below), `self`, `left`, `disabled`.

`player.job.isBoss` tells it too, on the server and in `ZEX.GetPlayerData().job` on the client.

Commands (open to everyone in `config.commands.lua`, ZEX checks the grade): `/hire <player> [grade]` (within 10 metres), `/promote <player> <grade>`, `/fire <player>`, `/resign` (leave your own job), `/society` (balance), `/society deposit <amount>`, `/society withdraw <amount>` (with the bank account of the boss).

## Owned vehicles

The vehicles that belong to a character, in `zex_vehicles` (plate, character, model, props, stored, key). Only the data: a garage, a shop or a key resource uses these functions. They wait for the database: call them in a thread (a command, an event or `CreateThread`). Plates: 1 to 8 capital letters, digits or spaces, written in capitals; each plate belongs to one vehicle.

| Function (server) | Returns |
|---|---|
| `ZEX.AddOwnedVehicle(id, model, plate, props, network)` | `true, plate`. `network`, optional: the network id of the vehicle if it is already in the world. `plate` nil: a free one is made. `ZEX.AddOwnedVehicle(source, 'thrax', nil, { color = 3 })` → `true, 'K4TZ8M2P'` |
| `ZEX.GetOwnedVehicles(id)` | `{ { plate, model, props, stored, key } }`, the vehicles of the character of this player |
| `ZEX.LinkVehicle(plate, network)` | `true`: this vehicle of the world is that one. Call it each time it comes out of a garage |
| `ZEX.GetVehicleOwner(plate)` | `characterId, id`: `id` is nil if the owner is not on the server, nothing if the plate is nobody's |
| `ZEX.SetVehicleProps(plate, props)` | `true`. `props`: your table (colours, mods…), kept as JSON |
| `ZEX.SetVehicleStored(plate, stored)` | `true`. `ZEX.SetVehicleStored('AB 12', false)` when it leaves the garage |
| `ZEX.TransferVehicle(plate, id)` | `true`: the vehicle now belongs to the character of the player `id` |
| `ZEX.RemoveOwnedVehicle(plate)` | `true`: the vehicle is deleted |

A refusal is `false` and why: `left` (no player with this id), `model`, `plate` (not written well), `taken` (this plate already exists), `props` (not a table, or too big), `vehicle` (no vehicle with this plate), `world` (this network id is no vehicle), `out` (this vehicle is already in the world), `database`, `disabled` (`Config.Modules.vehicles = false`).

**A garage: the trunk and the keys follow.** ZexM gives a new key to each vehicle it creates, so a vehicle taken out again would have an empty trunk, and its old keys would open nothing. `LinkVehicle` gives it back the key it had:

```lua
-- server, when the player takes plate out of the garage; network: sent by the game that created it
local ok, why = ZEX.LinkVehicle(plate, network)
if ok then
  ZEX.SetVehicleStored(plate, false)
  exports.zex_inventory:GiveVehicleKey(source, network)   -- only the first time: the item works again at each outing
end
```

Check before that this player owns the plate (`GetVehicleOwner`).

**A garage with its own table** declares its vehicles to ZEX, or a trunk that nobody opens for `Config.VehicleDays` days is erased. When the vehicle is bought, and each time it comes out (the vehicles bought before are then declared too):

```lua
-- server, in a thread; plate, model: from your table. The owner is on the server
local ok, why = ZEX.AddOwnedVehicle(source, model, plate, nil, network)   -- network: the vehicle in the world
if why == 'taken' then ok, why = ZEX.LinkVehicle(plate, network) end      -- already declared
```

ZEX then knows its key: its trunk, its glovebox and its keys stay. Your table still decides everything else. Sold to another player: `ZEX.TransferVehicle(plate, id)`; destroyed: `ZEX.RemoveOwnedVehicle(plate)`.

Event (server): `zex:vehicleOwnerChanged` (plate, characterId, oldCharacterId); `nil` when the vehicle is added or removed.

## Licenses

The licenses of a character (driving, weapon…), kept with the character (column `licenses`). `driver`, `weapon`, `boat` and `pilot` are already there, with their name in the 24 languages.

| Function (server) | Returns |
|---|---|
| `ZEX.RegisterLicense(name, label)` | `true`: a new kind. `ZEX.RegisterLicense('hunting', 'Hunting permit')` |
| `ZEX.AddLicense(id, name)` | `true`. `ZEX.AddLicense(source, 'driver')` |
| `ZEX.RemoveLicense(id, name)` | `true` |
| `ZEX.HasLicense(id, name)` | `true` or `false`. `if not ZEX.HasLicense(source, 'weapon') then return end` |
| `ZEX.GetLicenses(id)` | `{ { name = 'driver', label = 'Driving license', since = 1765900000 } }` (`since`: os.time) |
| `player.addLicense(name)`, `player.removeLicense(name)`, `player.hasLicense(name)`, `player.getLicenses()` | the same, on the player object |

A refusal is `false` and why: `license` (not registered), `already`, `missing`, `left`, `disabled` (`Config.Modules.licenses = false`).

| Function (client) | Returns |
|---|---|
| `ZEX.HasLicense(name)` | `true` or `false`, for this player |
| `ZEX.GetLicenses()` | the same list as on the server |

Events: `zex:licenseChanged` (id, name, has) on the server; `zex:onLicenses` (list) on the client.

Commands: `/givelicense <player> <license>`, `/removelicense <player> <license>` (admins in `config.commands.lua`).

## Handcuffs

zexframework keeps the handcuffs: the items of `zex_inventory`, a police menu or any script use the same functions. A cuffed player has no weapon, cannot hit, jump, sprint or get in a vehicle, and cannot use the inventory. Leaving and coming back does not free them (until the server restarts).

| Function | Returns |
|---|---|
| `ZEX.SetCuffed(id, on)` (server) | `true`, or `false, 'left'`. `ZEX.SetCuffed(target, true)` |
| `ZEX.IsCuffed(id)` (server) | `true` or `false`. `if ZEX.IsCuffed(source) then return end` |
| `player.isCuffed()`, `player.setCuffed(on)` | the same, on the player object |
| `ZEX.IsCuffed()` (client) | `true` or `false`, for this player |

Events: `zex:cuffChanged` (id, on) on the server; `zex:onCuffed` (on) on the client.

## Instances

Several worlds on the same server: a private flat, a race, a mission. Two players in different instances neither see nor hear nor hurt each other, even in the same place. Instance `0` is the common world, where everyone arrives. It needs a ZexM that has them: with an older one, or with `6m_instances 0`, `EnterInstance` returns `false, 'unavailable'` and nobody moves.

| Function (server) | Returns |
|---|---|
| `ZEX.CreateInstance(options)` | the number of a free instance. `{ keep = true }`: it stays when it is empty |
| `ZEX.EnterInstance(number, id)` | `true`. `id`: a player, or a list: `ZEX.EnterInstance(number, { 12, 15 })`. In a list, those who have left are skipped |
| `ZEX.LeaveInstance(id)` | `true`: back to the common world. A player, or a list |
| `ZEX.GetInstance(id)` | the number, `0` in the common world, `nil` if the player has left |
| `ZEX.GetInstancePlayers(number)` | the numbers of the players who are in it |
| `ZEX.SameInstance(id, other)` | `true` or `false`. Check it with the distance, when a player acts on another |
| `ZEX.SameInstanceAsVehicle(id, network id)` | the same, between a player and a vehicle; `false` if the vehicle is gone |
| `ZEX.DeleteInstance(number)` | `true`: everyone in it goes back to the common world |

A refusal is `false` and why: `instance` (it does not exist, or not any more), `left`, `unavailable`, `maximum`.

- **An instance changes the world, not the place.** Move the player yourself with `player.setCoords`, right after and without a `Wait`: the others only see them once they have arrived.
- **A driver takes their vehicle and everyone in it.** A passenger goes alone, on foot. A vehicle left in an instance stays there, unseen: remove it before.
- **What your script makes** on the server is in the common world: move it with `SetEntityRoutingBucket(network id, number)`. What the game of a player makes is in their instance.
- **The passers-by and the traffic stay**, in every instance: each player has their own, and they cannot be turned off for one instance.
- **`TriggerClientEvent(name, -1)` goes to every instance.** For what happens in one place, send it to `GetInstancePlayers`.
- **It is given back alone** when the last player leaves it, and when the resource that created it stops: the players still in it go back to the common world. What was dropped on its ground is lost with it. With `keep`, call `DeleteInstance` when you do not need it any more.
- **Leaving the server leaves the instance.** The player comes back at the same place, in the common world: see the flat of `SCRIPTS.md`.
- **In ZEX**, giving, searching, picking up, hiring, treating, handcuffing with an item, opening a trunk and filling up only work inside the same instance. Waking up at a hospital, `/unstuck` and changing character go back to the common world. `/goto` and `/bring` put both players in the same instance, `/return` goes back to the one of before.

Events (server): `zex:instanceChanged` (id, number, old), `zex:instanceRemoved` (number).

Command (admins, **off on a new server**: `enabled = true` on its line in `config.commands.lua`): `/instance [player] [number]`. Alone: yours. `/instance 12`: the one of player 12. `/instance 12 5`: puts them in instance 5. `/instance 12 0`: back to the common world. The numbers under 10000 are for you: ZEX never gives them to a script.

## Bills

A player or a company asks a player for money (table `zex_bills`). The player pays when they want, from `Config.BillAccount` (`bank`). A company bill goes to its account (see "Company accounts"); a bill of a player goes to their bank, and if they are away, they receive it when they come back. The functions wait for the database: call them in a thread.

| Function (server) | Returns |
|---|---|
| `ZEX.CreateBill(from, to, amount, label, society)` | `true, number`. `from`: the player id who asks, or `0` for a script (then `society` is needed). `ZEX.CreateBill(source, target, 250, 'Repair', 'mechanic')` |
| `ZEX.PayBill(id, number)` | `true`: paid once, the money moves. `ZEX.PayBill(source, 12)` |
| `ZEX.GetBills(id)` | the bills not paid yet: `{ { id = 12, amount = 250, label = 'Repair', from = 'Mechanic', society = 'mechanic', created = 1765900000 } }` |

A refusal is `false` and why: `left`, `self`, `amount` (a whole number above 0), `label` (empty), `job` (a company that does not exist, or none given by a script), `bill` (not theirs, or already paid), `money`, `maximum`, `database`, `disabled` (`bills` or `money` off).

The player who receives a bill is told. Events (server): `zex:billCreated` (number, from, to, amount, society), `zex:billPaid` (number, id, amount, society).

Commands (everyone): `/bills` (the 5 oldest), `/paybill <number>`.

## Several characters

`Config.MaxCharacters = 1` (the default): one character per account, nothing changes. With more, a player can have several; each has its own identity, look, job, money, items, vehicles, licenses, bills, hunger, position and death. Rank and bans stay on the account. ZEX keeps them; the screen where the player chooses is a resource, made with these functions. They wait for the database: call them in a thread.

| Function (server) | Returns |
|---|---|
| `ZEX.GetCharacters(id)` | `{ { id = 4, firstname = 'Ana', lastname = 'Diaz', dateofbirth = '1990-01-02', sex = 'f', job = 'Police', current = true } }`. Empty names: not created yet |
| `ZEX.CreateCharacter(id)` | `true, characterId`: an empty character. The player stays on theirs: switch to it after. `local ok, new = ZEX.CreateCharacter(source)` |
| `ZEX.SwitchCharacter(id, characterId)` | `true`: the player becomes this character, where it was left. With `zex_character`, an empty one opens the creation. `ZEX.SwitchCharacter(source, 4)` |
| `ZEX.DeleteCharacter(id, characterId)` | `true`: the character, its money, its items, its vehicles and its unpaid bills are deleted, for ever. Ask the player first |

A refusal is `false` and why: `left`, `maximum`, `character` (not of this account), `current` (already this one), `dead`, `cuffed`, `busy` (another change is going on), `database`. After a refusal, the player keeps the character they have.

Events (server): `zex:characterLeaving` (id, characterId) just before, `zex:characterSwitched` (id, characterId, oldCharacterId) just after. In the game of the player, `zex:onPlayerLoaded` comes again with the new data. A player object stays the same: read `player.characterId` when you need it, never keep it.

Lowering `Config.MaxCharacters` deletes nothing: the player only cannot create more.

## Hunger and thirst

Two statuses, `hunger` and `thirst`, from 100 (full) to 0. The server lowers them, keeps them in the database (column `status` of `zex_characters`) and sends them to the game of the player. Nothing a player sends can change them. Any inventory gives them back with `AddStatus`: `zex_inventory` does it for its food and drinks.

```lua
Config.Status = {
  Hunger = { Enabled = true, PerMinute = 0.8, Damage = 5 },
  Thirst = { Enabled = true, PerMinute = 1.2, Damage = 5 },
  DamageEvery = 30,
  AfterDeath = 50,
  Regen = 1,
  RegenEvery = 10,
  RegenAbove = 50,
}
```

| | |
|---|---|
| `Enabled` | `false`: this status does not exist (`GetStatus` gives `nil`, `AddStatus` answers `false, 'disabled'`) |
| `PerMinute` | what is lost each minute. `0.8`: full to empty in about 2 hours; `1.2`: in about 1 hour 25 |
| `Damage` | at 0, the health lost every `DamageEvery` seconds, in % of full health. `0`: nothing happens at 0 |
| `DamageEvery` | seconds, from 5 to 3600 |
| `AfterDeath` | when a player gets up, each status is at least this value. `-1`: kept as it was |
| `Regen` | when every status is above `RegenAbove`, the health comes back by this % of full health every `RegenEvery` seconds, up to full. `0`: never |
| `RegenEvery` | seconds, from 5 to 3600 |
| `RegenAbove` | from 0 to 100. Between 0 and this value, the health neither goes down nor comes back |

They only go down while the player is in the world and alive (with `zex_character`: once the character is created). A new character starts at 100. The player is told once under 20, and once at 0 if they lose health. `/heal` fills them. `Config.Modules.status = false` turns everything off.

### Functions

| Server | |
|---|---|
| `ZEX.GetStatus(id, name)` | the value, rounded to 0.1, or `nil`. `ZEX.GetStatus(12, 'thirst')` → `64.5` |
| `ZEX.GetStatuses(id)` | `{ hunger = 80, thirst = 64.5 }`, or `nil` |
| `ZEX.SetStatus(id, name, value)` | `ZEX.SetStatus(12, 'hunger', 100)` |
| `ZEX.AddStatus(id, name, amount)` | `ZEX.AddStatus(12, 'hunger', 30)`: a burger |
| `ZEX.RemoveStatus(id, name, amount)` | `ZEX.RemoveStatus(12, 'thirst', 10)`: salty food |

They return `true` and the new value, or `false` and why: `left` (not loaded), `status` (unknown name), `amount` (not a number, or below 0), `disabled`. Values always stay between 0 and 100. On the player object: `getStatus(name)`, `setStatus(name, value)`, `addStatus(name, amount)`, `removeStatus(name, amount)`.

| Client | |
|---|---|
| `ZEX.GetStatus(name)`, `ZEX.GetStatuses()` | what the server last said. To read only |

| Events | |
|---|---|
| server: `zex:statusChanged` (id, name, value, change) | after each change, the loss of every 10 seconds included |
| client: `zex:onStatus` (name, value, change) | for a HUD |

```lua
-- client.lua of a HUD
AddEventHandler('zex:onStatus', function(name, value)
  SendNUIMessage({ status = name, value = value })
end)
```

```lua
-- server.lua of another inventory: a sandwich
local ok, now = ZEX.AddStatus(source, 'hunger', 30)
```

To give some health back in a script, on the server: `ZexM.AddPlayerHealth(id, 25)`, in points out of 100, like `ZEX.GetHealth()` in the game. Only `Revive` counts to 200.

## All the functions

Each function `ZEX.Name(…)` of this page is also an export with the same name, on the server and in the game: `exports.zexframework:RegisterItem(…)`, `exports.zexframework:IsDead(id)`, `exports.zexframework:AddPoint(…)`. A script needs no `import.lua` for them.

### Server

| Function | Returns |
|---|---|
| `GetPlayer(id)` | the player, or `nil` if they are not loaded (yet) |
| `GetPlayers()` | the list of loaded players |
| `GetPlayerByIdentifier(identifier)`, `GetPlayerByCharacterId(number)` | the player if they are here |
| `CanUseCommand(id, name)` | `true` if this player has the right to this command: its name in `config.commands.lua` |
| `HasAccess(id, access, what)` | `true` or `false`; with `what`, a refusal goes in the history |
| `RegisterCommand`, `RegisterJob`, `RegisterItem`, `RegisterUsableItem`, `RegisterStash` | `true`, or `false` and why |
| `GetItems()`, `GetJobs()` | what exists, by name: `GetItems().water.label`, `GetJobs().police.grades[0].salary` |
| `GetDrops()` | what is on the ground |
| `GetItemSettings()` | `{ distance, trunk, glovebox }`, for a resource that shows the items |
| `GetStash(name)` | a stash, with the same item functions as a player (in a thread) |
| `Ban(id or license, duration, reason, by)`, `Unban(number, by)`, `IsBanned(id or license)` | see "Bans" |
| `GetAvatar(id)` | the photo of their ZexM account and its animated version, two addresses, or `nil` (in a thread), see "The photo of the account" |
| `GetPlayerCoords(id)` | position and heading read by the server, or `nil` |
| `GetStartPoint([id])` | the arrival point, `Config.Start`: `{ x, y, z, h }`. With `Config.Starts`: the closest one to this player, or the first one without a player |
| `IsUnseen(id)` | `true` while `/watch` or `/noclip` hides them: do not pick them as the closest player |
| `Teleport(id, x, y, z, h)` | |
| `Notify(id, text, kind, seconds, title)` | returns nothing; kind: `info`, `success`, `error`, `money`; `title`: optional. Two lines at most, about 60 letters: a longer text is cut |
| `RegisterServerCallback(name, function(source, …) return … end)` | `true`, or `false` and `'taken'`: the first resource keeps the name until it stops |
| `AwaitClientCallback(id, name, …)` | asks the game of a player (in a thread): `true` and its answer, or `false` and why: `left`, `timeout` (10 s), `missing`, `error`. Their game can answer anything: check it |
| `SetJobByIdentifier(license, job, grade)` | the job of an account, here or away (in a thread) |
| `ChangeMoneyByIdentifier(license, how, account, n, reason)` | the money of an account, here or away (in a thread). `how`: `'add'`, `'remove'` or `'set'`. `true` and the balance, or `false` and why |
| `GetOnDuty(job, grade)` | how many players are on duty in this job, from this grade, then their numbers: `if ZEX.GetOnDuty('police') < 2 then return end` |
| `FormatMoney(n)` | `$1,234`, or `1 234 $` in French |
| `GetLanguage()`, `GetTexts(script)` | `'en'`; every text of a script in this language |
| `HasLanguage(language)`, `GetTextsIn(script, language)` | the name of this language here (`'pt'`…), or `false`; every text of a script in it |
| `PickText(script, own, name, …)` | one text; `own`: your `Locales`. `ZEX.Text(name, …)` of `import.lua` does it for you |
| `GetState()` | `'ok'`, or `'no_database'`: the database is off, or was cut in the middle of the game. `if ZEX.GetState() ~= 'ok' then return end` |
| `GetCharacters(id)`, `CreateCharacter(id)`, `SwitchCharacter(id, characterId)`, `DeleteCharacter(id, characterId)` | see "Several characters" |
| `CreateBill(from, to, amount, label, society)`, `PayBill(id, number)`, `GetBills(id)` | bills, see "Bills" |
| `IsCuffed(id)`, `SetCuffed(id, on)` | handcuffs, see "Handcuffs" |
| `CreateInstance(options)`, `EnterInstance(number, id)`, `LeaveInstance(id)`, `GetInstance(id)`, `GetInstancePlayers(number)`, `SameInstance(id, other)`, `SameInstanceAsVehicle(id, network id)`, `DeleteInstance(number)` | several worlds, see "Instances" |
| `RegisterLicense(name, label)`, `AddLicense(id, name)`, `RemoveLicense(id, name)`, `HasLicense(id, name)`, `GetLicenses(id)` | licenses, see "Licenses" |
| `AddOwnedVehicle(id, model, plate, props, network)`, `LinkVehicle(plate, network)`, `GetOwnedVehicles(id)`, `GetVehicleOwner(plate)`, `SetVehicleProps(plate, props)`, `SetVehicleStored(plate, stored)`, `TransferVehicle(plate, id)`, `RemoveOwnedVehicle(plate)` | owned vehicles, see "Owned vehicles" |
| `RepairVehicle(network id)`, `SetEngineBlocked(network id, reason, on)`, `ModelKey(name)` | the body and the engine; an engine that cannot start while one reason is left (`'fuel'`, `'alarm'`…); the code of a model, as in `ZexM.GetNetworkVehicle(id).model` |
| `IsBoss(id)` | the player runs their job, see "Bosses" |
| `GetSocietyMoney(job)`, `AddSocietyMoney(job, n, reason)`, `RemoveSocietyMoney(job, n, reason)` | company accounts, see "Company accounts" |
| `GetStatus(id, name)`, `GetStatuses(id)`, `SetStatus(id, name, value)`, `AddStatus(id, name, amount)`, `RemoveStatus(id, name, amount)` | hunger and thirst, see "Hunger and thirst" |

### From a script that does not know ZEX

No `import.lua`, no `dependency`, nothing to learn: only exports, with the number of the player first. Nor a `zex_version`: that line is for the resources that need ZEX, and yours is not in the list of the console.

```lua
local zex = exports.zexframework
print(zex:GetMoney(source), zex:GetAccountMoney(source, 'bank'), zex:GetItemCount(source, 'water'))
if zex:RemoveMoney(source, 50, 'taxi') then print('paid') end
print(json.encode(zex:GetPlayerData(source)))
```

**When ZEX starts again**, it has forgotten what your script told it. Say it again, at your own start and at each start of ZEX:

```lua
local function tellZex()
  if GetResourceState('zexframework') ~= 'started' then return print('my_script: zexframework is not running') end
  local zex = exports.zexframework
  zex:RegisterItem('badge', { label = 'Badge', weight = 50 })
  zex:RegisterUsableItem('badge', function(source, item) print(source, item.slot) end)
end
AddEventHandler('onResourceStart', function(name)
  if name == 'zexframework' or name == GetCurrentResourceName() then tellZex() end
end)
```

In the game, a place given with `AddPoint` is forgotten too: write the same lines in a client script, with `onClientResourceStart`.

An export of a stopped resource is an error: look at `GetResourceState` first. The player object also passes: `exports.zexframework:GetPlayer(source).getMoney()`.

Below, the functions of a player, with their number first.

| Function | Returns |
|---|---|
| `GetPlayerData(id)` | a normal table: `source`, `identifier`, `name`, `characterId`, `group`, `job`, `identity`, `money`, `accounts`, `inventory`. `nil` if they are not here (yet) |
| `GetMoney(id)`, `GetAccountMoney(id, account)`, `GetAccounts(id)` | balances |
| `AddMoney(id, n, reason)`, `RemoveMoney`, `SetMoney`, `AddAccountMoney(id, account, n, reason)`, `RemoveAccountMoney`, `SetAccountMoney` | `true`, or `false` and why |
| `GetInventory(id)`, `GetItem(id, slot)`, `GetItemCount(id, name)`, `HasItem(id, name, n)`, `GetWeight(id)`, `GetMaxWeight(id)` | what they carry |
| `AddItem(id, name, n, data)`, `RemoveItem(id, name, n, slot)`, `CanCarryItem(id, name, n)`, `SetItemData(id, slot, data)` | `true`, or `false` and why |
| `GetJob(id)` | the job: `name`, `label`, `grade` (a number), `duty` (on duty or not)… |
| `HasJob(id, name, grade)` | this job, at this grade or above, on duty or not: for that, `GetJob(id).duty` |
| `SetJob(id, name, grade)`, `GetGroup(id)`, `HasGroup(id, rank, …)` | `HasGroup`: one of these ranks |
| `GetIdentity(id)`, `GetMeta(id, name)`, `SetMeta(id, name, value)` | |

Each one is the function of the player with the same name: same checks, same events. Without this player: `0`, `false`, `nil` or an empty list, then `'left'`.

In the database, read freely `zex_users`, `zex_characters`, `zex_money` and `zex_inventory`: they are about one second late. Do not write there for a player who is here, ZEX writes over it: use these functions, or `ChangeMoneyByIdentifier` and `SetJobByIdentifier`, which work for a player who is away too.

An item is asked for by its name (`water`, `weapon_pistol_polymer`) or, for a weapon, by its name in the game (`weaponspec_pistol_polymer_default`), everywhere.

### The player

| | |
|---|---|
| `source`, `identifier`, `name`, `characterId`, `group`, `job` | to read only |
| `getMoney()`, `getAccountMoney(account)`, `getAccounts()` | balances |
| `addMoney(n, reason)`, `removeMoney(n, reason)`, `setMoney(n, reason)` | cash |
| `addAccountMoney(account, n, reason)`, `removeAccountMoney(…)`, `setAccountMoney(…)` | one account |
| `payPlayer(id, account, n, reason)` | from one player to another, in one go |
| `hasJob(name, grade)`, `setJob(name, grade)`, `setDuty(yes)` | the job, and on duty or not |
| `hasGroup(rank, …)`, `setGroup(rank, by)` | |
| `addItem(name, n, data)`, `removeItem(name, n, slot)`, `canCarryItem(name, n)`, `getItemCount(name)` | items |
| `getInventory()`, `getItem(slot)`, `setItemData(slot, data)` | `data`: serial number, wear… |
| `getWeight()`, `getMaxWeight()`, `setMaxWeight(grams)` | |
| `useItem(slot)`, `giveItem(slot, id, n)`, `dropItem(slot, n)`, `placeItem(slot, { x, y, z, heading })`, `pickupItem(number, slot)`, `moveItem(from, slot, to, slot, n)` | |
| `renameItem(slot, name)` | another name for what is in this slot; `''`: its own name again |
| `openStash(name, coords)`, `closeStash()` | first check their right with `HasAccess` |
| `openPlayer(id)` | searches another player, while they stay close. First check that it is allowed: handcuffed, down, or they accepted |
| `openVehicle(network id, part, name)` | `'trunk'`: from behind, unlocked, stopped. `'glovebox'`: from a front seat. ZEX checks it. `name`, the name to spawn, is optional: the title then says which vehicle it is |
| `getIdentity()`, `setIdentity(…)`, `getSkin()`, `setSkin(…)` | the character |
| `getMeta(name)`, `setMeta(name, value)` | your own data, kept with the player |
| `isCuffed()`, `setCuffed(on)` | handcuffs |
| `addLicense(name)`, `removeLicense(name)`, `hasLicense(name)`, `getLicenses()` | licenses |
| `isBoss()`, `hire(id, grade)`, `promote(id, grade)`, `fire(id)`, `resign()` | the boss of a job, see "Bosses" |
| `paySociety(job, account, n, reason)`, `receiveFromSociety(job, account, n, reason)` | between the player and a company |
| `getStatus(name)`, `setStatus(name, value)`, `addStatus(name, amount)`, `removeStatus(name, amount)` | hunger and thirst |
| `notify(…)`, `triggerEvent(name, …)`, `getCoords()`, `setCoords(x, y, z, h)`, `kick(reason)` | |
| `save()`, `isOnline()` | writes now (in a thread); false after they leave |

A function that changes something returns `true`, or `false` and why: `money`, `amount`, `maximum`, `missing`, `limit`, `weight`, `slots`, `job`, `grade`, `left`… Always check the result of `removeMoney` and `removeItem` before giving something.

`addItem` refuses with `item` (unknown item), `count` (not a whole number above 0), `data` (not a small table), `limit` (`max` is reached), `weight`, `slots` (no room), `bag` (a bag inside a bag) or `left`; `removeItem` with `missing`.

### Server events

| | |
|---|---|
| `zex:playerLoaded` (id, player), `zex:playerDropped` (id, player) | |
| `zex:accountChanged` (id, account, balance, change, reason) | |
| `zex:groupChanged` (id, rank, old), `zex:jobChanged` (id, job, old) | |
| `zex:banned` (ban), `zex:unbanned` (ban) | |
| `zex:salary` (id, job, amount) | before the pay; `CancelEvent()` stops it, if your resource pays itself |
| `zex:itemAdded`, `zex:itemRemoved`, `zex:itemUsed`, `zex:itemGiven`, `zex:itemMoved`, `zex:itemRenamed` | |
| `zex:itemByCommand` (id, name, count) | after `giveitem`: zex_inventory puts a weapon in the hand, loaded |
| `zex:vehicleOpened` (id, network id, part) | a trunk or a glovebox |
| `zex:itemDropped` (id, drop: `id`, `name`, `label`, `count`, `coords`, `heading`, `placed`, `model`), `zex:itemPicked`, `zex:dropRemoved` (number) | to put the object in the world and remove it |
| `zex:statusChanged` (id, name, value, change) | hunger or thirst |
| `zex:societyChanged` (job, balance, change, reason) | a company account |
| `zex:vehicleOwnerChanged` (plate, characterId, oldCharacterId) | an owned vehicle |
| `zex:licenseChanged` (id, name, has) | a license |
| `zex:cuffChanged` (id, on) | handcuffs |
| `zex:instanceChanged` (id, number, old), `zex:instanceRemoved` (number) | instances |
| `zex:billCreated` (number, from, to, amount, society), `zex:billPaid` (number, id, amount, society) | bills |
| `zex:characterLeaving` (id, characterId), `zex:characterSwitched` (id, characterId, oldCharacterId) | another character of the account |
| `zex:database` (yes) | `false`: the database does not answer any more; `true`: it answers again, the players are loaded |
| `zex:identityChanged` | |

### Client

| | |
|---|---|
| `GetPlayerData()` | `{ name, characterId, group, job, accounts, accountLabels, identity }`, or `nil` |
| `IsPlayerLoaded()`, `IsDead()` | |
| `HasTexts()` | `false` until the server has given the words: wait for it before `GetTexts`, `PickText` or `ZEX.Text` |
| `HasArrived()` | true when they have arrived, after the arrival camera or when creating their character |
| `GetAvatar(number)` | the photo of a player who is here, by their server number (in a thread), see "The photo of the account" |
| `AwaitServerCallback(name, …)` | the answer of the server (in a thread) |
| `RegisterClientCallback(name, function(…) return … end)` | answers `AwaitClientCallback` of the server |
| `Notify(text, kind, seconds, title)` | the same, without the number |
| `GetInventory(which)`, `GetDrops()` | what they carry, what is on the ground around them (64 to 128 m: the server sends nothing else) |
| `UseItem(slot)`, `GiveItem(slot, id, n)`, `DropItem(slot, n)`, `PickupItem(number, slot)`, `MoveItem(from, slot, to, slot, n)`, `RenameItem(slot, name)`, `OpenVehicle(network id, part)`, `CloseStash()` | a request: the server checks everything |
| `ShowPrompt(key, text)`, `HidePrompt()` | what to press, at the bottom of the screen (by `zex_interact`); `false` without it. `ZEX.ShowPrompt(38, 'Open the garage')` |
| `AddPoint(point)`, `RemovePoint(id)` | a place where something can be done, see "A place, or something to aim at" |
| `AddTarget(what, choices)`, `RemoveTarget(id)`, `HasTarget()`, `HasTarget('entities')` | what can be aimed at (by `zex_target`) |
| `GetHealth()` | from 0 to 100; after the first call, `zex:onHealth` tells each change |
| `CreateBlip(…)`, `RemoveBlip(blip)`, `GetBlipCategories()` | |
| `GetStatus(name)`, `GetStatuses()` | hunger and thirst |
| `HasLicense(name)`, `GetLicenses()` | the licenses of the player |
| `IsCuffed()` | the player is handcuffed |

Events: `zex:onPlayerLoaded`, `zex:onAccountMoney` (account, balance, change), `zex:onGroup`, `zex:onJob`, `zex:onIdentity`, `zex:onInventory` (which, inventory), `zex:onSlots` (which, changed slots), `zex:onDrops`, `zex:onArrive` ({ first }), `zex:onStatus` (name, value, change), `zex:onHealth` (health, change), `zex:onInventoryOpen` (open), `zex:onTarget` (yes).

What the game of the player shows opens no right: the server decides at each request.

### Show a notification

```lua
-- Server: to one player, or to everyone with -1
exports.zexframework:Notify(source, 'Vehicle repaired', 'success')
exports.zexframework:Notify(-1, 'The server restarts at 22:00', 'announce', 15, 'Announcement')

-- Client: to the player
exports.zexframework:Notify('You do not have the keys', 'error')
exports.zexframework:Notify('Fuel', 'money', 5, 'Cash', '-$45')
```

With `import.lua`, write `ZEX.Notify(…)`. On a player object: `player.notify('Vehicle repaired', 'success')`.

| In this order | |
|---|---|
| text | what it says |
| kind | `'info'` (normal value), `'success'`, `'error'`, `'money'` or `'announce'`: the icon and the colour |
| seconds | how long it stays, 5 if you write nothing |
| title | optional, a short line above the text |
| amount | optional, at the right: `'+$200'` is green, `'-$45'` is grey (kind `'money'`) |

The same one again counts (`×2`, `×3`…) instead of piling up.

### Use your own notifications

zexframework draws nothing: it gives each notification to one resource, `zex_notify`. To use yours, write its name in `config.lua` (`Config.Resources = { Notify = 'my_notify' }`) and give one function:

```lua
-- client.lua of my_notify
exports('Notify', function(n)   -- n.text, n.kind, n.seconds, n.title, n.amount (or nil), n.codes (true: read ~r~ and ^1)
  show(n)
  return true                   -- false: it could not be shown, the text goes in the console (F8)
end)
```

`ZEX.Notify` does not change, for any script. The notifications of scripts made for other platforms come here too. If you want the place and the colour of `Config.Notify`: `AddEventHandler('my_notify:style', function(s) … end)`, with `s.position`, `s.max`, `s.accent` and `s.lang`. It comes at the start, and each time you call `TriggerEvent('my_notify:ready')`.

Only to take some of them, from any resource:

```lua
AddEventHandler('zex:notification', function(n)
  if n.kind == 'announce' then showBig(n) CancelEvent() end   -- CancelEvent: nobody else shows it
end)
```

Without any resource, nothing breaks and nothing goes in the chat: the console of the player (F8) says once per resource that none is running, and keeps each text.

### Show what to press

Three ways, choose one: `AddPoint` for a place (the simplest, below), `ShowPrompt` for a card you show and hide yourself, or the usual help texts (`BeginTextCommandDisplayHelp`), which also work without ZEX. In them, `~INPUT_CONTEXT~` becomes the key of the player.

```lua
-- Client. The key of the player is shown: 38 is E, 23 is F, the usual numbers.
ZEX.ShowPrompt(38, 'Open the garage')

-- Several choices, one card each
ZEX.ShowPrompt({ { key = 38, text = 'Open the garage' }, { key = 23, text = 'Lock it' } })

-- A key to hold for two seconds: the red line fills, then done() is called
ZEX.ShowPrompt({ key = 38, text = 'Search the trunk', hold = 2000, done = function() search() end })

ZEX.HidePrompt()
```

Without `import.lua`: `exports.zexframework:ShowPrompt(…)`.

The resource `zex_interact` shows them: `ensure zex_interact`, before or after zexframework. `ShowPrompt` returns `true`, or `false` without it: nothing breaks, show the text yourself. All that a card can do is in its [README](../../%5Bzex%5D/zex_interact/README.md); it also works without ZEX (`exports.zex_interact:ShowPrompt(…)`). Its colour and its language are the ones of zexframework.

The scripts made for other platforms need nothing: their help texts (`DisplayHelpText…`) are shown by `zex_interact`, and their notifications by `zex_notify`, with the same cards.

### A place, or something to aim at

```lua
-- Client. A place: aimed at with zex_target, else the card of zex_interact and the key E.
local id = ZEX.AddPoint({ coords = vector3(-2148.2, -5613.6, 4.8), text = 'Open the shop', icon = 'bag', action = function() open() end })
ZEX.RemovePoint(id)

-- Only for the aim: a player, a vehicle, a model, an entity
ZEX.AddTarget({ type = 'vehicle' }, { text = 'Wash', icon = 'car', action = function(t) wash(t.entity) end })
```

`AddPoint` works with either of them: the owner of the server chooses (`Config.Resources.Target = ''`: the key). Also: `distance` (2 metres), `key` (38), `condition`. What `AddTarget` takes: [README](../../%5Bzex%5D/zex_target/README.md) of `zex_target`. Some versions of ZexM can only aim at places: for a player, a vehicle or an object, keep another way (a key, a command) while `ZEX.HasTarget('entities')` is `false`. `ZEX.HasTarget()` tells if places can be aimed at, and the event `zex:onTarget` (yes) when it starts or stops. Both go away with your resource.

### Use your own prompts

Remove the line `ensure zex_interact`: `ShowPrompt` returns `false`, and ZexM draws the help texts itself. Your own resource can take them:

```lua
AddEventHandler('sixm:help', function(text, keys)   -- text = nil: it is gone
  show(text, keys)                                    -- keys: { { code = '~INPUT_CONTEXT~', key = 'E' } }
  CancelEvent()                                       -- before any Wait: ZexM draws nothing
end)
```

### Your own menu

ZEX has no menu and no window to write in. A script can still ask the player for an amount or for a choice: the menu of your server shows it, once one script has plugged it. One call, on the client:

```lua
ZEX.SetMenu({   -- or exports.zexframework:SetMenu({ … })
  amount = function(question, answer) … end,   -- answer(250), or answer(250, 'the reason')
  choice = function(question, answer) … end,   -- answer(2): the second line
  close = function() … end,                    -- close it now, without an answer
})
```

`answer()` with nothing: the player gave up. A complete resource to copy: `SCRIPTS.md`, "Plug your own menu". No file of zexframework changes.

| `question` | |
|---|---|
| `title`, `note`, `icon`, `lang` | the title; a line under it; the name of an icon; the language. `note` and `icon` can be missing |
| `ok`, `have`, `count`, `reason` | an amount: the text of the button; the most they can write; `true` for things, `false` for money; the title of a second text to fill. `have` and `reason` can be missing |
| `list` | a choice: `{ { label, count, note, icon }, … }`; only `label` is always there |

In your scripts, in a thread:

```lua
if ZEX.HasMenu('amount') then   -- or 'choice'; nothing: both
  local amount, reason = ZEX.AskAmount({ title = 'Amount of the bill', ok = 'Send', reason = 'For what' })
end
local line, number = ZEX.AskChoice({ title = 'Take', list = { { label = 'Water', count = 3 }, 'Bread' } })
```

Without an answer they return `nil` and why: `'menu'` (none is plugged), `'busy'` (something else is open, or the player is down or handcuffed), `'closed'` (they gave up), `'wrong'` (not a whole number above 0, more than `have`, no reason, a line that is not there), `'empty'` (a list without a line). `condition`, a function: no longer true, the question closes. In the action of a target, also write `owner = GetCurrentResourceName()`: the question then closes if your resource stops. The server must still check the amount: it comes from the game of the player.

- **Only one of the two is plugged**: the other question does as without a menu.
- **The menu stops, or has an error**: the question closes, the script receives `nil`, and ZEX does without this menu until it starts again. The console of the player (F8) says why.
- **It never answers**: closed after two minutes. Twice in a row: ZEX does without it.
- **Two menus**: the first one stays, the console says it.

Without a menu, nothing breaks. In `zex_actions`, the cash machine shows ready-made sums, and a bill is written in the text entry of ZexM.

### The photo of the account

The photo a player chose on their ZexM account, for your phone, your scoreboard or your menu. In a thread:

```lua
-- client.lua, with ui_page 'ui.html' in the fxmanifest.lua
RegisterCommand('myphoto', function()
  local photo, animated = ZEX.GetAvatar(GetPlayerServerId(PlayerId()))
  SendNUIMessage({ photo = animated or photo or false })
end)
```

```html
<!-- ui.html -->
<img id="photo" hidden>
<script>addEventListener('message', e => { photo.hidden = !e.data.photo; if (e.data.photo) photo.src = e.data.photo })</script>
```

- The same function is on the server: `ZEX.GetAvatar(source)`. With a function after the number, it does not wait: `ZEX.GetAvatar(source, function(photo, animated) end)`.
- `photo` is the address of a still image, `animated` the moving one, or `nil`. Both are `nil` without a photo, with a hidden profile, or when the service does not answer: always have an image of your own to show.
- Only for a player who is here. ZEX keeps the answer 10 minutes and asks for one account every 2.5 seconds: on a full server, the first answers can take several minutes. For a list, show it at once and add each photo when it comes, with the function.

### Names above the heads

Off in ZEX. Write `nametags = true` in `Config.Modules`: each player sees the names of the others from close, never through a wall.

```lua
Config.NameTags = {
  Show = 'character',
  Distance = 12,
  CanHide = true,
  Number = false,
  Health = false,
  Voice = false,
}
```

| `Show` | What is written |
|---|---|
| `'character'` | first name and last name of the character. No character yet: no name |
| `'id'` | the number of the player |
| `'name'` | the name of their ZexM account |

`Distance` is in metres (1 to 100), `Max` the most names at the same time (1 to 32, 8 if it is not written). With `CanHide = true`, `/nametag` hides or shows them, only for the player who types it; their choice is kept for the next time. With `false` the command does not exist and everyone sees the names, even who had hidden them before. Account names are never shown with `'character'` or `'id'`.

`Number = true` writes the number of the player before the name: `[12] Ana Lopez`, and `[12]` alone while they have no character. `Health = true` adds a health bar under the name. `Voice = true` changes the colour of the name while its player talks (`VoiceColor = '#ff2f64'`), with the voice of ZexM.

To use your own names, leave `nametags = false`: ZEX does nothing, and the command does not exist.

You had the resource `zex_nametags`? This part replaces it. Write `nametags = true`, remove `zex_nametags` from `server.cfg`, restart the server. While it still runs, ZEX shows no name and the console says it: there are never two names on one head.

### Elevators

The elevators stay as in the game until `config.cfg` has `set 6m_ascenseurs 1`. Then hold Alt and aim at the doors to call one, aim anywhere inside to choose the floor. The list opens next to the floor where you are, a closed one is grey.

```lua
Config.Elevators = {
  { at = vector3(x, y, z), floors = {
    [1] = 'Garage',
    [2] = { name = 'Police', access = { job = 'police', grade = 1 } },
    [3] = false,
  } },
}
```

`/elevator` writes this line for the one in front of you: it is **off on a new server**, write `enabled = true` on its line in `config.commands.lua`, then restart. Without a line, every floor is open, with its number. A line is for the closest elevator up to 6 metres from `at`: with two side by side, write both. A floor with a mistake in its line stays closed, and the console says it. `access` is written as in `config.commands.lua`. `false`: nobody goes there. The server refuses, not the game of the player; stairs and doors stay as they are. Someone who stands at a closed floor can still call the elevator to leave.

| Without | |
|---|---|
| `zex_target` | the card of `zex_interact`: E, and the up and down arrows |
| `zex_interact` too | `/floor 3`, and `/floor` alone to call it, once `/floor` is on in `config.commands.lua` |

Another rule in your script, on the server:

```lua
AddEventHandler('sixm:elevatorRequest', function(player, elevator, floor)
  if closed(player, floor) then CancelEvent() end
end)
```

### Doors and garage doors

Both are off until you add their line to `config.cfg`. Hold Alt and aim at the door to open or close it. Everyone sees the same, also those who arrive later.

| `config.cfg` | At 1 | At 0, or without the line |
|---|---|---|
| `set 6m_garages_alt` | garage doors stay shut until someone opens them with Alt | they open by themselves when someone arrives |
| `set 6m_portes_alt` | Alt opens and closes a door. You can still push it | you push it |

A door stays as the last player left it. A garage door does not close on a player or a vehicle. A door that your script locked with `ZexM.SetDoorLocked` shows no choice. The server checks where the player is. Without `zex_target`, there is no choice: leave both lines at 0.

## The resources around ZEX

Each part that is seen is another resource. Yours instead: its name in `config.lua`. `''`: nobody.

```lua
Config.Resources = { Notify = 'zex_notify', Interact = 'zex_interact', Target = 'zex_target', Death = 'zex_death', Character = 'zex_character', Inventory = '' }
```

| Part | What your resource gives | Without any |
|---|---|---|
| `Notify` | the export `Notify(n)`, see "Use your own notifications" | the texts are in F8 |
| `Interact` | the exports `ShowPromptFor(owner, key, text)` and `HidePromptFor(owner)`, as in the README of `zex_interact` | `ShowPrompt` returns `false`; the keys of `AddPoint` still work |
| `Target` | the exports `AddFor(owner, what, choices)` (returns a number), `Remove(number)` and `AimsAtEntities()` (`true` if it finds players, vehicles and objects, not only places), as in the README of `zex_target` | the key of `zex_interact` |
| `Death` | shows `zex:onDeathText` (text, title), calls `CancelEvent()`, and hides on `zex:onRespawn` | the start: a dead player gets up alone after `NoScreenAfter` seconds, or with `/revive` or a script |
| `Character` | see below | players arrive without a name; `setIdentity` on the player |
| `Inventory` | see below | ZEX keeps the items |

The others have no line in `Config.Resources`. Remove their `ensure` line, and put yours:

| Instead of | What yours does | More |
|---|---|---|
| `zex_hud` | reads ZEX and listens to its events | "A HUD" below |
| `zex_speedo` | anything; the fuel comes with the client event `zex_fuel:onLevel` (0 to 100) | |
| `zex_fuel` | the same exports and the same event | its README |
| `zex_actions` | `ZEX.AddTarget(…)` | "A place, or something to aim at" |
| no menu | `ZEX.SetMenu(…)` | "Your own menu" |
| `zex_proximity` | tells the HUD with `zex_hud:onVoice` | the README of `zex_hud` |
| `zex_phone` | the functions `ZexM.HoldPhone`… | its README |
| `zex_sql` | gives `lib/MySQL.lua` and the export `GetState` | its README |
| `chat` | the events `chat:addMessage`, `chat:addSuggestion`, `chat:removeSuggestion` and `chat:clear` | its README |

**Another script asks for the old name?** Write that name in the `fxmanifest.lua` of yours, and remove the old folder or its `ensure` line:

```lua
provide 'zex_fuel'     -- exports.zex_fuel, GetResourceState('zex_fuel') and dependency 'zex_fuel' now lead here
```

`Notify`, `Interact` and `Target` also receive the event `<your resource>:style` ({ accent, lang, position, max }), at the start and each time you call `TriggerEvent('<your resource>:ready')`.

### A HUD

Nothing to declare. Everything it shows is read here, and each change comes as an event:

```lua
-- client.lua of a HUD
local function start()
  local me = ZEX.GetPlayerData()                      -- me.accounts.money, me.job.label, me.job.gradeLabel
  show('money', me.accounts.money)
  show('job', me.job.label)
  show('health', ZEX.GetHealth())
  for name, value in pairs(ZEX.GetStatuses()) do show(name, value) end   -- hunger, thirst
end
if ZEX.IsPlayerLoaded() then start() end
AddEventHandler('zex:onPlayerLoaded', start)
AddEventHandler('zex:onAccountMoney', function(account, balance) show(account, balance) end)
AddEventHandler('zex:onJob', function(job) show('job', job.label) end)
AddEventHandler('zex:onHealth', function(health) show('health', health) end)
AddEventHandler('zex:onStatus', function(name, value) show(name, value) end)
AddEventHandler('zex:onInventoryOpen', function(open) hide(open) end)
```

### Another creation of the character

With `Config.Resources.Character = 'my_creator'`, ZEX leaves it the camera of a new player and waits for the character before lowering hunger and thirst.

1. Client: on `zex:onArrive` (info), `info.first` is `true` for a new player. Call `ZexM.HoldLoadingScreenForCamera(false)` when your screen is ready: the loading screen goes away.
2. Server: check what the player wrote, then `player.setIdentity({ firstname, lastname, dateofbirth = '1990-01-31', sex = 'f' })` (`'m'` or `'f'`) and `player.setSkin(skin)`, your own table. `getIdentity()` and `getSkin()` read them back; `dateofbirth` is `''` while there is no character.
3. Say when you start to put the look on, `TriggerEvent('zex:onCharacterReady', false)`, and when it is done, the same with `true`: a player who comes back dead is laid down only then.
4. Put the look on again at each `zex:onArrive`, and after the server event `zex:characterSwitched` if the server allows several characters.

### Another inventory

**Only another window**: do not install `zex_inventory`, and change nothing here. ZEX keeps the items: `GetInventory`, `zex:onInventory`, `zex:onSlots`, `UseItem`, `MoveItem`… (see "Client"). Say when it opens, for the HUD: `TriggerEvent('zex:onInventoryOpen', true)`, then `false`.

**The items too**: `Config.Resources.Inventory = 'my_inventory'`. The functions of ZEX then call the exports of your resource, with the same names, so the shops and the jobs work without a change. Server exports; `id` is the number of the player:

| | |
|---|---|
| needed | `AddItem(id, name, count, data)`, `RemoveItem(id, name, count, slot)`: `true`, or `false` and why. `GetItemCount(id, name)`, `CanCarryItem(id, name, count)`, `GetInventory(id)`: `{ items = { { slot, name, label, count, data } } }`, or only the list |
| if a script uses them | `GetItem(id, slot)`, `SetItemData(id, slot, data)`, `UseItem(id, slot)`, `GetWeight(id)`, `GetMaxWeight(id)`, `OpenStash(id, name, coords)`, `RegisterItem(name, def)`, `RegisterUsableItem(name, f)`, `RegisterStash(name, def)`, `GetItems()` |

Ten seconds after the start, the console names the ones that are missing: ZEX calls each of the five needed ones once, for the player 0 and 0 items. Answer `false` for a player who is not there.

The bins of `zex_actions` open in your inventory if it has `RegisterStash` and `OpenStash`. `def` is then `{ label, slots, weight, temporary, minutes, refused, put, take }`: the last five are for you to follow ("Add a job, an item, a stash"). Without these two exports, the bins are not offered, and the console says which one is missing at the start. Your scripts can ask too: `ZEX.HasStashes()` gives `true`, or `false` and why. In `GetInventory`, `slot` and `label` can be left out.

Without it, or with a missing export: the function returns `false, 'disabled'` (a count: 0), and the console says it once. What stops with another inventory: `zex_inventory`, `/giveitem`, `/removeitem`, `/items`, `/clearinventory`, the items on the ground, the trunks, and the cash as an item (it is a simple account). Money, jobs, hunger, death and the character do not change.

## Good to know

**Only install resources you trust.** All the resources of a server share the same Lua and the same database. ZEX checks every request of a player on the server, but it does not stop a malicious resource. It only prevents mistakes:

- The player object returns copies. Writing `player.money = 5` raises an error, nothing else changes.
- A resource that takes a command from ZEX with `RegisterCommand` is named in the console.
- An error in a resource only stops its thread. A loop without `Wait` blocks the whole server.

**The database.** A change is written one second later, and everything is written when ZEX stops. If the server is killed, this last second is lost, but nothing is doubled or cut in two; the last position can be about a minute old. A bill and its money, or the price of a vehicle and the vehicle (`removeMoney`, then `AddOwnedVehicle`), are written together. For a table of your own: take the money, call `player.save()`, then write your row. The tables of ZEX and what is in them: `DATABASE.md`.

**Restarts.** After `restart zexframework`, the items on the ground and the handcuffs are still there. After a restart of the server, the ground is empty and nobody is handcuffed.

**A game that lies.** Each event a player can send has a limit per second: `RegisterNetEvent(name, f, { debit = 5 })`; give one to yours. A game that never says it has arrived is counted in after 5 minutes, as soon as the server sees its character alive: hunger and death apply to it too.

**The history.** `zex_admin_log` keeps the staff commands and every refusal. `zex_money_log` keeps every money move with its reason.
