-- Offline tests for the fonts of the own tracker frame, used without ForeverCore (Lua 5.1). Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\objective_fonts_test.lua
-- Another addon may shrink the game's shared tracker fonts to 1 px (EllesmereUI's quest tracker does): the frame then
-- draws with a normal game font, and goes back to the shared one while it is readable.

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

local function Font(size)
  return { size = size, GetFont = function(self) return "font.ttf", self.size, "" end }
end

local fontStrings
-- a widget that accepts any method; font strings remember their font object and their text
local function Widget()
  local w = {}
  return setmetatable(w, { __index = function(_, k)
    if k == "CreateFontString" then
      return function(_, _, _, template)
        local fs = Widget()
        rawset(fs, "font", template and rawget(_G, template) or nil)
        fontStrings[#fontStrings + 1] = fs
        return fs
      end
    end
    if k == "CreateTexture" then return function() return Widget() end end
    if k == "SetFontObject" then
      return function(self, font) rawset(self, "font", type(font) == "string" and rawget(_G, font) or font) end
    end
    if k == "SetText" then return function(self, text) rawset(self, "text", text) end end
    if k == "GetStringHeight" then return function() return 12 end end
    if k == "GetLeft" then return function() return 100 end end
    if type(k) == "string" and k:match("^%u") then return function() end end
    return nil
  end })
end

-- draws one step with the given shared fonts and returns the font of the header, the entry and its line
local function draw(sharedHeader, sharedLine, again)
  fontStrings = {}
  _G.ObjectiveTrackerHeaderFont, _G.ObjectiveTrackerLineFont = sharedHeader, sharedLine
  _G.GameFontNormal, _G.GameFontNormalSmall, _G.GameFontHighlightSmall = Font(12), Font(10), Font(10)
  _G.ObjectiveTrackerFrame, _G.UIParent = Widget(), Widget()
  _G.CreateFrame = function() return Widget() end
  _G.C_Item = { GetItemInfo = function() return "Thing" end }
  local GF = { UI = { Skin = {} }, L = setmetatable({}, { __index = function(_, k) return k end }),
    ObjectiveBlock = function() return { id = "Cooking", header = "HEADER", lines = { { key = "a", text = "LINE" } } } end }
  assert(loadfile("features/tracker/objectives.lua"))("GoldFinder", GF)
  GF.InitObjectives({ Cfg = function() return nil end })
  GF.UI.Skin.Objectives.refresh({ {} })
  if again then
    again()
    GF.UI.Skin.Objectives.refresh({ {} })
  end
  local byText = {}
  for _, fs in ipairs(fontStrings) do
    if rawget(fs, "text") then byText[rawget(fs, "text")] = rawget(fs, "font") end
  end
  return byText["GoldFinder Forever"], byText["HEADER"], byText["- LINE"]
end

local sharedHeader, sharedLine = Font(14), Font(12)
local head, entry, line = draw(sharedHeader, sharedLine)
check("readable shared header font is used", head == sharedHeader)
check("readable shared line font is used by the entry", entry == sharedLine)
check("readable shared line font is used by the line", line == sharedLine)

head, entry, line = draw(Font(1), Font(1))
check("shrunk header font is replaced", head == _G.GameFontNormal)
check("shrunk line font is replaced in the entry", entry == _G.GameFontNormalSmall)
check("shrunk line font is replaced in the line", line == _G.GameFontHighlightSmall)

head, entry, line = draw(nil, nil)
check("missing header font falls back", head == _G.GameFontNormal)
check("missing line font falls back in the entry", entry == _G.GameFontNormalSmall)
check("missing line font falls back in the line", line == _G.GameFontHighlightSmall)

local shrunkLater, shrunkLine = Font(14), Font(12)
head, entry, line = draw(shrunkLater, shrunkLine, function() shrunkLater.size, shrunkLine.size = 1, 1 end)
check("header shrunk after the first draw is replaced", head == _G.GameFontNormal)
check("line shrunk after the first draw is replaced", entry == _G.GameFontNormalSmall and line == _G.GameFontHighlightSmall)

if failures > 0 then os.exit(1) end
