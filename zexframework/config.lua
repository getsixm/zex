-- The settings of your server. Restart the server after a change.

-- Language: ar cs da de en es fi fr he hu id it nl no pl pt pt-PT ro ru sv tr uk zh-Hans zh-Hant.
Config.Language = 'en'

-- Owners to start with: the first time each license joins, it becomes owner in the database, once.
-- After that the database is the only truth: "setgroup 1 user" works on them like on anyone.
-- Not needed if you wrote "setgroup 1 owner" in the server console (1: your number, /id).
Config.Owners = {
  -- 'license:YOUR_LICENSE',
}

-- Where a new player starts. h: the direction they face. /coords shows where you are.
Config.Start = { x = -2152.20, y = -5613.62, z = 4.84, h = 186.0 }

-- The camera that comes down from the sky when a player arrives:
-- 'always', 'new' (only the first time) or 'never' (off).
Config.Camera = 'always'

-- What a new player owns.
Config.StartMoney = { money = 500, bank = 5000 }

-- After death. KeyAfter and AutoAfter count while a death screen runs: zex_death (off) or yours.
Config.Death = {
  -- Where the player gets up:
  --   'spot'      where they died
  --   'location'  the first place of the list below
  --   'nearest'   the closest place of the list below
  --   'script'    another resource decides when and where (README.md: "A hospital")
  Mode = 'spot',
  Places = {
    { x = -2152.20, y = -5613.62, z = 4.84, h = 186.0 },
  },

  -- Seconds before they can press E, then before they get up alone (0: never alone).
  KeyAfter = 3,
  AutoAfter = 0,

  -- Without a death screen: seconds before they get up alone at Config.Start. Who leaves dead comes back
  -- alive there. 0, or Mode = 'script': only /revive or a script gets them up.
  NoScreenAfter = 30,
}

-- Hunger and thirst, from 100 (full) to 0. Food and drinks give them back (zex_inventory, items.lua).
-- PerMinute: what is lost each minute in the world (0.8: full to empty in about 2 hours).
-- Damage: at 0, the health lost every DamageEvery seconds, in % of full health (0: nothing happens).
-- AfterDeath: the least they have when they get up (-1: kept as they were).
-- Regen: health won every RegenEvery seconds while all are above RegenAbove, in % of full (0: never).
Config.Status = {
  Hunger = { Enabled = true, PerMinute = 0.8, Damage = 5 },
  Thirst = { Enabled = true, PerMinute = 1.2, Damage = 5 },
  DamageEvery = 30,
  AfterDeath = 50,
  Regen = 1,
  RegenEvery = 10,
  RegenAbove = 50,
}

-- /weather: the word players type = its name in the game. Add, rename or remove what you want.
Config.Weathers = {
  clear = 'am_clear', sunny = 'am_sunny', fair = 'am_highpressure_su',
  fog = 'am_fog', thickfog = 'am_veryfoggy',
  shower = 'shower', rain = 'rain', heavyrain = 'am_heavyrain',
  storm = 'thunderstorm', tropicalstorm = 'am_tropical_storm',
}

-- Where the notifications are: 'minimap' (above it, as wide as it), or a corner:
-- 'top-right', 'top-left', 'bottom-right' or 'bottom-left'. To turn them off: notify = false below.
-- Accent: the colour of your server, on the announcements.
Config.Notify = { Position = 'minimap', Accent = '#cf1236' }

-- The resources around ZEX. Yours instead: its name here ('': none). What each one must give:
-- README.md, "The resources around ZEX".
Config.Resources = {
  Notify = 'zex_notify',       -- ZEX.Notify: the notifications
  Interact = 'zex_interact',   -- ZEX.ShowPrompt: the key to press
  Target = 'zex_target',       -- hold Alt, aim, choose. '': the scripts show a key to press instead
  Death = 'zex_death',         -- the death screen, off in server.cfg: see NoScreenAfter above
  Character = 'zex_character', -- who creates the character when a player joins
  Inventory = '',              -- '': ZEX keeps the items (window: zex_inventory). Else who keeps them
}

-- The vehicles. Speed: 0.7 is slower, 2 is twice as fast, and is the most (acceleration can change too).
-- EngineDamage: 0, the engine never breaks; 2, it breaks twice as fast. A repair kit or /fix repairs it.
Config.Vehicles = {
  Speed = 1.0,
  EngineDamage = 1.0,
  Models = {     -- other values for some models: one line for each group
    -- { models = { 'ambulance', 'ambulance2' }, Speed = 1.2, EngineDamage = 0.5 },
  },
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
  nametags = false,   -- the names above the heads of the others
  status = true,      -- hunger and thirst
  vehicles = true,    -- the vehicles that belong to the characters (zex_vehicles)
  licenses = true,    -- driving, weapon… licenses
  bills = true,       -- bills between players and companies
}

Config.MaxCharacters = 1   -- per account; more than 1: a resource shows the choice (ZEX.GetCharacters)
Config.PlayerBlips = false -- the other players on the map and minimap: false = hidden, true = shown

-- Everything else already has a good value. To change one, add a line. The full list is in README.md.
-- Config.ItemWeight = 50000
