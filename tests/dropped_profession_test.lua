-- Run from the addon folder:
--   "C:\Program Files (x86)\Lua\5.1\lua.exe" tests\dropped_profession_test.lua [path to GoldFinder.lua]
-- Loads ReadSkills (up to the "-- SKILLUP FOREVER" block) with stubbed WoW APIs.

local src = assert(io.open((arg and arg[1]) or "GoldFinder.lua")):read("*a")
local a = assert(src:find("local skillSess = {}", 1, true), "start marker")
local b = assert(src:find("-- SKILLUP FOREVER", a, true), "end marker")
local chunk = src:sub(a, b - 1) .. "\nreturn ReadSkills"

local function eq(got, want, what)
  assert(got == want, what .. ": got " .. tostring(got) .. ", want " .. tostring(want))
end

-- slots: what GetProfessions returns (1 and 2 are the primary professions), each one nil or a table
local function read(prof, slots)
  local me = { prof = prof }
  local f = assert(loadstring(chunk))
  setfenv(f, setmetatable({
    GoldFinderForeverDB = {},
    Char = function() return me end,
    GetTime = function() return 0 end,
    GetProfessions = function()
      return slots[1] and 1, slots[2] and 2, nil, slots[4] and 4, slots[5] and 5, slots[6] and 6
    end,
    GetProfessionInfo = function(i)
      local s = slots[i]
      return s.name, nil, s.rank, 75, nil, nil, s.line
    end,
  }, { __index = _G }))
  f()()
  return me.prof
end

local function saved()
  return {
    Blacksmithing = { rank = 40, skillLine = 164 },
    Mining = { rank = 30, skillLine = 186 },
    Cooking = { rank = 10, skillLine = 185 },
    Fishing = { rank = 5, skillLine = 356 },
    ["First Aid"] = { rank = 20, skillLine = 129 },
  }
end

local mining = { name = "Mining", rank = 36, line = 186 }
local tailoring = { name = "Tailoring", rank = 1, line = 197 }

-- a dropped primary profession is removed; the rest stays and is updated
local p = read(saved(), { mining, tailoring })
eq(p.Blacksmithing, nil, "dropped profession")
eq(p.Mining.rank, 36, "kept primary rank")
eq(p.Tailoring.rank, 1, "new profession")
eq(p.Cooking.rank, 10, "secondary not reported stays")
eq(p.Fishing.rank, 5, "fishing not reported stays")
eq(p["First Aid"].rank, 20, "first aid not reported stays")

-- both primaries dropped: the read still brings a secondary one
p = read(saved(), { [5] = { name = "Cooking", rank = 12, line = 185 } })
eq(p.Blacksmithing, nil, "dropped with no new primary")
eq(p.Mining, nil, "second dropped primary")
eq(p.Cooking.rank, 12, "secondary rank")

-- empty read (the client has not loaded the skills yet): nothing is removed
p = read(saved(), {})
eq(p.Blacksmithing.rank, 40, "empty read keeps blacksmithing")
eq(p.Mining.rank, 30, "empty read keeps mining")

-- incomplete read (a slot without data yet): nothing is removed
p = read(saved(), { mining, {} })
eq(p.Blacksmithing.rank, 40, "incomplete read keeps blacksmithing")
p = read(saved(), { mining, { name = "Tailoring", rank = 1 } })
eq(p.Blacksmithing.rank, 40, "read without skill line keeps blacksmithing")

-- the same profession saved under its window name, and entries without a skill line, stay
local s = saved()
s.Smelting = { skillLine = 186 }
s.Profesion = {}
p = read(s, { mining, tailoring })
assert(p.Smelting, "same skill line under another name stays")
assert(p.Profesion, "entry without a skill line stays")

-- a kept profession keeps its cached recipes
local k = saved()
k.Mining.crafts = { x = 1 }
p = read(k, { mining, tailoring })
eq(p.Mining.crafts.x, 1, "cached recipes stay")

-- the first primary slot empty and the second one filled
p = read(saved(), { nil, tailoring })
eq(p.Blacksmithing, nil, "dropped with slot 1 empty")

print("dropped_profession_test OK")
