-- features/window/main.lua: the main window of the addon (/gff and the tab inside the auction house): header with the
-- scan button, bottom tabs, and one loader per view (summary, bags, shopping, craft, route, materials, session,
-- settings). Each call of CreateUI builds one instance; GF.UI.instances keeps them so they can all be refreshed.

local _, GF = ...

-- d: Char, Sess, BagRows, MarkSessionBaseline, StartFullScan, MakeSummary, MakeList, MakeSettings, OpenOptions,
--    NextStepList, Counts, AHApi, ItemLink, SourceText, LearnText, SearchMaterials, SendShoppingList, CapCost, ProfOn,
--    RouteFor, RecipeLookup, SkillUpChance, RecipeColor, MaterialRows, SellItem, BankerName, UnsavedUnits, ScanAgeText,
--    OpenProfession, ResetMissing, MissingState; for the auction Craft view also AH_CUT, BuyPrice, History, Money,
--    RefPrice, SellQty, TSMValue, VendorBuy, VendorPrice
-- Returns { Create = CreateUI(parent, opts) }.
function GF.InitMainWindow(d)
  local UI = GF.UI
  local Skin, NewFrame, Btn, Flat, Text, PAL = UI.Skin, UI.NewFrame, UI.Btn, UI.Flat, UI.Text, UI.PAL
  local GREEN, ORANGE, BLUE, DIM, uiInstances = UI.GREEN, UI.ORANGE, UI.BLUE, UI.DIM, UI.instances
  local Print, Money, ShortMoney, Cfg, L, CALLER = GF.Print, GF.Money, GF.ShortMoney, GF.Cfg, GF.L, GF.CALLER
  local floor, format = math.floor, string.format
  local Char, Sess, BagRows, MarkSessionBaseline, StartFullScan, MakeSummary, MakeList, MakeSettings, OpenOptions =
    d.Char, d.Sess, d.BagRows, d.MarkSessionBaseline, d.StartFullScan, d.MakeSummary, d.MakeList, d.MakeSettings, d.OpenOptions
  local NextStepList, Counts, AHApi, ItemLink, SourceText, LearnText, SearchMaterials, SendShoppingList =
    d.NextStepList, d.Counts, d.AHApi, d.ItemLink, d.SourceText, d.LearnText, d.SearchMaterials, d.SendShoppingList
  local CapCost, ProfOn, RouteFor, RecipeLookup, SkillUpChance, RecipeColor, MaterialRows, SellItem =
    d.CapCost, d.ProfOn, d.RouteFor, d.RecipeLookup, d.SkillUpChance, d.RecipeColor, d.MaterialRows, d.SellItem
  local BankerName, UnsavedUnits, ScanAgeText, OpenProfession, ResetMissing, MissingState =
    d.BankerName, d.UnsavedUnits, d.ScanAgeText, d.OpenProfession, d.ResetMissing, d.MissingState
  -- Lista de objetos que conviene subastar, en el formato de importacion de grupos de TSM ("i:ID,i:ID").
  -- GoldFinder decide QUE vender; TSM publica y envia por correo.
  local function ShowTSMExport()
    local rows = BagRows()
    local ids = {}
    for _, r in ipairs(rows) do
      if r.verdict == "AH" and not r.bound then ids[#ids + 1] = "i:" .. r.id end
    end
    if #ids == 0 then
      Print(L["export.none"])
      return
    end
    local f = GoldFinderExport
    if not f then
      -- dialogo clasico (como el panel de venta); sin BackdropTemplate, el fondo plano de antes
      f = Skin.Panel("GoldFinderExport", UIParent, "dialog")
      f:SetSize(540, 150)
      f:SetPoint("CENTER", 0, 140)
      f:SetFrameStrata("DIALOG")
      f:SetClampedToScreen(true)
      f:EnableMouse(true)
      f:SetMovable(true)
      f:RegisterForDrag("LeftButton")
      f:SetScript("OnDragStart", f.StartMoving)
      f:SetScript("OnDragStop", f.StopMovingOrSizing)
      f.title = Skin.Head(f, L["export.title"])
      f.note = Text(f, 12, PAL.text)
      f.note:SetPoint("TOPLEFT", 20, -40)
      f.note:SetWidth(500)
      f.note:SetWordWrap(true)
      f.note:SetJustifyV("TOP")
      f.note:SetText(L["export.note"])
      f.edit = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
      f.edit:SetSize(496, 22)
      f.edit:SetPoint("TOPLEFT", 24, -86)
      f.edit:SetAutoFocus(false)
      f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
      f.count = Text(f, 12, PAL.dim)
      f.count:SetPoint("BOTTOMLEFT", 20, 18)
      local close = Skin.Close(f, function() f:Hide() end)
      close:SetPoint("TOPRIGHT", -4, -4)
      tinsert(UISpecialFrames, "GoldFinderExport")
    end
    f.edit:SetText(table.concat(ids, ","))
    f.count:SetText(format(L["export.count"], #ids))
    f:Show()
    f.edit:SetFocus()
    f.edit:HighlightText()
  end

  -- opts (opcional): embedded = sin pestanas propias (las pone la ventana que lo aloja); only = vistas permitidas;
  -- onNav = se llama en lugar de recolocar las pestanas; back = accion para volver a la pagina del juego.
  -- auction = pestana de la casa de subastas: solo lo que se usa alli (Bolsas con la subasta primero, Compras, Cuero)
  -- y Ajustes como boton de la cabecera.
  local function CreateUI(parent, opts)
    -- VISTAS DE LA CASA DE SUBASTAS
    -- Compras sale en la subasta si su pestana esta activa o si faltan materiales para el paso actual
    -- (es donde se compran); el resto de vistas (Resumen, Ruta, Sesion) viven en otras ventanas.
    local function AHViewKeys(shoppingOn, missing)
      local keys = { "bolsas" }
      if shoppingOn or missing then keys[#keys + 1] = "compras" end
      -- Fabricar aqui es otra vista: si compensa comprar los materiales (features/auction/craft.lua)
      if Cfg("craftTab") then keys[#keys + 1] = "fabricar" end
      -- with the extra Materials window next to the auction house, Materials does not take a view here
      if not Cfg("auctionMaterials") then keys[#keys + 1] = "cuero" end
      return keys
    end
    -- filas de Bolsas con lo que se subasta aqui primero; luego subasta via banquero o ligado, vendedor, guardar.
    -- Orden estable: dentro de cada grupo se mantiene el orden de BagRows. No modifica la lista recibida.
    local function AHBagOrder(rows)
      local rank = { AH = 1, VENDOR = 3, KEEP = 4, NONE = 5 }
      local out, pos = {}, {}
      for i, r in ipairs(rows) do out[i] = r; pos[r] = i end
      local function rk(r)
        if r.verdict == "AH" and (r.toBanker or r.bound) then return 2 end
        return rank[r.verdict] or 6
      end
      table.sort(out, function(x, y)
        local rx, ry = rk(x), rk(y)
        if rx ~= ry then return rx < ry end
        return pos[x] < pos[y]
      end)
      return out
    end
    -- FIN DE VISTAS DE LA CASA DE SUBASTAS

    -- native: la ventana propia con marco de Blizzard (retrato, titulo e Inset del ButtonFrameTemplate).
    -- Si no, el contenido va incrustado (pestana de la subasta, que ya tiene su marco) con su propio Inset.
    local native = parent.gfNative
    local embedded = opts and opts.embedded
    local auction = opts and opts.auction
    local ui = CreateFrame("Frame", "GoldFinderUI" .. (#uiInstances + 1), parent)
    ui:SetAllPoints(parent)
    ui.back = opts and opts.back
    ui:SetFrameLevel(parent:GetFrameLevel() + 20)

    local header = CreateFrame("Frame", nil, ui)
    if native then
      -- franja entre la barra del titulo y el Inset, a la derecha del retrato
      header:SetPoint("TOPLEFT", ui, "TOPLEFT", 60, -24); header:SetPoint("TOPRIGHT", ui, "TOPRIGHT", -8, -24)
      header:SetHeight(34)
    elseif parent.gfPadRight then
      -- ventana propia sin plantilla: titulo dibujado aqui
      header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(42)
      local title = Text(header, 18, PAL.gold); title:SetPoint("TOPLEFT", 6, -4); title:SetText("GoldFinder Forever")
    else
      -- dentro de la subasta el titulo ya lo pone el marco de la casa de subastas
      header:SetPoint("TOPLEFT"); header:SetPoint("TOPRIGHT"); header:SetHeight(30)
    end
    ui.status = Text(header, 11, PAL.text)
    if parent.gfPadRight then ui.status:SetPoint("TOPLEFT", 6, -26) else ui.status:SetPoint("LEFT", header, "LEFT", 8, 0) end
    ui.status:SetPoint("RIGHT", header, "RIGHT", -240, 0)
    local bScan = Btn(header, L["win.scan"], 90, 22, nil, function() StartFullScan() end)
    bScan:SetPoint("RIGHT", header, "RIGHT", -(parent.gfPadRight or 4), 0)
    -- progreso del escaneo: el boton muestra el porcentaje y una barra fina recorre la base de la cabecera
    local scanBar = Flat(header, "OVERLAY", { 0.35, 0.9, 0.55, 0.9 })
    scanBar:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, 0)
    scanBar:SetHeight(3)
    scanBar:Hide()
    function ui.scanUpdate(st)
      if st and st.on then
        bScan.label:SetText(format(L["scan.progress"], GF.ScanPercent(st)))
        bScan:Disable()
        scanBar:SetWidth(math.max(1, (header:GetWidth() or 0) * (st.pct or 0)))
        scanBar:Show()
      else
        bScan.label:SetText(L["win.scan"])
        bScan:Enable()
        scanBar:Hide()
        if st and st.pct == 1 then pcall(ui.refresh) end   -- "Ultimo escaneo: hace 0 min"
        if st and st.failed then Print(L["scan.failedProgress"]) end
      end
    end

    local inset = native and parent.Inset
    if not inset then
      inset = NewFrame("Frame", nil, ui, "InsetFrameTemplate")
      if not inset then
        inset = CreateFrame("Frame", nil, ui)
        local ib = Flat(inset, "BACKGROUND", { 0, 0, 0, 0.35 }); ib:SetAllPoints()
      end
      if native then
        inset:SetPoint("TOPLEFT", ui, "TOPLEFT", 4, -60); inset:SetPoint("BOTTOMRIGHT", ui, "BOTTOMRIGHT", -6, 6)
      else
        -- abajo queda sitio para las pestanas, que cuelgan del Inset
        inset:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -2); inset:SetPoint("BOTTOMRIGHT", ui, "BOTTOMRIGHT", 0, embedded and 0 or 32)
      end
    end
    local bReset = Btn(header, L["win.resetSession"], 110, 22, nil, function()
      Char().session = nil
      Sess()
      MarkSessionBaseline()
      ui.refresh()
    end)
    bReset:SetPoint("RIGHT", bScan, "LEFT", -8, 0)
    bReset:Hide()
    local bExport = Btn(header, L["win.exportTSM"], 110, 22, nil, function() ShowTSMExport() end)
    bExport:SetPoint("RIGHT", bScan, "LEFT", -8, 0)
    bExport:Hide()
    if auction then
      -- en la subasta no hay pestana Ajustes: un boton abre la pagina de Opciones > AddOns
      local bOpts = Btn(header, L["win.settings"], 80, 22, nil, function()
        local function nope() Print(L["win.typeOptions"]) end
        if not OpenOptions(nope) then nope() end
      end)
      bOpts:SetPoint("RIGHT", bScan, "LEFT", -8, 0)
      ui.bOpts = bOpts
      bExport:ClearAllPoints(); bExport:SetPoint("RIGHT", bOpts, "LEFT", -8, 0)
      ui.status:SetPoint("RIGHT", header, "RIGHT", -330, 0)
    end

    -- Materials: the category selector lives in the header. As a list row with buttons it made every row reserve the
    -- action column and squeezed the names of the materials.
    function ui.catStep(step)
      local cat = GF.CurrentMaterialCategory(Char())
      Char().matCat = GF.NextMaterialCategory(cat.id, step)
      ui.refresh()
    end
    local catAnchor = ui.bOpts or bScan
    local catNext = Btn(header, ">", 22, 22, nil, function() ui.catStep(1) end)
    catNext:SetPoint("RIGHT", catAnchor, "LEFT", -6, 0)
    local catPrev = Btn(header, "<", 22, 22, nil, function() ui.catStep(-1) end)
    catPrev:SetPoint("RIGHT", catNext, "LEFT", -2, 0)
    local catLabel = Text(header, 11, PAL.gold, "RIGHT")
    catLabel:SetPoint("RIGHT", catPrev, "LEFT", -6, 0)
    catLabel:SetWidth(84)
    catLabel:Hide(); catPrev:Hide(); catNext:Hide()
    ui.catControls = { catLabel, catPrev, catNext }
    ui.catLabel = catLabel

    -- pestanas abajo, como en la ventana de personaje (PanelTabButtonTemplate). Sin la plantilla, botones.
    local navDefs = {
      { "resumen", L["tab.summary"] }, { "bolsas", L["tab.bags"] }, { "compras", L["tab.shopping"] },
      { "fabricar", L["tab.craft"] }, { "ruta", L["tab.route"] }, { "cuero", L["tab.materials"] },
      { "sesion", L["tab.session"] }, { "ajustes", L["tab.settings"] },
    }
    if embedded then navDefs = {} end
    ui.nav = {}
    ui.Tabs = {}
    for i, def in ipairs(navDefs) do
      local b = NewFrame("Button", ui:GetName() .. "Tab" .. i, ui, "PanelTabButtonTemplate")
      if b then
        b.gfTab = true
        b:SetID(i)
        b:SetText(def[2])
        -- margen de 12 y ancho minimo de 70: sin margen el texto queda pegado al borde de la pestana
        if PanelTemplates_TabResize then pcall(PanelTemplates_TabResize, b, 12, nil, 70) end
        b:SetScript("OnEnter", nil); b:SetScript("OnLeave", nil)
      else
        b = Btn(ui, def[2], 90, 22)
      end
      b:SetScript("OnClick", function()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_TAB then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_TAB) end
        -- Ajustes abre la pagina de Opciones > AddOns; si no se puede, queda la pagina propia de la ventana
        if def[1] == "ajustes" and OpenOptions(function() ui.open("ajustes") end) then return end
        ui.open(def[1])
      end)
      ui.nav[def[1]] = b
      ui.Tabs[i] = b
    end

    -- subasta: vistas que tocan ahora (Compras tambien sin su pestana si faltan materiales del paso actual)
    local function ahAllowed(key)
      for _, k in ipairs(ui.ahKeys or {}) do if k == key then return true end end
      return false
    end
    function ui.ahUpdate()
      local shop = Cfg("shopping") and true or false
      local missing = false
      if not shop then
        pcall(function()
          for _, e in ipairs(NextStepList()) do
            if e.unknown and e.learn and e.learn.item then
              local bags, bank = Counts(e.learn.item)
              if (bags or 0) + (bank or 0) < 1 then missing = true end
            end
            for _, m in ipairs(e.mats or {}) do
              if (m.need or 0) > (m.have or 0) then missing = true end
            end
          end
        end)
      end
      ui.ahKeys = AHViewKeys(shop, missing)
    end
    if auction then ui.ahUpdate() end
    -- subasta: panel lateral derecho con la navegacion entre vistas y las opciones de publicacion; las pestanas de
    -- abajo se ocultan porque la navegacion pasa al panel
    if auction and GF.SidePanel then
      local okSP, sp = pcall(GF.SidePanel.Attach, ui, header, inset, function(k) return Cfg(k) end)
      if okSP then ui.side = sp else Print(format(L["side.fail"], tostring(sp))) end
    end

    function ui.layoutNav()
      local prev
      if auction then ui.ahUpdate() end
      for _, def in ipairs(navDefs) do
        local b = ui.nav[def[1]]
        local hide
        if auction then
          hide = (not ahAllowed(def[1])) or ui.side ~= nil
        else
          hide = (def[1] == "compras" and not Cfg("shopping")) or (def[1] == "fabricar" and not Cfg("craftTab"))
            or (def[1] == "ruta" and not Cfg("routeTab"))
        end
        if hide then
          b:Hide()
        else
          b:ClearAllPoints()
          if prev then
            b:SetPoint("LEFT", prev, "RIGHT", b.gfTab and -8 or 4, 0)
          elseif native then
            b:SetPoint("TOPLEFT", parent, "BOTTOMLEFT", 11, 2)
          else
            b:SetPoint("TOPLEFT", inset, "BOTTOMLEFT", 6, 2)
          end
          b:Show()
          prev = b
        end
      end
    end
    ui.layoutNav()
    if embedded then ui.layoutNav = function() if opts.onNav then opts.onNav() end end end

    local area = CreateFrame("Frame", nil, ui)
    area:SetPoint("TOPLEFT", inset, "TOPLEFT", 8, -8)
    area:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", -6, 6)
    ui.summary = MakeSummary(area)
    ui.list = MakeList(area)
    local okS, settings = pcall(MakeSettings, area)
    ui.settings = okS and settings or nil

    -- FILTRO DE BOLSAS
    -- Fila visible en Bolsas: todo menos los objetos sin precio (ligados, de mision...); los que piden escanear la
    -- subasta, y el equipo del que solo se conoce el precio de la variante mas barata, se listan con su motivo. Solo filtra la lista: el vendedor y el correo siguen sin verlos (no son AH/VENDOR).
    local function BagListed(r)
      return r.verdict ~= "NONE" or r.code == "scan" or r.code == "variant"
    end
    -- FIN DE FILTRO DE BOLSAS
    local verdictText = {
      AH = GREEN .. L["verdict.AH"] .. "|r", VENDOR = ORANGE .. L["verdict.VENDOR"] .. "|r",
      KEEP = BLUE .. L["verdict.KEEP"] .. "|r", NONE = DIM .. L["win.noData"] .. "|r",
    }

    local craftView
    ui.loaders = {
      resumen = function()
        local s = ui.summary
        local _, sum = BagRows()
        s.c1.value:SetText(Money(sum.sell))
        s.c1.sub:SetText(format(L["win.sumAH"], sum.nAH, sum.nVendor))
        s.c2.value:SetText(format(L["win.sumKeepValue"], sum.nKeep))
        s.c2.sub:SetText(L["win.sumKeepSub"])
        local sess = Sess()
        if sess.count > 0 and sess.secs >= 60 then
          s.c3.value:SetText(Money(sess.total / (sess.secs / 3600)) .. "/h")
          s.c3.sub:SetText(format(L["win.sumRate"], sess.count, floor(sess.secs / 60)))
        elseif sess.count > 0 then
          s.c3.value:SetText(Money(sess.total))
          s.c3.sub:SetText(format(L["win.sumRateShort"], sess.count))
        else
          s.c3.value:SetText("-")
          s.c3.sub:SetText(L["win.sumStart"])
        end
        local tips = {}
        local known = {}
        for prof, d in pairs(Char().prof) do if d.learned then known[#known + 1] = prof:lower() end end
        local all = table.concat(known, " ")
        if not all:find("leather") then tips[#tips + 1] = L["win.tipLeather"] end
        if not all:find("cook") then tips[#tips + 1] = L["win.tipCooking"] end
        local st = Auctionator and Auctionator.SavedState
        local t = st and math.max(st.TimeOfLastReplicateScan or 0, st.TimeOfLastBrowseScan or 0) or 0
        if t == 0 then tips[#tips + 1] = L["win.tipScan"]
        elseif time() - t > 1800 then tips[#tips + 1] = L["win.tipStale"] end
        if (sum.nBank or 0) > 0 then
          tips[#tips + 1] = format(L["win.tipBanker"],
            sum.nBank, BankerName(), ShortMoney(sum.bankValue or 0))
        elseif sum.nAH > 0 then
          tips[#tips + 1] = format(L["win.tipAuction"], sum.nAH)
        end
        if sum.nKeep > 0 then tips[#tips + 1] = format(L["win.tipKeep"], sum.nKeep) end
        local unsaved = UnsavedUnits()
        if unsaved >= 5 then tips[#tips + 1] = format(L["win.tipUnsaved"], unsaved) end
        if sess.count > 0 then tips[#tips + 1] = L["win.tipSession"] end
        if #tips == 0 then tips[1] = L["win.tipAllGood"] end
        s.tips:SetText(table.concat(tips, "\n"))
      end,

      bolsas = function()
        ui.list.setHeaders(L["win.hItem"], L["win.hQty"], L["win.hDecision"], L["win.hValue"])
        local allRows = BagRows()
        -- en la subasta lo que se puede subastar alli va arriba (en /gff queda el orden de siempre)
        if auction then allRows = AHBagOrder(allRows) end
        local rows, hidden = {}, 0
        for _, r in ipairs(allRows) do
          -- los objetos sin precio (ligados, de mision, piedra de hogar...) no se listan; los de "escanea" si
          if BagListed(r) then rows[#rows + 1] = r else hidden = hidden + 1 end
        end
        -- Ocultar: lo que el jugador quito de la lista (solo la lista; no cambia las decisiones)
        local userHidden
        rows, userHidden = GF.FilterHidden(rows, Char().hide, ui.showHidden)
        local out = {}
        for _, r in ipairs(rows) do
          local c2 = verdictText[r.verdict]
          local name = ItemLink(r.id)
          if r.bound then name = name .. "  " .. DIM .. L["win.bound"] .. "|r" end
          if r.verdict == "KEEP" and r.count > 0 then
            name = name .. " " .. BLUE .. (r.forOther and format(L["win.toFor"], r.forOther) or L["win.toBank"]) .. "|r"
          end
          if r.verdict == "AH" and r.toBanker and not r.bound then
            name = name .. " " .. BLUE .. "> " .. BankerName() .. "|r"
          end
          local acts, shift = {}, nil
          -- Subastar: publica con un clic al precio y cantidad calculados (tambien si hay banquero: estas en la
          -- subasta). Mayus+clic (en el boton o en la fila): prepararlo en la pestana Selling de Auctionator.
          if r.verdict == "AH" and not r.bound then
            local A = Skin.Auction
            local okP, pl = pcall(A.Plan, r.id)
            shift = function() SellItem(r.id) end
            local stA = A.State and A.State(r.id)
            acts[#acts + 1] = {
              stA == "checking" and L["win.btnChecking"] or (stA == "posting" and L["win.btnPosting"] or L["win.btnPost"]),
              function() if IsShiftKeyDown() then SellItem(r.id) else A.Post(r.id) end end,
              tip = function(tt) A.Tooltip(tt, r.id, r.toBanker) end,
              -- bajo el minimo el boton sigue activo: pregunta antes de publicar
              disabled = stA ~= nil or not (okP and pl and (pl.post or pl.force)),
            }
          end
          if r.manual then
            acts[#acts + 1] = { L["win.btnRelease"], function() Char().keep[r.id] = nil; ui.refresh() end }
          elseif r.verdict ~= "KEEP" and r.verdict ~= "NONE" then
            acts[#acts + 1] = { L["win.btnKeep"], function() Char().keep[r.id] = true; ui.refresh() end }
          end
          -- unidades reservadas (tus profesiones y otros personajes): se muestran, y solo se vende o publica el resto
          local reserved
          if (r.verdict == "AH" or r.verdict == "VENDOR") and (r.sellQty or r.count) < r.count then
            reserved = format(r.verdict == "AH" and L["win.reservedAH"] or L["win.reservedVendor"],
              r.count - r.sellQty, r.reserveFor or L["win.yourProfessions"], r.sellQty)
            if r.reason then reserved = reserved .. " " .. r.reason end
          end
          local hideBtn
          if r.userHidden then
            name = DIM .. name .. "|r"
            hideBtn = { label = "+", tip = L["win.tipShow"], fn = function() local h = Char().hide; if h then h[r.id] = nil end; ui.refresh() end }
          else
            hideBtn = { label = "X", tip = L["win.tipHide"], fn = function() local c = Char(); c.hide = c.hide or {}; c.hide[r.id] = true; ui.refresh() end }
          end
          out[#out + 1] = {
            id = r.id, name = name, shift = shift, hide = hideBtn,
            reason = reserved or r.reason,
            c1 = "x" .. r.count .. (r.bank > 0 and (" +" .. r.bank .. "b") or ""),
            c2 = c2, c3 = r.verdict == "KEEP" and (DIM .. Money(r.value) .. "|r") or Money(r.value), actions = acts,
          }
        end
        if hidden > 0 then
          out[#out + 1] = { name = DIM .. format(L["win.hidden"], hidden) .. "|r" }
        end
        if userHidden > 0 then
          out[#out + 1] = {
            name = DIM .. format(L["win.hiddenByYou"], userHidden) .. "|r",
            actions = { { ui.showHidden and L["win.btnHideList"] or L["win.btnShowList"],
              function() ui.showHidden = not ui.showHidden; ui.refresh() end } },
          }
        end
        ui.list.setRows(out, L["win.bagsEmpty"])
      end,

      compras = function()
        ui.list.setHeaders(L["win.hMaterial"], L["win.hMissing"], L["win.hUnitPrice"], L["win.hCost"])
        local byId, order = {}, {}
        local function add(id, need, have, use)
          local n = byId[id]
          if not n then
            n = { id = id, need = 0, have = have, uses = {} }
            byId[id] = n
            order[#order + 1] = n
          end
          n.need = n.need + need
          n.uses[#n.uses + 1] = use
        end
        for _, e in ipairs(NextStepList()) do
          if e.unknown and e.learn and e.learn.item then
            local bags, bank = Counts(e.learn.item)
            add(e.learn.item, 1, bags + bank, format(L["win.useLearn"], e.what, LearnText(e)))
          end
          for _, m in ipairs(e.mats or {}) do
            add(m.id, m.need, m.have, e.prof .. (e.upto and (" " .. e.rank .. " > " .. e.upto) or ""))
          end
        end
        local v1 = AHApi()
        local out, total, unknown, allMats = {}, 0, false, {}
        for _, n in ipairs(order) do
          local miss = n.need - n.have
          if miss > 0 then
            local price = v1 and v1.GetAuctionPriceByItemID(CALLER, n.id) or nil
            if price and price <= 0 then price = nil end
            local cost = price and price * miss or nil
            if cost then total = total + cost else unknown = true end
            local mat = { id = n.id, need = n.need, have = n.have }
            allMats[#allMats + 1] = mat
            out[#out + 1] = {
              id = n.id, name = ItemLink(n.id),
              reason = format(L["win.for"], table.concat(n.uses, ", ")) .. format(L["win.have"], n.have, n.need) .. SourceText(n.id),
              c1 = "x" .. miss,
              c2 = price and ShortMoney(price) or (DIM .. L["win.noPrice"] .. "|r"),
              c3 = cost and Money(cost) or (DIM .. "-|r"),
              actions = { { L["win.btnSearch"], function() SearchMaterials({ mats = { mat } }) end } },
            }
          end
        end
        local final = {}
        if #out > 0 then
          final[1] = {
            name = L["win.totalBuy"], c1 = format(L["win.matShort"], #out), c2 = "",
            c3 = Money(total) .. (unknown and "+" or ""),
            actions = { { L["win.btnSearchAll"], function() SearchMaterials({ mats = allMats }) end },
              { L["win.btnList"], function() SendShoppingList(allMats) end,
                tip = function(tt) tt:AddLine(L["win.tipList"], 1, 1, 1, true) end } },
          }
          for _, r in ipairs(out) do final[#final + 1] = r end
        end
        -- hasta el tope de rango de cada profesion
        local capRows = {}
        for prof, pd in pairs(Char().prof) do
          if ProfOn(prof) then
            local c = CapCost(prof, pd)
            if c and (c.n > 0 or c.truncated) then
              local short = Skin.Route.CapReason(c)
              capRows[#capRows + 1] = {
                name = format("%s %d > %d", prof, pd.rank, c.truncated and c.to or c.cap),
                reason = (short and (short .. "\n") or "") .. format(L["win.capBuy"],
                  c.n, c.unknown > 0 and format(L["win.capUnknown"], c.unknown) or ""),
                c1 = format(L["win.matShort"], c.n), c2 = "",
                c3 = Money(c.cost) .. (c.unknown > 0 and "+" or ""),
                actions = { { L["win.btnSearchAll"], function() SearchMaterials({ mats = c.mats }) end },
                  { L["win.btnList"], function() SendShoppingList(c.mats, "GoldFinder - " .. prof) end,
                    tip = function(tt) tt:AddLine(format(L["win.tipListProf"], prof, prof), 1, 1, 1, true) end } },
              }
            end
          end
        end
        table.sort(capRows, function(a, b) return a.name < b.name end)
        if #capRows > 0 then
          final[#final + 1] = { name = L["win.capHead"], c1 = "", c2 = "", c3 = "" }
          for _, r in ipairs(capRows) do final[#final + 1] = r end
        end
        ui.list.setRows(final, L["win.shopEmpty"])
      end,

      fabricar = function()
        if auction then
          craftView = craftView or GF.InitCraftView(d)
          return craftView.Show(ui)
        end
        ui.list.setHeaders(L["win.hCraft"], L["win.hCanMake"], L["win.hWorthEa"], L["win.hProfitEa"])
        local rows = {}
        for prof, pd in pairs(Char().prof) do
          if ProfOn(prof) and pd.crafts and (not ui.profFilter or ui.profFilter == prof) then
            for name, cr in pairs(pd.crafts) do
              local p = Skin.Route.CraftProfit(cr)
              if p.outVal > 0 then
                rows[#rows + 1] = {
                  prof = prof, pd = pd, name = name, out = cr.o, q = p.q, n = p.n, outVal = p.outVal, d = cr.d,
                  x = RecipeLookup(pd.skillLine, name), skill = pd.rank or 0, total = p.total, noPrice = p.noPrice,
                  viaAH = p.viaAH, gain = p.gain, gainBuy = p.gainBuy,
                }
              end
            end
          end
        end
        table.sort(rows, function(a, b)
          if (a.n > 0) ~= (b.n > 0) then return a.n > 0 end
          if a.n > 0 then return a.total > b.total end
          return (a.gainBuy or -1e12) > (b.gainBuy or -1e12)
        end)
        local out = {}
        for i, r in ipairs(rows) do
          if i > 80 then break end
          -- sin materiales propios: la ganancia comprandolos; algun material sin precio: "sin precio"
          local g = r.n > 0 and r.gain or r.gainBuy
          local gtxt = (r.noPrice or not g) and (DIM .. L["win.noPrice"] .. "|r")
            or ((g >= 0 and GREEN .. "+" or "|cffff6666-") .. Money(math.abs(g)) .. "|r")
          local chance = r.x and SkillUpChance(r.x, r.skill) or nil
          local color = r.x and RecipeColor(r.x, r.skill) or r.d
          local lines = {
            format(L["win.craftLoose"], DIM, r.prof, Money(r.outVal - r.gain),
              r.gainBuy and format(L["win.craftBuyGain"], r.gainBuy >= 0 and "+" or "-", Money(math.abs(r.gainBuy)))
                or L["win.craftNoPriceMat"]),
          }
          if chance and chance > 0 and r.gainBuy then
            local psu = r.gainBuy / chance
            lines[#lines + 1] = format(L["win.craftSkillUp"],
              math.floor(chance * 100 + 0.5), psu >= 0 and "+" or "-", Money(math.abs(psu)))
          end
          if r.n > 0 then
            lines[#lines + 1] = format(L["win.craftSpare"],
              r.n, (r.total >= 0 and "+" or "-") .. Money(math.abs(r.total)))
            lines[#lines + 1] = format(L["win.craftCap"],
              DIM, Cfg("sellCap") or 5)
          end
          out[#out + 1] = {
            id = r.out,
            name = (C_Item.GetItemInfo(r.out) or ItemLink(r.out)) .. (r.q > 1 and (" x" .. r.q) or "")
              .. ((color == 0 and ("  |cffff8040" .. L["win.colorOrange"] .. "|r")) or (color == 1 and ("  |cffffff00" .. L["win.colorYellow"] .. "|r"))
                or (color == 2 and ("  |cff40c040" .. L["win.colorGreen"] .. "|r")) or (color == 3 and ("  " .. DIM .. L["win.colorGrey"] .. "|r")) or "")
              .. (chance and format("  %d%%", math.floor(chance * 100 + 0.5)) or ""),
            reason = table.concat(lines, "\n"),
            c1 = r.n > 0 and ("x" .. r.n) or (DIM .. "-|r"),
            c2 = ShortMoney(r.outVal) .. (r.viaAH and "" or (" " .. DIM .. L["win.vendorTag"] .. "|r")),
            c3 = gtxt,
            -- dentro de la ventana de profesiones, Abrir la cerraria: se vuelve a la lista de recetas del juego
            actions = { ui.back and { L["win.btnRecipes"], ui.back }
              or { L["win.btnOpen"], function() OpenProfession({ prof = r.prof, skillLine = r.pd.skillLine }) end } },
          }
        end
        ui.list.setRows(out, L["win.craftEmpty"])
      end,

      ruta = function()
        ui.list.setHeaders(L["win.hRoute"], L["win.hAmount"], L["win.hCost"], L["win.hSale"])
        local out = {}
        local span = Cfg("routeSpan") or 25
        local names = {}
        for prof, pd in pairs(Char().prof) do
          if ProfOn(prof) and pd.crafts and pd.rank and pd.skillLine and (not ui.profFilter or ui.profFilter == prof) then
            names[#names + 1] = prof
          end
        end
        table.sort(names)
        for _, prof in ipairs(names) do
          local plan = RouteFor(Char(), prof, Char().prof[prof].rank + span)
          if plan then
            local net = plan.cost - plan.sell
            out[#out + 1] = {
              name = "|cffffd100" .. prof .. "|r  " .. plan.from .. " > " .. plan.to,
              reason = format(L["win.routeSummary"], Money(plan.cost), Money(plan.sell),
                net >= 0 and "" or "-", Money(math.abs(net)),
                plan.unknown > 0 and format(L["win.routeUnknown"], plan.unknown) or "")
                .. L["win.routeNote1"]
                .. format(L["win.routeNote2"], plan.cap),
              c1 = "", c2 = Money(plan.cost), c3 = Money(plan.sell),
            }
            for _, l in ipairs(plan.learns) do
              local t = l.t
              local where = t.zone and (format(L["win.inZone"], t.zone) .. (t.x and (" (" .. t.x .. ", " .. t.y .. ")") or "")) or ""
              out[#out + 1] = {
                name = format(L["win.learnName"], t.n, l.at),
                reason = format(L["win.learnWhy"], t.npc or L["win.yourTrainer"], where, t.req or 0),
                c1 = "", c2 = t.cost and Money(t.cost) or (DIM .. L["win.noPrice"] .. "|r"), c3 = "",
              }
            end
            for _, st in ipairs(plan.steps) do
              local chance = SkillUpChance(st.c.x, st.from)
              local nm = (st.c.o and C_Item.GetItemInfo(st.c.o)) or st.c.name
              out[#out + 1] = {
                id = st.c.o,
                name = format(L["win.craftName"], nm, st.from, st.to, math.floor(chance * 100 + 0.5)),
                reason = format(L["win.craftStepWhy"],
                  st.c.name, Money(st.c.unitBuy), Money(st.c.outVal), st.ahUnits, st.n, Money(st.c.outVend)),
                c1 = "x" .. st.n, c2 = Money(st.n * st.c.unitBuy), c3 = Money(st.value),
              }
            end
            local shown = 0
            for _, m in ipairs(plan.mats) do
              if m.missing > 0 and shown < 12 then
                shown = shown + 1
                out[#out + 1] = {
                  id = m.id, name = format(L["win.buyName"], ItemLink(m.id)),
                  reason = format(L["win.need"], m.need, m.have)
                    .. (m.price and format(L["win.unitPrice"], Money(m.price), m.est and L["win.estimated"] or "") or ""),
                  c1 = "x" .. m.missing,
                  c2 = m.cost and (Money(m.cost) .. (m.est and "~" or "")) or (DIM .. L["win.noPrice"] .. "|r"),
                  c3 = "",
                  actions = { { L["win.btnSearch"], function() SearchMaterials({ mats = { { id = m.id, need = m.need, have = m.have } } }) end } },
                }
              end
            end
          end
        end
        ui.list.setRows(out, L["win.routeEmpty"])
      end,

      cuero = function()
        -- the Materials tab (its key stays "cuero"): one category at a time, opening on the one of your professions
        local cat = GF.CurrentMaterialCategory(Char())
        ui.list.setHeaders(L["mat." .. cat.id .. ".h"], L["win.hAuction"], L["win.hStack"], L["win.hAdvice"])
        ui.list.setC1Width(80)   -- the price per unit needs more room than a quantity
        ui.catLabel:SetText(L["mat." .. cat.id])
        for _, c in ipairs(ui.catControls) do c:Show() end
        local out = {}
        local rows = MaterialRows(cat)
        for _, r in ipairs(rows) do
          local name = ItemLink(r.id)
          if r.owned > 0 then name = name .. "  " .. DIM .. format(L["win.owned"], r.owned) .. "|r" end
          local lines = {}
          if cat.id == "leather" then lines[#lines + 1] = r.farm or L["win.notSkinned"] end
          if r.region then lines[#lines + 1] = format(L["win.regionPrice"], Money(r.region)) end
          out[#out + 1] = {
            id = r.id, name = name,
            reason = #lines > 0 and table.concat(lines, "\n") or nil,
            c1 = ShortMoney(r.price), c2 = ShortMoney(r.stack), c3 = r.advice,
          }
        end
        ui.list.setRows(out, format(L["win.matEmpty"], L["mat." .. cat.id .. ".l"]))
      end,

      sesion = function()
        ui.list.setHeaders(L["win.hZoneItem"], L["win.hQty"], L["win.hTime"], L["win.hValue"])
        local s = Sess()
        if s.count == 0 then
          ui.list.setRows({}, L["win.sessEmpty"])
          return
        end
        local out = {}
        local function rate(value, secs)
          return secs >= 60 and (" " .. DIM .. "(" .. Money(value / (secs / 3600)) .. "/h)|r") or ""
        end
        out[#out + 1] = {
          name = "|cffffd100" .. L["win.total"] .. "|r", c1 = format(L["win.units"], s.count), c2 = format(L["win.minutes"], floor(s.secs / 60)),
          c3 = Money(s.total) .. rate(s.total, s.secs),
        }
        local zs = {}
        for name, z in pairs(s.zones) do zs[#zs + 1] = { name = name, z = z } end
        table.sort(zs, function(a, b) return a.z.value > b.z.value end)
        for _, e in ipairs(zs) do
          out[#out + 1] = {
            name = "  " .. e.name, c1 = format(L["win.units"], e.z.count), c2 = format(L["win.minutes"], floor(e.z.secs / 60)),
            c3 = Money(e.z.value) .. rate(e.z.value, e.z.secs),
          }
        end
        local its = {}
        for id, it in pairs(s.items) do its[#its + 1] = { id = id, it = it } end
        table.sort(its, function(a, b) return a.it.value > b.it.value end)
        for _, e in ipairs(its) do
          out[#out + 1] = { id = e.id, c1 = "x" .. e.it.count, c2 = "", c3 = Money(e.it.value) }
        end
        ui.list.setRows(out, "")
      end,

      ajustes = function() if ui.settings and ui.settings.refresh then ui.settings.refresh() end end,
    }

    ui.current = auction and "bolsas" or (opts and opts.only and opts.only[1]) or "resumen"
    function ui.open(key, retry)
      if auction then
        if not ahAllowed(key) then key = (ui.ahKeys and ui.ahKeys[1]) or "bolsas" end
      elseif (key == "compras" and not Cfg("shopping")) or (key == "fabricar" and not Cfg("craftTab"))
          or (key == "ruta" and not Cfg("routeTab")) then key = "resumen" end
      if opts and opts.only then
        local allowed = false
        for _, k in ipairs(opts.only) do if k == key then allowed = true end end
        if not allowed then key = opts.only[1] end
      end
      ui.current = key
      if ui.side then pcall(ui.side.update) end
      for k, b in pairs(ui.nav) do
        local on = (k == key)
        if b.gfTab then
          local fn = on and PanelTemplates_SelectTab or PanelTemplates_DeselectTab
          if fn then pcall(fn, b) end
        elseif on then b:LockHighlight() else b:UnlockHighlight() end
      end
      ui.summary:Hide(); ui.list:Hide()
      if ui.settings then ui.settings:Hide() end
      if key == "resumen" then ui.summary:Show()
      elseif key == "ajustes" then if ui.settings then ui.settings:Show() end
      else ui.list:Show() end
      if key == "sesion" then bReset:Show() else bReset:Hide() end
      for _, c in ipairs(ui.catControls) do c:Hide() end
      if key == "bolsas" then bExport:Show() else bExport:Hide() end
      ResetMissing()
      local ok, err = pcall(ui.loaders[key])
      local nameMissing, missingNow = MissingState()
      ui.namesMissing, ui.missingIds = nameMissing, missingNow   -- the item-info event below redraws this view when one of them arrives
      if not ok then Print(format(L["win.screenError"], key, tostring(err))) end
      -- si algun nombre aun no estaba cargado, se vuelve a dibujar una sola vez
      if nameMissing and (retry or 0) < 4 then
        C_Timer.After(1.5, function()
          if ui.current == key and ui:IsShown() then ui.open(key, (retry or 0) + 1) end
        end)
      end
    end

    function ui.refresh()
      if GF.redrawProbe then   -- diagnostic: /gff redraws counts who asks for each redraw
        local s = debugstack and debugstack(2, 3, 0) or "?"
        s = s:gsub("Interface\\AddOns\\GoldFinderForever\\", ""):gsub("%s*\n%s*", " <- "):sub(1, 160)
        GF.redrawProbe[s] = (GF.redrawProbe[s] or 0) + 1
      end
      local parts = { ScanAgeText(), TSM_API and L["win.tsmOn"] or L["win.tsmOff"] }
      ui.status:SetText(table.concat(parts, "   |   "))
      -- en la subasta, Compras aparece o desaparece segun lo que falte para el paso actual
      if auction then pcall(ui.layoutNav) end
      if ui.side then pcall(ui.side.update) end
      ui.open(ui.current)
    end

    ui:SetScript("OnShow", function() ui.refresh() end)
    uiInstances[#uiInstances + 1] = ui
    ui.refresh()
    return ui
  end

  return { Create = CreateUI }
end
