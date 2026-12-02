-- Bracket: the pure core.
--
-- Each function here gives the same result for the same arguments. No function
-- reads the game API, a frame, or saved state, so tests/core_test.lua can call
-- them without the game. Bracket.lua holds all effects.
--
-- A zone is { min, max, outliers }: `min` and `max` are the level range, and
-- each outlier is { name, min, max }. A zone with no range, such as a city,
-- has only outliers.

local _, ns = ...

local Core = {}
ns.Core = Core

local GREY, GREEN, YELLOW, ORANGE, RED = "808080", "40c040", "ffff00", "ff8040", "ff2020"

--- The difficulty colour of the levels `min` to `max` for a player of
--- `level`, as RRGGBB. The steps are those of the quest colours.
function Core.Colour(level, min, max)
  local above = level < min and min - level or level > max and max - level or 0
  if above >= 5 then return RED end
  if above >= 3 then return ORANGE end
  if above >= -2 then return YELLOW end
  if above >= -7 then return GREEN end
  return GREY
end

--- Puts each dungeon in its zone, and keeps it there if it is an outlier:
--- its full level range is above or below the range of the zone.
--- `zoneAt(map, x, y)` gives the zone at a position on a continent map, or
--- nil. Returns a new table of zones; `data` does not change.
function Core.Place(data, zoneAt)
  local zones = {}
  for id, zone in pairs(data.zones) do
    local copy = { min = zone.min, max = zone.max }
    for i, outlier in ipairs(zone) do copy[i] = outlier end
    zones[id] = copy
  end
  for _, dungeon in ipairs(data.dungeons) do
    local id = dungeon.zone or zoneAt(dungeon.map, dungeon.x, dungeon.y)
    if id then
      local zone = zones[id] or {}
      if not zone.min or dungeon[2] > zone.max or dungeon[3] < zone.min then
        zone[#zone + 1] = dungeon
        zones[id] = zone
      end
    end
  end
  for _, zone in pairs(zones) do
    table.sort(zone, function(a, b)
      if a[2] ~= b[2] then return a[2] < b[2] end
      return a[1] < b[1]
    end)
  end
  return zones
end

local function Levels(min, max)
  return min == max and tostring(min) or min .. "-" .. max
end

--- The text of the levels `min` to `max`, with the colour of their
--- difficulty for `playerLevel`.
function Core.Range(playerLevel, min, max)
  return "|cff" .. Core.Colour(playerLevel, min, max) .. Levels(min, max) .. "|r"
end

--- The coloured level range of the sub-areas `ids`, or nil if `levels`
--- (area ID -> level) has none of them.
function Core.AreaText(levels, ids, playerLevel)
  local min, max
  for _, id in ipairs(ids) do
    local level = levels[id]
    if level then
      min, max = math.min(min or level, level), math.max(max or level, level)
    end
  end
  return min and Core.Range(playerLevel, min, max)
end

--- The line for a zone: its name, its level range, and its outliers. Each
--- range has the colour of its difficulty for `playerLevel`. With no `name`,
--- the line starts with the range. With `width`, the text breaks after a
--- comma, so that no row has more than `width` characters. A part that is
--- longer than `width` gets a row of its own.
function Core.Line(name, zone, playerLevel, width)
  -- Each part is the text a player reads, then the same text with colours.
  local plain, parts = { name }, { name }
  if zone.min then
    local prefix = name and name .. " " or ""
    plain[1] = prefix .. Levels(zone.min, zone.max)
    parts[1] = prefix .. Core.Range(playerLevel, zone.min, zone.max)
  end
  for _, outlier in ipairs(zone) do
    plain[#plain + 1] = outlier[1] .. " " .. Levels(outlier[2], outlier[3])
    parts[#parts + 1] = outlier[1] .. " " .. Core.Range(playerLevel, outlier[2], outlier[3])
  end
  local text, row = "", 0
  for i, part in ipairs(parts) do
    local length = #plain[i]
    if i == 1 then
      row = length
    elseif width and row + 2 + length > width then
      text, row = text .. ",\n", length
    else
      text, row = text .. ", ", row + 2 + length
    end
    text = text .. part
  end
  return text
end
