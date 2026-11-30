-- The pure functions of Core.lua.

local H = dofile("tests/helpers.lua")
local eq = H.eq
local Core = H.Load({ "Core.lua" }).Core

local GREY, GREEN, YELLOW, ORANGE, RED = "808080", "40c040", "ffff00", "ff8040", "ff2020"

-- The colour of the range 20 to 30, for each player level at a step.
for level, colour in pairs({
  [15] = RED, [16] = ORANGE, [17] = ORANGE, [18] = YELLOW, [20] = YELLOW, [25] = YELLOW,
  [30] = YELLOW, [32] = YELLOW, [33] = GREEN, [37] = GREEN, [38] = GREY, [60] = GREY,
}) do
  eq(Core.Colour(level, 20, 30), colour, "colour of 20-30 at level " .. level)
end

-- Place: a dungeon goes to its zone, and stays only if its full range is
-- outside the range of the zone.
local data = {
  zones = {
    [1] = { min = 10, max = 20, { "High Pass", 30, 30 } },
    [2] = { min = 40, max = 50 },
  },
  dungeons = {
    { "Deep Mine", 21, 28, zone = 1 },                   -- starts above the range: an outlier
    { "Shallow Mine", 20, 28, zone = 1 },                -- starts at the top of the range: not an outlier
    { "Old Crypt", 30, 39, zone = 2 },                   -- ends below the range: an outlier
    { "New Crypt", 30, 40, zone = 2 },                   -- ends at the bottom of the range: not an outlier
    { "City Jail", 23, 30, map = 9, x = 0.5, y = 0.5 },  -- found by position, in a city with no range
    { "Lost Vault", 60, 60, map = 9, x = 0.1, y = 0.1 }, -- the game finds no zone
  },
}
local function ZoneAt(map, x, y)
  if map == 9 and x == 0.5 and y == 0.5 then return 3 end
end
local function Names(zone)
  local names = {}
  for i, outlier in ipairs(zone) do names[i] = outlier[1] .. " " .. outlier[2] .. "-" .. outlier[3] end
  return table.concat(names, ", ")
end
local zones = Core.Place(data, ZoneAt)
eq(Names(zones[1]), "Deep Mine 21-28, High Pass 30-30", "outliers of zone 1, in level order")
eq(Names(zones[2]), "Old Crypt 30-39", "outliers of zone 2")
eq(Names(zones[3]), "City Jail 23-30", "outliers of the city")
eq(zones[3].min, nil, "range of the city")
eq(zones[1].min .. "-" .. zones[1].max, "10-20", "range of zone 1")
eq(#data.zones[1], 1, "the data does not change")
eq(Names(Core.Place(data, ZoneAt)[1]), "Deep Mine 21-28, High Pass 30-30", "a second call gives the same result")

-- Outliers that start at the same level are in name order.
local tied = Core.Place({ zones = {}, dungeons = { { "B", 5, 9, zone = 1 }, { "A", 5, 7, zone = 1 } } }, ZoneAt)
eq(Names(tied[1]), "A 5-7, B 5-9", "ties")

-- Line.
eq(Core.Line("Tirisfal Glades", { min = 5, max = 12 }, 10),
  "Tirisfal Glades |cffffff005-12|r", "a zone with no outlier")
eq(Core.Line("Tirisfal Glades", { min = 5, max = 12, { "Scarlet Monastery", 30, 46 } }, 10),
  "Tirisfal Glades |cffffff005-12|r, Scarlet Monastery |cffff202030-46|r", "a zone with an outlier")
eq(Core.Line("Moonglade", { min = 15, max = 15 }, 60), "Moonglade |cff80808015|r", "a range of one level")
eq(Core.Line("Stormwind City", { { "Stormwind Stockade", 24, 32 } }, 24),
  "Stormwind City, Stormwind Stockade |cffffff0024-32|r", "a city")
-- With no name: for the line below the game's name of the zone.
eq(Core.Line(nil, { min = 5, max = 12, { "Scarlet Monastery", 30, 46 } }, 10),
  "|cffffff005-12|r, Scarlet Monastery |cffff202030-46|r", "no name")
eq(Core.Line(nil, { { "Stormwind Stockade", 24, 32 } }, 24),
  "Stormwind Stockade |cffffff0024-32|r", "no name, a city")
