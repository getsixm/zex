-- What to press, at the bottom of the screen: shown by the resource of Config.Resources.Interact (zex_interact). These
-- only pass it on.
--   ZEX.ShowPrompt(38, 'Open the garage')   ZEX.HidePrompt()   the whole list: zex_interact/README.md
-- false: nobody shows it.
local function caller() return GetInvokingResource() or GetCurrentResourceName() end

ZEX.Publish('ShowPrompt', function(key, text)
  if not ZEX.Provider('Interact') then
    if ZEX.HasSettings() then ZEX.Missing('Interact', caller()) end
    return false
  end
  return ZEX.Provide('Interact', 'ShowPromptFor', caller(), key, text)
end)
ZEX.Publish('HidePrompt', function()
  if not ZEX.Provider('Interact') then return false end
  ZEX.Provide('Interact', 'HidePromptFor', caller())
  return true
end)
