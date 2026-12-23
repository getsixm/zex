-- The jobs: a register, the job of each player, and the pay. No job is ready: other resources add
-- their own, without changing anything here.
--
--   ZEX.RegisterJob('agency', { label = 'Agency', grades = {
--     [0] = { label = 'Trainee', salary = 20 },
--     [1] = { label = 'Agent', salary = 50 },
--   } })
--
-- boss = true on a grade: it hires, promotes and fires (modules/jobs/boss.lua). None: the highest grade.
-- The first time, the job is written in zex_jobs and zex_job_grades. Then the database wins: change a
-- label or a salary there, then /zexreload. The job stays if the resource stops.
local Players, Database, S, T = ZEX.Players, ZEX.Database, ZEX.Saving, ZEX.Text
local M, Fields = Players.Methods, Players.Fields

local NONE = 'unemployed'
local jobs = {}        -- name → { name, label, grades = { [0] = { name, label, salary } } }
local requests = {}    -- given by a resource: written in the database at the next reading
local count = 0        -- of requests: one that comes during a reading makes another one
ZEX.Jobs = {}

local function whole(n) n = type(n) == 'number' and math.tointeger(n) return n and n >= 0 and n <= 1000000000 and n or nil end

-- "unemployed" has an empty label in the database: it is read in the language of the server.
local function labelOf(label, name) return label ~= '' and label or name == NONE and T('unemployed') or name end

function ZEX.Jobs.Exists(name, grade)
  local j = jobs[name]
  return j ~= nil and (grade == nil or j.grades[grade] ~= nil)
end

-- A job and its grade, always valid. A job deleted from the database: unemployed, but the record keeps
-- the old name, in case it comes back.
local function read(job)
  local j = jobs[job.name]
  if not j then return jobs[NONE], jobs[NONE].grades[0], 0 end
  local g = j.grades[job.grade]
  if g then return j, g, job.grade end
  local lowest
  for n in pairs(j.grades) do if not lowest or n < lowest then lowest = n end end
  return j, j.grades[lowest], lowest
end

-- { name, label, grade, gradeName, gradeLabel, salary, duty }, from what a record keeps: { name, grade, duty }.
function ZEX.Jobs.Describe(job)
  local j, g, n = read(job)
  return { name = j.name, label = labelOf(j.label, j.name), grade = n, gradeName = g.name, gradeLabel = labelOf(g.label, j.name == NONE and NONE or g.name),
    salary = g.salary, duty = job.duty, isBoss = j.name ~= NONE and g.boss == true }
end
function Fields.job(s) return ZEX.Jobs.Describe(s.record.job) end
function M.getJob(s) return Fields.job(s) end

-- player.hasJob('agency', 1): this job, at this grade or above.
function M.hasJob(s, name, grade)
  local j = Fields.job(s)
  return j.name == name and j.grade >= (grade or 0)
end

local function change(s, new)
  local old = Fields.job(s)
  for k, v in pairs(new) do s.record.job[k] = v end
  S.Change(s.record)
  local j = Fields.job(s)
  TriggerClientEvent('zex:job', s.src, j)
  TriggerEvent('zex:jobChanged', s.src, j, old)
  if ZEX.SendCommands then ZEX.SendCommands(s.src) end
  return true
end

if not ZEX.Module('jobs') then
  jobs[NONE] = { name = NONE, label = '', grades = { [0] = { name = NONE, label = '', salary = 0 } } }
  local said
  local function off()
    if not said then said = true; print('^3a resource uses the jobs, but Config.Modules.jobs is off (config.lua)^7') end
    return false, 'disabled'
  end
  M.setJob, M.setDuty, ZEX.Jobs.Give = off, off, off
  ZEX.Publish('RegisterJob', off)
  ZEX.Publish('SetJobByIdentifier', off)
  ZEX.Publish('GetOnDuty', function() return 0, {} end)
  ZEX.Publish('GetJobs', function() return {} end)
  function ZEX.Jobs.Reload() return true end
  return
end

local function wrong(name, grade)
  if not jobs[name] then return 'job' end
  if not grade or not jobs[name].grades[grade] then return 'grade' end
end

-- player.setJob('agency', 1). Returns true, or false and why: 'left', 'job', 'grade'.
function M.setJob(s, name, grade)
  grade = grade == nil and 0 or whole(grade)
  if not M.isOnline(s) then return false, 'left' end
  local why = wrong(name, grade)
  if why then return false, why end
  return change(s, { name = name, grade = grade, duty = true })
end

-- Gives a job to an account, here or not. by: the name kept in the history.
-- Returns true, or false and why: 'job', 'grade', 'account', 'database'. In a thread.
function ZEX.Jobs.Give(identifier, name, grade, by)
  grade = grade == nil and 0 or whole(grade)
  local why = wrong(name, grade)
  if why then return false, why end
  local before, target
  -- Their record is in memory: here, joining, or gone but not written yet. The memory wins over the database.
  local function inMemory()
    local r = Players.Record(identifier)
    if not r then return false end
    before = before or ZEX.Copy(r.job)
    if r.session and r.session.record then
      target = r.session.name
      M.setJob(r.session, name, grade)
    else
      r.job = { name = name, grade = grade, duty = true }
      S.Change(r)
    end
    return true
  end
  if not inMemory() then
    local user = Database.Read('SELECT name, last_character FROM zex_users WHERE identifier = ?', { identifier })
    if not user then return false, 'database' end
    local l = user[1] and Database.Read('SELECT id, job, job_grade FROM zex_characters WHERE identifier = ? ORDER BY id = ? DESC, id LIMIT 1',
      { identifier, user[1].last_character })
    if user[1] and not l then return false, 'database' end
    if not l or not l[1] then return false, 'account' end
    if not Database.Read('UPDATE zex_characters SET job = ?, job_grade = ?, on_duty = 1, rev = rev + 1 WHERE id = ?', { name, grade, l[1].id }) then return false, 'database' end
    before, target = { name = l[1].job, grade = l[1].job_grade }, user[1].name
    inMemory()   -- they joined meanwhile, maybe with the old job
  end
  ZEX.History.Note({ action = 'job', author = by, target = identifier, targetName = target,
    before = ('%s %d'):format(before.name, before.grade), after = ('%s %d'):format(name, grade) })
  return true
end
-- The job of an account, here or away: ZEX.SetJobByIdentifier('license:…', 'police', 1). In a thread.
ZEX.Publish('SetJobByIdentifier', function(identifier, name, grade)
  if type(identifier) ~= 'string' then return false, 'account' end
  return ZEX.Jobs.Give(identifier, name, grade, GetInvokingResource() or 'script')
end)

-- ZEX.GetOnDuty('police', 1): how many players are on duty in this job, from this grade; then their numbers.
ZEX.Publish('GetOnDuty', function(name, grade)
  local l = {}
  for _, s in ipairs(Players.Sessions()) do
    if M.hasJob(s, name, grade) and Fields.job(s).duty then l[#l + 1] = s.src end
  end
  table.sort(l)
  return #l, l
end)

function M.setDuty(s, yes)
  if not M.isOnline(s) then return false, 'left' end
  return change(s, { duty = yes == true })
end

-- The register --------------------------------------------------------------------------------------

local function inMemory(d)
  local j = jobs[d.name] or { name = d.name, label = d.label, grades = {} }
  jobs[d.name] = j
  for n, g in pairs(d.grades) do j.grades[n] = j.grades[n] or ZEX.Copy(g) end
end

-- Writes what is missing, then reads everything again: the database wins.
local function inDatabase(list)
  local l = {}
  for _, d in ipairs(list) do
    l[#l + 1] = { 'INSERT IGNORE INTO zex_jobs (name, label) VALUES (?, ?)', { d.name, d.label } }
    for n, g in pairs(d.grades) do
      l[#l + 1] = { 'INSERT IGNORE INTO zex_job_grades (job_name, grade, name, label, salary, boss) VALUES (?, ?, ?, ?, ?, ?)', { d.name, n, g.name, g.label, g.salary, g.boss and 1 or 0 } }
    end
  end
  return #l == 0 or Database.Transaction(l)
end

function ZEX.Jobs.Reload()
  local at = count
  if not inDatabase(ZEX.List(requests)) then return false end
  local names = Database.Read('SELECT name, label FROM zex_jobs')
  local grades = names and Database.Read('SELECT job_name, grade, name, label, salary, boss FROM zex_job_grades')
  if not grades then return false end
  if at ~= count then return ZEX.Jobs.Reload() end
  local new = {}
  for _, l in ipairs(names) do new[l.name] = { name = l.name, label = l.label, grades = {} } end
  for _, g in ipairs(grades) do
    if new[g.job_name] then new[g.job_name].grades[g.grade] = { name = g.name, label = g.label, salary = whole(g.salary) or 0, boss = g.boss == 1 } end
  end
  -- No grade written as boss: the highest one is.
  for _, j in pairs(new) do
    local top, any
    for n, g in pairs(j.grades) do top = (not top or n > top) and n or top; any = any or g.boss end
    if top and not any then j.grades[top].boss = true end
  end
  for name, j in pairs(new) do
    if next(j.grades) == nil then
      print(('^3zex_jobs: the job "%s" has no grade in zex_job_grades. Ignored.^7'):format(name))
      new[name] = nil
    end
  end
  local before = {}
  for _, s in ipairs(Players.Sessions()) do before[s] = json.encode(Fields.job(s)) end
  jobs = new
  for _, s in ipairs(Players.Sessions()) do
    if before[s] and before[s] ~= json.encode(Fields.job(s)) then change(s, {}) end
  end
  return true
end

-- Returns true, or false and what is wrong.
ZEX.Publish('RegisterJob', function(name, d)
  local who = GetInvokingResource() or GetCurrentResourceName()
  local function no(why)
    print(('^1%s: the job "%s" is refused, %s^7'):format(who, tostring(name), why))
    return false, why
  end
  if type(name) ~= 'string' or ZEX.CleanName(name, 32) ~= name then return no('its name must only have small letters, digits and _') end
  if type(d) ~= 'table' or type(d.grades) ~= 'table' or next(d.grades) == nil then return no('it needs at least one grade: grades = { [0] = { label = …, salary = … } }') end
  local j = { name = name, label = ZEX.CleanText(d.label or name, 64), grades = {} }
  for n, g in pairs(d.grades) do
    if not whole(n) then return no(('"%s" is not the number of a grade'):format(tostring(n))) end
    if type(g) ~= 'table' or (g.salary ~= nil and not whole(g.salary)) then return no(('grade %d is not written well'):format(n)) end
    j.grades[n] = { name = ZEX.CleanName(g.name or g.label or 'grade_' .. n, 32) or 'grade_' .. n, label = ZEX.CleanText(g.label or g.name or 'Grade ' .. n, 64), salary = g.salary or 0, boss = g.boss == true }
  end
  requests[name], count = j, count + 1
  inMemory(j)
  ZEX.Soon('jobs', ZEX.Jobs.Reload)
  return true
end)

-- { agency = { name, label, grades = { [0] = { name, label, salary } } } }
ZEX.Publish('GetJobs', function()
  local l = ZEX.Copy(jobs)
  for name, j in pairs(l) do
    j.label = labelOf(j.label, name)
    for _, g in pairs(j.grades) do g.label = labelOf(g.label, name == NONE and NONE or g.name) end
  end
  return l
end)

ZEX.RegisterJob(NONE, { label = '', grades = { [0] = { name = NONE, label = '', salary = 0 } } })

-- The pay -------------------------------------------------------------------------------------------
--
-- Every PayEvery minutes spent on duty on the server. Before paying, ZEX sends
-- "zex:salary" (id, job, amount): a resource that pays itself cancels it with CancelEvent().
-- Config.PayFromSociety: the pay comes out of the account of the job (modules/society).
if Config.PayEvery == 0 or not ZEX.Module('money') then return end
local minutes = {}   -- session → minutes on duty
CreateThread(function()
  while true do
    Wait(60000)
    local now = {}
    for _, s in ipairs(Players.Sessions()) do
      now[s] = (minutes[s] or 0) + (s.record.job.duty and 1 or 0)
      if now[s] >= Config.PayEvery then
        now[s] = 0
        local j = Fields.job(s)
        if j.salary > 0 and not TriggerEvent('zex:salary', s.src, j, j.salary) then
          local paid, why
          if Config.PayFromSociety and j.name ~= NONE then paid, why = M.receiveFromSociety(s, j.name, Config.PayAccount, j.salary, 'pay ' .. j.name)
          else paid = M.addAccountMoney(s, Config.PayAccount, j.salary, 'pay ' .. j.name) end
          if paid then ZEX.Notify(s.src, T('pay'), 'money', nil, ZEX.AccountLabel(Config.PayAccount), '+' .. ZEX.FormatMoney(j.salary))
          elseif why == 'money' then ZEX.Notify(s.src, T('pay_no_society'), 'error') end
        end
      end
    end
    minutes = now
  end
end)
