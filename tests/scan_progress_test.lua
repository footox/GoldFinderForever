-- Offline test for features/auction/scanprogress.lua (Lua 5.1). Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\scan_progress_test.lua

local GF = {}
local core = assert(loadfile("core/scan.lua"))
setfenv(core, setmetatable({}, { __index = _G }))
core("GoldFinder", GF)

local registered, frameScript
Auctionator = {
  EventBus = { Register = function(_, listener) registered = listener end },
  FullScan = { Events = { ScanStart = "FS", ScanProgress = "FP", ScanComplete = "FC", ScanFailed = "FF" } },
}
function CreateFrame()
  return { RegisterEvent = function() end, SetScript = function(_, _, f) frameScript = f end }
end

local env = setmetatable({}, { __index = _G })
local fn = assert(loadfile("features/auction/scanprogress.lua"))
setfenv(fn, env)
fn("GoldFinder", GF)

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

local last
check("starts", GF.ScanProgress.Start(function(st) last = st end) == true)
registered:ReceiveEvent("FP", 0.99)
check("progress shows the scan running at 99", last.on and GF.ScanPercent(last) == 99)
frameScript()
check("closing the auction house mid-scan clears the indicator", last.on == false and last.failed == nil)
check("State() agrees", GF.ScanProgress.State().on == false)
registered:ReceiveEvent("FP", 0.5)
check("a scan that continues after reopening shows again", last.on and GF.ScanPercent(last) == 50)
registered:ReceiveEvent("FC")
last = nil
frameScript()
check("closing with no scan running changes nothing", last == nil)

-- several windows of the addon are open: all follow the scan, the failure is told once
local drawn, told = 0, 0
local function window() return { scanUpdate = function() drawn = drawn + 1 end } end
local function report() told = told + 1 end
local three = { window(), window(), window() }
GF.ScanProgress.Broadcast({ on = false, pct = 0, failed = true }, three, report)
check("a failed scan reaches every window and is reported once", drawn == 3 and told == 1)
GF.ScanProgress.Broadcast({ on = false, pct = 1 }, three, report)
check("a finished scan reports no failure", drawn == 6 and told == 1)
GF.ScanProgress.Broadcast({ on = false, pct = 0, failed = true }, {}, report)
check("with no window nothing is reported, as before", told == 1)
local function read(p) return assert(io.open(p, "rb")):read("*a") end
check("the windows do not print it themselves",
  not read("features/window/main.lua"):find("scan.failedProgress", 1, true))
local main = read("GoldFinder.lua")
check("the main file broadcasts and prints it", main:find("GF.ScanProgress.Broadcast", 1, true) ~= nil
  and main:find('L["scan.failedProgress"]', 1, true) ~= nil)

if failures > 0 then print(failures .. " FAILED"); os.exit(1) end
print("ALL PASS")
