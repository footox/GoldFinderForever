-- features/settings/page.lua: the Ajustes tab of the main window (own checkboxes and boxes). It is the fallback of the
-- native Options > AddOns page (features/settings/options.lua) and writes the same GoldFinderForeverDB keys.

local _, GF = ...

-- d: uiInstances, UpdateTracker, Char, BankerName, ResolveFullName, FirstName
-- Returns MakeSettings(parent): the frame with .refresh.
function GF.InitSettingsPage(d)
  local UI = GF.UI
  local Text, PAL, Skin = UI.Text, UI.PAL, UI.Skin
  local Cfg, L = GF.Cfg, GF.L
  local uiInstances, UpdateTracker, Char, BankerName, ResolveFullName, FirstName =
    d.uiInstances, d.UpdateTracker, d.Char, d.BankerName, d.ResolveFullName, d.FirstName
  local floor, format = math.floor, string.format
  local settingsScrollCount = 0
  local function MakeSettings(parent)
    local outer = CreateFrame("Frame", nil, parent)
    outer:SetAllPoints(parent)
    settingsScrollCount = settingsScrollCount + 1
    local sf = CreateFrame("ScrollFrame", "GoldFinderSettingsScroll" .. settingsScrollCount, outer, "UIPanelScrollFrameTemplate")
    sf:SetPoint("TOPLEFT", outer, "TOPLEFT", 0, 0)
    sf:SetPoint("BOTTOMRIGHT", outer, "BOTTOMRIGHT", -26, 0)
    local v = CreateFrame("Frame", nil, sf)
    v:SetSize(700, 1335)
    sf:SetScrollChild(v)
    sf:SetScript("OnSizeChanged", function(_, w) if w and w > 0 then v:SetWidth(w) end end)
    local title = Text(v, 13, PAL.gold); title:SetPoint("TOPLEFT", v, "TOPLEFT", 0, 0); title:SetText(L["set.title"])
    local y = -32
    local checks = {
      { "tip", L["set.tip"] },
      { "track", L["set.track"] },
      { "nextSteps", L["set.nextSteps"] },
      { "crossChars", L["set.crossChars"] },
      { "questItems", L["set.questItems"] },
      { "gamePlan", L["set.gamePlan"] },
      { "trackerGather", L["set.trackerGather"] },
      { "shopping", L["set.shopping"] },
      { "readyAlert", L["set.readyAlert"] },
      { "mailPanel", L["set.mailPanel"] },
      { "bankPanel", L["set.bankPanel"] },
      { "vendorBox", L["set.vendorBox"] },
      { "sellPanel", L["set.sellPanel"] },
      { "useSkillUp", L["set.useSkillUp"] },
      { "craftTab", L["set.craftTab"] },
      { "routeTab", L["set.routeTab"] },
      { "profTabs", L["set.profTabs"] },
      { "recipeNotes", L["set.recipeNotes"] },
      { "auctionMaterials", L["set.auctionMaterials"] },
      { "trainerMarks", L["set.trainerMarks"] },
      { "penguin", L["set.penguin"] },
      -- eleccion de dos valores como casilla: marcada = seguimiento de objetivos, sin marcar = ventana flotante
      { "trackerMode", L["set.trackerMode"],
        get = function() return Cfg("trackerMode") ~= "flotante" end,
        set = function(on) GoldFinderForeverDB.trackerMode = on and "objetivos" or "flotante" end },
    }
    v.cbs = {}
    for _, c in ipairs(checks) do
      local cb = CreateFrame("CheckButton", nil, v, "UICheckButtonTemplate")
      cb:SetSize(26, 26)
      cb:SetPoint("TOPLEFT", v, "TOPLEFT", 0, y)
      cb.get = c.get
      if c.get then cb:SetChecked(c.get() and true or false) else cb:SetChecked(Cfg(c[1]) and true or false) end
      cb:SetScript("OnClick", function(self)
        if c.set then c.set(self:GetChecked() and true or false)
        else GoldFinderForeverDB[c[1]] = self:GetChecked() and true or false end
        if c[1] == "nextSteps" or c[1] == "trackerMode" then UpdateTracker() end
        if c[1] == "recipeNotes" and Skin.RecipeNotes then pcall(Skin.RecipeNotes.refresh) end
        if c[1] == "shopping" or c[1] == "craftTab" or c[1] == "routeTab" or c[1] == "profTabs" then
          if Skin.ProfTabs then pcall(Skin.ProfTabs.later) end
          for _, u in ipairs(uiInstances) do
            pcall(u.layoutNav)
            if (not Cfg("shopping") and u.current == "compras") or (not Cfg("craftTab") and u.current == "fabricar")
                or (not Cfg("routeTab") and u.current == "ruta") then
              pcall(u.open, "resumen")
            end
          end
        end
      end)
      local l = Text(v, 13); l:SetPoint("LEFT", cb, "RIGHT", 6, 0); l:SetText(c[2])
      v.cbs[c[1]] = cb
      y = y - 32
    end
    y = y - 8
    local eb = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
    eb:SetSize(70, 22)
    eb:SetPoint("TOPLEFT", v, "TOPLEFT", 8, y)
    eb:SetAutoFocus(false)
    local function show() eb:SetText(tostring((Cfg("minGain") or 0) / 10000)) end
    local function save()
      local val = tonumber(eb:GetText())
      if val and val >= 0 then GoldFinderForeverDB.minGain = val * 10000 end
      show()
    end
    eb:SetScript("OnEnterPressed", function(self) save(); self:ClearFocus() end)
    eb:SetScript("OnEditFocusLost", save)
    local l = Text(v, 13); l:SetPoint("LEFT", eb, "RIGHT", 12, 0)
    l:SetText(L["set.minGain"])
    y = y - 34
    local eb2 = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
    eb2:SetSize(70, 22)
    eb2:SetPoint("TOPLEFT", v, "TOPLEFT", 8, y)
    eb2:SetAutoFocus(false)
    local function show2() eb2:SetText(tostring(Cfg("reserve") or 20)) end
    local function save2()
      local val = tonumber(eb2:GetText())
      if val and val >= 0 then GoldFinderForeverDB.reserve = floor(val) end
      show2()
    end
    eb2:SetScript("OnEnterPressed", function(self) save2(); self:ClearFocus() end)
    eb2:SetScript("OnEditFocusLost", save2)
    local l2 = Text(v, 13); l2:SetPoint("LEFT", eb2, "RIGHT", 12, 0)
    l2:SetText(L["set.reserve"])
    y = y - 34
    -- boton Subastar (mismas claves que en Opciones > AddOns)
    for _, o in ipairs({
      { "postMinPct", L["set.postMin"], 0, 100 },
      { "postMaxPct", L["set.postMax"], 100, 500 },
      { "postUndercut", L["set.postUndercut"], 0, 500 },
      { "postCapDays", L["set.postCap"], 1, 14 },
      { "postRefreshMin", L["set.postRefresh"], 0, 120 },
      { "postDuration", L["set.postDuration"], 12, 24 },
    }) do
      local box = CreateFrame("EditBox", nil, v, "InputBoxTemplate")
      box:SetSize(70, 22)
      box:SetPoint("TOPLEFT", v, "TOPLEFT", 8, y)
      box:SetAutoFocus(false)
      local function showO() box:SetText(tostring(Cfg(o[1]))) end
      local function saveO()
        local val = tonumber(box:GetText())
        if val then
          val = math.min(math.max(floor(val + 0.5), o[3]), o[4])
          if o[1] == "postDuration" then val = val <= 12 and 12 or 24 end
          GoldFinderForeverDB[o[1]] = val
        end
        showO()
      end
      box:SetScript("OnEnterPressed", function(self) saveO(); self:ClearFocus() end)
      box:SetScript("OnEditFocusLost", saveO)
      showO()
      v.postShows = v.postShows or {}
      v.postShows[#v.postShows + 1] = showO
      local lo = Text(v, 13); lo:SetPoint("LEFT", box, "RIGHT", 12, 0); lo:SetText(o[2])
      y = y - 34
    end
    local bh = Text(v, 13, PAL.gold)
    bh:SetPoint("TOPLEFT", v, "TOPLEFT", 0, y)
    bh:SetText(L["set.banker"])
    local bankTop = y - 24
    v.bankChecks = {}

    -- Se elige entre los personajes con los que ya has entrado (el addon los identifica al iniciar sesion).
    local function layoutBankers()
      local names = {}
      for key in pairs(GoldFinderForeverDB.chars or {}) do
        names[#names + 1] = ResolveFullName(key:match("^([^-]+)") or key)
      end
      table.sort(names)
      table.insert(names, 1, "")   -- "" = ninguno
      local cur = BankerName()
      for i, name in ipairs(names) do
        if i <= 9 then
          local cb = v.bankChecks[i]
          if not cb then
            cb = CreateFrame("CheckButton", nil, v, "UICheckButtonTemplate")
            cb:SetSize(24, 24)
            cb.label = Text(v, 12)
            cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
            cb:SetScript("OnClick", function(self)
              GoldFinderForeverDB.banker = ResolveFullName(self.charName or "")
              for _, u in ipairs(uiInstances) do pcall(u.refresh) end
            end)
            v.bankChecks[i] = cb
          end
          local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
          cb:ClearAllPoints()
          cb:SetPoint("TOPLEFT", v, "TOPLEFT", col * 220, bankTop - row * 26)
          cb.charName = name
          cb.label:SetText(name == "" and L["set.none"] or name)
          cb:SetChecked((cur == nil and name == "")
            or (cur ~= nil and (name:lower() == cur:lower()
              or (not cur:find(" ", 1, true) and FirstName(name):lower() == cur:lower()))))
          cb:Show()
          cb.label:Show()
        end
      end
      for i = #names + 1, #v.bankChecks do
        v.bankChecks[i]:Hide()
        v.bankChecks[i].label:Hide()
      end
    end
    y = bankTop - 3 * 26 - 12
    local ph = Text(v, 13, PAL.gold)
    ph:SetPoint("TOPLEFT", v, "TOPLEFT", 0, y)
    ph:SetText(L["set.profs"])
    local profTop = y - 24
    v.profChecks = {}
    v.info = Text(v, 12, PAL.dim)
    v.info:SetWordWrap(true)
    v.info:SetJustifyV("TOP")
    v.info:SetSpacing(4)

    local function layoutProfs()
      local names = {}
      for prof in pairs(Char().prof) do names[#names + 1] = prof end
      table.sort(names)
      for i, name in ipairs(names) do
        local cb = v.profChecks[i]
        if not cb then
          cb = CreateFrame("CheckButton", nil, v, "UICheckButtonTemplate")
          cb:SetSize(24, 24)
          cb.label = Text(v, 12)
          cb.label:SetPoint("LEFT", cb, "RIGHT", 4, 0)
          cb:SetScript("OnClick", function(self)
            Char().off[self.profName] = (not self:GetChecked()) or nil
            UpdateTracker()
            for _, u in ipairs(uiInstances) do pcall(u.refresh) end
          end)
          v.profChecks[i] = cb
        end
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", v, "TOPLEFT", col * 330, profTop - row * 26)
        cb.profName = name
        local d = Char().prof[name]
        cb.label:SetText(name .. (d.rank and format(L["set.skill"], d.rank) or ""))
        cb:SetChecked(not Char().off[name])
        cb:Show()
        cb.label:Show()
      end
      for i = #names + 1, #v.profChecks do
        v.profChecks[i]:Hide()
        v.profChecks[i].label:Hide()
      end
      local rows = math.ceil(#names / 2)
      v.info:ClearAllPoints()
      v.info:SetPoint("TOPLEFT", v, "TOPLEFT", 0, profTop - rows * 26 - 10)
      v.info:SetPoint("TOPRIGHT", v, "TOPRIGHT", 0, profTop - rows * 26 - 10)
    end

    v.refresh = function()
      for k, cb in pairs(v.cbs) do
        if cb.get then cb:SetChecked(cb.get() and true or false) else cb:SetChecked(Cfg(k) and true or false) end
      end
      show()
      show2()
      for _, fn in ipairs(v.postShows or {}) do fn() end
      layoutBankers()
      layoutProfs()
      v.info:SetText(L["set.info"])
    end
    outer.refresh = v.refresh
    return outer
  end

  return MakeSettings
end
