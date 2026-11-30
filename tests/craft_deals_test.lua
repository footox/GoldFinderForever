-- Offline tests for the Craft view of the auction house tab (Lua 5.1): is it worth buying the materials and
-- crafting? Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\craft_deals_test.lua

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
local L = GF.L

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

-- 1. the plan of one recipe (Cured Heavy Hide: 1 hide at the auction house, 3 salt from the vendor)
local function deal(t)
  t.value = t.value or 1181
  t.mats = t.mats or { { id = 4235, qty = 1, price = 865 }, { id = 4289, qty = 3, price = 50, vendor = true } }
  t.goal = t.goal or 10000
  t.won, t.total = t.won or 7, t.total or 10
  return GF.CraftDeal(t)
end
local p = deal({})
check("cost, gain and crafts for the goal", p.cost == 1015 and p.gain == 166 and p.n == 61)
check("what you invest", p.invest == 61 * 1015)
check("highest price per material with no loss", p.mats[1].max == 1031 and p.mats[2].max == 105)
check("worth it", p.code == "good")
check("a bigger goal asks for more crafts", deal({ goal = 20000 }).n == 121)
p = deal({ value = 1000 })
check("no gain: not worth it, no quantity", p.code == "loss" and p.n == nil and p.invest == nil)
p = deal({ mats = { { id = 1, qty = 2 } } })
check("a material without price: no verdict", p.code == "noprice" and p.gain == nil)
check("under 3 days of history: few data", deal({ won = 2, total = 2 }).code == "few")
check("losing at the reference price: only tight", deal({ refValue = 900 }).code == "tight")
check("winning at the reference price: worth it", deal({ refValue = 1100 }).code == "good")
check("losing on most days: only tight", deal({ won = 4 }).code == "tight")
check("an estimated material price: only tight",
  deal({ mats = { { id = 1, qty = 1, price = 100, vendor = true, estimated = true } } }).code == "tight")

-- 2. days of the saved history that made a profit
local out = { h = { ["1"] = 1200, ["2"] = 1100, ["3"] = 1300, ["4"] = 1300 }, l = { ["2"] = 900 } }
local hide = { h = { ["1"] = 800, ["2"] = 800, ["3"] = 900 } }
local won, total = GF.CraftDays({ q = 1, vendor = 225, sellable = true, cut = 0.05, out = out,
  mats = { { qty = 1, entry = hide }, { qty = 3, vendor = 50 } } })
-- day 1: 1140 - 950 wins; day 2 (low 900): 855 - 950 loses; day 3: 1235 - 1050 wins; day 4: no hide price
check("days with a gain, over the days with every price", won == 2 and total == 3)
won, total = GF.CraftDays({ q = 2, vendor = 600, sellable = false, cut = 0.05, out = out,
  mats = { { qty = 1, entry = hide } } })
check("an item that cannot be auctioned is valued at the vendor", won == 3 and total == 3)
won, total = GF.CraftDays({ q = 1, vendor = 0, sellable = true, cut = 0.05, mats = {} })
check("no history: no days", won == 0 and total == 0)
for _, none in ipairs({ false, { h = {} } }) do
  won, total = GF.CraftDays({ q = 1, vendor = 225, sellable = true, cut = 0.05, out = none or nil,
    mats = { { qty = 1, entry = hide } } })
  check("a sellable item without saved prices: no days", won == 0 and total == 0)
end
check("gaining on exactly half of the days is not most days", deal({ won = 5 }).code == "tight")
check("gaining on just over half of the days is", deal({ won = 6 }).code == "good")

-- 3. order: verdict first, then gain weighted by the sale rate
local function row(code, gain, rate) return { code = code, gain = gain, saleRate = rate } end
local rows = {
  row("loss", -5), row("tight", 900, 0.9), row("good", 191, 0.392), row("good", 168), row("good", 191, 0.487),
  row("noprice"), row("few", 500, 0.5),
}
table.sort(rows, GF.CraftDealLess)
local order = {}
for _, r in ipairs(rows) do order[#order + 1] = r.code .. ":" .. tostring(r.saleRate or r.gain) end
check("worth it, tight, few data, not worth it, no price; better sellers first: " .. table.concat(order, " "),
  table.concat(order, " ") == "good:0.487 good:0.392 good:168 tight:0.9 few:0.5 loss:-5 noprice:nil")

-- a sale to the vendor is sure: it weighs as a sale rate of 100%
rows = { row("good", 150, 0.5), { code = "good", gain = 100, byVendor = true }, row("good", 300) }
table.sort(rows, GF.CraftDealLess)
check("a vendor sale ranks as a sure sale", rows[1].byVendor and rows[2].gain == 150 and rows[3].gain == 300)

-- 4. the view
local function setup(opt)
  local s = { lists = {} }
  local env = setmetatable({}, { __index = _G })
  env.C_Item = { GetItemInfo = function(id) return "Item" .. id end }
  local chunk = assert(loadfile("features/auction/craft.lua"))
  setfenv(chunk, env); chunk("GoldFinder", GF)
  GF.UI.Skin.Route.CraftProfit = function(cr)
    return { outVal = cr.o == 4236 and 1181 or 100, viaAH = not opt.unlisted }
  end
  GF.Cfg = function(k) return ({ craftGoal = opt.goal or 1 })[k] end
  local prices = { [4235] = 865, [4289] = 50, [1] = 500 }
  local view = GF.InitCraftView({
    AH_CUT = 0.05,
    Char = function() return { prof = {
      Leatherworking = { crafts = {
        Cured = { o = 4236, r = { { 4235, 1 }, { 4289, 3 } }, q = 1 },
        Bad = { o = 2, r = { { 1, 1 } }, q = 1 },
      } },
      Off = { crafts = { Hidden = { o = 3, r = { { 1, 1 } } } } },
    } } end,
    ProfOn = function(prof) return prof ~= "Off" end,
    BuyPrice = function(id) return prices[id], false end,
    VendorBuy = function(id) return id == 4289 and 50 or nil end,
    VendorPrice = function(id) return opt.vendorPays and id == 4236 and opt.vendorPays or 0 end,
    SellQty = function(id) return id == 4235 and 11 or 0 end,
    RefPrice = function() return nil end,
    TSMValue = function(src, id)
      if not opt.tsm or id ~= 4236 then return nil end
      return src:find("SaleRate") and 757 or 359575
    end,
    History = function(id)
      if id == 4236 and not opt.noOutHistory then return { h = { ["1"] = 1200, ["2"] = 1200, ["3"] = 1200 } } end
      if id == 4235 then return { h = { ["1"] = 800, ["2"] = 800, ["3"] = 800 } } end
    end,
    Money = function(c) return c .. "c" end,
    ItemLink = function(id) return "item:" .. id end,
    SendShoppingList = function(mats, name) s.lists[#s.lists + 1] = { mats = mats, name = name } end,
  })
  local ui = { list = {
    setHeaders = function(...) s.headers = { ... } end,
    setC1Width = function(px) s.width = px end,
    setC2Width = function(px) s.width2 = px end,
    setRows = function(r, empty) s.rows, s.empty = r, empty end,
  } }
  view.Show(ui)
  return s
end

local s = setup({ tsm = true })
local r = s.rows[1]
check("headers", s.headers[1] == L["win.hCraft"] and s.headers[2] == L["win.hDaysRate"]
  and s.headers[3] == L["win.hGoal"] and s.headers[4] == L["win.hProfitEa"])
check("the profitable recipe first, switched-off professions left out", #s.rows == 2 and r.id == 4236)
-- the name keeps the whole column: the verdict is its colour, written out in the tooltip
check("the name is the item, coloured by the verdict", r.name == "|cff40c040Item4236|r")
check("the verdict is written in the tooltip", r.reason:find(L["craft.good"], 1, true) ~= nil)
check("a losing recipe is red", s.rows[2].name == "|cffff6666Item2|r")
check("narrow number columns", s.width == 76 and s.width2 == 56)
check("days and sale rate", r.c1 == "3/3 76%")
check("crafts for 1 gold", r.c2 == "x61")
check("gain per craft", r.c3:find("+166c", 1, true) ~= nil)
check("the tooltip says what to buy and the highest price",
  r.reason:find("61 x Item4235", 1, true) and r.reason:find("1031c", 1, true) and r.reason:find("183 x Item4289", 1, true))
check("the tooltip gives the investment and the sales", r.reason:find("61915c", 1, true) and r.reason:find("359", 1, true))
r.actions[1][2]()
local l = s.lists[1]
check("List sends only what is bought at the auction house, minus what is spare",
  l and l.name == "GoldFinder - Craft" and #l.mats == 1 and l.mats[1].id == 4235 and l.mats[1].need == 61
  and l.mats[1].have == 11)
check("a losing recipe has no List button", s.rows[2].c2 == "-" and not s.rows[2].actions)

s = setup({ goal = 2 })
check("without TradeSkillMaster: only the days", s.headers[2] == L["win.hDays"] and s.rows[1].c1 == "3/3"
  and s.rows[1].reason:find(L["craft.tip.noSales"], 1, true))
check("narrower still without sales data", s.width == 60 and s.width2 == 56)
check("the goal option changes the quantity", s.rows[1].c2 == "x121")

-- 5. the vendor pays at least what the auction house would leave: the sale is to the vendor
local format = string.format
local function has(row_, text) return row_.reason:find(text, 1, true) ~= nil end
r = setup({ tsm = true }).rows[1]
check("an auction sale speaks of the cut", has(r, format(L["craft.tip.numbers"], "1015c", "1181c", "+166c"))
  and has(r, L["craft.tip.warn"]))
for _, opt in ipairs({ { tsm = true, vendorPays = 1181 }, { tsm = true, vendorPays = 1181, unlisted = true } }) do
  local tag = opt.unlisted and " (not auctionable)" or ""
  s = setup(opt)
  r = s.rows[1]
  check("vendor sale: the column says vendor, not the sale rate" .. tag,
    r.c1 == "3/3 " .. L["craft.sellVendor"])
  -- the word takes its room from the goal column, so the two together stay at 132 and the names keep theirs
  check("vendor sale: wider column for the word, same room for the name" .. tag,
    s.width == 84 and s.width2 == 48)
  check("vendor sale: what the vendor pays, no cut" .. tag,
    has(r, format(L["craft.tip.numbersVendor"], "1015c", "1181c", "+166c")) and not has(r, "after the cut"))
  check("vendor sale: no sales figures and no deposit warning" .. tag,
    not has(r, "TradeSkillMaster") and not has(r, L["craft.tip.warn"]))
  check("vendor sale: still warns about the listing of what is bought" .. tag, has(r, L["craft.tip.warnVendor"]))
  check("vendor sale: List still there" .. tag, r.actions ~= nil)
end

-- 6. no saved prices of the crafted item
r = setup({ noOutHistory = true }).rows[1]
check("auction sale without saved prices: few data", r.c1 == "-" and has(r, L["craft.few"]))
r = setup({ noOutHistory = true, vendorPays = 1181 }).rows[1]
check("vendor sale needs no saved prices of the item", r.c1 == "3/3 " .. L["craft.sellVendor"])

if failures > 0 then print(failures .. " FAILED"); os.exit(1) end
print("ALL PASS")
