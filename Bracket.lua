-- Bracket: the edges. Core.lua holds the logic, Data.lua the levels.
--
-- Two lines of text on the world map, and only one has text at a time. On a
-- continent map, the line is below the game's name of the zone at the cursor.
-- On a zone map, the line is at the bottom. The frame is a child of the map,
-- so nothing runs while the map is closed.

local _, ns = ...
local Core, Data = ns.Core, ns.Data

local zones -- zone ID -> zone, made the first time the map shows
local hoverLine, zoneLine
-- The zone ID of the line on the map (nil for no line), and the map it is
-- on. OnShow sets the zone to false: the line is then made again.
local shown, shownOn

--- The zone at a position on a map, as the game sees it, or nil. A result
--- from the game with a wrong shape is ignored.
local function ZoneAt(map, x, y)
  local info = C_Map.GetMapInfoAtPosition(map, x, y)
  return type(info) == "table" and type(info.mapID) == "number" and info.mapID or nil
end

local function OnUpdate()
  zones = zones or Core.Place(Data, ZoneAt)
  local map = WorldMapFrame:GetMapID()
  local id = map
  -- A map that is not a zone in the data shows the zone below the cursor.
  if map and not zones[map] then
    local container = WorldMapFrame.ScrollContainer
    id = container:IsMouseOver() and ZoneAt(map, container:GetNormalizedCursorPosition()) or nil
  end
  if id == shown and map == shownOn then return end
  shown, shownOn = id, map
  local zone, level = zones[id], UnitLevel("player")
  local info = zone and id == map and C_Map.GetMapInfo(id)
  -- The game shows the name of the zone at the cursor, so the hover line has none.
  hoverLine:SetText(zone and id ~= map and Core.Line(nil, zone, level) or "")
  zoneLine:SetText(type(info) == "table" and type(info.name) == "string" and Core.Line(info.name, zone, level) or "")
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
  frame:SetScript("OnShow", function() shown = false end)
end)
