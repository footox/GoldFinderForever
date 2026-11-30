-- Offline tests for GoldFinderGuides (Lua 5.1): a trainer band never starts before the recipe can be learned.
-- Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\guide_learn_test.lua

dofile("GoldFinderGuides.lua")

local failures = 0
local function check(name, cond)
  if cond then print("PASS " .. name) else print("FAIL " .. name); failures = failures + 1 end
end

-- Verified trainer skill by recipe spell id (the generator used to estimate these too low).
local learn = {
  [7836] = 80,   -- Blackmouth Oil
  [17551] = 250, -- Stonescale Oil
  [3929] = 75,   -- Coarse Blasting Powder
  [3945] = 125,  -- Heavy Blasting Powder
  [9271] = 150,  -- Aquadynamic Fish Attractor
  [12585] = 175, -- Solid Blasting Powder
  [12596] = 210, -- Hi-Impact Mithril Slugs
  [19788] = 250, -- Dense Blasting Powder
  [3277] = 80,   -- Wool Bandage
  [7928] = 150,  -- Silk Bandage
  [18629] = 260, -- Runecloth Bandage
  [20648] = 75,  -- Medium Leather
  [20649] = 125, -- Heavy Leather
}

local seen = 0
local untaught = false
for key, guide in pairs(GoldFinderGuides) do
  for _, b in ipairs(guide.bands or {}) do
    if b.s == 2365 then untaught = true end -- Draught of Tongues: nobody teaches it
    local need = b.s and learn[b.s]
    if need then
      seen = seen + 1
      check(string.format("%s %s band %d-%d starts at or after %d", key, b.n, b.f, b.t, need), b.f >= need)
      check(string.format("%s %s requirement is %d", key, b.n, need), b.q == need and not b.a)
    end
  end
end
check("the verified recipes are still in the guides", seen > 0)
check("no band uses a recipe nobody teaches", not untaught)

-- Bands stay contiguous from 1 to 300 in every crafting profession.
for key, guide in pairs(GoldFinderGuides) do
  if guide.bands then
    local at, ok = 1, true
    for _, b in ipairs(guide.bands) do
      if b.f ~= at or b.t <= b.f or not b.s then ok = false end
      at = b.t
    end
    check(key .. " covers 1-300 with a recipe in every band", ok and at == 300)
  end
end

if failures > 0 then
  print(failures .. " failure(s)")
  os.exit(1)
end
print("all passed")
