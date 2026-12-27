-- The photo of the ZexM account of a player.
--   local photo, animated = ZEX.GetAvatar(source)                      in a thread: it waits for the answer
--   ZEX.GetAvatar(source, function(photo, animated) … end)             does not wait
-- Two addresses for a page, or nil: no photo, a hidden profile, or no answer. `animated` is nil for a still photo.
--
-- Nothing is asked before a script calls it. The service takes 300 questions in 10 minutes from one address: one
-- question per account, kept 10 minutes, one at a time and 2.5 s apart. If it says to wait or does not answer,
-- everyone gets nil and ZEX leaves it alone.
local SERVICE = 'https://id.getzexm.com/v1/'
local KEPT, FAILED, APART, PATIENCE = 600000, 60000, 2500, 8000

local known = {}               -- account → { photo, animated, till }
local asked = {}               -- account → { ids = { [player] = true }, promise }: in the queue, or on its way
local queue, running = {}, false
local last, quiet = -APART, 0  -- the last question, and until when nothing is asked

-- The account of a player who is here, or nil. A name with anything else in it never leaves the server.
local function accountOf(id)
  id = math.tointeger(tonumber(id))
  local name = id and id > 0 and DoesPlayerExist(id) and GetPlayerName(id)
  if type(name) ~= 'string' or #name < 3 or #name > 20 or name:find('[^%w_.-]') then return nil end
  return name:lower(), id
end

-- Only an address of the service, with nothing a page could read as something else.
local function address(v)
  if type(v) ~= 'string' or #v > 200 or v:sub(1, #SERVICE) ~= SERVICE then return nil end
  local rest = v:sub(#SERVICE + 1)
  return rest:find('^[%w_/-]+%.?%w*$') and v or nil
end

local function finish(account, photo, animated, kept)
  local a = asked[account]
  asked[account] = nil
  if kept then known[account] = { photo = photo, animated = animated, till = GetGameTimer() + kept } end
  a.promise:resolve({ photo, animated })
end

local function stillHere(account)
  for id in pairs(asked[account].ids) do
    if accountOf(id) == account then return true end
  end
  return false
end

local function ask(account)
  last = GetGameTimer()
  local p = promise.new()
  local function answer(...) if p then local q = p; p = nil; q:resolve({ ... }) end end
  SetTimeout(PATIENCE, function() answer(0) end)      -- ZexM itself waits 30 s: too long for a page
  PerformHttpRequest(SERVICE .. 'profils/' .. account, answer, 'GET', '', { Accept = 'application/json' }, { followLocation = false })
  local r = Citizen.Await(p)
  local status, body, headers = r[1], r[2], r[3]
  if status == 200 then
    local ok, d = pcall(json.decode, body or '')
    if not ok or type(d) ~= 'table' then return finish(account, nil, nil, FAILED) end
    local photo = address(d.avatar)
    return finish(account, photo, photo and address(d.avatar_anime), KEPT)
  end
  if status == 404 then return finish(account, nil, nil, KEPT) end      -- hidden, or no such account
  if status ~= 429 and status >= 400 and status < 500 then return finish(account, nil, nil, FAILED) end
  local wait = status == 429 and tonumber(headers and headers['Retry-After']) or 0
  quiet = GetGameTimer() + math.max(FAILED, math.min(3600, wait) * 1000)
  finish(account, nil, nil, FAILED)
end

local function run()
  if running then return end
  running = true
  CreateThread(function()
    while queue[1] do
      local now = GetGameTimer()
      local wait = last + APART - now
      if now < quiet then
        for _, account in ipairs(queue) do finish(account) end
        queue = {}
      elseif wait > 0 then
        Wait(wait)
      else
        local account = table.remove(queue, 1)
        if stillHere(account) then ask(account) else finish(account) end
      end
    end
    running = false
  end)
end

-- What is known already: true, photo, animated.
local function ready(account)
  local now, k = GetGameTimer(), known[account]
  if k and now < k.till then return true, k.photo, k.animated end
  return now < quiet and not asked[account]
end

-- The question about this account, asked once whoever asks.
local function question(account, id)
  local a = asked[account]
  if not a then
    local now = GetGameTimer()
    for name, k in pairs(known) do if now >= k.till then known[name] = nil end end
    a = { ids = { [id] = true }, promise = promise.new() }
    asked[account] = a
    queue[#queue + 1] = account
    run()      -- a new thread starts at once: `a` is complete before
  end
  a.ids[id] = true
  return a
end

local function get(who)
  local account, id = accountOf(who)
  if not account then return nil end
  local done, photo, animated = ready(account)
  if not done then
    local r = Citizen.Await(question(account, id).promise)
    photo, animated = r[1], r[2]
  end
  if accountOf(id) ~= account then return nil end      -- they left, and the number may be someone else's
  return photo, animated
end

ZEX.Publish('GetAvatar', function(id, f)
  if f == nil then return get(id) end
  CreateThread(function() f(get(id)) end)
end)

-- From a game: the same answer, for a player who is here. 20 new questions a minute per player; what is known is free.
-- Third answer: true when it is still in the queue, the game asks again (client.lua).
ZEX.RegisterServerCallback('zex:avatar', function(src, who)
  local account, id = accountOf(who)
  if not account then return nil end
  local done, photo, animated = ready(account)
  if done then return photo, animated end
  if not asked[account] and not ZEX.Limit(src, 'avatar', 20, 60) then return nil end
  local a = question(account, id)
  local till = GetGameTimer() + 7000
  while asked[account] == a and GetGameTimer() < till do Wait(100) end
  if asked[account] == a then return nil, nil, true end
  done, photo, animated = ready(account)
  if not done or accountOf(id) ~= account then return nil end
  return photo, animated
end)
