# The tables of ZEX

ZEX makes these tables by itself. Nothing here has to be typed. Read them as much as you want; to change a player who is online, use the functions of ZEX (README.md, "All the functions"): what is written in the table meanwhile would be replaced by what the server has in memory.

| Table | One line is | What a script usually reads |
|---|---|---|
| `zex_users` | an account | `identifier` (the license), `user_group`, `name`, `last_seen` |
| `zex_characters` | a character | `id`, `identifier`, `firstname`, `lastname`, `dateofbirth`, `job`, `job_grade`, `on_duty`, `position`, `status`, `licenses` (JSON) |
| `zex_money` | an account of a character | `character_id`, `account` (`money`, `bank`…), `amount` |
| `zex_money_log` | a move of money | `character_id`, `created_at`, `account`, `delta`, `amount`, `reason` |
| `zex_inventory` | a slot | `owner`, `slot`, `item`, `count`, `data` (JSON) |
| `zex_items` | an item that exists | `name`, `label`, `weight` in grams, `max_count` |
| `zex_jobs`, `zex_job_grades` | a job, a grade of a job | `name`, `label` ; `job_name`, `grade`, `label`, `salary`, `boss` |
| `zex_society`, `zex_society_log` | the account of a job, its moves | `job`, `amount` ; `delta`, `reason` |
| `zex_vehicles` | a vehicle someone owns | `plate`, `character_id`, `model`, `props` (JSON), `stored`, `vehicle_key` |
| `zex_vehicle_storage` | a trunk or a glovebox that was used | `owner`, `used_at` |
| `zex_bills` | a bill | `character_id`, `from_name`, `amount`, `label`, `paid_at` (empty: not paid) |
| `zex_bans` | a ban | `license`, `reason`, `ends_at` (0: for ever), `lifted_at` |
| `zex_ranks`, `zex_admin_log` | a rank, an action of the staff | `name` ; `action`, `actor_name`, `target_name`, `created_at` |
| `zex_version` | what has already been made | never change it |
| `zex_fuel` | the tank of an owned vehicle (`zex_fuel`) | `vehicle_key`, `level` |
| `zex_character` | the look of a character without zexframework (`zex_character`) | `identifier`, `skin` (JSON) |

The dates are in seconds since 1970: `FROM_UNIXTIME(created_at)` shows them.

```lua
-- The ten richest characters. Server side.
MySQL.query([[SELECT c.firstname, c.lastname, m.amount FROM zex_money m
  JOIN zex_characters c ON c.id = m.character_id
  WHERE m.account = 'bank' ORDER BY m.amount DESC LIMIT 10]], {}, function(rows)
  for i, r in ipairs(rows) do print(i, r.firstname, r.lastname, r.amount) end
end)
```

Your own tables: give them a name of yours, not one that begins with `zex_`.
