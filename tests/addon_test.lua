-- Runs the full add-on, with the real data, on a fake game API and checks
-- what a player sees: the line on the world map.

local H = dofile("tests/helpers.lua")
local Fake = dofile("tests/fake_game.lua")
local eq = H.eq

local AZEROTH, KALIMDOR, EASTERN_KINGDOMS = 947, 1414, 1415
local TIRISFAL, WESTFALL, STORMWIND, IRONFORGE = 1420, 1436, 1453, 1455

local TIRISFAL_LINE = "Tirisfal Glades |cffffff005-12|r, Scarlet Monastery |cffff202030|r"

--- Runs one case in a fresh game, with the map of a part of the Eastern
--- Kingdoms: Tirisfal Glades in the north, Stormwind City and Westfall in
--- the south. `beforeLogin` runs after the add-on files load.
local function Case(name, body, beforeLogin)
  Fake.Install()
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

Case("a zone map shows the range and the dungeon that is much higher", function()
  Fake.Open(TIRISFAL)
  eq(Fake.Text(), TIRISFAL_LINE, "line")
end)

Case("a dungeon near the range of its zone is not on the line", function()
  Fake.Open(WESTFALL) -- Deadmines is 16
  eq(Fake.Text(), "Westfall |cffffff009-18|r", "line")
end)

Case("a city shows only its dungeon", function()
  Fake.level = 30
  Fake.Open(STORMWIND)
  eq(Fake.Text(), "Stormwind City, Stormwind Stockade |cff40c04023|r", "line")
end)

Case("a continent map shows the zone below the cursor", function()
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Text(), "", "line with the cursor off the map")
  Fake.Cursor(0.45, 0.20)
  eq(Fake.Text(), TIRISFAL_LINE, "line on Tirisfal Glades")
  Fake.Cursor(0.40, 0.80)
  eq(Fake.Text(), "Westfall |cffffff009-18|r", "line on Westfall")
  Fake.Cursor(0.90, 0.90)
  eq(Fake.Text(), "", "line on the sea")
  Fake.Cursor(0.45, 0.20)
  Fake.Cursor()
  eq(Fake.Text(), "", "line after the cursor left the map")
end)

Case("a zone with no levels and no dungeon shows no line", function()
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.47, 0.51)
  eq(Fake.Text(), "", "line on Ironforge")
  Fake.Open(IRONFORGE)
  eq(Fake.Text(), "", "line on the map of Ironforge")
  Fake.Open(AZEROTH)
  Fake.Cursor(0.80, 0.50)
  eq(Fake.Text(), "", "line on a continent of the world map")
end)

Case("the line goes away when the map changes to one with no line", function()
  Fake.Open(TIRISFAL)
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Text(), "", "line on the continent")
  Fake.Open(TIRISFAL)
  Fake.Close()
  Fake.Open(EASTERN_KINGDOMS)
  eq(Fake.Text(), "", "line on the continent after the map opened again")
end)

Case("the colours follow the player level when the map opens again", function()
  Fake.Open(TIRISFAL)
  Fake.Close()
  Fake.level = 28
  Fake.Open(TIRISFAL)
  eq(Fake.Text(), "Tirisfal Glades |cff8080805-12|r, Scarlet Monastery |cffffff0030|r", "line at level 28")
end)

Case("the add-on does no work that it does not need", function()
  eq(Fake.hitTests, 0, "map lookups before the map opens")
  Fake.Open(TIRISFAL)
  local hitTests, textChanges = Fake.hitTests, Fake.textChanges
  for _ = 1, 10 do Fake.Frame() end
  Fake.Cursor(0.5, 0.5)
  eq(Fake.hitTests, hitTests, "map lookups on a zone map")
  eq(Fake.textChanges, textChanges, "text changes while the line stays the same")
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.45, 0.20)
  textChanges = Fake.textChanges
  Fake.Cursor(0.46, 0.21)
  eq(Fake.textChanges, textChanges, "text changes while the cursor stays in a zone")
  -- The frame is a child of the map, so the game stops it with the map.
  for _, widget in ipairs(Fake.widgets) do
    if widget.scripts.OnUpdate then eq(widget.parent, Fake.container, "parent of the frame") end
  end
end)

Case("results from the game with a wrong shape give no line and no error", function()
  Fake.Open(TIRISFAL)
  eq(Fake.Text(), "", "line on a zone map")
  Fake.Open(EASTERN_KINGDOMS)
  Fake.Cursor(0.45, 0.20)
  eq(Fake.Text(), "", "line on a continent map")
end, function() Fake.badInfo = true end)

Case("a map with no ID gives no line and no error", function()
  Fake.Open(nil)
  eq(Fake.Text(), "", "line")
end)
