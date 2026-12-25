-- Developer mode (settings.lua, startup), for testing: drill heads last ten
-- times the hits and hit ten times as fast (shared/bore.lua), stone and
-- hardened stone drop a fifth as often (shared/layers.lua), and grinders run
-- twice as fast (prototypes/grinding.lua). Only the data and control stages
-- have `settings`; tests/progression_export.lua runs without, as off.
local setting = settings and settings.startup["ttc-developer-mode"]
return setting ~= nil and setting.value == true
