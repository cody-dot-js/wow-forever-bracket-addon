-- A small fake of the WoW API, enough to run the add-on outside the game.
-- It is the edge of the test. A test sets what the game would report (the map
-- shown, the cursor, the zone at a map position, the player level) and reads
-- what a player would see: the text of the two lines on the map, and what
-- each line is attached to.
--
-- Strict globals are on while the add-on runs: a read or a write of a global
-- that the fake does not define is an error. A frame method that the fake
-- does not know is an error too. This catches a leaked local and a wrong API
-- name on each path the tests run.

local Fake = {}

local methods = {}
function methods:SetScript(what, fn) self.scripts[what] = fn end
function methods:RegisterEvent(event) self.events[event] = true end
function methods:UnregisterEvent(event) self.events[event] = nil end
function methods:GetFrameLevel() return 1 end
function methods:GetFont() return "font", 14 end
function methods:SetText(text)
  self.text = text
  Fake.textChanges = Fake.textChanges + 1
end
function methods:GetText() return self.text end
function methods:CreateFontString()
  local widget = Fake.New("FontString", self)
  Fake.lines[#Fake.lines + 1] = widget
  return widget
end
function methods:SetPoint(point, relativeTo, relativePoint)
  self.point, self.relativeTo, self.relativePoint = point, relativeTo, relativePoint
end
-- Layout and style calls have no result that a test reads.
for _, name in ipairs({ "SetAllPoints", "SetFrameLevel", "SetFont", "SetJustifyH" }) do
  methods[name] = function() end
end

function Fake.New(kind, parent)
  local widget = { kind = kind, parent = parent or false, scripts = {}, events = {} }
  Fake.widgets[#Fake.widgets + 1] = widget
  return setmetatable(widget, { __index = function(_, key)
    return methods[key] or error("unknown frame method: " .. tostring(key), 2)
  end })
end

--- Installs the fake API as globals. With `noAreaName`, the client does not
--- have the game's area name where the add-on looks for it.
function Fake.Install(noAreaName)
  Fake.widgets = {}
  Fake.lines = {}        -- the font strings of the add-on, in the order made
  Fake.textChanges = 0   -- calls of SetText
  Fake.hitTests = 0      -- calls of C_Map.GetMapInfoAtPosition
  Fake.open = false      -- the world map is open
  Fake.mapID = nil       -- the map shown
  Fake.cursor = nil      -- { x, y } normalized, or nil when off the map
  Fake.level = 1         -- the player level
  Fake.names = {}        -- map ID -> name
  Fake.regions = {}      -- { map, x0, y0, x1, y1, id }: the zone at a map position
  Fake.badInfo = false   -- the game gives results with a wrong shape
  Fake.hitError = false  -- C_Map.GetMapInfoAtPosition gives an error
  Fake.areas = {}        -- { map, x0, y0, x1, y1, ids }: the discovered sub-areas at a map position
  Fake.areaTests = 0     -- calls of C_MapExplorationInfo.GetExploredAreaIDsAtPosition

  local container = Fake.New("Frame")
  function container:IsMouseOver() return Fake.cursor ~= nil end
  function container:GetNormalizedCursorPosition() return Fake.cursor[1], Fake.cursor[2] end
  Fake.container = container

  -- The game's label for the area at the cursor: a part of a data provider.
  Fake.areaName = Fake.New("FontString")
  local providers = { [{}] = true, [{ Label = { Name = Fake.areaName } }] = true }

  local globals = {
    WorldMapFrame = {
      ScrollContainer = container,
      dataProviders = not noAreaName and providers or nil,
      GetMapID = function() return Fake.mapID end,
    },
    CreateFrame = function(kind, _, parent) return Fake.New(kind, parent) end,
    UnitLevel = function(unit)
      assert(unit == "player")
      return Fake.level
    end,
    CreateVector2D = function(x, y) return { x = x, y = y } end,
    C_MapExplorationInfo = {
      GetExploredAreaIDsAtPosition = function(map, position)
        Fake.areaTests = Fake.areaTests + 1
        if Fake.badInfo then return "?" end
        for _, r in ipairs(Fake.areas) do
          if r[1] == map and position.x >= r[2] and position.y >= r[3] and position.x <= r[4] and position.y <= r[5] then
            return r[6]
          end
        end
        return nil
      end,
    },
    C_Map = {
      GetMapInfo = function(id)
        if Fake.badInfo then return "?" end
        return Fake.names[id] and { mapID = id, name = Fake.names[id] } or nil
      end,
      GetMapInfoAtPosition = function(map, x, y)
        Fake.hitTests = Fake.hitTests + 1
        if Fake.badInfo then return { mapID = "?" } end
        if Fake.hitError then error("the game refuses the position") end
        for _, r in ipairs(Fake.regions) do
          if r[1] == map and x >= r[2] and y >= r[3] and x <= r[4] and y <= r[5] then
            return { mapID = r[6], name = Fake.names[r[6]] }
          end
        end
        return nil
      end,
    },
  }
  for key, value in pairs(globals) do
    rawset(_G, key, value)
  end
  setmetatable(_G, {
    __index = function(_, key) error("read of an undefined global: " .. tostring(key), 2) end,
    -- `Bracket` is the one global of the add-on.
    __newindex = function(_, key, value)
      if key ~= "Bracket" then error("write of an unexpected global: " .. tostring(key), 2) end
      rawset(_G, key, value)
    end,
  })
end

--- Removes the strict mode, for the next test.
function Fake.Uninstall()
  setmetatable(_G, nil)
  Bracket = nil
end

--- Sends a game event to each frame that registered it.
function Fake.Event(event)
  for _, widget in ipairs(Fake.widgets) do
    if widget.events[event] and widget.scripts.OnEvent then widget.scripts.OnEvent(widget, event) end
  end
end

local function Run(script)
  for _, widget in ipairs(Fake.widgets) do
    -- A frame runs its scripts only while its parents are shown.
    if widget.scripts[script] and widget.parent == Fake.container then widget.scripts[script](widget, 0.016) end
  end
end

--- Opens the world map on a map.
function Fake.Open(mapID)
  Fake.mapID = mapID
  if not Fake.open then
    Fake.open = true
    Run("OnShow")
  end
  Fake.Frame()
end

function Fake.Close()
  Fake.open = false
end

--- Runs one frame: each OnUpdate script of a frame on the open map.
function Fake.Frame()
  if Fake.open then Run("OnUpdate") end
end

--- Moves the cursor to a map position, or off the map with no arguments.
function Fake.Cursor(x, y)
  Fake.cursor = x and { x, y } or nil
  Fake.Frame()
end

local function Line(point)
  for _, line in ipairs(Fake.lines) do
    if line.point == point then return line end
  end
  error("no line at " .. point)
end

--- The line for the zone at the cursor, and its text.
function Fake.HoverLine() return Line("TOP") end
function Fake.Hover() return Fake.HoverLine().text or "" end

--- The text of the line at the bottom of a zone map.
function Fake.Zone() return Line("BOTTOM").text or "" end

return Fake
