-- Runs the full add-on, with the real data, on a fake game API and checks
-- what a player sees: the line on a zone map, and the line below the game's
-- zone name on a continent map.

local H = dofile("tests/helpers.lua")
local Fake = dofile("tests/fake_game.lua")
local eq = H.eq

local AZEROTH, KALIMDOR, EASTERN_KINGDOMS = 947, 1414, 1415
local TIRISFAL, WESTFALL, STORMWIND, IRONFORGE = 1420, 1436, 1453, 1455

local TIRISFAL_HOVER = "|cffffff005-12|r, Ruins of Lordaeron |cffff202015-22|r, Scarlet Monastery |cffff202030-46|r"
-- The line at the bottom breaks after a comma, to stay narrow.
local TIRISFAL_LINE = "Tirisfal Glades |cffffff005-12|r,\nRuins of Lordaeron |cffff202015-22|r,\nScarlet Monastery |cffff202030-46|r"
local BRILL, HIGH_AREA = 159, 160 -- sub-areas of Tirisfal Glades: levels 5 and 12

--- Runs one case in a fresh game, with the map of a part of the Eastern
--- Kingdoms: Tirisfal Glades in the north, Stormwind City and Westfall in
--- the south. `beforeLogin` runs after the add-on files load.
local function Case(name, body, beforeLogin, noAreaName)
  Fake.Install(noAreaName)
  Fake.level = 10
  Fake.names = {
    [TIRISFAL] = "Tirisfal Glades", [WESTFALL] = "Westfall",
    [STORMWIND] = "Stormwind City", [IRONFORGE] = "Ironforge",
    [EASTERN_KINGDOMS] = "Eastern Kingdoms", [KALIMDOR] = "Kalimdor",
  }
  Fake.regions = {
    { EASTERN_KINGDOMS, 0.40, 0.15, 0.52, 0.25, TIRISFAL },
    { EASTERN_KINGDOMS, 0.42, 0.68, 0.44, 0.70, STORMWIND },
    { EASTERN_KINGDOMS, 0.36, 0.74, 0.42, 0.82, WESTFALL },
    { EASTERN_KINGDOMS, 0.46, 0.50, 0.48, 0.52, IRONFORGE },
    { AZEROTH, 0.60, 0.00, 1.00, 1.00, EASTERN_KINGDOMS },
  }
  local ok, message = xpcall(function()
    H.Load(H.TocFiles())
    if beforeLogin then beforeLogin() end
    Fake.Event("PLAYER_LOGIN")
    body()
  end, debug.traceback)
  Fake.Uninstall()
  if not ok then error(name .. ": " .. message, 0) end
end

Case("a zone map shows the range and the dungeons that are higher", function()
  Fake.Open(TIRISFAL)
  eq(Fake.Zone(), TIRISFAL_LINE, "line")
  Fake.Cursor(0.5, 0.5)
  eq(Fake.Hover(), "", "hover line on a zone map, on no sub-area")
end)

Case("a zone map shows the level of the discovered sub-area at the cursor", function()
  Fake.areas = {
    { TIRISFAL, 0.55, 0.45, 0.65, 0.55, { BRILL } },
    { TIRISFAL, 0.25, 0.60, 0.35, 0.70, { 999999, HIGH_AREA } }, -- the first ID has no level
  }
  Fake.Open(TIRISFAL)
  Fake.Cursor(0.60, 0.50)
  eq(Fake.Hover(), "|cff40c0405|r", "hover line on Brill")
  eq(Fake.Zone(), TIRISFAL_LINE, "the bottom line stays")
  eq(Fake.HoverLine().relativeTo, Fake.areaName, "the hover line is attached to")
  Fake.Cursor(0.30, 0.65)
  eq(Fake.Hover(), "|cffffff0012|r", "hover line on the level 12 sub-area")
  Fake.Cursor(0.90, 0.90)
  eq(Fake.Hover(), "", "hover line on a place that is not discovered")
  Fake.Cursor(0.60, 0.50)
  Fake.Cursor()
  eq(Fake.Hover(), "", "hover line after the cursor left the map")
  Fake.Cursor(0.60, 0.50)
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Hover(), "", "hover line after the map changed to the continent")
end)

Case("another add-on can ask for the level text of sub-areas", function()
  eq(Bracket.AreaText({ BRILL }), "|cff40c0405|r", "one sub-area")
  eq(Bracket.AreaText({ HIGH_AREA, BRILL }), "|cffffff005-12|r", "two sub-areas give a range")
  eq(Bracket.AreaText({ 999999 }), nil, "a sub-area with no level")
  eq(Bracket.AreaText(nil), nil, "an argument with a wrong shape")
end)

Case("a dungeon that starts in the range of its zone is not on the line", function()
  Fake.Open(WESTFALL) -- Deadmines is 17-26
  eq(Fake.Zone(), "Westfall |cffffff009-18|r", "line")
end)

Case("a city shows only its dungeon", function()
  Fake.level = 30
  Fake.Open(STORMWIND)
  eq(Fake.Zone(), "Stormwind City, Stormwind Stockade |cffffff0024-32|r", "line")
end)

Case("a continent map shows the zone at the cursor, below the game's zone name", function()
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Hover(), "", "hover line with the cursor off the map")
  Fake.Cursor(0.45, 0.20)
  eq(Fake.Hover(), TIRISFAL_HOVER, "hover line on Tirisfal Glades")
  eq(Fake.Zone(), "", "bottom line on a continent map")
  eq(Fake.HoverLine().relativeTo, Fake.areaName, "the hover line is attached to")
  eq(Fake.HoverLine().relativePoint, "BOTTOM", "at its")
  Fake.Cursor(0.40, 0.80)
  eq(Fake.Hover(), "|cffffff009-18|r", "hover line on Westfall")
  Fake.Cursor(0.43, 0.69)
  eq(Fake.Hover(), "Stormwind Stockade |cffff202024-32|r", "hover line on Stormwind City")
  Fake.Cursor(0.90, 0.90)
  eq(Fake.Hover(), "", "hover line on the sea")
  Fake.Cursor(0.45, 0.20)
  Fake.Cursor()
  eq(Fake.Hover(), "", "hover line after the cursor left the map")
end)

Case("a client with no area name in the expected place has the hover line at the top", function()
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.45, 0.20)
  eq(Fake.Hover(), TIRISFAL_HOVER, "hover line")
  eq(Fake.HoverLine().relativeTo.kind, "Frame", "the hover line is attached to a")
  eq(Fake.HoverLine().relativePoint, "TOP", "at its")
end, nil, true)

Case("a zone with no levels and no dungeon shows no line", function()
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.47, 0.51)
  eq(Fake.Hover(), "", "hover line on Ironforge")
  Fake.Open(IRONFORGE)
  eq(Fake.Zone() .. Fake.Hover(), "", "lines on the map of Ironforge")
  Fake.Open(AZEROTH)
  Fake.Cursor(0.80, 0.50)
  eq(Fake.Zone() .. Fake.Hover(), "", "lines on a continent of the world map")
end)

Case("a line goes away when the map changes", function()
  Fake.Open(TIRISFAL)
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Zone(), "", "bottom line on the continent")
  Fake.Cursor(0.45, 0.20)
  Fake.Open(TIRISFAL)
  eq(Fake.Hover(), "", "hover line on the zone map")
  Fake.Close()
  Fake.Cursor()
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Zone(), "", "bottom line on the continent after the map opened again")
end)

Case("the colours follow the player level when the map opens again", function()
  Fake.Open(TIRISFAL)
  Fake.Close()
  Fake.level = 28
  Fake.Open(TIRISFAL)
  eq(Fake.Zone(), "Tirisfal Glades |cff8080805-12|r,\nRuins of Lordaeron |cff40c04015-22|r,\nScarlet Monastery |cffffff0030-46|r", "line at level 28")
end)

Case("the add-on does no work that it does not need", function()
  eq(Fake.hitTests, 0, "map lookups before the map opens")
  Fake.Open(TIRISFAL)
  local hitTests, textChanges = Fake.hitTests, Fake.textChanges
  for _ = 1, 10 do Fake.Frame() end
  eq(Fake.areaTests, 0, "sub-area lookups with the cursor off the map")
  Fake.Cursor(0.5, 0.5)
  for _ = 1, 10 do Fake.Frame() end
  eq(Fake.areaTests, 1, "sub-area lookups while the cursor does not move")
  eq(Fake.hitTests, hitTests, "map lookups on a zone map")
  eq(Fake.textChanges, textChanges, "text changes while the line stays the same")
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.45, 0.20)
  textChanges = Fake.textChanges
  Fake.Cursor(0.46, 0.21)
  eq(Fake.textChanges, textChanges, "text changes while the cursor stays in a zone")
  hitTests = Fake.hitTests
  for _ = 1, 10 do Fake.Frame() end
  eq(Fake.hitTests, hitTests, "map lookups while the cursor does not move")
  eq(Fake.areaTests, 1, "sub-area lookups on a continent map")
  -- The frame is a child of the map, so the game stops it with the map.
  for _, widget in ipairs(Fake.widgets) do
    if widget.scripts.OnUpdate then eq(widget.parent, Fake.container, "parent of the frame") end
  end
end)

Case("results from the game with a wrong shape give no line and no error", function()
  Fake.Open(TIRISFAL)
  eq(Fake.Zone(), "", "line on a zone map")
  Fake.Cursor(0.60, 0.50)
  eq(Fake.Hover(), "", "hover line on a zone map")
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.45, 0.20)
  eq(Fake.Hover(), "", "hover line on a continent map")
end, function() Fake.badInfo = true end)

Case("an error of the game in the zone lookup gives no line and no error", function()
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.45, 0.20)
  eq(Fake.Hover(), "", "hover line on a continent map")
end, function() Fake.hitError = true end)

Case("a map with no ID gives no line and no error", function()
  Fake.Open(nil)
  eq(Fake.Zone() .. Fake.Hover(), "", "lines")
end)
