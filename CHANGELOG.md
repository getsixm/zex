# What changed in zex

## zexframework 0.10.0 and zex_sql 1.1.0, for ZexM 0.4.6

- `/money`, `/items`, `/floor`, `/elevator`, `/stopweapon`, `/bringall` and `/instance` are now off at first. To turn one on: `enabled = true` on its line in `config.commands.lua`, then restart the server.
- `/dv 20` now clears every vehicle within 20 metres at once, even with somebody inside. It also needs the right to use `/dvall`.
- `shortRange` in `ZEX.CreateBlip`: choose, for each map icon, if it stays on the edge of the minimap. Without ZEX: `SetBlipAsShortRange`.
- New for your scripts: `ZEX.GetAvatar` gives the photo of the ZexM account of a player, to show in a page of your resource. It gives `nil` without a photo: have an image of your own ready.
- Names now say ZexM. Old SixM names still work.

## zexframework 0.9.0 and zex_sql 1.1.0, for ZexM 0.4.5

- `Config.Vehicles.Keep`: vehicles that the automatic cleaning leaves alone, up to `Config.Vehicles.KeepMax`. Above that number, the oldest empty ones go.
- A player who falls under the map comes back at their last ground, or at the arrival point.
- With the `zex_target` eye, Alt opens the doors of a map that a resource adds.

## zexframework 0.9.0 and zex_sql 1.1.0, for ZexM 0.4.4

- One language for every ZEX script: `Config.Language`.
- New commands for the staff: `/dvall`, `/stopweapon` and `/bringall`.
- New settings, off at first: several arrival points, banned vehicles, a number of vehicles for each player, and the cleaning of empty vehicles.
- Names above the players can show their number, their health and who talks. Off at first.
