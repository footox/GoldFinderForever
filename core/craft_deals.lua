-- core/craft_deals.lua: is it worth buying the materials of a recipe and crafting it? Pure: prices and history come
-- in as numbers and tables, a plan comes out.

local _, GF = ...

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local MIN_DAYS = 3   -- fewer saved days than this: no verdict
local RANK = { good = 1, tight = 2, few = 3, loss = 4, noprice = 5 }

-- lowest price saved for that day in an Auctionator history entry (l is stored only when it differs from h)
local function DayPrice(entry, day)
  local hi = entry and entry.h and entry.h[day]
  if not hi then return nil end
  return (entry.l and entry.l[day]) or hi
end

-- Days of the saved history on which crafting made a profit. t = { q, vendor (what the vendor pays for one crafted
-- unit), sellable (it can be auctioned), cut, out = history entry of the crafted item, mats = { { qty, entry,
-- vendor = price of the vendor that sells it } } }. A day counts only if every price needed that day is known.
-- Returns won, total.
function GF.CraftDays(t)
  if t.sellable and not t.out then return 0, 0 end   -- no saved price of the crafted item: no day is known
  local out = t.sellable and t.out or nil
  local days = {}
  local function collect(entry) for day in pairs(entry and entry.h or {}) do days[day] = true end end
  collect(out)
  for _, m in ipairs(t.mats) do collect(m.entry) end
  local won, total = 0, 0
  for day in pairs(days) do
    local cost, known = 0, true
    for _, m in ipairs(t.mats) do
      local ah, vendor = DayPrice(m.entry, day), m.vendor
      local price = ah and vendor and min(ah, vendor) or ah or vendor
      if price then cost = cost + m.qty * price else known = false end
    end
    local ah = DayPrice(out, day)
    if out and not ah then known = false end
    if known then
      local value = max(ah and ah * (1 - t.cut) or 0, t.vendor or 0) * (t.q or 1)
      total = total + 1
      if value > cost then won = won + 1 end
    end
  end
  return won, total
end

-- t = { value (net of one craft), mats = { { id, qty, price, vendor, estimated } }, goal (copper), won, total,
-- refValue (net of one craft at the reference price, optional) }. Returns { code, mats } and, when every material has
-- a price, cost and gain per craft; with a gain also n (crafts to earn the goal) and invest.
function GF.CraftDeal(t)
  local p = { mats = {}, won = t.won or 0, total = t.total or 0 }
  local cost, estimated = 0, false
  for i, m in ipairs(t.mats) do
    p.mats[i] = { id = m.id, qty = m.qty, price = m.price, vendor = m.vendor, estimated = m.estimated }
    if not (m.price and cost) then cost = nil else cost = cost + m.qty * m.price end
    estimated = estimated or m.estimated
  end
  if not cost then p.code = "noprice"; return p end
  p.cost, p.gain = cost, floor(t.value - cost)
  -- highest price of each material that still loses nothing, the others at today's price
  for _, m in ipairs(p.mats) do m.max = floor((t.value - (cost - m.qty * m.price)) / m.qty) end
  if p.gain <= 0 then p.code = "loss"; return p end
  p.n = ceil(t.goal / p.gain)
  p.invest = p.n * cost
  if p.total < MIN_DAYS then
    p.code = "few"
  elseif estimated or (t.refValue and t.refValue <= cost) or p.won * 2 <= p.total then
    p.code = "tight"
  else
    p.code = "good"
  end
  return p
end

-- chance of selling what is crafted: sure at the vendor, otherwise the sale rate (nil: unknown)
local function Odds(p) if p.byVendor then return 1 end return p.saleRate end

-- Sort order: verdict first; inside it, recipes with known odds of selling first, by gain weighted with them
function GF.CraftDealLess(a, b)
  if RANK[a.code] ~= RANK[b.code] then return RANK[a.code] < RANK[b.code] end
  local oa, ob = Odds(a), Odds(b)
  if (oa ~= nil) ~= (ob ~= nil) then return oa ~= nil end
  local x = a.gain and a.gain * (oa or 1) or -math.huge
  local y = b.gain and b.gain * (ob or 1) or -math.huge
  return x > y
end
