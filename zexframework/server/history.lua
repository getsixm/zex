-- The history of the staff (table zex_admin_log): who, what, on whom, when, accepted or refused.
local Database = ZEX.Database
local H = {}
ZEX.History = H
local waiting, writing = {}, false

local function short(v, n) return v and ZEX.CleanText(v, n) or nil end

-- The query of one line: to write it in the same transaction as the change.
-- e: { action, src or author, target, targetName, before, after, details, refused }
function H.Query(e)
  local author, name = e.author or 'console', nil
  if e.src and e.src ~= 0 then
    author, name = ZEX.Players.Identifier(e.src) or ('player ' .. e.src), GetPlayerName(e.src)
  end
  return { [[INSERT INTO zex_admin_log (created_at, action, actor, actor_name, target, target_name, old_value, new_value, details, accepted)
    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)]],
    { os.time(), short(e.action, 32), short(author, 64), short(name, 64) or '', short(e.target, 64) or '', short(e.targetName, 64) or '',
      short(e.before, 32) or '', short(e.after, 32) or '', short(e.details, 255) or '', e.refused and 0 or 1 } }
end

local function write()
  if writing or #waiting == 0 or not Database.ready then return end
  writing = true
  local l = waiting
  waiting = {}
  if not Database.Transaction(l) then
    for i = 1, math.min(#l, 1000) do table.insert(waiting, i, l[i]) end   -- the database is cut: later
  end
  writing = false
end

function H.Note(e)
  if not Config.StaffHistory then return end
  if #waiting < 2000 then waiting[#waiting + 1] = H.Query(e) end
end

CreateThread(function()
  while true do Wait(2000) write() end
end)
table.insert(ZEX.Saving.BeforeStop, write)

-- 0 days: everything is kept.
function H.Clean()
  if Config.StaffHistoryDays > 0 then
    Database.Read('DELETE FROM zex_admin_log WHERE created_at < ?', { os.time() - math.floor(Config.StaffHistoryDays * 86400) })
  end
end
