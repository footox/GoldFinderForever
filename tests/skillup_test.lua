-- Offline tests for the reading of SkillUp Forever's shopping list (Lua 5.1). Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\skillup_test.lua [path to GoldFinder.lua]
-- Loads the block "-- SKILLUP FOREVER" .. "local function SuOwned" with stubbed WoW APIs.

local src = assert(io.open((arg and arg[1]) or "GoldFinder.lua")):read("*a")
local a = assert(src:find("-- SKILLUP FOREVER", 1, true), "start marker")
local b = assert(src:find("-- Profesion del personaje actual que SkillUp", a, true), "end marker")
local chunk = src:sub(a, b - 1) .. "\nreturn SkillUpNeed"

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

local function load(lists)
  local me = {}
  local f = assert(loadstring(chunk))
  local env = setmetatable({
    Cfg = function() return true end,
    Char = function() return me end,
    GetTime = function() return 100 end,
    SkillUpForever = { API = { ShoppingList = function() return lists end } },
  }, { __index = _G })
  env._G = env
  setfenv(f, env)
  return f(), me
end

-- one item in two rows of the same profession (limited vendor stock plus the rest from the auction house)
local need, me = load({
  { profession = "Tailoring", target = 100, items = { { itemID = 1, need = 5 }, { itemID = 2, need = 1 },
    { itemID = 1, need = 7 } } },
})
local e = need(1)
check("two rows of one item are added", e and e.need == 12)
check("the profession is named once", e and table.concat(e.profs, ", ") == "Tailoring")
check("the saved copy names it once", me.suNeed[1].p == "Tailoring" and me.suNeed[1].n == 12)
check("a single row keeps its profession", table.concat(need(2).profs, ", ") == "Tailoring")
check("the tracked profession is saved", me.suTracked.Tailoring == true)

-- one item shared by two professions
need, me = load({
  { profession = "Cooking", target = 50, items = { { itemID = 1, need = 2 } } },
  { profession = "Tailoring", target = 100, items = { { itemID = 1, need = 3 }, { itemID = 1, need = 4 } } },
})
e = need(1)
check("needs of two professions are added", e and e.need == 9)
check("both professions are named, once each", e and table.concat(e.profs, ", ") == "Cooking, Tailoring")
check("the saved copy names both", me.suNeed[1].p == "Cooking, Tailoring")

if failures > 0 then os.exit(1) end
