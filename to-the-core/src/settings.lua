data:extend({
  {
    -- For testing: drill heads last ten times the hits and hit ten times as
    -- fast (shared/bore.lua).
    type = "bool-setting",
    name = "ttc-developer-mode",
    setting_type = "startup",
    default_value = false,
    order = "a"
  }
})
