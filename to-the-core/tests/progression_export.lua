-- Prints the mod's floor and progression config as JSON for
-- tests/check_unlocks.py: the layers (drops, veins, shafts and what they
-- unlock) and the base technology triggers; and the bores and drill heads
-- for tests/pollution_estimate.py and tests/drilling_time.py (with the silo
-- and the hole drill).
-- Usage: lua tests/progression_export.lua <mod src dir>
package.path = arg[1] .. "/?.lua;" .. package.path
local layers = require("shared.layers")
local progression = require("shared.progression")
local bore = require("shared.bore")
local air = require("shared.air")
local silo = require("shared.silo")
local hole_drill = require("shared.hole_drill")

local function encode(value)
  local kind = type(value)
  if kind == "table" then
    if #value > 0 or next(value) == nil then
      local parts = {}
      for _, item in ipairs(value) do
        parts[#parts + 1] = encode(item)
      end
      return "[" .. table.concat(parts, ",") .. "]"
    end
    local keys = {}
    for key in pairs(value) do
      keys[#keys + 1] = tostring(key)
    end
    table.sort(keys)
    local parts = {}
    for _, key in ipairs(keys) do
      parts[#parts + 1] = string.format("%q", key) .. ":" .. encode(value[key] == nil and value[tonumber(key)] or value[key])
    end
    return "{" .. table.concat(parts, ",") .. "}"
  elseif kind == "string" then
    return string.format("%q", value)
  elseif kind == "number" or kind == "boolean" then
    return tostring(value)
  end
  return "null"
end

print(encode({layers = layers, triggers = progression.triggers,
  bore = {tiers = bore.tiers, heads = bore.heads, weak_factor = bore.weak_factor,
    max_tiles_per_second = bore.max_tiles_per_second}, air = air,
  silo = {cleared_size = silo.cleared_size, shaft_size = silo.shaft_size, bottom_floor = silo.bottom_floor,
    shaft_tiles = #silo.disc(silo.shaft_radius), stake = silo.stake, lining = silo.lining},
  hole_drill = {tiles_per_shaft = hole_drill.tiles_per_shaft, crafting_speed = hole_drill.crafting_speed,
    energy = hole_drill.energy}}))
