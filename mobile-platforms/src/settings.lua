data:extend({
  {
    -- Off for PvP: a team's pushers and rotators then leave other teams'
    -- buildings where they are (runtime/platform.lua).
    type = "bool-setting",
    name = "mobile-platforms-push-foreign",
    setting_type = "runtime-global",
    default_value = true,
    order = "a"
  }
})
