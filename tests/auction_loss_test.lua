-- Offline tests for posting under the minimum (Lua 5.1): the button asks with an accept/cancel window and nothing
-- is sent without accepting. Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\auction_loss_test.lua

local GF = { L = setmetatable({}, { __index = function(_, k) return k end }) }
assert(loadfile("locales/enUS.lua"))
do
  local env = setmetatable({}, { __index = _G })
  env.GetLocale = function() return "enUS" end
  local chunk = assert(loadfile("core/locale.lua"))
  setfenv(chunk, env); chunk("GoldFinder", GF)
  chunk = assert(loadfile("locales/enUS.lua"))
  setfenv(chunk, env); chunk("GoldFinder", GF)
end
assert(loadfile("core/auction.lua"))("GoldFinder", GF)

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

-- the plan: refused as before, plus the offer the player may accept
local function plan(t)
  t.market = t.market or 1000
  t.vendor = t.vendor or 0
  t.available = t.available or 3
  return GF.AuctionPlan(t)
end
local p = plan({ lowest = 500, undercut = 1 })
check("under the minimum is still refused", not p.post and p.code == "belowMin" and p.qty == 0)
check("it offers the undercut price and the quantity", p.force and p.force.unit == 499 and p.force.qty == 3)
p = plan({ lowest = 500, undercut = 1, silver = true })
check("the offer is rounded to whole silver", p.force and p.force.unit == 400)
p = plan({ lowest = 50, undercut = 1, silver = true })
check("the offer is never under one silver", p.force and p.force.unit == 100)
-- one silver is already at or over the minimum: there is no price under the minimum to offer
for _, market in ipairs({ 150, 167 }) do   -- minimum 90 and 100
  p = plan({ lowest = 80, market = market, undercut = 1, silver = true })
  check("no offer that is not under the minimum " .. p.min, not p.post and p.code == "belowMin" and not p.force)
end
p = plan({ lowest = 500, available = 0 })
check("no offer when everything is reserved", not p.force)
p = plan({ lowest = 500, available = 20, soldPerDay = 3.2, capDays = 2 })
check("the offer keeps the quantity cap", p.force and p.force.qty == 7)
p = plan({ lowest = 950 })
check("a normal plan has no offer", p.post and not p.force)
p = plan({ lowest = 500, variant = true })
check("variant gear has no offer", not p.force)

-- the button and its window
local function setup(opt)
  local s = { sent = {}, prints = {}, lowest = opt.lowest or 500, open = true }
  local env = setmetatable({}, { __index = _G })
  env._G = env
  env.CreateFrame = function() return { RegisterEvent = function() end, SetScript = function() end } end
  env.GetTime = function() return 100 end
  env.C_Timer = { After = function() end }
  env.Enum = { ItemCommodityStatus = { Commodity = 2 } }
  env.AuctionHouseFrame = { IsShown = function() return s.open end }
  env.ItemLocation = { CreateFromBagAndSlot = function() return { IsValid = function() return true end } end }
  env.C_Item = { GetItemInfo = function() return "Thing" end,
    GetItemInfoInstant = function() return 1, nil, nil, nil, nil, 9 end }
  env.StaticPopupDialogs = {}
  env.StaticPopup_Show = function(which, text, _, data) s.popup = { which = which, text = text, data = data } end
  env.StaticPopup_Hide = function() s.popup = nil end
  env.C_AuctionHouse = {
    IsSellItemValid = function() return true end,
    GetItemCommodityStatus = function() return s.status or 2 end,
    PostItem = function(_, _, qty, _, unit) s.sent[#s.sent + 1] = { qty = qty, unit = unit } end,
    CalculateCommodityDeposit = function() return 33 end,
    PostCommodity = function(_, _, qty, unit) s.sent[#s.sent + 1] = { qty = qty, unit = unit } end,
  }
  local G = { UI = { Skin = {}, instances = {} }, L = GF.L, CALLER = "test", AH_CUT = 0.05,
    AuctionPlan = GF.AuctionPlan, AuctionNeedsLive = GF.AuctionNeedsLive,
    BagApiReady = function() return true end,
    BagSlots = function() return { { id = 1, bag = 0, slot = 1 } } end }
  local f = assert(loadfile("features/auction/post.lua"))
  setfenv(f, env)
  f("GoldFinder", G)
  G.InitAuction({
    Cfg = function(k) return ({ postRefreshMin = 0, postUndercut = 1 })[k] end,
    AHApi = function() return { GetAuctionPriceByItemID = function() return s.lowest end } end,
    TSMValue = function(src) return src == "DBMarket" and 1000 or nil end,
    RefPrice = function() return nil end, SellQty = function() return 2 end,
    VendorPrice = function() return opt.vendor or 0 end, Money = function(c) return c .. "c" end,
    Print = function(m) s.prints[#s.prints + 1] = m end, BankerName = function() return "" end,
  })
  s.button = G.UI.Skin.Auction.Post
  s.accept = function()
    local d = env.StaticPopupDialogs[s.popup.which]
    d.OnAccept({}, s.popup.data)
  end
  s.dialog = function() return env.StaticPopupDialogs[s.popup.which] end
  return s
end
local function has(s, text) return s.popup and s.popup.text:find(text, 1, true) ~= nil end

local s = setup({ vendor = 600 })
s.button(1)
check("the click asks first and sends nothing", s.popup and #s.sent == 0)
check("the window has accept and cancel", s.popup and s.dialog().button1 == "Post" and s.dialog().button2 == "Cancel")
-- 499 x 2 = 998, after the 5% cut 948; the vendor pays 1200; vendor floor 600 * 1.05 / 0.95 = 664
check("it shows price, quantity and minimum", has(s, "Thing x2 at 499c each") and has(s, "(664c)"))
check("it shows net, vendor and deposit", has(s, "948c") and has(s, "1200c") and has(s, "33c"))
check("it says how much is lost", has(s, "You LOSE 252c"))
s.accept()
check("accept posts what was shown", #s.sent == 1 and s.sent[1].unit == 499 and s.sent[1].qty == 2)

s = setup({ vendor = 100 })
s.button(1)
check("above the vendor it says so", has(s, "748c more than the vendor") and not has(s, "LOSE"))
check("without accepting nothing is sent", #s.sent == 0)

s = setup({})
s.button(1)
check("an item the vendor does not buy says so", has(s, "does not buy"))

s = setup({})
s.button(1); s.lowest = 400; s.accept()
check("a changed price is not posted", #s.sent == 0 and s.prints[#s.prints] == GF.L["auction.loss.changed"])

s = setup({})
s.button(1); s.open = false; s.accept()
check("a closed auction house posts nothing", #s.sent == 0)

s = setup({ lowest = 950 })
s.button(1)
check("a good price still posts with one click", not s.popup and #s.sent == 1 and s.sent[1].unit == 949)

-- accepting while several auctions of another post are still being created
s = setup({})
s.button(1)
local shown = s.popup
s.status, s.lowest = 1, 950
s.button(1)
s.status, s.lowest, s.popup = 2, 500, shown
s.accept()
check("while a post is in progress it says so and sends nothing more",
  #s.sent == 1 and s.prints[#s.prints] == GF.L["auction.reason.busy"])

if failures > 0 then print(failures .. " FAILED"); os.exit(1) end
print("ALL PASS")
