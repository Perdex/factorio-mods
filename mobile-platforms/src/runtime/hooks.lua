-- Other mods' part in moves (prototypes/base.lua, `hook_interfaces`): each
-- registered remote interface is called round every moved entity, and asked
-- what comes along with what moves.
local pusher_config = require("shared.pusher")

local interfaces = prototypes.mod_data[pusher_config.mod_data].data.hook_interfaces or {}

local hooks = {}

local function each(method, ...)
  for _, name in ipairs(interfaces) do
    local interface = remote.interfaces[name]
    if interface and interface[method] then
      remote.call(name, method, ...)
    end
  end
end

function hooks.before(entity)
  each("mobile_platforms_before_move", entity)
end

function hooks.after(entity)
  each("mobile_platforms_after_move", entity)
end

-- What comes along with `entities` without being on the platform.
function hooks.carried(entities)
  local carried = {}
  for _, name in ipairs(interfaces) do
    local interface = remote.interfaces[name]
    if interface and interface.mobile_platforms_carried then
      for _, entity in ipairs(remote.call(name, "mobile_platforms_carried", entities) or {}) do
        carried[#carried + 1] = entity
      end
    end
  end
  return carried
end

return hooks
