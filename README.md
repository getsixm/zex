# ZEX

The open framework of [ZexM](https://getzexm.com): players, ranks, jobs, money, items, vehicles, commands, spawn and death. Everything here can be read, changed and replaced.

> [!WARNING]
> ZEX is still in beta. Names and functions can change between two versions: read the release notes before you update.

## What is inside

| Folder | What it does |
|---|---|
| [`zexframework`](zexframework) | the framework |
| [`zex_sql`](zex_sql) | the link with the database, the only resource ZEX needs |

ZEX forces no content: no ready job, no ready item, no window. Notifications, inventory, character creation, death screen and the rest are separate resources. Use the ones that come with a ZexM server, or yours: the name goes in `Config.Resources`, and [the README of zexframework](zexframework/README.md) says what each one must give.

## Install

A server created with the ZexM launcher already has ZEX: you have nothing to do. To add it to another ZexM server:

1. Stop the server. If it already has these two folders, keep a copy: `config.lua` would be replaced.
2. Copy `zexframework` and `zex_sql` into the `resources` folder.
3. Create an empty MariaDB or MySQL database. The tables are created alone.
4. In `server.cfg`:

```cfg
set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database"

ensure zex_sql
ensure zexframework
```

5. Start the server, join it, then write `setgroup 1 owner` in its console, where `1` is your number.

This repository holds the framework only: not ZexM itself, not the launcher, not the panel, not the other resources, and no file of the game.

## The other scripts

A server created with the ZexM launcher has them too. Each one has its own repository, and you can replace it with yours.

| Resource | What it does |
|---|---|
| [`zex_actions`](https://github.com/getzexm/zex_actions) | Alt on a player, a vehicle or an object: give, search, cuff, repair, sit, bank |
| [`zex_character`](https://github.com/getzexm/zex_character) | character creation, clothes shops, barber |
| [`zex_death`](https://github.com/getzexm/zex_death) | the death screen |
| [`zex_fuel`](https://github.com/getzexm/zex_fuel) | fuel and pumps |
| [`zex_hud`](https://github.com/getzexm/zex_hud) | money, job, health, hunger and voice on screen |
| [`zex_interact`](https://github.com/getzexm/zex_interact) | the key prompts |
| [`zex_inventory`](https://github.com/getzexm/zex_inventory) | the inventory, items and weapons |
| [`zex_notify`](https://github.com/getzexm/zex_notify) | the notifications |
| [`zex_phone`](https://github.com/getzexm/zex_phone) | a small phone, off by default |
| [`zex_proximity`](https://github.com/getzexm/zex_proximity) | the voice |
| [`zex_speedo`](https://github.com/getzexm/zex_speedo) | the speedometer |
| [`zex_target`](https://github.com/getzexm/zex_target) | the Alt eye |

## What changed

Each version, with the newest first: [CHANGELOG](CHANGELOG.md).

## Documentation

- [getzexm.com/docs](https://getzexm.com/docs/), in English and in French.
- [zexframework/README.md](zexframework/README.md): every setting and every function.
- [zexframework/COMMANDS.md](zexframework/COMMANDS.md): the commands.
- [zex_sql/README.md](zex_sql/README.md): the database.

## Report a problem

Open an issue with the version of ZexM, what you did and what the console says. Issues are public: never paste your `server.cfg`, a password, an IP address or the license of a player.

## Licence

[MIT](LICENSE): use it, change it, share it, sell what you make with it. Keep the `LICENSE` file with it.

ZexM is not affiliated with Rockstar Games or Take-Two Interactive.
