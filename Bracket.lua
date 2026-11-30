-- Bracket: the edges. Core.lua holds the logic, Data.lua the levels.
--
-- One line of text at the bottom of the world map. On a zone map it is the
-- line of that zone. On a continent map it is the line of the zone below the
-- cursor. The frame is a child of the map, so nothing runs while the map is
-- closed.

local _, ns = ...
local Core, Data = ns.Core, ns.Data

local zones -- zone ID -> zone, made the first time the map shows
local label
-- The zone ID of the line on the map, or nil for no line. OnShow sets it to
-- false: the line is then made again.
local shown

--- The zone at a position on a map, as the game sees it, or nil. An ID that
--- is not a zone in the data has no line, so only the table shape is checked.
local function ZoneAt(map, x, y)
  local info = C_Map.GetMapInfoAtPosition(map, x, y)
  return type(info) == "table" and info.mapID or nil
end

--- The zone whose line the map must show now: the map itself if it is a
--- zone, or else the zone below the cursor.
local function Current()
  local map = WorldMapFrame:GetMapID()
  if not map or zones[map] then return map end
  local container = WorldMapFrame.ScrollContainer
  if container:IsMouseOver() then
    return ZoneAt(map, container:GetNormalizedCursorPosition())
  end
end

local function OnUpdate()
  zones = zones or Core.Place(Data, ZoneAt)
  local id = Current()
  if id == shown then return end
  shown = id
  local zone, info = zones[id], id and C_Map.GetMapInfo(id)
  if zone and type(info) == "table" and type(info.name) == "string" then
    label:SetText(Core.Line(info.name, zone, UnitLevel("player")))
  else
    label:SetText("")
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
  label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
  label:SetPoint("BOTTOM", frame, "BOTTOM", 0, 14)
  local font, size = label:GetFont()
  label:SetFont(font, size, "OUTLINE")
  frame:SetScript("OnUpdate", OnUpdate)
  -- A new level changes the colours: make the line again when the map opens.
  frame:SetScript("OnShow", function() shown = false end)
end)
