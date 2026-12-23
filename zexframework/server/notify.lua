-- ZEX.Notify(player, text, kind, seconds, title, amount): player -1 is everyone.
-- kind: 'info', 'success', 'error', 'money' or 'announce'. title: optional, a short line above the text.
-- amount: optional, at the right, like '+$200' or '-$45'. The game of the player shows it (client/notify.lua).
ZEX.Publish('Notify', function(src, text, kind, seconds, title, amount)
  TriggerClientEvent('zex:notify', src, { text = tostring(text), kind = kind or 'info', seconds = tonumber(seconds),
    title = title and tostring(title) or nil, amount = amount and tostring(amount) or nil }, GetInvokingResource() or GetCurrentResourceName())
end)
