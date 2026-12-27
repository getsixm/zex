-- /dv and /dvall in the game of each player. The vehicles can no longer be seen nor touched at once, all together; the game then
-- frees them little by little: many in the same instant can close it. One that stays in the end is shown again.
local LOCAL, REST = 5, 250            -- vehicles of this game only, removed before a short rest (ms)
local HIDDEN = 100                    -- ms without being seen before its removal
local LONG, AGAIN = 8000, 1500        -- ms: the server says nothing any more; time left to one asked a second time

local function idOf(v) return ZexM.GetVehicleNetworkId and ZexM.GetVehicleNetworkId(v) or 0 end   -- 0: only in this game
local function hide(v, yes)
  SetEntityVisible(v, not yes, false)
  SetEntityCollision(v, not yes, not yes)
  FreezeEntityPosition(v, yes)        -- without its collision it would fall
end
local function exists(v) return DoesEntityExist(v) and DoesEntityExist(v) ~= 0 end

-- Beside the vehicle, on foot; those of the same vehicle not all at the same place.
function ZEX.LeaveVehicleNow()
  local ped = PlayerPedId()
  local v = GetVehiclePedIsIn(ped, false)
  if not v or v == 0 then return end
  local p, a = GetEntityCoords(ped), math.rad(90 * ((GetPlayerServerId(PlayerId()) or 0) % 4))
  local x, y, z = p.x + 2.5 * math.cos(a), p.y + 2.5 * math.sin(a), p.z + 0.5
  local found, ground = GetGroundZFor_3dCoord(x, y, p.z + 2.0, false)
  if found and math.abs(ground - p.z) < 4.0 then z = ground + 1.0 end
  SetEntityCoords(ped, x, y, z, false, false, false, false)
  return v
end

local leaving = {}                    -- hidden by an earlier one: still in the game for a moment, already counted
function ZEX.IsLeaving(v)
  if leaving[v] and IsEntityVisible(v) then leaving[v] = nil end   -- its number serves again
  return leaving[v] == true
end

local answer = {}                     -- what the server has said: true, it is removed; false, it is not
function ZEX.VehicleAnswer(v, yes) answer[v] = yes end

-- /dv: one vehicle. ask: how its removal is asked. The second time is for this game alone, so never against the server:
-- shared (the others have it too), only once it has said yes.
function ZEX.RemoveNow(v, ask, shared)
  if ZEX.LeaveVehicleNow() then SetEntityVisible(v, false, false) Wait(100) end
  hide(v, true)
  leaving[v], answer[v] = true, nil
  for _ = 1, 2 do
    Wait(150)                         -- a few images without it, then it goes
    if not exists(v) then return true end
    ask(v)
    local stop = GetGameTimer() + AGAIN
    while exists(v) and answer[v] ~= false and GetGameTimer() < stop do Wait(50) end
    if shared and not answer[v] then break end
    ask = DeleteVehicle
  end
  if not exists(v) then return true end
  hide(v, false)
  leaving[v] = nil
  if answer[v] ~= false then          -- refused: the server has told them
    print('^3/dv: this vehicle is still there' .. (shared and not answer[v] and ', the server did not answer' or ', the game did not remove it') .. '^7')
  end
  answer[v] = nil
  return false
end

local jobs = {}                       -- turn → what the server asked
local function matches(job, v)
  if job.mine[v] then return true end
  local id = idOf(v)
  return id ~= 0 and job.ids[id] == true
end
local function empty(v)
  for seat = -1, 7 do
    local ped = GetPedInVehicleSeat(v, seat)
    if ped and ped ~= 0 then return false end
  end
  return true
end

local function run(turn, job)
  local touched, gone, rest = {}, 0, 0
  for _, v in ipairs(not job.far and GetGamePool('CVehicle') or {}) do   -- those that only this game has: the server cannot know them
    if idOf(v) == 0 and not ZEX.IsLeaving(v) and (not job.empty or empty(v)) then
      local p = job.radius and GetEntityCoords(v)
      if not p or #(vector3(p.x, p.y, p.z) - vector3(job.at.x, job.at.y, job.at.z)) <= job.radius then job.mine[v] = true end
    end
  end
  local stop, out, asked, sent = GetGameTimer() + LONG + 30 * #job.list, 0, false, {}
  local silent = false                -- the server never said it had finished: those of the others are not ours to remove
  while true do
    local left, now, freed, here = 0, GetGameTimer(), 0, {}
    local me = GetVehiclePedIsIn(PlayerPedId(), false)
    for _, v in ipairs(GetGamePool('CVehicle') or {}) do
      if matches(job, v) and exists(v) then
        here[v], left = true, left + 1
        if v == me then
          SetEntityVisible(v, false, false)
          if now >= out then out = now + 500 ZEX.LeaveVehicleNow() end   -- its collision goes once they are out
        else
          if not touched[v] or IsEntityVisible(v) then hide(v, true) leaving[v] = true end   -- ZexM shows a vehicle again when it has just arrived
          touched[v] = touched[v] or now
          if (job.mine[v] or asked and not silent) and not sent[v] and now - touched[v] >= HIDDEN and now >= rest and freed < LOCAL then
            DeleteVehicle(v)
            sent[v], freed = true, freed + 1
          end
        end
      end
    end
    for v in pairs(job.mine) do if not here[v] then job.mine[v] = nil gone = gone + 1 end end   -- its number can serve again
    if freed > 0 then rest = now + REST end
    if job.done and not job.heard then job.heard, stop = true, now + AGAIN + left * REST // LOCAL end
    if left == 0 and job.done then break end
    if now >= stop then
      if asked then break end
      silent = not job.done
      asked, sent, job.done, job.heard, stop = true, {}, true, true, now + AGAIN + left * REST // LOCAL   -- a second time, then it is over
    end
    Wait(left > 0 and 0 or 50)
  end
  local still = 0
  for _, v in ipairs(GetGamePool('CVehicle') or {}) do
    if matches(job, v) and exists(v) then
      hide(v, false)
      leaving[v] = nil
      if not job.mine[v] then still = still + 1 end
    end
  end
  jobs[turn] = nil
  if job.yours then TriggerServerEvent('zex:cleared', turn, gone, still) end
end

RegisterNetEvent('zex:clear', function(job)
  local ids = {}
  for _, id in ipairs(job.ids) do ids[id] = true end
  job.list, job.ids, job.mine = job.ids, ids, {}
  jobs[job.turn] = job
  CreateThread(function() run(job.turn, job) end)
end)
-- The server has finished. keep: these stay, somebody got in meanwhile or the server could not.
RegisterNetEvent('zex:clearDone', function(turn, keep)
  local job = jobs[turn]
  if not job then return end
  for _, id in ipairs(keep or {}) do
    job.ids[id] = nil
    local v = ZexM.GetVehicleFromNetworkId and ZexM.GetVehicleFromNetworkId(id) or 0
    if v ~= 0 then hide(v, false) leaving[v] = nil end
  end
  job.done = true
end)

AddEventHandler('onClientResourceStop', function(resource)
  if resource ~= GetCurrentResourceName() or not next(jobs) then return end
  for _, v in ipairs(GetGamePool('CVehicle') or {}) do
    for _, job in pairs(jobs) do if matches(job, v) then hide(v, false) end end
  end
end)
