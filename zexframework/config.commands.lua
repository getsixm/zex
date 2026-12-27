-- The commands: one line each.
--
--   enabled   true: on. false: off for everyone. What scripts do with bills, items or jobs still works.
--   name      what players type. Change it here: the word on the left never changes.
--   access    who can use it: 'everyone', or a list of ranks. Only the ranks written here, nobody else.
--
-- Examples
--   Another name:     car = { enabled = true, name = 'vehicle', access = { 'admin', 'superadmin', 'owner' } },
--   Other ranks:      time = { enabled = true, name = 'time', access = { 'superadmin', 'owner' } },
--   On again:         money = { enabled = true, name = 'money', access = 'everyone' },   (then restart the server)
--   Off:              paybill = { enabled = false, name = 'paybill', access = 'everyone' },
--   A job too:        fix = { enabled = true, name = 'fix', access = { 'admin', { job = 'mechanic', grade = 1 } } },
--
-- The server checks every use. A mistake closes the command, and the console says the line to fix.
-- A command of another script can have its line here too, with its name on the left: this line wins.
-- Become owner: README.md, "Become owner".
Config.Commands = {
  -- Players
  id            = { enabled = true, name = 'id',            access = 'everyone'                          },   -- see your number
  help          = { enabled = true, name = 'help',          access = 'everyone'                          },   -- the commands you can use
  nametag       = { enabled = true, name = 'nametag',       access = 'everyone'                          },   -- hide or show the names, for yourself
  -- Off on a new server, both: write enabled = true below, then restart the server.
  floor         = { enabled = false, name = 'floor',        access = 'everyone'                          },   -- the elevator: go to this floor, or call it
  elevator      = { enabled = false, name = 'elevator',     access = { 'admin', 'superadmin', 'owner' }  },   -- the line of this elevator, for config.lua
  players       = { enabled = true, name = 'players',       access = { 'admin', 'superadmin', 'owner' }  },   -- list of players
  kick          = { enabled = true, name = 'kick',          access = { 'admin', 'superadmin', 'owner' }  },   -- remove a player from the server
  ban           = { enabled = true, name = 'ban',           access = { 'admin', 'superadmin', 'owner' }  },   -- ban a player
  banoffline    = { enabled = true, name = 'banoffline',    access = { 'admin', 'superadmin', 'owner' }  },   -- ban a player who has left
  unban         = { enabled = true, name = 'unban',         access = { 'superadmin', 'owner' }           },   -- lift a ban
  bans          = { enabled = true, name = 'bans',          access = { 'admin', 'superadmin', 'owner' }  },   -- list of the current bans
  announce      = { enabled = true, name = 'announce',      access = { 'admin', 'superadmin', 'owner' }  },   -- write to everyone
  clearall      = { enabled = true, name = 'clearall',      access = { 'admin', 'superadmin', 'owner' }  },   -- empty the chat for everyone

  -- Ranks
  setgroup      = { enabled = true, name = 'setgroup',      access = { 'superadmin', 'owner' }           },   -- change the rank of a player
  ranks         = { enabled = true, name = 'ranks',         access = { 'superadmin', 'owner' }           },   -- list of ranks
  createrank    = { enabled = true, name = 'createrank',    access = { 'owner' }                         },   -- create a rank
  deleterank    = { enabled = true, name = 'deleterank',    access = { 'owner' }                         },   -- delete a rank
  zexreload     = { enabled = true, name = 'zexreload',     access = { 'owner' }                         },   -- read ranks, jobs, items and bans again

  -- Money
  -- Off on a new server: write enabled = true below, then restart the server.
  money         = { enabled = false, name = 'money',        access = 'everyone'                          },   -- see your money
  givemoney     = { enabled = true, name = 'givemoney',     access = { 'admin', 'superadmin', 'owner' }  },   -- add money to a player
  removemoney   = { enabled = true, name = 'removemoney',   access = { 'admin', 'superadmin', 'owner' }  },   -- take money from a player
  setmoney      = { enabled = true, name = 'setmoney',      access = { 'superadmin', 'owner' }           },   -- set an account

  -- Jobs
  job           = { enabled = true, name = 'job',           access = 'everyone'                          },   -- see your job
  setjob        = { enabled = true, name = 'setjob',        access = { 'admin', 'superadmin', 'owner' }  },   -- change the job of a player
  hire          = { enabled = true, name = 'hire',          access = 'everyone'                          },   -- the boss of a job hires (ZEX checks the grade)
  promote       = { enabled = true, name = 'promote',       access = 'everyone'                          },   -- the boss changes a grade
  fire          = { enabled = true, name = 'fire',          access = 'everyone'                          },   -- the boss fires
  resign        = { enabled = true, name = 'resign',        access = 'everyone'                          },   -- leave your own job
  society       = { enabled = true, name = 'society',       access = 'everyone'                          },   -- the boss: account of the job, deposit, withdraw
  givelicense   = { enabled = true, name = 'givelicense',   access = { 'admin', 'superadmin', 'owner' }  },   -- give a license (driver, weapon…)
  removelicense = { enabled = true, name = 'removelicense', access = { 'admin', 'superadmin', 'owner' }  },   -- take a license back
  bills         = { enabled = true, name = 'bills',         access = 'everyone'                          },   -- see your bills
  paybill       = { enabled = true, name = 'paybill',       access = 'everyone'                          },   -- pay a bill

  -- Items
  -- Off on a new server: write enabled = true below, then restart the server.
  items         = { enabled = false, name = 'items',        access = 'everyone'                          },   -- see your items
  giveitem      = { enabled = true, name = 'giveitem',      access = { 'admin', 'superadmin', 'owner' }  },   -- give an item, or a weapon by its game name
  removeitem    = { enabled = true, name = 'removeitem',    access = { 'admin', 'superadmin', 'owner' }  },   -- take an item
  clearinventory = { enabled = true, name = 'clearinventory', access = { 'superadmin', 'owner' }         },   -- remove every item of a player, not the money

  -- Health
  heal          = { enabled = true, name = 'heal',          access = { 'admin', 'superadmin', 'owner' }  },   -- give full health
  revive        = { enabled = true, name = 'revive',        access = { 'admin', 'superadmin', 'owner' }  },   -- get a dead player up
  god           = { enabled = true, name = 'god',           access = { 'admin', 'superadmin', 'owner' }  },   -- take no more damage
  -- Off on a new server. To turn /noclip on, write enabled = true below: only the ranks listed can use it. Then restart the server.
  noclip        = { enabled = false, name = 'noclip',        access = { 'admin', 'superadmin', 'owner' }  },   -- fly through walls, unseen
  watch         = { enabled = true, name = 'watch',         access = { 'admin', 'superadmin', 'owner' }  },   -- watch a player, unseen; alone: go back
  freeze        = { enabled = true, name = 'freeze',        access = { 'admin', 'superadmin', 'owner' }  },   -- hold a player still, or let them go
  kill          = { enabled = true, name = 'kill',          access = { 'superadmin', 'owner' }           },   -- kill a player
  -- Off on a new server: write enabled = true below, then restart the server.
  stopweapon    = { enabled = false, name = 'stopweapon',   access = { 'admin', 'superadmin', 'owner' }  },   -- no weapons for anybody; again: allowed

  -- Moving
  coords        = { enabled = true, name = 'coords',        access = 'everyone'                          },   -- see your position
  tp            = { enabled = true, name = 'tp',            access = { 'admin', 'superadmin', 'owner' }  },   -- go to coordinates
  tpm           = { enabled = true, name = 'tpm',           access = { 'admin', 'superadmin', 'owner' }  },   -- go to the map waypoint
  ['goto']      = { enabled = true, name = 'goto',          access = { 'admin', 'superadmin', 'owner' }  },   -- go to a player
  bring         = { enabled = true, name = 'bring',         access = { 'admin', 'superadmin', 'owner' }  },   -- bring a player
  -- Off on a new server: write enabled = true below, then restart the server.
  bringall      = { enabled = false, name = 'bringall',     access = { 'admin', 'superadmin', 'owner' }  },   -- bring everyone; back: where they were; stop
  ['return']    = { enabled = true, name = 'return',        access = { 'admin', 'superadmin', 'owner' }  },   -- go back to where you were before
  -- Off on a new server: write enabled = true below, then restart the server.
  instance      = { enabled = false, name = 'instance',     access = { 'admin', 'superadmin', 'owner' }  },   -- see or change the instance of a player
  unstuck       = { enabled = true, name = 'unstuck',       access = { 'admin', 'superadmin', 'owner' }  },   -- put a character back at the arrival point

  -- Vehicles
  car           = { enabled = true, name = 'car',           access = { 'admin', 'superadmin', 'owner' }  },   -- spawn a vehicle
  dv            = { enabled = true, name = 'dv',            access = { 'admin', 'superadmin', 'owner' }  },   -- delete the closest vehicle; a number: all near
  dvall         = { enabled = true, name = 'dvall',         access = { 'admin', 'superadmin', 'owner' }  },   -- delete the vehicles around you, all or empty
  fix           = { enabled = true, name = 'fix',           access = { 'admin', 'superadmin', 'owner' }  },   -- repair a vehicle

  -- World
  time          = { enabled = true, name = 'time',          access = { 'admin', 'superadmin', 'owner' }  },   -- change the time for everyone
  weather       = { enabled = true, name = 'weather',       access = { 'admin', 'superadmin', 'owner' }  },   -- change the weather (words: config.lua)
}
