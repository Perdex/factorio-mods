-- The surface is radioactive, shared by the data and control stages
-- (prototypes/surface.lua, runtime/radiation.lua).
return {
  -- A surface property: how radioactive a surface is. The surface (nauvis)
  -- has 1, the floors 0. Most buildings are made for where it's 0: built
  -- up there anyway, they take `building_damage_per_second` until they break
  -- (runtime/radiation.lua).
  property = "ttc-radiation",
  damage_type = "ttc-radiation",
  -- Health lost a second per unit of radiation (a character has 250), dealt
  -- every `interval` ticks.
  damage_per_second = 2,
  -- What a building that isn't made for the surface loses a second there.
  building_damage_per_second = 1,
  interval = 120,
  -- Seconds an armor's shielding lasts while worn on a radioactive surface;
  -- then it falls apart.
  lasts = 360,
  -- The share of the radiation each armor keeps off.
  shielding = {
    ["ttc-radiation-shielding"] = 0.8,
    ["light-armor"] = 0.4,
    ["heavy-armor"] = 0.6,
    ["modular-armor"] = 0.6,
    ["power-armor"] = 0.8,
    ["power-armor-mk2"] = 0.9
  },
  -- Shielding equipment for an armor's grid (prototypes/shielding_equipment.lua).
  -- Each passive one keeps another `player` of the radiation off the player
  -- (up to all of it) and slows the armor's wear by `wear` (five: none).
  passive_equipment = {name = "ttc-passive-radiation-shielding", player = 0.05, wear = 0.2},
  -- An active one keeps it all off, the player and the armor, while the grid
  -- powers it: `power` watts, drawn from its own buffer every interval on a
  -- radioactive surface.
  active_equipment = {name = "ttc-active-radiation-shielding", power = 50000},
  -- Every player starts in this (nothing on respawn: fish from the lake
  -- heal, and the stairs are near).
  starting_armor = "ttc-radiation-shielding",
  -- What stands the surface unharmed: by type, and by name.
  surface_types = {
    -- Defending the surface: turrets, walls and gates.
    ["ammo-turret"] = true,
    ["electric-turret"] = true,
    ["fluid-turret"] = true,
    ["artillery-turret"] = true,
    ["wall"] = true,
    ["gate"] = true,
    ["transport-belt"] = true,
    ["splitter"] = true,
    ["underground-belt"] = true,
    ["linked-belt"] = true,
    ["electric-pole"] = true,
    ["pipe"] = true,
    ["pipe-to-ground"] = true,
    ["pump"] = true,
    ["offshore-pump"] = true,
    ["inserter"] = true,
    ["container"] = true,
    ["logistic-container"] = true,
    ["lamp"] = true,
    -- Radars see over the surface: they are built to stand it.
    ["radar"] = true,
    -- Space is still a way out: the silo needs open sky, so only up here
    -- (runtime/init.lua keeps it off the floors).
    ["rocket-silo"] = true
  },
  surface_names = {
    ["ttc-core-drill"] = true,
    -- Holes from the surface down (the silo's shaft), and the silo's
    -- surface sections.
    ["ttc-hole-drill"] = true,
    ["ttc-stairs"] = true,
    -- The silo's survey stake marks its shaft up here.
    ["ttc-silo-stake"] = true,
    ["ttc-silo-walls-0"] = true,
    ["ttc-silo-fit-out-0"] = true,
    ["ttc-winnower"] = true,
    ["ttc-electric-duster"] = true,
    -- Lets the floors' pollution out.
    ["ttc-air-vent"] = true,
    ["ttc-air-pump"] = true,
    ["ttc-air-discharge"] = true,
    ["ttc-pollution-monitor"] = true,
    -- The floor pipe's top end (a storage tank).
    ["ttc-pipe-down"] = true,
    -- A low pipe riser (a storage tank, but a pipe's kin).
    ["ttc-low-pipe-riser"] = true,
    ["ttc-low-pipe-riser-legacy"] = true
  }
}
