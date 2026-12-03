-- Bracket: the edges. Core.lua holds the logic, Data.lua the levels.
--
-- Two lines of text on the world map. The hover line is below the game's
-- name of the place at the cursor: a zone on a continent map, a discovered
-- sub-area on a zone map. The zone line is at the bottom of a zone map. The
-- frame is a child of the map, so nothing runs while the map is closed.
--
-- The global `Bracket` is for other add-ons: `Bracket.AreaText(ids)` gives
-- the coloured level range of sub-areas, for a tooltip. `Bracket.HoverLine()`
-- gives the hover line, so another add-on can put a line below it.

local _, ns = ...
local Core, Data = ns.Core, ns.Data

local zones -- zone ID -> zone, made the first time the map shows
local hoverLine, zoneLine
-- The zone ID and the sub-area level of the lines on the map (nil for
-- none), and the map they are on. OnShow sets the zone to false: the lines
-- are then made again.
local shown, shownArea, shownOn
-- The map and the cursor position of the last frame. With no change, a frame
-- does no work.
local seenMap, seenX, seenY = false, nil, nil

-- A row of the zone line has at most this many characters, so the line stays
-- clear of the texts and buttons in the corners of the map.
local ZONE_LINE_WIDTH = 42

--- The zone at a position on a map, as the game sees it, or nil. An error
--- of the game, or a result with a wrong shape, is ignored.
local function ZoneAt(map, x, y)
  local ok, info = pcall(C_Map.GetMapInfoAtPosition, map, x, y)
  return ok and type(info) == "table" and type(info.mapID) == "number" and info.mapID or nil
end

--- The level of the discovered sub-area at a position on a zone map, or nil.
--- The game gives no sub-area that the player did not discover.
local function AreaLevelAt(map, x, y)
  local ok, ids = pcall(C_MapExplorationInfo.GetExploredAreaIDsAtPosition, map, CreateVector2D(x, y))
  for _, id in ipairs(ok and type(ids) == "table" and ids or {}) do
    if Data.areas[id] then return Data.areas[id] end
  end
end

local function OnUpdate()
  local container = WorldMapFrame.ScrollContainer
  local map = WorldMapFrame:GetMapID()
  local x, y
  if container:IsMouseOver() then x, y = container:GetNormalizedCursorPosition() end
  if map == seenMap and x == seenX and y == seenY then return end
  seenMap, seenX, seenY = map, x, y
  zones = zones or Core.Place(Data, ZoneAt)
  local id, area = map, nil
  if map and zones[map] then
    area = x and AreaLevelAt(map, x, y) or nil
  else
    -- A map that is not a zone in the data shows the zone below the cursor.
    id = map and x and ZoneAt(map, x, y) or nil
  end
  if id == shown and area == shownArea and map == shownOn then return end
  shown, shownArea, shownOn = id, area, map
  local zone, level = zones[id], UnitLevel("player")
  local info = zone and id == map and C_Map.GetMapInfo(id)
  -- The game shows the name of the place at the cursor, so the hover line has none.
  hoverLine:SetText(area and Core.Range(level, area, area) or zone and id ~= map and Core.Line(nil, zone, level) or "")
  zoneLine:SetText(type(info) == "table" and type(info.name) == "string"
    and Core.Line(info.name, zone, level, ZONE_LINE_WIDTH) or "")
end

--- The game's text for the name of the area at the cursor, or nil if this
--- client does not have it in the expected place.
local function AreaName()
  for provider in pairs(type(WorldMapFrame.dataProviders) == "table" and WorldMapFrame.dataProviders or {}) do
    local area = type(provider) == "table" and provider.Label
    if type(area) == "table" and type(area.Name) == "table" and area.Name.GetText then
      return area.Name
    end
  end
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:SetScript("OnEvent", function(self, event)
  self:UnregisterEvent(event)
  local container = WorldMapFrame.ScrollContainer
  local frame = CreateFrame("Frame", nil, container)
  frame:SetAllPoints(container)
  frame:SetFrameLevel(container:GetFrameLevel() + 600) -- above the map pins
  local function NewLine(...)
    local line = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    line:SetPoint(...)
    local font, size = line:GetFont()
    line:SetFont(font, size, "OUTLINE")
    line:SetJustifyH("CENTER")
    return line
  end
  local name = AreaName()
  if name then
    hoverLine = NewLine("TOP", name, "BOTTOM", 0, -4)
  else
    hoverLine = NewLine("TOP", frame, "TOP", 0, -56)
  end
  zoneLine = NewLine("BOTTOM", frame, "BOTTOM", 0, 14)
  frame:SetScript("OnUpdate", OnUpdate)
  -- A new level changes the colours: make the line again when the map opens.
  frame:SetScript("OnShow", function() shown, seenMap = false, false end)
end)

Bracket = {
  --- The hover line, or nil before login. Another add-on can put its own
  --- line below it.
  HoverLine = function() return hoverLine end,
  --- The coloured level range of the sub-areas with the AreaTable IDs `ids`
  --- (a list), for the level of the player, or nil if no ID has a level.
  AreaText = function(ids)
    return type(ids) == "table" and Core.AreaText(Data.areas, ids, UnitLevel("player")) or nil
  end,
}
