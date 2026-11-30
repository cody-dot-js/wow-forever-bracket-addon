-- Data.lua is generated. This checks its shape, and some known values, so a
-- wrong build of the data cannot pass.

local H = dofile("tests/helpers.lua")
local eq = H.eq
local ns = H.Load({ "Core.lua", "Data.lua" })
local Core, Data = ns.Core, ns.Data

local MAX_LEVEL = 63 -- the highest level in the client tables (The Dark Portal)

local function Level(value, what)
  assert(type(value) == "number" and value >= 1 and value <= MAX_LEVEL and value % 1 == 0, what .. ": level " .. tostring(value))
end

local zoneCount = 0
for id, zone in pairs(Data.zones) do
  zoneCount = zoneCount + 1
  local what = "zone " .. id
  Level(zone.min, what)
  Level(zone.max, what)
  assert(zone.min <= zone.max, what .. ": min is above max")
  for _, outlier in ipairs(zone) do
    assert(type(outlier[1]) == "string" and outlier[1] ~= "", what .. ": outlier name")
    Level(outlier[2], what .. " " .. outlier[1])
    assert(outlier[2] >= zone.max + Core.GAP or outlier[2] <= zone.min - Core.GAP,
      what .. ": " .. outlier[1] .. " is not far from the range")
  end
end
assert(zoneCount >= 40, "zones: " .. zoneCount)

local byName = {}
for _, dungeon in ipairs(Data.dungeons) do
  local name = dungeon[1]
  assert(type(name) == "string" and name ~= "", "dungeon name")
  assert(not byName[name], name .. " is there two times")
  byName[name] = dungeon
  Level(dungeon[2], name)
  if dungeon.zone then
    assert(dungeon.map == nil, name .. " has a zone and a position")
    assert(Data.zones[dungeon.zone], name .. ": zone " .. dungeon.zone .. " is not in the data")
  else
    assert(dungeon.map == 1414 or dungeon.map == 1415, name .. ": not on a continent")
    for _, axis in ipairs({ "x", "y" }) do
      assert(type(dungeon[axis]) == "number" and dungeon[axis] > 0 and dungeon[axis] < 1, name .. ": " .. axis)
    end
  end
end
assert(#Data.dungeons >= 25, "dungeons: " .. #Data.dungeons)

-- Known values. Map IDs: 1413 The Barrens, 1420 Tirisfal Glades, 1426 Dun
-- Morogh, 1430 Deadwind Pass, 1444 Feralas, 1415 Eastern Kingdoms.
eq(Data.zones[1420].min .. "-" .. Data.zones[1420].max, "5-12", "Tirisfal Glades")
eq(Data.zones[1413].min .. "-" .. Data.zones[1413].max, "10-25", "The Barrens")
eq(#Data.zones[1430], 0, "outliers of Deadwind Pass: its high areas are half of the zone")
eq(#Data.zones[1444], 2, "outliers of Feralas")
eq(byName["Scarlet Monastery"][2], 30, "level of Scarlet Monastery")
eq(byName["Scarlet Monastery"].map, 1415, "continent of Scarlet Monastery")
eq(byName["Gnomeregan"].zone, 1426, "zone of Gnomeregan")

-- With each dungeon placed, no zone names an outlier two times. The Barrens
-- has a sub-area and a dungeon with the name Razorfen Downs.
local zones = Core.Place(Data, function() return 1420 end)
for id, zone in pairs(zones) do
  local seen = {}
  for _, outlier in ipairs(zone) do
    assert(not seen[outlier[1]], "zone " .. id .. " names " .. outlier[1] .. " two times")
    seen[outlier[1]] = true
  end
end
eq(zones[1413][1][1] .. " " .. zones[1413][1][2], "Razorfen Downs 34", "the outlier of The Barrens")
