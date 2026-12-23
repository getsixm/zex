-- The resources that show things for ZEX: the notifications, the prompts… Their names: Config.Resources
-- (config.lua). ZEX only passes on what the scripts ask; README.md ("The resources around ZEX") says what each one gives.
local settings

-- The name of the resource of a part ('Notify', 'Interact'…), if it is there. Else nil.
function ZEX.Provider(part)
  local name = settings and settings.resources[part] or ''
  return name ~= '' and GetResourceState(name) == 'started' and name or nil
end

-- Nobody does this part: said in the console of the player (F8), once per resource that asks.
local WORDS = { Notify = 'a notification', Interact = 'a key to show', Target = 'a choice to aim at' }
local KINDS = { Notify = 'notification', Interact = 'interact', Target = 'target' }
local asked = {}
function ZEX.Missing(part, who)
  who = who or GetInvokingResource() or GetCurrentResourceName()
  if asked[part .. who] then return end
  asked[part .. who] = true
  print(('[%s] asked for %s, but no %s script is running.'):format(who, WORDS[part], KINDS[part]))
end

-- Calls a function of this resource. Returns false without it, or if it has a problem: each one is said once.
local told = {}
function ZEX.Provide(part, f, ...)
  local name = ZEX.Provider(part)
  if not name then return false end
  local args, theirs = table.pack(...), exports[name]
  local ok, r = pcall(function() return theirs[f](theirs, table.unpack(args, 1, args.n)) end)
  if ok then return r end
  local problem = ('^1%s (Config.Resources.%s), %s: %s^7'):format(name, part, f, tostring(r))
  if not told[problem] then
    told[problem] = true
    print(problem)
  end
  return false
end

-- False until the server has given its settings: nobody can show anything yet.
function ZEX.HasSettings() return settings ~= nil end

-- The colour, the language and the settings of this server: the event "<resource>:style", at the start and each time
-- the resource says "<resource>:ready".
local function style(name) TriggerEvent(name .. ':style', ZEX.Copy(settings.style)) end
RegisterNetEvent('zex:settings', function(s)
  local before = settings
  settings = { resources = s.resources or {}, style = { accent = s.accent, lang = s.language, position = s.notify.Position, max = s.notify.Max } }
  for _, name in pairs(settings.resources) do
    if name ~= '' then
      if not before then AddEventHandler(name .. ':ready', function() style(name) end) end
      style(name)
    end
  end
end)
