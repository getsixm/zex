-- Several characters per account, up to Config.MaxCharacters. ZEX keeps them; a resource shows the choice.
-- Call the functions in a thread (they wait for the database).
--
--   ZEX.GetCharacters(id)                { { id, firstname, lastname, dateofbirth, sex, job, current } }
--   ZEX.CreateCharacter(id)              true, characterId: an empty character (the player stays on theirs)
--   ZEX.SwitchCharacter(id, characterId) true: the player becomes this character, where it was left
--   ZEX.DeleteCharacter(id, characterId) true: the character, its money, its items and its vehicles are deleted
-- A refusal is false and why: 'left', 'maximum', 'character' (not of this account), 'current', 'dead',
-- 'cuffed', 'busy' (another change is going on), 'database'. Refused: nothing has changed.
--   zex:characterLeaving (id, characterId)   zex:characterSwitched (id, characterId, oldCharacterId)
local Players, Database = ZEX.Players, ZEX.Database
local busy = {}   -- identifier → true: one change at a time for each account

local function session(id) return Players.Session(id) end
-- f(session, …), never twice at the same time for one account.
local function alone(f)
  return function(id, ...)
    local s = session(id)
    if not s then return false, 'left' end
    local key = s.identifier
    if busy[key] then return false, 'busy' end
    busy[key] = true
    local l = table.pack(pcall(f, s, ...))
    busy[key] = nil
    if not l[1] then
      print(('^1characters: %s^7'):format(tostring(l[2])))
      return false, 'database'
    end
    return table.unpack(l, 2, l.n)
  end
end

-- The number of a character of this account, or nil and why.
local function owned(s, number)
  number = math.tointeger(tonumber(number))
  if not number then return nil, 'character' end
  local l = Database.Read('SELECT id FROM zex_characters WHERE id = ? AND identifier = ?', { number, s.identifier })
  if not l then return nil, 'database' end
  if not l[1] then return nil, 'character' end
  return number
end

ZEX.Publish('GetCharacters', function(id)
  local s = session(id)
  if not s then return {} end
  local l = Database.Read('SELECT id, firstname, lastname, dateofbirth, sex, job, job_grade FROM zex_characters WHERE identifier = ? ORDER BY id', { s.identifier }) or {}
  for i, c in ipairs(l) do
    local current = c.id == s.record.id
    local who = current and s.record.identity or c
    local job = ZEX.Jobs.Describe(current and s.record.job or { name = c.job or 'unemployed', grade = c.job_grade or 0 })
    local made = (who.dateofbirth or '') ~= ''   -- before: the first name is only the name of the account
    l[i] = { id = c.id, firstname = made and who.firstname or '', lastname = made and who.lastname or '', dateofbirth = who.dateofbirth or '',
      sex = who.sex or 'm', job = job.label, current = current }
  end
  return l
end)

ZEX.Publish('CreateCharacter', alone(function(s)
  local n = Database.Read('SELECT COUNT(*) AS n FROM zex_characters WHERE identifier = ?', { s.identifier })
  if not n then return false, 'database' end
  if n[1].n >= Config.MaxCharacters then return false, 'maximum' end
  local number = Database.Insert("INSERT INTO zex_characters (identifier, firstname, lastname, dateofbirth, created_at) VALUES (?, ?, '', '', ?)",
    { s.identifier, s.name, os.time() })
  if not number then return false, 'database' end
  return true, number
end))

ZEX.Publish('SwitchCharacter', alone(function(s, number)
  local function refused()
    if not s.object.isOnline() then return 'left' end
    if ZEX.IsDead(s.src) then return 'dead' end
    if ZEX.IsCuffed(s.src) then return 'cuffed' end
  end
  if refused() then return false, refused() end
  local wanted, why = owned(s, number)
  if not wanted then return false, why end
  local old = s.record.id
  if wanted == old then return false, 'current' end
  if refused() then return false, refused() end
  local ok, problem = Players.Switch(s, wanted)
  if not ok then return false, problem end
  -- The way of walking a script gave belongs to the character who left. An older ZexM has none.
  if SixM.SetPlayerWalkStyle then SixM.SetPlayerWalkStyle(s.src, nil) end
  TriggerEvent('zex:characterSwitched', s.src, wanted, old)
  return true
end))

ZEX.Publish('DeleteCharacter', alone(function(s, number)
  local gone, why = owned(s, number)
  if not gone then return false, why end
  if gone == s.record.id then return false, 'current' end
  local owner = 'char:' .. gone
  local slots = Database.Read('SELECT data FROM zex_inventory WHERE owner = ? AND count > 0', { owner })
  if not slots then return false, 'database' end
  local l = {
    { 'DELETE FROM zex_money WHERE character_id = ?', { gone } },
    { 'DELETE FROM zex_inventory WHERE owner = ?', { owner } },
    { 'DELETE FROM zex_vehicles WHERE character_id = ?', { gone } },
    { 'DELETE FROM zex_bills WHERE character_id = ? AND paid_at IS NULL', { gone } },
  }
  for _, c in ipairs(slots) do   -- what is in the bags they carry
    local data = ZEX.ReadJson(c.data)
    if type(data) == 'table' and data.bag then l[#l + 1] = { 'DELETE FROM zex_inventory WHERE owner = ?', { 'bag:' .. tostring(data.bag) } } end
  end
  l[#l + 1] = { 'DELETE FROM zex_characters WHERE id = ? AND identifier = ?', { gone, s.identifier } }
  if not Database.Transaction(l) then return false, 'database' end
  return true
end))
