-- The settings of your server. Restart the server after a change.
-- Everything else has a good value: to change one, add its line here (README.md, "Every other setting").

-- The language of the whole server: every ZEX script follows it, whatever the launcher of a player says.
-- ar cs da de en es fi fr he hu id it nl no pl pt pt-PT ro ru sv tr uk zh-Hans zh-Hant
Config.Language = 'en'

-- Each license becomes owner the first time it joins. Or write "setgroup 1 owner" in the server console.
Config.Owners = {
  -- 'license:YOUR_LICENSE',
}
Config.StrictRanks = false   -- true: every staff command only on players below you, not just kick, ban

-- Players
-- Where a new player starts. h: the way they face. /coords shows where you are.
Config.Start = { x = -2152.20, y = -5613.62, z = 4.84, h = 186.0 }
-- Several places instead: each new player starts at one of them, drawn at random. Empty: Config.Start.
Config.Starts = {
  -- { x = 0.0, y = 0.0, z = 0.0, h = 0.0 },
}
Config.StartMoney = { money = 500, bank = 5000 }                     -- what a new player owns
Config.Camera = 'always'    -- the camera from the sky: 'always', 'new' (the first time only) or 'never'
Config.MaxCharacters = 1    -- per account. More than 1: README.md, "Several characters"
Config.PlayerBlips = false  -- true: the other players are on the map
Config.MapName = 'character'   -- the name on the map: 'character' or 'account'

Config.Death = {
  -- Where they get up: 'spot' (where they died), 'location' (the first one), 'nearest', 'script'
  Mode = 'spot',
  Places = {
    { x = -2152.20, y = -5613.62, z = 4.84, h = 186.0 },
  },
  KeyAfter = 3,             -- with a death screen: seconds before they can press E
  AutoAfter = 0,            -- with a death screen: seconds before they get up alone. 0: never
  NoScreenAfter = 30,       -- without one: seconds before they get up alone at Config.Start. 0: never
  Black = 2.5,              -- when they get up far away: seconds of black screen, while the place loads
}

-- Hunger and thirst, from 100 (full) to 0. Damage: at 0, % of health lost each time.
Config.Status = {
  Hunger = { Enabled = true, PerMinute = 0.8, Damage = 5 },
  Thirst = { Enabled = true, PerMinute = 1.2, Damage = 5 },
  DamageEvery = 30,         -- seconds between two losses of health
  AfterDeath = 50,          -- the least they have when they get up. -1: as they were
  Regen = 1,                -- % of health won each time, while all are above RegenAbove. 0: never
  RegenEvery = 10,          -- seconds between two gains
  RegenAbove = 50,
}

-- /weather: the word players type = its name in the game. Add, rename or remove what you want.
Config.Weathers = {
  clear = 'am_clear', sunny = 'am_sunny', fair = 'am_highpressure_su',
  fog = 'am_fog', thickfog = 'am_veryfoggy',
  shower = 'shower', rain = 'rain', heavyrain = 'am_heavyrain',
  storm = 'thunderstorm', tropicalstorm = 'am_tropical_storm',
}

-- 'minimap', 'top-right', 'top-left', 'bottom-right', 'bottom-left'. Accent: of announcements.
Config.Notify = { Position = 'minimap', Accent = '#cf1236' }

Config.Vehicles = {
  Speed = 1.0,              -- 0.7: slower. 2: twice as fast, the most
  EngineDamage = 1.0,       -- 0: the engine never breaks. 2: twice as fast
  Models = {                -- other values for some models, one line for each group
    -- { models = { 'ambulance', 'ambulance2' }, Speed = 1.2, EngineDamage = 0.5 },
  },
  Banned = {},              -- vehicles nobody can have, by the name of /car: { 'rhino', 'lazer' }
  PerPlayer = 0,            -- the most each player can have out: the oldest empty one goes. 0: no limit
  CleanEvery = 0,           -- minutes between two removals of the empty vehicles, announced. 0: never
  Keep = {},                -- vehicles the two lines above never remove: { 'seashark', 'sedna', 'azure' }
  KeepMax = 60,             -- above this number of them in all, the oldest empty ones go, never with somebody close. 0: no limit
}

-- The parts of ZEX. false: off, for example to use your own resource.
Config.Modules = {
  money = true,
  jobs = true,
  items = true,
  spawn = true,
  death = true,
  commands = true,
  notify = true,
  interact = true,
  bans = true,
  nametags = false,         -- the names above the heads: true to show them, the choices are below
  status = true,            -- hunger and thirst
  vehicles = true,          -- the vehicles that belong to the characters
  licenses = true,          -- driving, weapon… licenses
  bills = true,             -- bills between players and companies
  waypoint = true,          -- the point on the map, shared by the people of one vehicle
  elevators = true,         -- Alt chooses the floor, with set 6m_ascenseurs 1 in config.cfg
}

-- The names above the heads, with nametags = true
Config.NameTags = {
  Show = 'character',       -- 'character', 'id' (their number) or 'name' (their ZexM account)
  Distance = 12,            -- metres
  CanHide = true,           -- true: a player can hide them, for themselves only, with /nametag
  Number = false,           -- true: the number of the player before the name: [12] Ana Lopez
  Health = false,           -- true: a health bar under the name
  Voice = false,            -- true: the name changes colour while the player talks
}

-- The elevators: set 6m_ascenseurs 1 in config.cfg. Without a line here, every floor is open.
-- /elevator (off, see config.commands.lua) writes the line of the one in front of you.
Config.Elevators = {
  -- { at = vector3(1.0, 2.0, 3.0), floors = {
  --   [1] = 'Garage', [2] = { name = 'Police', access = { job = 'police', grade = 1 } }, [3] = false,
  -- } },
}

-- The resources around ZEX. Yours instead: its name ('': none). README.md, same title.
Config.Resources = {
  Notify = 'zex_notify',       -- the notifications
  Interact = 'zex_interact',   -- the key to press
  Target = 'zex_target',       -- hold Alt, aim, choose
  Death = 'zex_death',         -- the death screen
  Character = 'zex_character', -- who creates the character when a player joins
  Inventory = '',              -- '': ZEX keeps the items. Else who keeps them
}
