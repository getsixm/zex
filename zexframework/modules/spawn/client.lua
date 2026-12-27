-- Arriving: the player is placed, the camera comes down to them, then "zex:onArrive" { first }.
-- first: true the first time they join. A resource that creates the character starts there.
local function holdLoading(yes)
  if ZexM.HoldLoadingScreenForCamera then ZexM.HoldLoadingScreenForCamera(yes) end
end

-- The map seen from the sky, then one jump down per step, then the player's own view with a flash.
local JUMP, SETTLE, FLASH = 180, 150, 450   -- milliseconds: a jump, the shake that fades after it, the flash

local function comeDown(c)
  local ped = PlayerPedId()
  local p, turn = GetEntityCoords(ped), GetEntityHeading(ped)   -- read once: the view never moves sideways
  local steps = c.steps
  local cam = CreateCamWithParams('DEFAULT_SCRIPTED_CAMERA', p.x, p.y, p.z + steps[1], -90.0, 0.0, turn, 50.0, true, 2)
  FreezeEntityPosition(ped, true)
  RenderScriptCams(true, false, 0, true, true)
  local ok, err = pcall(function()
    -- The first view counts when the loading screen is gone. On a slow disk that takes many minutes: no limit here.
    while ZexM.IsLoadingScreenShown and ZexM.IsLoadingScreenShown() do Wait(50) end
    local view = math.max(0, math.floor((c.seconds * 1000 - (#steps - 1) * (JUMP + SETTLE)) / #steps))
    Wait(view)
    for i = 2, #steps do
      local from, to, start = steps[i - 1], steps[i], GetGameTimer()
      repeat
        Wait(0)
        local t = GetGameTimer() - start
        local left = 1.0 - math.min(1.0, t / JUMP)
        local shake = to * 0.015 * math.max(0.0, 1.0 - t / (JUMP + SETTLE))
        SetCamCoord(cam, p.x + (math.random() * 2 - 1) * shake, p.y + (math.random() * 2 - 1) * shake, p.z + to + (from - to) * left ^ 3)
      until t >= JUMP + SETTLE
      SetCamCoord(cam, p.x, p.y, p.z + to)
      Wait(view)
    end
    if ZexM.Flash then ZexM.Flash(FLASH) end
  end)
  -- Whatever happens, the player gets their view and their moves back.
  RenderScriptCams(false, false, 0, true, true)
  DestroyCam(cam, false)
  FreezeEntityPosition(PlayerPedId(), false)
  if not ok then print(('^1arrival camera: %s^7'):format(tostring(err))) end
end

-- While loading, ZexM puts the player at the point it received. In the world, they are moved.
-- p.safe: p is in the air. A ZexM with SetArrivalPointInAir looks for the ground below, and takes p.start if there is none.
-- An older one gets p.safe, the last ground they had.
-- p.check: p is low, a metro or under the map. ZexM keeps it if there is a ground just below, else it takes p.start. Never the search
-- of p.safe: any ground under the sea level is the bottom of the sea for it, and they would leave the metro.
local function place(p)
  local to = p.safe or p
  if ZEX.InWorld() or not ZexMSetArrivalPoint then
    local ped = PlayerPedId()
    local from = GetEntityCoords(ped)
    SetEntityCoords(ped, to.x, to.y, to.z, false, false, false, false)
    SetEntityHeading(ped, to.h or 0.0)
    if ZEX.HoldForGround(from, to) then ZEX.WaitForGround() end
    if p.check and ZEX.GroundBelow(to) == false then TriggerServerEvent('zex:noGround') end
  else
    local s = p.start or p
    if p.safe and ZexM.SetArrivalPointInAir and ZexM.SetArrivalPointInAir(p.x, p.y, p.z, p.h or 0.0, s.x, s.y, s.z, s.h or 0.0) then return end
    ZexMSetArrivalPoint(to.x, to.y, to.z, to.h or 0.0, s.x, s.y, s.z, s.h or 0.0)
  end
end

-- No ground at the place, or they fall: the server is told, and puts them at the arrival point. Until 10 seconds after the
-- arrival. A ZexM that looks for the ground does it alone behind the loading screen.
local NO_GROUND, WATCH = 30000, 10000
local current, landed, entered   -- entered: where they were when they entered the world
local function watch(p)
  local alone = ZexM.SetArrivalPointInAir ~= nil
  local since, falling, z = nil, 0, nil
  while current == p and not (landed and GetGameTimer() - landed > WATCH) do
    Wait(250)
    local ped = PlayerPedId()
    local at = ped and ped ~= 0 and GetEntityCoords(ped)
    local to = landed and entered or p.safe or p
    local near = at and (math.abs(at.x) > 1.0 or math.abs(at.y) > 1.0) and (at.x - to.x) ^ 2 + (at.y - to.y) ^ 2 < 900.0
    local found = near and ZEX.GroundBelow(at)
    if not near or found == nil or alone and not landed then since, falling, z = nil, 0, nil
    else
      if found or landed then since = nil else since = since or GetGameTimer() end
      local air = not found or at.z - found > 3.0
      falling = air and z and z - at.z > 0.2 and falling + 1 or 0
      z = at.z
      -- In the world they may jump: only a long fall counts.
      if since and GetGameTimer() - since > NO_GROUND or falling >= 3 and (not landed or at.z < to.z - 15.0) then
        return TriggerServerEvent('zex:noGround')
      end
    end
  end
end

RegisterNetEvent('zex:arrivalMoved', function(p)
  current = nil
  place(p)
end)

RegisterNetEvent('zex:arrival', function(p)
  current, landed, entered = p, nil, nil
  if not ZEX.InWorld() and ZexMSetArrivalPoint then
    if p.camera or p.create then holdLoading(true) end
    place(p)
    CreateThread(function() watch(p) end)
  else place(p) end
  -- The character is placed behind the loading screen: the camera starts there.
  while GetIsLoadingScreenActive() or not ZEX.IsPlaced() do Wait(50) end
  if p.camera then
    comeDown(p.camera)
    holdLoading(false)
  elseif not p.create then   -- create: zex_character puts its camera now, then lets the loading screen go
    while not ZEX.InWorld() do Wait(50) end
  end
  entered, landed = GetEntityCoords(PlayerPedId()), GetGameTimer()
  TriggerEvent('zex:onArrive', { first = p.first })
end)
