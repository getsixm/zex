-- ZEX.Notify(text, kind, seconds, title, amount)
-- kind: 'info', 'success', 'error', 'money' or 'announce'. title: optional, a short line above the text.
-- amount: optional, at the right, like '+$200' or '-$45'.
--
-- ZEX draws nothing: it passes it on. First to who listens to "zex:notification" and calls CancelEvent(), then to the
-- resource of Config.Resources.Notify (zex_notify). Nobody: the console of the player (F8) says it
-- once per resource, and gets each text.
local function show(n)
  return TriggerEvent('zex:notification', n) or ZEX.Provider('Notify') ~= nil and ZEX.Provide('Notify', 'Notify', n) ~= false
end

local function notify(who, text, kind, seconds, title, amount)
  local n = { text = tostring(text), kind = kind or 'info', seconds = tonumber(seconds) or 5,
    title = title and tostring(title) or nil, amount = amount and tostring(amount) or nil }
  if show(n) then return end
  if ZEX.HasSettings() and not ZEX.Provider('Notify') then ZEX.Missing('Notify', who) end
  -- Nobody, still loading, or it has a problem: the text is not lost.
  print((n.title and n.title .. ': ' or '') .. n.text .. (n.amount and ': ' .. n.amount or ''))
end
ZEX.Publish('Notify', function(...) notify(GetInvokingResource() or GetCurrentResourceName(), ...) end)

-- From the server: who is the resource that asked.
RegisterNetEvent('zex:notify', function(n, who)
  if type(n) == 'table' then notify(who, n.text, n.kind, n.seconds, n.title, n.amount) end
end)

-- The notifications of FiveM scripts, sent by ZexM. Nobody cancels: ZexM draws its own.
-- codes: the colours of the game (~r~, ^1) are read in this text.
AddEventHandler('sixm:notification', function(text, title)
  if show({ text = tostring(text), kind = 'info', seconds = 5, title = title and title ~= '' and tostring(title) or nil, codes = true }) then CancelEvent() end
end)
