# zex_sql

The database of your scripts: MariaDB or MySQL, with the same calls as oxmysql. Works without zexframework. Creates no table.

## Install

In `server.cfg`:

```cfg
set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database"
ensure zex_sql
```

Scripts made for oxmysql work without a change: `ensure oxmysql`, `dependency 'oxmysql'`, `'@oxmysql/lib/MySQL.lua'` and `exports.oxmysql` all come here.

## Use it

```lua
-- fxmanifest.lua
server_scripts { '@zex_sql/lib/MySQL.lua', 'server.lua' }
```

```lua
CreateThread(function()
  local rows = MySQL.query.await('SELECT * FROM houses WHERE owner = ?', { id })
  local house = MySQL.single.await('SELECT * FROM houses WHERE id = ?', { 4 })
  local price = MySQL.scalar.await('SELECT price FROM houses WHERE id = ?', { 4 })
  local newId = MySQL.insert.await('INSERT INTO houses (price) VALUES (?)', { 1000 })
  local changed = MySQL.update.await('UPDATE houses SET price = ? WHERE id = ?', { 900, 4 })
  local ok = MySQL.transaction.await({
    { 'UPDATE houses SET owner = ? WHERE id = ?', { id, 4 } },
    { 'INSERT INTO sales (house) VALUES (?)', { 4 } },
  })
end)

MySQL.query('SELECT * FROM houses', function(rows) end)   -- without waiting
```

Values: `?`, `:name`, `@name`, and `IN (?)` with a list.

Good to know:

- `.await` raises an error if the query fails: your script stops instead of believing the table is empty.
- Two queries sent without waiting can end in any order. Wait for the first one, or use a transaction.
- `MySQL.startTransaction` does not exist yet.

## Settings

| Line of `server.cfg` | What it does |
|---|---|
| `set mysql_slow_query_warning 200` | points out a query longer than 200 ms; `0`: never |
| `set mysql_debug true` | writes each query |

`exports.zex_sql:GetState()` returns `'ok'`, `'no_database'` or `'unreachable'`.

## Another database resource

`zexframework`, `zex_character` and `zex_fuel` load the file `@zex_sql/lib/MySQL.lua` and call the export `GetState`. Yours needs three things, whatever the name of its folder:

- `provide 'zex_sql'` in its `fxmanifest.lua`, and `provide 'oxmysql'` for the other scripts;
- the file `lib/MySQL.lua`, with the calls above;
- the server export `GetState()`: `'ok'`, `'no_database'` or `'unreachable'`.

Then remove the line `ensure zex_sql`, and its folder. `oxmysql` itself does not have `GetState`: it cannot take this place as it is. `exports.zex_sql:Run` is only for the file `lib/MySQL.lua`.

Without any, ZEX starts, says it in the console and keeps nothing.
