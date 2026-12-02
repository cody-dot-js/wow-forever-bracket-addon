-- Data.lua is generated. This checks its shape, and some known values, so a
-- wrong build of the data cannot pass.

local H = dofile("tests/helpers.lua")
local eq = H.eq
local ns = H.Load({ "Core.lua", "Data.lua" })
local Core, Data = ns.Core, ns.Data

local MAX_LEVEL = 63 -- the highest level in the client tables (The Dark Portal)

--- Checks a name and a level range at positions 1 to 3 of `entry`.
local function Entry(entry, what)
  assert(type(entry[1]) == "string" and entry[1] ~= "", what .. ": name")
  for i = 2, 3 do
    local level = entry[i]
    assert(type(level) == "number" and level >= 1 and level <= MAX_LEVEL and level % 1 == 0,
      what .. " " .. entry[1] .. ": level " .. tostring(level))
  end
  assert(entry[2] <= entry[3], what .. " " .. entry[1] .. ": min is above max")
end

local zoneCount = 0
for id, zone in pairs(Data.zones) do
  zoneCount = zoneCount + 1
  local what = "zone " .. id
  Entry({ what, zone.min, zone.max }, "range")
  for _, outlier in ipairs(zone) do
    Entry(outlier, what)
    assert(outlier[2] > zone.max or outlier[3] < zone.min, what .. ": " .. outlier[1] .. " is in the range")
  end
end
assert(zoneCount >= 40, "zones: " .. zoneCount)

local areaCount = 0
for id, level in pairs(Data.areas) do
  areaCount = areaCount + 1
  Entry({ "area " .. tostring(id), level, level }, "level")
  assert(type(id) == "number" and id % 1 == 0, "area ID " .. tostring(id))
end
assert(areaCount >= 500, "areas: " .. areaCount)

local byName = {}
for _, dungeon in ipairs(Data.dungeons) do
  local name = dungeon[1]
  Entry(dungeon, "dungeon")
  assert(not byName[name], name .. " is there two times")
  byName[name] = dungeon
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
assert(#Data.dungeons >= 30, "dungeons: " .. #Data.dungeons)

-- Known values. Map IDs: 1413 The Barrens, 1420 Tirisfal Glades, 1426 Dun
-- Morogh, 1430 Deadwind Pass, 1444 Feralas, 2482 Mount Hyjal, 1415 Eastern
-- Kingdoms.
local function Range(entry) return (entry.min or entry[2]) .. "-" .. (entry.max or entry[3]) end
eq(Range(Data.zones[1420]), "5-12", "Tirisfal Glades")
eq(Range(Data.zones[1413]), "10-25", "The Barrens")
eq(Range(Data.zones[2482]), "55-60", "Mount Hyjal, from the Group Finder")
eq(Data.areas[159], 5, "level of Brill")
eq(Data.areas[154], nil, "Deathknell has no level in the client tables")
eq(#Data.zones[1430], 0, "outliers of Deadwind Pass: its high areas are half of the zone")
eq(#Data.zones[1444], 2, "outliers of Feralas")
eq(Range(byName["Scarlet Monastery"]), "30-46", "Scarlet Monastery, all wings")
eq(byName["Scarlet Monastery"].map, 1415, "continent of Scarlet Monastery")
eq(byName["Gnomeregan"].zone, 1426, "zone of Gnomeregan")

-- With each dungeon placed, no zone names an outlier two times. The Barrens
-- has a sub-area and a dungeon with the name Razorfen Downs.
local zones = Core.Place(Data, function() return 1420 end)
local barrens = {}
for id, zone in pairs(zones) do
  local seen = {}
  for _, outlier in ipairs(zone) do
    assert(not seen[outlier[1]], "zone " .. id .. " names " .. outlier[1] .. " two times")
    seen[outlier[1]] = true
    if id == 1413 then barrens[#barrens + 1] = outlier[1] .. " " .. Range(outlier) end
  end
end
eq(table.concat(barrens, ", "), "Razorfen Kraul 29-38, Razorfen Downs 37-46", "outliers of The Barrens")
