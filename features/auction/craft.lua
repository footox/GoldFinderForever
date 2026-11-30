-- features/auction/craft.lua: the Craft view of the auction house tab. For each recipe of this character it shows
-- whether buying the materials and crafting pays, how many crafts earn the goal, and sends the materials to an
-- Auctionator shopping list. Nothing is bought or posted. Container: all data comes from d; the numbers are decided
-- in core/craft_deals.lua.

local _, GF = ...

local LIST_NAME = "GoldFinder - Craft"
local MAX_ROWS = 80
local COLOR = { good = "|cff40c040", tight = "|cffffd100", few = "|cffb3b3b3", loss = "|cffff6666",
  noprice = "|cffb3b3b3" }

-- d: AH_CUT, BuyPrice, Char, History, ItemLink, Money, ProfOn, RefPrice, SellQty, SendShoppingList, TSMValue,
--    VendorBuy, VendorPrice
function GF.InitCraftView(d)
  local L = GF.L
  local format, floor, max = string.format, math.floor, math.max
  local C_Item = C_Item

  local function Name(id) return C_Item.GetItemInfo(id) or d.ItemLink(id) end
  local function Signed(v) return (v >= 0 and "+" or "-") .. d.Money(math.abs(v)) end

  -- TSM keeps both numbers as decimals; asked times 1000 so the price API does not round them away
  local function Sales(id)
    local rate = d.TSMValue("DBRegionSaleRate * 1000", id)
    local sold = d.TSMValue("DBRegionSoldPerDay * 1000", id)
    return rate and rate / 1000 or nil, sold and sold / 1000 or nil
  end

  local function Deal(cr, goal)
    local profit = GF.UI.Skin.Route.CraftProfit(cr)
    if profit.outVal <= 0 then return nil end
    local q = cr.q or 1
    local mats, past = {}, {}
    for i, m in ipairs(cr.r) do
      local price, estimated = d.BuyPrice(m[1])
      local vendorBuy = d.VendorBuy(m[1])
      -- only a recorded vendor price spares the auction house: a guessed one is bought there and proves no past day
      local fromVendor = (vendorBuy and price == vendorBuy) and true or false
      mats[i] = { id = m[1], qty = m[2], price = price, vendor = fromVendor, estimated = estimated or nil }
      past[i] = { qty = m[2], entry = d.History(m[1]), vendor = vendorBuy }
    end
    local vendor = d.VendorPrice(cr.o) or 0
    -- viaAH only says the item has an auction price: when the vendor pays as much or more, the sale is to the vendor
    local byVendor = vendor * q >= profit.outVal
    local out = d.History(cr.o)
    -- a vendor sale does not depend on saved auction prices of the crafted item
    local won, total = GF.CraftDays({ q = q, vendor = vendor, cut = d.AH_CUT, out = out, mats = past,
      sellable = profit.viaAH and (out ~= nil or not byVendor) })
    local ref = profit.viaAH and d.RefPrice(cr.o) or nil
    local deal = GF.CraftDeal({ value = profit.outVal, mats = mats, goal = goal, won = won, total = total,
      refValue = ref and max(ref * (1 - d.AH_CUT), vendor) * q or nil })
    deal.id, deal.q, deal.value = cr.o, q, profit.outVal
    deal.byVendor = byVendor
    if profit.viaAH and not deal.byVendor then deal.saleRate, deal.sold = Sales(cr.o) end
    return deal
  end

  local function Tooltip(p, goal)
    local lines = { COLOR[p.code] .. L["craft." .. p.code] .. "|r: " .. L["craft.why." .. p.code] }
    if p.gain then
      local key = p.byVendor and "craft.tip.numbersVendor" or "craft.tip.numbers"
      lines[#lines + 1] = format(L[key], d.Money(p.cost), d.Money(floor(p.value)), Signed(p.gain))
    end
    if p.n then lines[#lines + 1] = format(L["craft.tip.goal"], d.Money(goal), p.n, d.Money(p.invest)) end
    for _, m in ipairs(p.mats) do
      if m.price and p.gain then
        local key = (m.estimated and "craft.tip.estimated") or (m.vendor and "craft.tip.vendor") or "craft.tip.ah"
        lines[#lines + 1] = format(L[key], m.qty * (p.n or 1), Name(m.id), d.Money(m.price), d.Money(max(m.max, 0)))
      end
    end
    if p.byVendor then
      -- no sales figures nor deposit at the vendor; the materials bought at the auction house still need a look
      for _, m in ipairs(p.mats) do
        if not m.vendor then
          lines[#lines + 1] = L["craft.tip.warnVendor"]
          break
        end
      end
    else
      if p.saleRate then
        -- many items sell less than once a day: a whole number would read as "none"
        local sold = p.sold or 0
        sold = sold < 10 and format("%.1f", sold) or tostring(floor(sold))
        lines[#lines + 1] = format(L["craft.tip.sales"], floor(p.saleRate * 100 + 0.5), sold)
      else
        lines[#lines + 1] = L["craft.tip.noSales"]
      end
      lines[#lines + 1] = L["craft.tip.warn"]
    end
    return table.concat(lines, "\n")
  end

  -- what has to be bought at the auction house for n crafts; spare units (not reserved) count as owned
  local function ToBuy(p)
    local list = {}
    for _, m in ipairs(p.mats) do
      if not m.vendor then
        list[#list + 1] = { id = m.id, need = m.qty * p.n, have = d.SellQty(m.id, true) or 0 }
      end
    end
    return list
  end

  local function Show(ui)
    local goal = (GF.Cfg("craftGoal") or 1) * 10000
    local deals, anyRate, anyVendor = {}, false, false
    for prof, pd in pairs(d.Char().prof) do
      if d.ProfOn(prof) and pd.crafts then
        for _, cr in pairs(pd.crafts) do
          local p = Deal(cr, goal)
          if p then
            deals[#deals + 1] = p
            anyRate = anyRate or p.saleRate ~= nil
          end
        end
      end
    end
    table.sort(deals, GF.CraftDealLess)
    local rows = {}
    for i, p in ipairs(deals) do
      if i > MAX_ROWS then break end
      local days = p.total > 0 and (p.won .. "/" .. p.total) or "-"
      if p.byVendor then
        days, anyVendor = days .. " " .. L["craft.sellVendor"], true
      elseif p.saleRate then
        days = days .. " " .. floor(p.saleRate * 100 + 0.5) .. "%"
      end
      local toBuy = p.n and ToBuy(p) or {}
      rows[#rows + 1] = {
        id = p.id,
        -- the verdict is the colour of the name (written out in the tooltip): a word here cut the names off
        name = COLOR[p.code] .. Name(p.id) .. (p.q > 1 and (" x" .. p.q) or "") .. "|r",
        c1 = days,
        c2 = p.n and ("x" .. p.n) or "-",
        c3 = p.gain and (COLOR[p.code] .. Signed(p.gain) .. "|r") or L["win.noPrice"],
        reason = Tooltip(p, goal),
        actions = #toBuy > 0 and { { L["win.btnList"], function() d.SendShoppingList(toBuy, LIST_NAME) end } } or nil,
      }
    end
    ui.list.setHeaders(L["win.hCraft"], L[anyRate and "win.hDaysRate" or "win.hDays"], L["win.hGoal"],
      L["win.hProfitEa"])
    -- the word "vendor" takes its room from the goal column: any wider in total and the names are cut
    ui.list.setC1Width((anyVendor and 84) or (anyRate and 76) or 60)
    ui.list.setC2Width(anyVendor and 48 or 56)
    ui.list.setRows(rows, L["win.craftEmpty"])
  end

  return { Show = Show }
end
