-- Offline tests for whole-silver posting (Lua 5.1). Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\auction_silver_test.lua
-- The client refuses copper in some buyouts: AuctionPlan then gives a whole-silver price, and the button asks for it
-- when the client has no copper values or the item is not a commodity.

local GF = {}
for _, path in ipairs({ "core/locale.lua", "locales/enUS.lua", "core/auction.lua" }) do
  local f = assert(loadfile(path))
  setfenv(f, setmetatable({}, { __index = _G }))
  f("GoldFinder", GF)
end

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end
local function plan(t)
  t.money = function(c) return c .. "c" end
  t.available = t.available or 3
  return GF.AuctionPlan(t)
end
local function says(p, text) return p.reason:find(text, 1, true) ~= nil end

local p = plan({ lowest = 950, market = 1000, silver = true })
check("undercut price is rounded down to silver", p.post and p.unit == 900)
check("the reason compares the rounded price", says(p, "50c below the cheapest (950c)") and says(p, "whole silver"))
p = plan({ lowest = 950, market = 1000 })
check("without the flag copper is kept", p.post and p.unit == 949 and not says(p, "whole silver"))
p = plan({ lowest = 901, market = 1000, silver = true })
check("a price already in silver is not marked", p.post and p.unit == 900 and not says(p, "whole silver"))
p = plan({ lowest = 650, market = 1050, silver = true })
-- minimum 630: rounding 649 down to 600 would break it, so the next silver over the minimum is used
check("never under the minimum", p.post and p.unit == 700)
check("a price over the cheapest says so", says(p, "50c above the cheapest (650c)"))
p = plan({ lowest = 3000, market = 1050, silver = true })
check("the normal price is rounded too", p.post and p.unit == 1000)
p = plan({ lowest = 80, market = 90, silver = true })
check("never under one silver", p.post and p.unit == 100)
p = plan({ lowest = 500, market = 1000, silver = true })
check("a refused plan stays refused", not p.post and p.code == "belowMin")

-- the button: what is really sent to the auction house
local function post(opt)
  local sent
  local env = setmetatable({}, { __index = _G })
  env._G = env
  local function frame() return { RegisterEvent = function() end, SetScript = function() end } end
  env.CreateFrame = frame
  env.GetTime = function() return 100 end
  env.C_Timer = { After = function() end }
  env.Enum = { ItemCommodityStatus = { Commodity = 2 } }
  env.AuctionHouseFrame = { IsShown = function() return true end }
  env.ItemLocation = { CreateFromBagAndSlot = function() return { IsValid = function() return true end } end }
  env.C_Item = { GetItemInfo = function() return "Thing" end,
    GetItemInfoInstant = function() return 1, nil, nil, nil, nil, 9 end }
  env.C_AuctionHouse = {
    IsSellItemValid = function() return true end,
    GetItemCommodityStatus = function() return opt.commodity and 2 or 1 end,
    PostItem = function(_, _, _, _, buyout) sent = buyout end,
    PostCommodity = function(_, _, _, unit) sent = unit end,
  }
  if opt.copper ~= nil then env.C_AuctionHouse.SupportsCopperValues = function() return opt.copper end end
  local G = { UI = { Skin = {}, instances = {} }, L = GF.L, CALLER = "test", AH_CUT = 0.05,
    AuctionPlan = GF.AuctionPlan, AuctionNeedsLive = GF.AuctionNeedsLive,
    BagApiReady = function() return true end,
    BagSlots = function() return { { id = 1, bag = 0, slot = 1 } } end }
  local f = assert(loadfile("features/auction/post.lua"))
  setfenv(f, env)
  f("GoldFinder", G)
  G.InitAuction({
    Cfg = function(k) return ({ postRefreshMin = 0, postUndercut = 1 })[k] end,
    AHApi = function() return { GetAuctionPriceByItemID = function() return 950 end } end,
    TSMValue = function(src) return src == "DBMarket" and 1000 or nil end,
    RefPrice = function() return nil end, SellQty = function() return 1 end,
    VendorPrice = function() return 0 end, Money = function(c) return c .. "c" end,
    Print = function() end, BankerName = function() return "" end,
  })
  G.UI.Skin.Auction.Post(1)
  return sent
end

check("a single item is posted in whole silver", post({ commodity = false, copper = true }) == 900)
check("a commodity keeps copper when the client takes it", post({ commodity = true, copper = true }) == 949)
check("a commodity is rounded when the client refuses copper", post({ commodity = true, copper = false }) == 900)
check("a single item is rounded when the client refuses copper", post({ commodity = false, copper = false }) == 900)
check("an older client without the question keeps commodity copper", post({ commodity = true }) == 949)

if failures > 0 then print(failures .. " FAILED"); os.exit(1) end
print("ALL PASS")
