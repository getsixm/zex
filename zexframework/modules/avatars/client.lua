-- The photo of the ZexM account of a player who is here, by their server number. In a thread:
--   local photo, animated = ZEX.GetAvatar(GetPlayerServerId(PlayerId()))
-- or, without waiting: ZEX.GetAvatar(number, function(photo, animated) … end). The server asks: modules/avatars/server.lua.
local function get(number)
  number = math.tointeger(tonumber(number))
  if not number then return nil end
  while true do
    local photo, animated, later = ZEX.AwaitServerCallback('zex:avatar', number)
    if not later then return photo, animated end
  end
end

ZEX.Publish('GetAvatar', function(number, f)
  if f == nil then return get(number) end
  CreateThread(function() f(get(number)) end)
end)
