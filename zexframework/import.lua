-- ZEX in your resource. In your fxmanifest.lua, first:
--   dependency 'zexframework'
--   shared_script '@zexframework/import.lua'
--   zex_version '0.9'      -- the version you made it with: ZEX says it if the server has an older one
-- Then: local player = ZEX.GetPlayer(source)
-- Each function is also an export: exports.zexframework:GetPlayer(source)
ZEX = setmetatable({}, {
  __index = function(_, name)
    return function(...) return exports.zexframework[name](nil, ...) end
  end,
})

-- Your own texts, one file per language (locales/en.lua):  Locales['en'] = { hello = 'Hello %s' }
-- Then ZEX.Text('hello', name), in the language of the server. A missing text is read in English.
Locales = {}
local RESOURCE = GetCurrentResourceName()
function ZEX.Text(name, ...) return exports.zexframework:PickText(RESOURCE, Locales, name, ...) end
