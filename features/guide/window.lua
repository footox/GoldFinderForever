-- features/guide/window.lua: the full guide window of a profession (tabs per profession, step rows, material search).
-- The steps themselves come from GF.InitGuide (features/guide/hybrid.lua); this file only draws them and handles clicks.

local _, GF = ...

-- d: Char, ProfOn, GuideKey, BuildGuide, RouteSummary, FarmCombos, ZoneTag, SearchMaterials, Destination, SetDestination,
--    OpenProfession, SourceText, LearnText, TrainReq, WhereText, StepText, AltZoneText, NextStepList, LeaveText, TooltipName
-- Returns { Open = OpenGuide(name), Refresh = RefreshGuide() }.
function GF.InitGuideWindow(d)
  local UI = GF.UI
  local Skin, NewFrame, Btn, Flat, Text, PAL = UI.Skin, UI.NewFrame, UI.Btn, UI.Flat, UI.Text, UI.PAL
  local L = GF.L
  local Char, ProfOn, GuideKey, BuildGuide, RouteSummary, FarmCombos, ZoneTag, SearchMaterials, Destination =
    d.Char, d.ProfOn, d.GuideKey, d.BuildGuide, d.RouteSummary, d.FarmCombos, d.ZoneTag, d.SearchMaterials, d.Destination
  local SetDestination, OpenProfession, SourceText, LearnText, TrainReq, WhereText, StepText, AltZoneText =
    d.SetDestination, d.OpenProfession, d.SourceText, d.LearnText, d.TrainReq, d.WhereText, d.StepText, d.AltZoneText
  local NextStepList, LeaveText, TooltipName = d.NextStepList, d.LeaveText, d.TooltipName
  local format = string.format
  local RefreshGuide, OpenGuide
  local guideRows = {}
  local GUIDE_W = 580
  local guideProf

  local function GuideRow(content, i)
    local r = guideRows[i]
    if r then return r end
    r = CreateFrame("Button", nil, content)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r:SetWidth(GUIDE_W - 14)
    -- paso actual: resaltado de la lista de misiones en dorado
    r.bg = Skin.Quest(r:CreateTexture(nil, "BACKGROUND"), 1, 0.82, 0.25, 0.45)
    r.bg:SetAllPoints()
    r.curBar = Flat(r, "ARTWORK", { 1, 0.82, 0.25, 1 })
    r.curBar:SetPoint("TOPLEFT")
    r.curBar:SetPoint("BOTTOMLEFT")
    r.curBar:SetWidth(2)
    r.curBar:Hide()
    local hl = Skin.Quest(r:CreateTexture(nil, "HIGHLIGHT"))
    hl:SetAllPoints()
    -- paso pendiente: casilla vacia (la marca de hecho es la casilla con check)
    r.dot = r:CreateTexture(nil, "ARTWORK")
    r.dot:SetTexture("Interface\\Buttons\\UI-CheckBox-Up")
    r.dot:SetSize(22, 22)
    r.dot:SetPoint("TOPLEFT", 1, -2)
    r.check = r:CreateTexture(nil, "OVERLAY")
    r.check:SetTexture("Interface/Buttons/UI-CheckBox-Check")
    r.check:SetSize(22, 22)
    r.check:SetPoint("TOPLEFT", 1, -2)
    r.text = Text(r, 12, PAL.text)
    r.text:SetPoint("TOPLEFT", 28, -5)
    r.text:SetWidth(GUIDE_W - 14 - 36)
    r.text:SetWordWrap(true)
    r.text:SetJustifyV("TOP")
    r.text:SetSpacing(3)
    -- lineas secundarias del tramo (aprender, alternativa, materiales): letra menor y apagada
    r.sub = Text(r, 11, PAL.text)
    r.sub:SetPoint("TOPLEFT", r.text, "BOTTOMLEFT", 0, -3)
    r.sub:SetWidth(GUIDE_W - 14 - 36)
    r.sub:SetWordWrap(true)
    r.sub:SetJustifyV("TOP")
    r.sub:SetSpacing(2)
    r.barBg = Flat(r, "BORDER", { 1, 1, 1, 0.10 })
    r.barBg:SetHeight(4)
    r.barBg:SetPoint("BOTTOMLEFT", 28, 2)
    r.barBg:SetPoint("BOTTOMRIGHT", -6, 2)
    r.bar = Skin.Bar(Flat(r, "ARTWORK", { 1, 0.82, 0.25, 1 }))
    r.bar:SetHeight(4)
    r.bar:SetPoint("BOTTOMLEFT", 28, 2)
    r:SetScript("OnClick", function(self, btn)
      local it = self.item
      if not it or it.kind == "tip" then return end
      if it.kind == "section" then
        GoldFinderGuide.cmpOpen = not GoldFinderGuide.cmpOpen
        RefreshGuide()
        return
      end
      if btn == "RightButton" then
        if it.mats and #it.mats > 0 then SearchMaterials({ mats = it.mats }) end
      elseif it.e and Destination(it.e) then
        SetDestination(it.e)
      elseif it.learn and it.learn.zone then
        SetDestination({ prof = guideProf or "", unknown = true, learn = it.learn })
      elseif guideProf and Char().prof[guideProf] then
        OpenProfession({ prof = guideProf, skillLine = Char().prof[guideProf].skillLine })
      end
    end)
    r:SetScript("OnEnter", function(self)
      local it = self.item
      if not it then return end
      local dest = (it.e and Destination(it.e)) or (it.learn and it.learn.zone)
      local mats = it.mats and #it.mats > 0
      if not dest and not mats and not it.unknown then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if mats then
        GameTooltip:AddLine(L["win.tipMats"], 0.7, 0.7, 0.7)
        for _, m in ipairs(it.mats) do
          local nm = C_Item.GetItemInfo(m.id) or ("item:" .. m.id)
          local ok = m.have >= m.need
          GameTooltip:AddDoubleLine(nm, m.have .. " / " .. m.need, 1, 1, 1, ok and 0.35 or 1, ok and 0.92 or 0.65, ok and 0.55 or 0.25)
          if not ok then
            local st = (SourceText(m.id):gsub("^\n", ""))
            if st ~= "" then GameTooltip:AddLine("  " .. st, 0.42, 0.71, 1, true) end
          end
        end
        GameTooltip:AddLine(" ")
      end
      if it.unknown then
        GameTooltip:AddLine(format(L["win.tipUnknown"], LearnText({ learn = it.learn })), 1, 0.4, 0.4, true)
      end
      if dest then GameTooltip:AddLine(L["win.tipClickMap"], 0.7, 0.7, 0.7) end
      if mats then GameTooltip:AddLine(L["win.tipClickSearch"], 0.7, 0.7, 0.7) end
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    guideRows[i] = r
    return r
  end

  -- Name of a material for the guide search: the game's, else the hidden tooltip's; an unknown one is asked for once.
  local askedSearch = {}
  local searchMissing = false   -- a name was unknown on the last search: the guide is drawn again a moment later, a few times at most
  local function SearchName(id)
    local nm = C_Item.GetItemInfo(id)
    if nm then return nm end
    nm = TooltipName(id)
    if nm then return nm end
    if not askedSearch[id] and C_Item.RequestLoadItemDataByID then askedSearch[id] = true; C_Item.RequestLoadItemDataByID(id) end
    searchMissing = true
    return nil
  end

  function RefreshGuide()
    local f = GoldFinderGuide
    if not f or not f:IsShown() then return end
    -- pestanas: una por profesion con guia
    local names = {}
    for prof in pairs(Char().prof) do
      if ProfOn(prof) and GuideKey(prof) then names[#names + 1] = prof end
    end
    table.sort(names)
    if not guideProf or not Char().prof[guideProf] or not GuideKey(guideProf) or not ProfOn(guideProf) then
      guideProf = names[1]
    end
    local tn = math.max(#names, 1)
    local tw = math.min(96, math.floor((GUIDE_W + 34 - 24 - (tn - 1) * 4) / tn))
    for i, name in ipairs(names) do
      local b = f.tabs[i]
      if not b then
        local function pick(self)
          if self.gfTab and PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then
            pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB)
          end
          guideProf = self.profName
          f.needScroll = true
          RefreshGuide()
        end
        -- marco nativo: pestanas abajo como en la ventana de personaje; si no, botones arriba
        b = f.native and NewFrame("Button", "GoldFinderGuideTab" .. i, f, "PanelTabButtonTemplate")
        if b then
          b.gfTab = true
          b:SetID(i)
          b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
          b:SetScript("OnClick", pick)
        else
          b = Btn(f, "", tw, 20, nil, pick)
        end
        f.tabs[i] = b
      end
      b.profName = name
      b:ClearAllPoints()
      if b.gfTab then
        b:SetText(name)
        -- ancho segun el texto (sin tope); solo si no caben todas se limita el ancho de cada una
        local maxW = math.floor((GUIDE_W + 34 - 20 + 8 * (tn - 1)) / tn)
        if PanelTemplates_TabResize then
          pcall(PanelTemplates_TabResize, b, 16, nil, 70, (tn > 4) and maxW or nil)
        end
        if i == 1 then b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 11, 2)
        else b:SetPoint("LEFT", f.tabs[i - 1], "RIGHT", -8, 0) end
        local fn = (name == guideProf) and PanelTemplates_SelectTab or PanelTemplates_DeselectTab
        if fn then pcall(fn, b) end
      else
        b:SetSize(tw, 20)
        if f.native then
          b:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 12 + (i - 1) * (tw + 4), -2)
        else
          b:SetPoint("TOPLEFT", f, "TOPLEFT", 12 + (i - 1) * (tw + 4), -30)
        end
        b.label:SetWidth(tw - 4)
        b.label:SetText(name)
        if name == guideProf then b:LockHighlight() else b:UnlockHighlight() end
        b.base = (name == guideProf) and { 1, 0.82, 0.25, 0.30 } or { 1, 1, 1, 0.09 }
        b.bg:SetColorTexture(b.base[1], b.base[2], b.base[3], b.base[4])
      end
      b:Show()
    end
    for i = #names + 1, #f.tabs do f.tabs[i]:Hide() end

    local pd = guideProf and Char().prof[guideProf]
    local items = pd and BuildGuide(guideProf, pd) or nil
    if items then
      -- comparacion de rutas: seccion propia al final, plegada por defecto (clic en la cabecera la abre)
      local okR, summary = pcall(RouteSummary, guideProf, GuideKey(guideProf), pd)
      if okR and summary then
        items[#items + 1] = { kind = "section", open = f.cmpOpen }
        if f.cmpOpen then items[#items + 1] = { kind = "tip", text = summary } end
      end
    end
    if items then
      local combos = FarmCombos()
      if #combos > 0 then
        for idx, it in ipairs(items) do
          if it.current then
            local zoneNow = GetRealZoneText()
            for ci = 1, math.min(2, #combos) do
              local g = combos[ci]
              table.insert(items, idx + ci, {
                kind = "tip",
                text = format(L["farm.head"], g.mob or L["farm.zone"], g.zone, ZoneTag(g.zone),
                  g.zone == zoneNow and L["farm.here"] or "", table.concat(g.list, ", ")),
              })
            end
            break
          end
        end
      end
    end
    if items and f.query and f.query ~= "" then
      searchMissing = false
      local found = GF.GuideBandsUsing(items, GoldFinderRecipes and GoldFinderRecipes.spells, SearchName, f.query)
      if searchMissing then   -- names that were not loaded yet may have arrived: look again (3 times at most for what was typed)
        searchMissing = false
        f.searchTries = f.searchTries or 0
        if f.searchTries < 3 then
          f.searchTries = f.searchTries + 1
          local asked = f.query
          C_Timer.After(1.5, function()
            local g = GoldFinderGuide
            if g and g:IsShown() and g.query == asked then pcall(RefreshGuide) end
          end)
        end
      end
      local q = f.query:gsub("^%s+", ""):gsub("%s+$", "")
      if found then
        items = { { kind = "tip", text = (#found > 0) and format(L["gsearch.found"], q, #found) or format(L["gsearch.none"], q) } }
        for _, it in ipairs(found) do items[#items + 1] = it end
      end
    end
    if not items then
      f.title:SetText(L["gwin.none"])
      for _, r in ipairs(guideRows) do r:Hide() end
      f.content:SetHeight(1)
      return
    end
    f.title:SetText(format("%s  %d / %d", guideProf, pd.rank or 0, pd.maxRank or 0))
    f.gbar:SetWidth(math.max(1, (f.gbarW or (GUIDE_W + 34 - 24)) * math.min(1, (pd.rank or 0) / 300)))

    local y, curTop, missing = 0, 0, false
    for i, it in ipairs(items) do
      local r = GuideRow(f.content, i)
      r.item = it
      local grey = it.done
      local lines, sub = {}, nil
      if it.kind == "tip" then
        lines[1] = it.text
      elseif it.kind == "section" then
        lines[1] = format(L["gwin.compare"], it.open and "[-]" or "[+]",
          it.open and L["gwin.fold"] or L["gwin.unfold"])
      elseif it.band then
        local head, sl, miss = Skin.GuideBand(it)
        lines[1], sub = head, sl
        if miss then missing = true end
      elseif it.kind == "train" then
        local d = it.d
        local rq = TrainReq(guideProf, d.max)
        local ready = (not it.done) and rq and (pd.rank or 0) >= rq.skill and UnitLevel("player") >= rq.lvl
        lines[1] = (ready and L["gwin.canNow"] or "")
          .. format(L["gwin.train"], d.name, d.npc and format(L["obj.with"], d.npc) or "", WhereText(d))
          .. ((rq and rq.skill > 0) and format(L["gwin.requires"], rq.skill, rq.lvl) or "")
      elseif it.kind == "gather" then
        lines[1] = (grey and "" or "|cffffd100") .. it.st.upto .. (grey and "  " or "|r  ") .. StepText(it.e)
      else
        lines[1] = (grey and "" or "|cffffd100") .. it.st.upto .. (grey and "  " or "|r  ")
          .. format(L["gwin.make"], it.st.qty, it.st.what)
      end
      if not grey and not it.current and it.unknown and not it.band then
        lines[1] = lines[1] .. L["gwin.pending"]
      end
      if it.current and it.mats and #it.mats > 0 and not it.band then
        local parts, ready = {}, true
        for _, m in ipairs(it.mats) do
          local nm = C_Item.GetItemInfo(m.id)
          if not nm then
            missing = true
            if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(m.id) end
            nm = "item:" .. m.id
          end
          if m.have < m.need then ready = false end
          parts[#parts + 1] = format("%s%s %d/%d|r", m.have >= m.need and "|cff59eb8d" or "|cffffa640", nm, m.have, m.need)
        end
        lines[#lines + 1] = (ready and L["gwin.ready"] or "") .. table.concat(parts, "  ")
      end
      if it.current and it.unknown and not it.band then
        lines[#lines + 1] = format(L["gwin.unknown"], LearnText({ learn = it.learn }))
      end
      if it.current and it.kind == "gather" then
        local alt = AltZoneText(guideProf, pd.rank or 0, it.st.zone)
        if alt then lines[#lines + 1] = "|cffffa640" .. alt .. "|r" end
        for _, ne in ipairs(NextStepList()) do
          if ne.prof == guideProf then
            local lt = LeaveText(ne)
            if lt then lines[#lines + 1] = "|cffb3b3b3" .. lt .. "|r" end
            break
          end
        end
      end
      -- cabecera del tramo mas fuerte (13-14) que las lineas secundarias (11, apagadas)
      r.text:SetFont(STANDARD_TEXT_FONT, it.current and 14 or (grey and 11 or (it.band and 13 or 12)), "")
      r.text:SetText(table.concat(lines, "\n"))
      if grey then r.text:SetTextColor(0.42, 0.44, 0.50)
      elseif it.kind == "train" then r.text:SetTextColor(1, 0.65, 0.25)
      else r.text:SetTextColor(0.92, 0.92, 0.92) end
      local h = (r.text:GetStringHeight() or 16) + (it.current and 14 or 8)
      if sub and #sub > 0 then
        r.sub:SetFont(STANDARD_TEXT_FONT, 11, "")
        r.sub:SetTextColor(0.72, 0.72, 0.76)
        r.sub:SetText(table.concat(sub, "\n"))
        r.sub:Show()
        h = h + (r.sub:GetStringHeight() or 12) + 3
      else
        r.sub:SetText("")
        r.sub:Hide()
      end
      r:SetHeight(h)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", f.content, "TOPLEFT", 0, -y)
      if it.kind == "tip" or it.kind == "section" then r.check:Hide(); r.dot:Hide()
      elseif it.done then r.check:Show(); r.dot:Hide()
      else r.check:Hide(); r.dot:Show() end
      if it.current then
        r.bg:Show()
        r.curBar:Show()
        curTop = y
        if it.st then
          local span = it.st.upto - (it.from or 0)
          local frac = span > 0 and math.min(1, math.max(0, ((pd.rank or 0) - (it.from or 0)) / span)) or 0
          r.barBg:Show(); r.bar:Show()
          r.bar:SetWidth(math.max(1, (GUIDE_W - 14 - 34) * frac))
        else
          r.barBg:Hide(); r.bar:Hide()
        end
      else
        r.bg:Hide(); r.curBar:Hide(); r.barBg:Hide(); r.bar:Hide()
      end
      r:Show()
      y = y + h + 8
    end
    for i = #items + 1, #guideRows do guideRows[i]:Hide() end
    f.content:SetHeight(y + 8)
    -- se ajusta a los pasos, sin pasar del alto de la pantalla (la lista se desplaza)
    local maxH = math.max(300, math.min(640, ((UIParent and UIParent:GetHeight()) or 768) - 120))
    f:SetHeight(math.min(maxH, math.max(200, y + (f.padH or 78))))
    f.curTop = curTop
    if f.needScroll then
      f.needScroll = false
      C_Timer.After(0.05, function()
        local maxS = math.max(0, f.content:GetHeight() - f.sf:GetHeight())
        f.sf:SetVerticalScroll(math.min(maxS, math.max(0, (f.curTop or 0) - 30)))
      end)
    end
    if missing and not f.retry then
      f.retry = true
      C_Timer.After(1.5, function() f.retry = false; pcall(RefreshGuide) end)
    end
  end

  function OpenGuide(name)
    local f = GoldFinderGuide
    if not f then
      -- marco nativo (retrato con libro, titulo, X e Inset) y pestanas abajo; sin la plantilla, el marco plano
      f = NewFrame("Frame", "GoldFinderGuide", UIParent, "ButtonFrameTemplate")
      f = f or CreateFrame("Frame", "GoldFinderGuide", UIParent)
      f.native = f.Inset ~= nil
      f:SetSize(GUIDE_W + 34, 520)
      f:SetFrameStrata("MEDIUM")
      f:SetClampedToScreen(true)
      f:SetMovable(true)
      f:EnableMouse(true)
      f:RegisterForDrag("LeftButton")
      f:SetScript("OnDragStart", f.StartMoving)
      f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GoldFinderForeverDB.guidePos = { point, relPoint, x, y }
      end)
      -- top: donde va el texto de la profesion; gx: margen izquierdo (a la derecha del retrato si es nativo)
      local top, gx = -8, 12
      if f.native then
        top, gx = -30, 66
        if ButtonFrameTemplate_HideButtonBar then pcall(ButtonFrameTemplate_HideButtonBar, f) end
        local icon = "Interface\\Icons\\INV_Misc_Book_09"
        if f.SetPortraitToAsset then
          pcall(f.SetPortraitToAsset, f, icon)
        else
          local p = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait or _G["GoldFinderGuidePortrait"]
          if p and p.SetTexture then
            if SetPortraitToTexture then pcall(SetPortraitToTexture, p, icon) else p:SetTexture(icon) end
          end
        end
        if f.SetTitle then
          pcall(f.SetTitle, f, "GoldFinder Forever")
        else
          local t = (f.TitleContainer and f.TitleContainer.TitleText) or f.TitleText or _G["GoldFinderGuideTitleText"]
          if t then t:SetText("GoldFinder Forever") end
        end
      else
        local bg = Flat(f, "BACKGROUND", PAL.bg)
        bg:SetAllPoints()
        local bar = Flat(f, "ARTWORK", { 1, 0.82, 0.25, 1 })
        bar:SetPoint("TOPLEFT"); bar:SetPoint("BOTTOMLEFT"); bar:SetWidth(3)
      end
      f.title = Text(f, 13, PAL.gold)
      f.title:SetPoint("TOPLEFT", gx, top)
      -- search by material: leaves only the steps whose recipe uses it
      local sb = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
      sb:SetSize(150, 20)
      sb:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, top - 2)
      sb:SetAutoFocus(false)
      sb:SetMaxLetters(40)
      sb.hint = Text(sb, 11, PAL.dim)
      sb.hint:SetPoint("LEFT", 4, 0)
      sb.hint:SetText(L["gsearch.hint"])
      sb:SetScript("OnTextChanged", function(self, user)
        local txt = self:GetText() or ""
        if txt == "" then self.hint:Show() else self.hint:Hide() end
        if user then f.query = txt; f.searchTries = 0; RefreshGuide() end
      end)
      sb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
      sb:SetScript("OnEscapePressed", function(self)
        self:SetText(""); self:ClearFocus(); f.query = ""; RefreshGuide()
      end)
      f.search = sb
      local gy = f.native and -50 or -53
      f.gbg = Flat(f, "BACKGROUND", { 1, 1, 1, 0.10 })
      f.gbg:SetHeight(4)
      f.gbg:SetPoint("TOPLEFT", f, "TOPLEFT", gx, gy)
      f.gbg:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, gy)
      f.gbar = Skin.Bar(Flat(f, "ARTWORK", { 1, 0.82, 0.25, 1 }))
      f.gbar:SetHeight(4)
      f.gbar:SetPoint("TOPLEFT", f, "TOPLEFT", gx, gy)
      f.gbarW = GUIDE_W + 34 - gx - 12
      if not (f.native and (f.CloseButton or _G["GoldFinderGuideCloseButton"])) then
        local close = Skin.Close(f, function() f:Hide() end)
        close:SetPoint("TOPRIGHT", f.native and 2 or -2, f.native and 2 or -2)
        close:SetFrameLevel(f:GetFrameLevel() + 50)
      end
      f.tabs = {}
      local sf = CreateFrame("ScrollFrame", "GoldFinderGuideScroll", f, "UIPanelScrollFrameTemplate")
      if f.native then
        -- la lista va dentro del Inset (el recuadro hundido de las ventanas del juego)
        sf:SetPoint("TOPLEFT", f.Inset, "TOPLEFT", 6, -6)
        sf:SetPoint("BOTTOMRIGHT", f.Inset, "BOTTOMRIGHT", -26, 6)
        f.padH = 84
      else
        sf:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -58)
        sf:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -28, 10)
      end
      f.content = CreateFrame("Frame", nil, sf)
      f.content:SetSize(GUIDE_W - 14, 100)
      sf:SetScrollChild(f.content)
      f.sf = sf
      local pos = GoldFinderForeverDB.guidePos
      if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
      else f:SetPoint("RIGHT", UIParent, "RIGHT", -60, 0) end
      tinsert(UISpecialFrames, "GoldFinderGuide")   -- Esc la cierra
    end
    if name and name ~= "" then
      local q = name:lower()
      for prof in pairs(Char().prof) do
        if prof:lower():find(q, 1, true) and GuideKey(prof) then guideProf = prof; break end
      end
    end
    if f:IsShown() and (not name or name == "") then f:Hide(); return end
    f.needScroll = true
    f:Show()
    RefreshGuide()
  end

  return { Open = OpenGuide, Refresh = RefreshGuide }
end
