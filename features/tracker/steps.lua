-- features/tracker/steps.lua: the floating "next step" window (one row per profession) and its refresh. The steps come
-- from NextStepList; with trackerMode "objetivos" the same entries go to the objective tracker (features/tracker/
-- objectives.lua) and this window stays hidden.

local _, GF = ...

-- d: skillSess, NextStepList, RefreshGuide, OpenGuide, StepText, TrainText, LeaveText, AltZoneText, LearnText, SourceText,
--    Destination, SetDestination, SearchMaterials, OpenProfession
-- Returns { Update = UpdateTracker(retry, tick) }.
function GF.InitTrackerSteps(d)
  local UI = GF.UI
  local Skin, Text, Flat, PAL, uiInstances = UI.Skin, UI.Text, UI.Flat, UI.PAL, UI.instances
  local Cfg, Print, L = GF.Cfg, GF.Print, GF.L
  local skillSess, NextStepList, RefreshGuide, OpenGuide, StepText, TrainText =
    d.skillSess, d.NextStepList, d.RefreshGuide, d.OpenGuide, d.StepText, d.TrainText
  local LeaveText, AltZoneText, LearnText, SourceText, Destination, SetDestination, SearchMaterials, OpenProfession =
    d.LeaveText, d.AltZoneText, d.LearnText, d.SourceText, d.Destination, d.SetDestination, d.SearchMaterials, d.OpenProfession
  local format = string.format
  local UpdateTracker
  local trackerRows = {}
  local TRACK_W = 306

  local readyState = {}   -- por paso: tenia ya todos los materiales? (para avisar solo al conseguirlos)
  local lastStep = {}   -- ultimo tramo mostrado por profesion (para avisar al completarlo)

  -- "+5 esta sesion - 12 pts para 100 - ~8 min"
  local function SessionLine(e)
    local ss = skillSess[e.prof]
    if not ss or not ss.start then return "" end
    local parts = {}
    local gain = e.rank - ss.start
    if gain > 0 then parts[#parts + 1] = format(L["sess.gain"], gain) end
    if e.upto and e.upto > e.rank then
      local left = e.upto - e.rank
      local el = GetTime() - ss.t
      if gain >= 2 and el > 60 then
        local mins = left / (gain / el) / 60
        parts[#parts + 1] = "|cffb3b3b3" .. (mins < 1 and "<1 min" or format("~%d min", math.ceil(mins))) .. "|r"
      end
    end
    return table.concat(parts, "  ")
  end

  local function TrackerRow(f, i)
    local r = trackerRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, f)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetWidth(TRACK_W)
    local hl = Skin.Quest(r:CreateTexture(nil, "HIGHLIGHT"), 1, 0.82, 0.25, 0.6)
    hl:SetAllPoints()
    r.text = Text(r, 12, PAL.text)
    r.text:SetPoint("TOPLEFT", 0, 0)
    r.text:SetWidth(TRACK_W)
    r.text:SetWordWrap(true)
    r.text:SetJustifyV("TOP")
    r.text:SetSpacing(3)
    r.barBg = Flat(r, "BACKGROUND", { 1, 1, 1, 0.10 })
    r.barBg:SetHeight(4)
    r.barBg:SetPoint("BOTTOMLEFT")
    r.barBg:SetPoint("BOTTOMRIGHT")
    r.bar = Skin.Bar(Flat(r, "ARTWORK", { 1, 0.82, 0.25, 1 }))
    r.bar:SetHeight(4)
    r.bar:SetPoint("BOTTOMLEFT")
    r.flashTex = Flat(r, "BACKGROUND", { 0.35, 0.92, 0.55, 1 })
    r.flashTex:SetAllPoints()
    r.flashTex:SetAlpha(0)
    function r:Flash()
      self.ft = 1.5
      self:SetScript("OnUpdate", function(sf, dt)
        sf.ft = sf.ft - dt
        if sf.ft <= 0 then
          sf.flashTex:SetAlpha(0)
          sf:SetScript("OnUpdate", nil)
        else
          sf.flashTex:SetAlpha(0.35 * sf.ft / 1.5)
        end
      end)
    end
    r:SetScript("OnClick", function(self, btn)
      local e = self.entry
      if not e then return end
      if IsControlKeyDown() then OpenGuide(e.prof); return end
      if e.gather then
        if btn == "LeftButton" then SetDestination(e) end
        return
      end
      if btn == "RightButton" then SearchMaterials(e)
      elseif IsShiftKeyDown() and Destination(e) then SetDestination(e)
      else OpenProfession(e) end
    end)
    r:SetScript("OnEnter", function(self)
      local e = self.entry
      if not e then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:AddLine(e.prof .. " " .. e.rank, 1, 0.82, 0.25)
      if e.game then
        GameTooltip:AddLine(format(L["trk.cheapest"], StepText(e)), 1, 1, 1, true)
      else
        GameTooltip:AddLine(format(L["trk.next"], StepText(e), e.upto), 1, 1, 1, true)
      end
      if e.train then GameTooltip:AddLine(TrainText(e), 1, 0.65, 0.25, true) end
      if e.unknown then
        GameTooltip:AddLine(format(L["trk.unknown"], LearnText(e)), 1, 0.4, 0.4, true)
      end
      if #e.mats > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(e.game and L["trk.matsCraft"] or L["trk.matsBand"], 0.7, 0.7, 0.7)
        for _, m in ipairs(e.mats) do
          local nm = C_Item.GetItemInfo(m.id) or ("item:" .. m.id)
          local done = m.have >= m.need
          GameTooltip:AddDoubleLine(nm, m.have .. " / " .. m.need,
            1, 1, 1, done and 0.35 or 1, done and 0.92 or 0.65, done and 0.55 or 0.25)
        end
      end
      local shown = false
      for _, m in ipairs(e.mats) do
        if m.have < m.need then
          local st = (SourceText(m.id):gsub("^\n", ""))
          if st ~= "" then
            if not shown then GameTooltip:AddLine(" "); shown = true end
            GameTooltip:AddLine((C_Item.GetItemInfo(m.id) or "") .. ": " .. st, 0.42, 0.71, 1, true)
          end
        end
      end
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine(L["trk.ctrl"], 0.7, 0.7, 0.7)
      if Destination(e) then
        GameTooltip:AddLine(e.gather and L["trk.clickMap"] or L["trk.shiftMap"], 0.7, 0.7, 0.7)
      end
      if not e.gather then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L["trk.openClose"], 0.7, 0.7, 0.7)
        GameTooltip:AddLine(L["trk.rightClick"], 0.7, 0.7, 0.7)
      end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    trackerRows[i] = r
    return r
  end

  function UpdateTracker(retry, tick)
    if RefreshGuide then xpcall(RefreshGuide, geterrorhandler()) end
    local entries = Cfg("nextSteps") and NextStepList() or {}
    -- lo que puedes hacer en la zona donde estas va arriba: farmeo de esa zona o materiales
    -- que ya conseguiste aqui (el addon los aprende solo al abrir botines)
    local zoneNow = GetRealZoneText()
    local SS = GoldFinderForeverDB.sources
    for _, e in ipairs(entries) do
      e.score = 0
      if e.gather and e.zone == zoneNow then
        e.score = 2
      else
        for _, m in ipairs(e.mats or {}) do
          if m.have < m.need and SS and SS[m.id] and SS[m.id][zoneNow] then e.score = 1; break end
        end
      end
    end
    table.sort(entries, function(a, b)
      if a.score ~= b.score then return a.score > b.score end
      return a.prof < b.prof
    end)
    -- firma barata de lo calculado: en el aviso periodico (tick, cada 4 s) sin cambios no se repinta nada oculto
    local function sv(x) return type(x) == "table" and "t" or tostring(x) end
    local sig = { sv(Cfg("trackerMode")), sv(GoldFinderForeverDB.trackerCollapsed), sv(zoneNow) }
    for _, e in ipairs(entries) do
      sig[#sig + 1] = table.concat({ sv(e.prof), sv(e.rank), sv(e.from), sv(e.upto), sv(e.what or e.recipe or e.zone),
        sv(e.qty), sv(e.score), sv(e.unknown), e.train and "1" or "0", e.game and "1" or "0" }, "|")
      for _, m in ipairs(e.mats or {}) do sig[#sig + 1] = sv(m.id) .. ":" .. sv(m.have) .. "/" .. sv(m.need) end
    end
    sig = table.concat(sig, ";")
    local same = tick and Skin.trackerSig == sig and not (Skin.Objectives and Skin.Objectives.pending())
    Skin.trackerSig = sig
    -- bloque del seguimiento de objetivos (trackerMode "objetivos") y notas de la lista de recetas
    local OB, onObjectives, obWaiting = Skin.Objectives, false, false
    if same then
      onObjectives = OB and OB.active() or false
    else
      if OB then
        onObjectives = xpcall(function() obWaiting = OB.refresh(entries) end, geterrorhandler()) and OB.active()
      end
      if Skin.RecipeNotes then xpcall(Skin.RecipeNotes.refresh, geterrorhandler()) end
    end
    local f = GoldFinderTracker
    if #entries == 0 then
      if f then f:Hide() end
      return
    end
    -- la ventana flotante no se ve (el paso va al seguimiento de objetivos): sin cambios no se rehace
    if same and onObjectives then
      if f then f:Hide() end
      return
    end
    if not f then
      -- panel ligero como el seguimiento de misiones: borde de tooltip y fondo translucido
      f = Skin.Panel("GoldFinderTracker", UIParent, "tooltip")
      f:SetSize(TRACK_W + 24, 60)
      f:SetFrameStrata("MEDIUM")
      f:SetClampedToScreen(true)
      f:SetMovable(true)
      f:EnableMouse(true)
      f:RegisterForDrag("LeftButton")
      f:SetScript("OnDragStart", f.StartMoving)
      f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GoldFinderForeverDB.trackerPos = { point, relPoint, x, y }
      end)
      f.title = Text(f, 12, PAL.gold); f.title:SetPoint("TOPLEFT", 12, -9)
      f.title:SetText(L["ft.title"])
      local close = Skin.Close(f, function()
        GoldFinderForeverDB.nextSteps = false
        UpdateTracker()
        for _, u in ipairs(uiInstances) do pcall(u.refresh) end
      end, 22)
      close:SetPoint("TOPRIGHT", -1, -1)
      local fold = Skin.Icon(f, 14, GoldFinderForeverDB.trackerCollapsed and Skin.PLUS or Skin.MINUS,
        GoldFinderForeverDB.trackerCollapsed and "+" or "-", L["ft.fold"], function(self)
        GoldFinderForeverDB.trackerCollapsed = (not GoldFinderForeverDB.trackerCollapsed) or nil
        Skin.Fold(self, GoldFinderForeverDB.trackerCollapsed)
        UpdateTracker()
      end)
      fold:SetPoint("RIGHT", close, "LEFT", -2, 0)
      local gbtn = Skin.Icon(f, 16, Skin.BOOK, "G", L["ft.guide"], function() OpenGuide() end)
      gbtn:SetPoint("RIGHT", fold, "LEFT", -4, 0)
      local pos = GoldFinderForeverDB.trackerPos
      if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
      else f:SetPoint("LEFT", UIParent, "LEFT", 20, 120) end
    end

    local missing = obWaiting and true or false
    local y = -30
    for i, e in ipairs(entries) do
      local r = TrackerRow(f, i)
      r.entry = e
      local mats = {}
      for j, m in ipairs(e.mats) do
        if j <= 3 then
          local nm = C_Item.GetItemInfo(m.id)
          if not nm then
            missing = true
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(m.id) end
            nm = "item:" .. m.id
          end
          local col = m.have >= m.need and "|cff59eb8d" or "|cffffa640"
          mats[#mats + 1] = format("%s%s %d/%d|r", col, nm, m.have, m.need)
        end
      end
      local now = GetTime()
      if #e.mats > 0 then
        local ready = true
        for _, m in ipairs(e.mats) do
          if m.have < m.need then ready = false; break end
        end
        local key = e.prof .. "|" .. (e.upto or 0) .. "|" .. (e.what or e.recipe or "")
        if ready and readyState[key] == false and Cfg("readyAlert") and not e.unknown then
          Print(format(L["ft.readyAlert"], e.prof, StepText(e)))
          pcall(PlaySound, SOUNDKIT and SOUNDKIT.IG_QUEST_LIST_COMPLETE or 878)
          r:Flash()
        end
        readyState[key] = ready
      end
      local ss = skillSess[e.prof]
      local prevStep = lastStep[e.prof]
      -- La ruta se recalcula (precios, bolsas): el objetivo del paso puede subir sin haberlo cumplido. Solo cuenta
      -- como completado si tu habilidad llego al objetivo anterior.
      if ss and prevStep and e.upto and e.upto > prevStep and e.rank and e.rank >= prevStep then ss.done = now end
      lastStep[e.prof] = e.upto or prevStep
      local collapsed = GoldFinderForeverDB.trackerCollapsed
      local txt
      if collapsed then
        txt = format("|cffffd100%s|r  %d%s", e.prof, e.rank, e.upto and (" > " .. e.upto) or "")
      elseif e.game then
        txt = format("|cffffd100%s %d|r  %s", e.prof, e.rank, StepText(e))
      else
        txt = format("|cffffd100%s|r  %d > %d: %s", e.prof, e.rank, e.upto, StepText(e))
      end
      if not collapsed then
        if e.train then txt = txt .. "\n|cffffa640" .. TrainText(e) .. "|r" end
        local leaveTxt = LeaveText(e)
        if leaveTxt then txt = txt .. "\n|cffb3b3b3" .. leaveTxt .. "|r" end
        if e.gather then
          local alt = AltZoneText(e.prof, e.rank, e.zone)
          if alt then txt = txt .. "\n|cffffa640" .. alt .. "|r" end
        end
        if e.unknown then
          txt = txt .. "\n" .. format(L["gwin.unknown"], LearnText(e))
          if e.learn and e.learn.item and not C_Item.GetItemInfo(e.learn.item) then missing = true end
        end
        if #mats > 0 then
          local ready = true
          for _, m in ipairs(e.mats) do
            if m.have < m.need then ready = false; break end
          end
          txt = txt .. "\n" .. (ready and L["gwin.ready"] or "") .. table.concat(mats, "  ")
        end
        local here = {}
        for _, m in ipairs(e.mats) do
          local z = m.have < m.need and SS and SS[m.id] and SS[m.id][zoneNow]
          if z then
            local nm = C_Item.GetItemInfo(m.id) or ("item:" .. m.id)
            here[#here + 1] = nm .. (z.mob and (" (" .. z.mob .. ")") or "")
          end
        end
        if #here > 0 then txt = txt .. "\n" .. format(L["ft.here"], table.concat(here, ", ")) end
        local sl = SessionLine(e)
        if sl ~= "" then txt = txt .. "\n" .. sl end
      end
      if ss and ss.done and now - ss.done < 10 then
        txt = format(L["ft.bandDone"], txt)
        if ss.doneTimer ~= ss.done then
          ss.doneTimer = ss.done
          C_Timer.After(10.5, function() xpcall(UpdateTracker, geterrorhandler()) end)
        end
      end
      if e.score and e.score > 0 then txt = "|cff6bb5ff>|r " .. txt end
      r.text:SetText(txt)
      if ss and ss.flash and now - ss.flash < 1.5 and ss.flashShown ~= ss.flash then
        ss.flashShown = ss.flash
        r:Flash()
      end
      local h = (r.text:GetStringHeight() or 28) + 8
      r:SetHeight(h)
      local frac = 0
      if e.upto then
        local span = e.upto - (e.from or 0)
        frac = span > 0 and math.min(1, math.max(0, (e.rank - (e.from or 0)) / span)) or 0
      end
      r.bar:SetWidth(math.max(1, TRACK_W * frac))
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", f, "TOPLEFT", 12, y)
      r:Show()
      y = y - h - 8
    end
    for i = #entries + 1, #trackerRows do trackerRows[i]:Hide() end
    f:SetHeight(-y + 4)
    -- con el bloque en el seguimiento de objetivos la ventana flotante no se muestra (sus avisos siguen igual)
    if onObjectives then f:Hide() else f:Show() end
    if missing and not retry then
      C_Timer.After(1.5, function() UpdateTracker(true) end)
    end
  end

  return { Update = UpdateTracker }
end
