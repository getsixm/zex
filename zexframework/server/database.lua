-- The database: its tables and its state. Without a database, ZEX still starts.
local Database = { ready = false }
ZEX.Database = Database

-- The changes of the tables, in order: a query, or { query, values }. A delivered line is never
-- changed: we only add lines. Every table of every ZEX script has the same charset and collation: without
-- them, MariaDB refuses to compare two tables.
local STEPS = {
  [[CREATE TABLE IF NOT EXISTS zex_users (
    identifier VARCHAR(64) NOT NULL PRIMARY KEY,
    user_group VARCHAR(32) NOT NULL DEFAULT 'user',
    last_character INT NOT NULL DEFAULT 0,
    name VARCHAR(64) NULL,
    last_seen INT NOT NULL DEFAULT 0
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[CREATE TABLE IF NOT EXISTS zex_characters (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    identifier VARCHAR(64) NOT NULL,
    firstname VARCHAR(32) NOT NULL,
    lastname VARCHAR(32) NOT NULL,
    dateofbirth VARCHAR(10) NOT NULL,
    sex VARCHAR(1) NOT NULL DEFAULT 'm',
    accounts LONGTEXT NULL,
    job VARCHAR(32) NOT NULL DEFAULT 'unemployed',
    job_grade INT NOT NULL DEFAULT 0,
    on_duty INT NOT NULL DEFAULT 1,
    position LONGTEXT NULL,
    metadata LONGTEXT NULL,
    created_at INT NOT NULL DEFAULT 0,
    last_seen INT NOT NULL DEFAULT 0,
    KEY identifier (identifier)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[CREATE TABLE IF NOT EXISTS zex_admin_log (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    created_at INT NOT NULL DEFAULT 0,
    action VARCHAR(32) NOT NULL,
    actor VARCHAR(64) NOT NULL,
    actor_name VARCHAR(64) NULL,
    target VARCHAR(64) NOT NULL,
    target_name VARCHAR(64) NULL,
    old_value VARCHAR(32) NULL,
    new_value VARCHAR(32) NULL,
    KEY target (target)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  'ALTER TABLE zex_characters ADD COLUMN IF NOT EXISTS rev BIGINT NOT NULL DEFAULT 0',
  [[CREATE TABLE IF NOT EXISTS zex_money (
    character_id INT NOT NULL,
    account VARCHAR(32) NOT NULL,
    amount BIGINT NOT NULL DEFAULT 0,
    rev BIGINT NOT NULL DEFAULT 0,
    PRIMARY KEY (character_id, account)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[CREATE TABLE IF NOT EXISTS zex_money_log (
    character_id INT NOT NULL,
    rev BIGINT NOT NULL,
    created_at INT NOT NULL,
    account VARCHAR(32) NOT NULL,
    delta BIGINT NOT NULL,
    amount BIGINT NOT NULL,
    reason VARCHAR(128) NULL,
    PRIMARY KEY (character_id, rev)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- The staff ranks: a name, nothing else. Those of an older version are kept.
  [[CREATE TABLE IF NOT EXISTS zex_ranks (
    name VARCHAR(32) NOT NULL PRIMARY KEY
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[INSERT IGNORE INTO zex_ranks (name) SELECT DISTINCT user_group FROM zex_users
    WHERE user_group NOT IN ('user', 'admin', 'superadmin', 'owner')]],
  'ALTER TABLE zex_admin_log ADD COLUMN IF NOT EXISTS details VARCHAR(255) NULL',
  'ALTER TABLE zex_admin_log ADD COLUMN IF NOT EXISTS accepted INT NOT NULL DEFAULT 1',
  -- The jobs.
  [[CREATE TABLE IF NOT EXISTS zex_jobs (
    name VARCHAR(32) NOT NULL PRIMARY KEY,
    label VARCHAR(64) NOT NULL,
    whitelisted INT NOT NULL DEFAULT 0
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[CREATE TABLE IF NOT EXISTS zex_job_grades (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    job_name VARCHAR(32) NOT NULL,
    grade INT NOT NULL DEFAULT 0,
    name VARCHAR(32) NOT NULL,
    label VARCHAR(64) NOT NULL,
    salary INT NOT NULL DEFAULT 0,
    UNIQUE KEY job_grade (job_name, grade)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- The items: what they are (weight in grams, 0: no limit), then one line per slot.
  [[CREATE TABLE IF NOT EXISTS zex_items (
    name VARCHAR(32) NOT NULL PRIMARY KEY,
    label VARCHAR(64) NOT NULL,
    weight INT NOT NULL DEFAULT 0,
    max_count INT NOT NULL DEFAULT 0,
    stack INT NOT NULL DEFAULT 0,
    model VARCHAR(64) NULL,
    bag_slots INT NOT NULL DEFAULT 0,
    bag_weight INT NOT NULL DEFAULT 0
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[CREATE TABLE IF NOT EXISTS zex_inventory (
    owner VARCHAR(64) NOT NULL,
    slot INT NOT NULL,
    item VARCHAR(32) NOT NULL DEFAULT '',
    count INT NOT NULL DEFAULT 0,
    data LONGTEXT NULL,
    rev BIGINT NOT NULL DEFAULT 0,
    PRIMARY KEY (owner, slot)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- The look of the character, kept for the resource that draws it.
  'ALTER TABLE zex_characters ADD COLUMN IF NOT EXISTS skin LONGTEXT NULL',
  -- Version 0.3.0. A dead player stays dead after leaving.
  'ALTER TABLE zex_characters ADD COLUMN IF NOT EXISTS death LONGTEXT NULL',
  -- Version 0.3.0: the words ZEX wrote itself in French, before it was all in English.
  { 'UPDATE zex_characters SET metadata = REPLACE(REPLACE(metadata, ?, ?), ?, ?) WHERE metadata IS NOT NULL',
    { '"zex_poids":', '"zex_weight":', '"exemple_recu":', '"example_received":' } },
  -- An empty label: the text of the chosen language.
  "UPDATE zex_jobs SET label = '' WHERE name = 'unemployed' AND label = 'Sans emploi'",
  "UPDATE zex_job_grades SET name = 'unemployed', label = '' WHERE job_name = 'unemployed' AND label = 'Sans emploi'",
  [[UPDATE zex_admin_log SET action = CASE action WHEN 'rang' THEN 'rank' WHEN 'rang créé' THEN 'rank created'
    WHEN 'rang effacé' THEN 'rank deleted' WHEN 'accès' THEN 'access' WHEN 'annoncer' THEN 'announce' WHEN 'personnage' THEN 'character' ELSE action END,
    details = CASE details WHEN 'trop de commandes' THEN 'too many commands' ELSE details END]],
  "UPDATE zex_money_log SET reason = REPLACE(REPLACE(reason, 'paie ', 'pay '), 'zex_exemple', 'zex_example') WHERE reason LIKE 'paie %' OR reason = 'zex_exemple'",
  -- The money is also an item: a slot can hold as much as an account.
  'ALTER TABLE zex_inventory MODIFY count BIGINT NOT NULL DEFAULT 0',
  -- The bans. ends_at = 0: for good. lifted_at = 0: not lifted. No line is ever erased.
  [[CREATE TABLE IF NOT EXISTS zex_bans (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    license VARCHAR(64) NOT NULL,
    name VARCHAR(64) NOT NULL DEFAULT '',
    reason VARCHAR(255) NOT NULL DEFAULT '',
    author VARCHAR(64) NOT NULL DEFAULT '',
    created_at BIGINT NOT NULL DEFAULT 0,
    ends_at BIGINT NOT NULL DEFAULT 0,
    lifted_by VARCHAR(64) NULL,
    lifted_at BIGINT NOT NULL DEFAULT 0,
    KEY license (license)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- Version 0.8.0: hunger and thirst.
  'ALTER TABLE zex_characters ADD COLUMN IF NOT EXISTS status LONGTEXT NULL',
  -- The account of each job, and its moves.
  [[CREATE TABLE IF NOT EXISTS zex_society (
    job VARCHAR(32) NOT NULL PRIMARY KEY,
    amount BIGINT NOT NULL DEFAULT 0,
    rev BIGINT NOT NULL DEFAULT 0
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  [[CREATE TABLE IF NOT EXISTS zex_society_log (
    job VARCHAR(32) NOT NULL,
    rev BIGINT NOT NULL,
    created_at INT NOT NULL,
    delta BIGINT NOT NULL,
    amount BIGINT NOT NULL,
    reason VARCHAR(128) NULL,
    PRIMARY KEY (job, rev)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- The grades that run the job.
  'ALTER TABLE zex_job_grades ADD COLUMN IF NOT EXISTS boss INT NOT NULL DEFAULT 0',
  -- The vehicles of the characters.
  [[CREATE TABLE IF NOT EXISTS zex_vehicles (
    plate VARCHAR(8) NOT NULL PRIMARY KEY,
    character_id INT NOT NULL,
    model VARCHAR(64) NOT NULL,
    props LONGTEXT NULL,
    stored INT NOT NULL DEFAULT 1,
    created_at INT NOT NULL DEFAULT 0,
    KEY character_id (character_id)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- The licenses of the characters: { driver = since }.
  'ALTER TABLE zex_characters ADD COLUMN IF NOT EXISTS licenses LONGTEXT NULL',
  -- Bills: who pays, who asked, paid or not.
  [[CREATE TABLE IF NOT EXISTS zex_bills (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
    character_id INT NOT NULL,
    from_character_id INT NOT NULL DEFAULT 0,
    from_name VARCHAR(64) NOT NULL DEFAULT '',
    society VARCHAR(32) NOT NULL DEFAULT '',
    amount BIGINT NOT NULL,
    label VARCHAR(128) NOT NULL,
    created_at INT NOT NULL,
    paid_at INT NULL,
    paid_out INT NOT NULL DEFAULT 0,
    KEY character_id (character_id)
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
  -- At each arrival, ZEX looks for the paid bills of a character.
  'ALTER TABLE zex_bills ADD INDEX IF NOT EXISTS from_character (from_character_id, paid_out)',
  -- The key of the vehicle in the world: its trunk, its glovebox and its keys are found again with it.
  "ALTER TABLE zex_vehicles ADD COLUMN IF NOT EXISTS vehicle_key VARCHAR(32) NOT NULL DEFAULT ''",
  -- When each trunk and each glovebox was last used.
  [[CREATE TABLE IF NOT EXISTS zex_vehicle_storage (
    owner VARCHAR(64) NOT NULL PRIMARY KEY,
    used_at INT NOT NULL DEFAULT 0
  ) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]],
}

-- Like MySQL.*.await, but returns nil instead of raising an error: a lost database must not stop any
-- part of ZEX. An empty list is never nil.
function Database.Read(query, values)
  local ok, r = pcall(MySQL.query.await, query, values)
  return ok and type(r) == 'table' and r or nil
end
function Database.Insert(query, values)
  local ok, id = pcall(MySQL.insert.await, query, values)
  return ok and id or nil
end
-- The number of rows changed, or nil.
function Database.Update(query, values)
  local ok, n = pcall(MySQL.update.await, query, values)
  return ok and type(n) == 'number' and n or nil
end
function Database.Transaction(list)
  local ok, r = pcall(MySQL.transaction.await, list)
  return ok and r == true
end

-- Runs f without ever pausing: when a resource stops, ZexM ends its threads just after.
-- A function called by string.gsub cannot pause; zex_sql then waits on the spot.
function Database.InPlace(f)
  local ok, err
  string.gsub('x', 'x', function() ok, err = pcall(f) end)
  if not ok then print(('^1%s^7'):format(tostring(err))) end
end

-- Runs f once in a moment, even if ten resources ask for it in a row. Before the database answers:
-- nothing, the start does it.
local planned = {}
function ZEX.Soon(name, f)
  if planned[name] or not Database.ready then return end
  planned[name] = true
  SetTimeout(50, function()
    planned[name] = nil
    f()
  end)
end

local TABLES = { 'zex_version' }
for _, step in ipairs(STEPS) do
  TABLES[#TABLES + 1] = type(step) == 'string' and step:match('^CREATE TABLE IF NOT EXISTS ([%w_]+)') or nil
end

local function install()
  if not Database.Read([[CREATE TABLE IF NOT EXISTS zex_version (
      part VARCHAR(32) NOT NULL PRIMARY KEY, version INT NOT NULL) DEFAULT CHARSET = utf8mb4 COLLATE = utf8mb4_unicode_ci]]) then return false end
  local rows = Database.Read('SELECT version FROM zex_version WHERE part = ?', { 'zex' })
  if not rows then return false end
  local done = rows[1] and rows[1].version or 0
  if done > #STEPS then
    print(('^3the database comes from a newer version of ZEX (%d, here %d): nothing is removed from it^7'):format(done, #STEPS))
  end
  for n = done + 1, #STEPS do
    local step = type(STEPS[n]) == 'table' and STEPS[n] or { STEPS[n] }
    if not Database.Read(step[1], step[2]) then return false end
    if not Database.Read('REPLACE INTO zex_version (part, version) VALUES (?, ?)', { 'zex', n }) then return false end
  end
  if done > 0 and done < #STEPS then print(('^2the tables are up to date (%d → %d), nothing was lost^7'):format(done, #STEPS)) end
  MySQL.align(TABLES)   -- those of an older version, or of a database with another collation
  return true
end

local STILL = 'Still working: joining, start point, death, notifications, commands of the owners of config.lua. '
  .. 'Not working: money, ranks, jobs, items, last position.'

-- Tries until the database answers, then calls `ready` once.
function Database.Start(ready)
  CreateThread(function()
    local said
    while true do
      local state, why = Database.Ask()
      if state == 'ok' then
        if install() then
          print(said and '^2the database answers: the data of the players is loaded^7' or 'database ready')
          Database.silent = false
          ready()
          return Database.SetDown(nil)
        end
        state, why = 'tables', 'the tables of ZEX could not be created (error just above)'
      end
      if said ~= state then
        said = state
        Database.silent = true
        Database.SetDown(state)
        ZEX.Players.PlaceAll()
        print((state == 'no_database' and '^1ZEX runs without a database: %s.^7' or '^1THE DATABASE DOES NOT ANSWER: %s.^7'):format(why))
        if Database.IsNeededToJoin() or not Config.JoinWithoutDatabase then
          print('^1Nobody can join until it answers: the bans could not be read. Nothing is lost.^7')
        else
          print('^3' .. STILL .. '^7')
        end
        if state == 'no_database' then
          print('^3To connect it: set mysql_connection_string "mysql://user:password@127.0.0.1:3306/database" in server.cfg, before the ensure lines.^7')
        elseif state == 'unreachable' and (GetConvar('mysql_connection_string', '') .. '/'):find('@127%.0%.0%.1[:/]') then
          print('^3The database is on this machine and is not started. Start MySQL or MariaDB: ZEX connects by itself, no restart needed.^7')
          print('^3Server made by the ZexM launcher: stop it there, then start it again. The launcher starts both.^7')
        end
      end
      Wait(3000)
    end
  end)
end
