-- Offline tests for the auction house tab helpers (Lua 5.1): AHViewKeys (which views the auction house tab shows)
-- and AHBagOrder (bag rows with the auction verdict first). Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\ah_tab_test.lua

local src = assert(io.open("features/window/main.lua")):read("*a")
local a = assert(src:find("-- VISTAS DE LA CASA DE SUBASTAS", 1, true), "start marker")
local b = assert(src:find("-- FIN DE VISTAS DE LA CASA DE SUBASTAS", 1, true), "end marker")
local chunk = src:sub(a, b - 1) .. "\nreturn AHViewKeys, AHBagOrder"
local f = assert(loadstring(chunk))
local OPT = { auctionMaterials = false }   -- false: Materials stays inside the tab (the case these checks were written for)
setfenv(f, setmetatable({ Cfg = function(k) return OPT[k] end }, { __index = _G }))
local AHViewKeys, AHBagOrder = f()

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end
local function keys(...) return table.concat(AHViewKeys(...), ",") end

check("shopping on: Bolsas, Compras, Cuero", keys(true, false) == "bolsas,compras,cuero")
check("shopping off but materials missing: Compras still shown", keys(false, true) == "bolsas,compras,cuero")
check("shopping off and nothing missing: no Compras", keys(false, false) == "bolsas,cuero")
-- with the extra Materials window next to the auction house, the tab does not take a Materials view
OPT.auctionMaterials = true
check("extra window on: Bolsas and Compras only", keys(true, false) == "bolsas,compras" and keys(false, false) == "bolsas")
check("extra window on: never a Materials view", not keys(true, true):find("cuero") and not keys(false, true):find("cuero"))
OPT.auctionMaterials = nil
check("an unset option counts as off: Materials stays in the tab", keys(false, false) == "bolsas,cuero")
OPT.auctionMaterials = false
check("never Resumen, Ruta, Sesion or Ajustes; no Fabricar with its tab off", not keys(true, true):find("resumen")
  and not keys(true, true):find("fabricar") and not keys(true, true):find("ruta")
  and not keys(true, true):find("sesion") and not keys(true, true):find("ajustes"))
OPT.craftTab = true
check("Craft tab on: Fabricar after Compras", keys(true, false) == "bolsas,compras,fabricar,cuero"
  and keys(false, false) == "bolsas,fabricar,cuero")
OPT.craftTab = nil
-- wiring of the Craft view: load order, side panel and every value the view asks the main file for
local function read(p) return (assert(io.open(p, "rb")):read("*a"):gsub("\r\n", "\n")) end
local toc, side, view = read("GoldFinderForever.toc"), read("features/auction/sidepanel.lua"), read("features/auction/craft.lua")
local function at(s) return toc:find(s, 1, true) or 0 end
check("toc: logic and view load before the main window", at("core/craft_deals.lua") > 0
  and at("features/auction/craft.lua") > 0 and at("features/auction/craft.lua") < at("features/window/main.lua"))
check("side panel: Fabricar view and goal option", side:find('{ "fabricar", "tab.craft" }', 1, true) ~= nil
  and side:find('{ "craftGoal", "side.goal"', 1, true) ~= nil)
check("main window: the auction tab draws the Craft view", src:find("GF.InitCraftView(d)", 1, true) ~= nil)
local main = read("GoldFinder.lua")
local from = assert(main:find("GF.InitMainWindow({", 1, true))
local deps = main:sub(from, assert(main:find("}).Create", from, true)))
local missing, asked = {}, 0
for name in view:gmatch("%f[%w_]d%.([%a_][%w_]*)") do
  asked = asked + 1
  if not deps:find("\n  " .. name .. " = ", 1, true) and not deps:find(" " .. name .. " = ", 1, true) then
    missing[#missing + 1] = name
  end
end
check("main file passes everything the view uses: " .. table.concat(missing, " "), asked > 0 and #missing == 0)

local rows = {
  { id = 1, verdict = "VENDOR" }, { id = 2, verdict = "KEEP" }, { id = 3, verdict = "AH", toBanker = true },
  { id = 4, verdict = "AH" }, { id = 5, verdict = "NONE" }, { id = 6, verdict = "AH" }, { id = 7, verdict = "VENDOR" },
  { id = 8, verdict = "AH", bound = true },
}
local ids = {}
for _, r in ipairs(AHBagOrder(rows)) do ids[#ids + 1] = r.id end
local order = table.concat(ids, ",")
check("auctionable first, then AH via banker or bound, then vendor, keep, none (stable): " .. order,
  order == "4,6,3,8,1,7,2,5")
check("input rows are not reordered", rows[1].id == 1 and rows[4].id == 4 and #rows == 8)
check("empty list", #AHBagOrder({}) == 0)

if failures > 0 then print(failures .. " FAILED"); os.exit(1) end
print("ALL PASS")
