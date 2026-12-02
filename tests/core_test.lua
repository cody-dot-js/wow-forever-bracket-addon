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
-- With a width, the line breaks after a comma.
local wide = { min = 55, max = 59, { "Ahn'Qiraj Temple", 60, 60 }, { "Ruins of Ahn'Qiraj", 60, 60 }, { "The Crystal Vale", 60, 60 } }
eq(Core.Line("Silithus", wide, 60, 42),
  "Silithus |cffffff0055-59|r, Ahn'Qiraj Temple |cffffff0060|r,\nRuins of Ahn'Qiraj |cffffff0060|r, The Crystal Vale |cffffff0060|r",
  "rows of 35 and 42 characters at width 42")
eq(Core.Line("Silithus", wide, 60, 41),
  "Silithus |cffffff0055-59|r, Ahn'Qiraj Temple |cffffff0060|r,\nRuins of Ahn'Qiraj |cffffff0060|r,\nThe Crystal Vale |cffffff0060|r",
  "a row of 42 characters does not fit at width 41")
eq(Core.Line("Silithus", wide, 60, 5),
  "Silithus |cffffff0055-59|r,\nAhn'Qiraj Temple |cffffff0060|r,\nRuins of Ahn'Qiraj |cffffff0060|r,\nThe Crystal Vale |cffffff0060|r",
  "a part that is longer than the width gets a row of its own")
eq(Core.Line("Moonglade", { min = 15, max = 15 }, 60, 5), "Moonglade |cff80808015|r", "one part does not break")

-- AreaText: the levels of sub-areas, by area ID.
local levels = { [1] = 48, [2] = 52, [3] = 48 }
eq(Core.AreaText(levels, { 1 }, 48), "|cffffff0048|r", "one sub-area")
eq(Core.AreaText(levels, { 2, 1, 9 }, 40), "|cffff202048-52|r", "the range of the sub-areas that have a level")
eq(Core.AreaText(levels, { 1, 3 }, 60), "|cff80808048|r", "two sub-areas with the same level")
eq(Core.AreaText(levels, { 9 }, 48), nil, "no sub-area with a level")
eq(Core.AreaText(levels, {}, 48), nil, "no sub-area")

-- With no name: for the line below the game's name of the zone.
eq(Core.Line(nil, { min = 5, max = 12, { "Scarlet Monastery", 30, 46 } }, 10),
  "|cffffff005-12|r, Scarlet Monastery |cffff202030-46|r", "no name")
eq(Core.Line(nil, { { "Stormwind Stockade", 24, 32 } }, 24),
  "Stormwind Stockade |cffffff0024-32|r", "no name, a city")
