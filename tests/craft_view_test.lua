-- Offline tests for the Craft view container (Lua 5.1): what it buys, counts and says. Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\craft_view_test.lua

local GF = { UI = { Skin = { Route = {} } }, CALLER = "test" }
do
  local env = setmetatable({}, { __index = _G })
  env.GetLocale = function() return "enUS" end
  for _, f in ipairs({ "core/locale.lua", "locales/enUS.lua" }) do
    local chunk = assert(loadfile(f))
    setfenv(chunk, env); chunk("GoldFinder", GF)
  end
end
assert(loadfile("core/craft_deals.lua"))("GoldFinder", GF)
GF.Cfg = function() return 1 end
GF.UI.Skin.Route.CraftProfit = function() return { outVal = 1000, viaAH = true } end

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

-- item 10: output; 20: never seen anywhere (guessed price); 30: sold by a vendor the player has visited
local function view(opt)
  local s = {}
  local env = setmetatable({ C_Item = { GetItemInfo = function(id) return "item" .. id end } }, { __index = _G })
  local chunk = assert(loadfile("features/auction/craft.lua")); setfenv(chunk, env); chunk("GoldFinder", GF)
  local days = { h = { ["1"] = 1100, ["2"] = 1100, ["3"] = 1100 } }
  local v = GF.InitCraftView({
    AH_CUT = 0.05,
    BuyPrice = function(id) if id == 20 then return 100, true end return 50, false end,
    Char = function() return { prof = { Leatherworking = { crafts = { Thing = { o = 10, q = 1, r = opt.mats } } } } } end,
    History = function(id) if id == 10 then return days end return nil end,
    ItemLink = function(id) return "link" .. id end, Money = function(c) return c .. "c" end,
    ProfOn = function() return true end, RefPrice = function() return nil end, SellQty = function() return 0 end,
    SendShoppingList = function(list) s.list = list end,
    TSMValue = function(src) if src:find("SaleRate") then return 250 end return opt.sold end,
    VendorBuy = function(id) if id == 30 then return 50 end end, VendorPrice = function() return 0 end,
  })
  v.Show({ list = { setHeaders = function() end, setC1Width = function() end, setC2Width = function() end,
    setRows = function(rows) s.row = rows[1] end } })
  if s.row.actions then s.row.actions[1][2]() end
  return s
end

local s = view({ mats = { { 20, 1 }, { 30, 3 } }, sold = 600 })
check("a material with a guessed price goes to the shopping list", s.list and #s.list == 1 and s.list[1].id == 20)
check("the tooltip still says the price is guessed", s.row.reason:find("guessed vendor price", 1, true) ~= nil)
check("a guessed price does not count as a saved day", s.row.c1:sub(1, 1) == "-")
check("under one sale a day is not shown as zero", s.row.reason:find("0.6 sold a day", 1, true) ~= nil)

s = view({ mats = { { 30, 3 } }, sold = 12600 })
check("a recorded vendor material is not listed", s.list == nil)
check("with every price known the days count", s.row.c1:sub(1, 3) == "3/3")
check("ten or more sales a day show whole", s.row.reason:find("12 sold a day", 1, true) ~= nil)

if failures > 0 then print(failures .. " FAILED"); os.exit(1) end
print("ALL PASS")
