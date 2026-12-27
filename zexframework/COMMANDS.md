# All the commands

Every command and who has it when the server is new. To turn one off, rename it or change its ranks: one line in
`config.commands.lua`. In the game, `/help` shows each player only those they can use.
**off**: closed for everyone until you write `enabled = true` on its line.

`<…>` is needed, `[…]` can be left out. `<player>`: their number (`/id`), `#` and the number of their character, or `me`. For the money, the
job and the rank, the player can be away: `#45` or `license:…`.

<!-- Written from config.commands.lua -->

## Players

| Command | What it does | Who |
|---|---|---|
| `/id [player]` | see your number | everyone |
| `/help [command]` | the commands you can use | everyone |
| `/nametag` | hide or show the names, for yourself | everyone |
| `/floor [floor]` | the elevator: go to this floor, or call it | **off**; then everyone |
| `/elevator` | the line of this elevator, for config.lua | **off**; then admin, superadmin, owner |
| `/players` | list of players | admin, superadmin, owner |
| `/kick <player> [reason]` | remove a player from the server | admin, superadmin, owner |
| `/ban <player> <duration> <reason>` | ban a player | admin, superadmin, owner |
| `/banoffline <license> <duration> <reason>` | ban a player who has left | admin, superadmin, owner |
| `/unban <number>` | lift a ban | superadmin, owner |
| `/bans` | list of the current bans | admin, superadmin, owner |
| `/announce <text>` | write to everyone | admin, superadmin, owner |
| `/clearall` | empty the chat for everyone | admin, superadmin, owner |

## Ranks

| Command | What it does | Who |
|---|---|---|
| `/setgroup <player> <rank>` | change the rank of a player | superadmin, owner |
| `/ranks` | list of ranks | superadmin, owner |
| `/createrank <name>` | create a rank | owner |
| `/deleterank <rank>` | delete a rank | owner |
| `/zexreload` | read ranks, jobs, items and bans again | owner |

## Money

| Command | What it does | Who |
|---|---|---|
| `/money` | see your money | **off**; then everyone |
| `/givemoney <player> <account> <amount>` | add money to a player | admin, superadmin, owner |
| `/removemoney <player> <account> <amount>` | take money from a player | admin, superadmin, owner |
| `/setmoney <player> <account> <amount>` | set an account | superadmin, owner |

## Jobs

| Command | What it does | Who |
|---|---|---|
| `/job` | see your job | everyone |
| `/setjob <player> <job> [grade]` | change the job of a player | admin, superadmin, owner |
| `/hire <player> [grade]` | the boss of a job hires (ZEX checks the grade) | everyone |
| `/promote <player> <grade>` | the boss changes a grade | everyone |
| `/fire <player>` | the boss fires | everyone |
| `/resign` | leave your own job | everyone |
| `/society [deposit or withdraw] [amount]` | the boss: account of the job, deposit, withdraw | everyone |
| `/givelicense <player> <license>` | give a license (driver, weapon…) | admin, superadmin, owner |
| `/removelicense <player> <license>` | take a license back | admin, superadmin, owner |
| `/bills` | see your bills | everyone |
| `/paybill <number>` | pay a bill | everyone |

## Items

| Command | What it does | Who |
|---|---|---|
| `/items` | see your items | **off**; then everyone |
| `/giveitem <player> <item> [count]` | give an item, or a weapon by its game name | admin, superadmin, owner |
| `/removeitem <player> <item> [count]` | take an item | admin, superadmin, owner |
| `/clearinventory <player>` | remove every item of a player, not the money | superadmin, owner |

## Health

| Command | What it does | Who |
|---|---|---|
| `/heal [player]` | give full health | admin, superadmin, owner |
| `/revive [player]` | get a dead player up | admin, superadmin, owner |
| `/god` | take no more damage | admin, superadmin, owner |
| `/noclip` | fly through walls, unseen | **off**; then admin, superadmin, owner |
| `/watch [player]` | watch a player, unseen; alone: go back | admin, superadmin, owner |
| `/freeze <player>` | hold a player still, or let them go | admin, superadmin, owner |
| `/kill <player>` | kill a player | superadmin, owner |
| `/stopweapon [on or off]` | no weapons for anybody; again: allowed | **off**; then admin, superadmin, owner |

## Moving

| Command | What it does | Who |
|---|---|---|
| `/coords` | see your position | everyone |
| `/tp <x> <y> <z> [heading]` | go to coordinates | admin, superadmin, owner |
| `/tpm` | go to the map waypoint | admin, superadmin, owner |
| `/goto <player>` | go to a player | admin, superadmin, owner |
| `/bring <player>` | bring a player | admin, superadmin, owner |
| `/bringall [back or stop]` | bring everyone; back: where they were; stop | **off**; then admin, superadmin, owner |
| `/return [player]` | go back to where you were before | admin, superadmin, owner |
| `/instance [player] [instance]` | see or change the instance of a player | **off**; then admin, superadmin, owner |
| `/unstuck <character>` | put a character back at the arrival point | admin, superadmin, owner |

## Vehicles

| Command | What it does | Who |
|---|---|---|
| `/car <vehicle>` | spawn a vehicle | admin, superadmin, owner |
| `/dv [metres]` | delete the closest vehicle; a number: all near | admin, superadmin, owner |
| `/dvall [metres, all or empty]` | delete the vehicles around you, all or empty | admin, superadmin, owner |
| `/fix` | repair a vehicle | admin, superadmin, owner |

## World

| Command | What it does | Who |
|---|---|---|
| `/time <14:30>` | change the time for everyone | admin, superadmin, owner |
| `/weather <word>` | change the weather (words: config.lua) | admin, superadmin, owner |

**The whole map**: write `/dvall all`, not a very large number of metres.

## The other scripts

| Command | What it does | Who | Where to change it |
|---|---|---|---|
| `/perso` | change your model, body and clothes | everyone, at the arrival point; admin, superadmin, owner anywhere | `zex_character/config.lua`, `Config.Change` |
| `/character <player>` | ask a player to make their character again | admin, superadmin, owner | the same, `Config.Again` |
| `/testperso`, `/testpieces`, `/photopieces` | tools to prepare the clothes | **off**; then owner, or admin and above | the same: `Enabled = true` |
| `/clear` | empty your own chat | everyone | `chat/config.lua` |
| `/stopchat` | hide or show arrivals and departures, for yourself | everyone | `chat/config.lua` |

A line with the name of one of the first three in `config.commands.lua` comes before what the script says.

**Without `zexframework`**, the chat has its own `/clearall`, `/announce <text>` and `/say <text>`, given by the ACE `command.<name>` of `server.cfg`. With it, they are not there: `/clearall` and `/announce` above replace them.
