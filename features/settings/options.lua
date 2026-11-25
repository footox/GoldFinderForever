-- features/settings/options.lua: Options > AddOns > GoldFinder Forever, built with the native Settings API (checkboxes,
-- sections, Defaults and the game's search). Each row goes in through Settings.RegisterInitializer, which inserts it
-- from Blizzard's secure code, so the options search is not tainted by the addon. Without the API (or on another
-- client) nothing is registered and the Ajustes tab of /gff keeps showing its own page (features/settings/page.lua).

local _, GF = ...

-- d: uiInstances, UpdateTracker, Char, BankerName, ResolveFullName, FirstName, InvalidateRoutes, Vendor
-- Returns { Register = fn, Open = fn(fallback), Set = fn(key, value) }.
function GF.InitOptions(d)
  local UI = GF.UI
  local Skin = UI.Skin
  local Cfg, L, Print, Money, DEFAULTS = GF.Cfg, GF.L, GF.Print, GF.Money, GF.DEFAULTS
  local uiInstances, UpdateTracker, Char, BankerName, ResolveFullName, FirstName, InvalidateRoutes, Vendor =
    d.uiInstances, d.UpdateTracker, d.Char, d.BankerName, d.ResolveFullName, d.FirstName, d.InvalidateRoutes, d.Vendor
  local floor, format = math.floor, string.format
  local optionsCategory

  local function RegisterOptions()
    local S = Settings
    if optionsCategory or type(S) ~= "table" or type(S.VarType) ~= "table" then return end
    for _, fn in ipairs({ "RegisterVerticalLayoutCategory", "RegisterAddOnCategory", "RegisterAddOnSetting",
        "RegisterProxySetting", "RegisterInitializer", "CreateCheckboxInitializer", "CreateSliderOptions",
        "CreateSliderInitializer" }) do
      if type(S[fn]) ~= "function" then return end
    end
    local BOOL, NUM = S.VarType.Boolean, S.VarType.Number
    local cat = S.RegisterVerticalLayoutCategory("GoldFinder Forever")

    local function refreshAll() for _, u in ipairs(uiInstances) do pcall(u.refresh) end end
    local function refreshShown() for _, u in ipairs(uiInstances) do if u:IsVisible() then pcall(u.refresh) end end end
    local function tracker() xpcall(UpdateTracker, geterrorhandler()) end

    -- los mismos efectos que tenia la pagina de Ajustes (y los comandos /gff ruta y /gff tope)
    local function applied(key)
      if key == "nextSteps" or key == "gamePlan" or key == "trackerMode" or key == "trackerGather" then tracker() end
      if key == "recipeNotes" and Skin.RecipeNotes then pcall(Skin.RecipeNotes.refresh) end
      if key == "shopping" or key == "craftTab" or key == "routeTab" or key == "profTabs" then
        if Skin.ProfTabs then pcall(Skin.ProfTabs.later) end
        for _, u in ipairs(uiInstances) do
          pcall(u.layoutNav)
          if (not Cfg("shopping") and u.current == "compras") or (not Cfg("craftTab") and u.current == "fabricar")
              or (not Cfg("routeTab") and u.current == "ruta") then
            pcall(u.open, "resumen")
          end
        end
      end
      if key == "sellPanel" or key == "vendorBox" then pcall(Vendor.RefreshSellPanel); pcall(Vendor.RefreshVendor) end
      if key == "routeSpan" or key == "sellCap" then
        InvalidateRoutes()
        tracker()
        refreshAll()
      else
        refreshShown()
      end
    end

    local function header(name, tip)
      local make = CreateSettingsListSectionHeaderInitializer
      if type(make) ~= "function" then return end
      if type(CreateSecureDelegate) == "function" then make = CreateSecureDelegate(make) end
      local init = make(name, tip)
      if type(init) == "table" then S.RegisterInitializer(cat, init) end
    end

    local function check(key, label, tip)
      local setting = S.RegisterAddOnSetting(cat, "GoldFinderForever_" .. key, key, GoldFinderForeverDB, BOOL, label, DEFAULTS[key])
      setting:SetValueChangedCallback(function() applied(key) end)
      S.RegisterInitializer(cat, S.CreateCheckboxInitializer(setting, nil, tip))
    end

    local function slider(setting, lo, hi, step, fmt, tip)
      local o = S.CreateSliderOptions(lo, hi, step)
      local mixin = MinimalSliderWithSteppersMixin
      if fmt and o.SetLabelFormatter and mixin and mixin.Label then o:SetLabelFormatter(mixin.Label.Right, fmt) end
      S.RegisterInitializer(cat, S.CreateSliderInitializer(setting, o, tip))
      return o
    end

    -- numeros enteros guardados tal cual en GoldFinderForeverDB (mismos nombres que usan Cfg y los comandos)
    local function number(key, label, lo, hi, step, tip)
      local setting = S.RegisterAddOnSetting(cat, "GoldFinderForever_" .. key, key, GoldFinderForeverDB, NUM, label, DEFAULTS[key])
      setting:SetValueChangedCallback(function()
        local v = tonumber(GoldFinderForeverDB[key])
        if v and v ~= floor(v) then GoldFinderForeverDB[key] = floor(v + 0.5) end
        applied(key)
      end)
      slider(setting, lo, hi, step, function(v) return tostring(floor(v + 0.5)) end, tip)
    end

    header(L["opt.hLang"])
    local LANGS = { "auto", "enUS", "esES" }
    local langSetting = S.RegisterProxySetting(cat, "GoldFinderForever_language", NUM, L["opt.language.l"], 1,
      function()
        for i, k in ipairs(LANGS) do if k == Cfg("language") then return i end end
        return 1
      end,
      function(i)
        GoldFinderForeverDB.language = LANGS[floor((tonumber(i) or 1) + 0.5)] or "auto"
        GF.SetLocale(GF.ResolveLocale(GoldFinderForeverDB.language, GetLocale()))
        Print(L["opt.language.reload"])
        refreshAll()
      end)
    slider(langSetting, 1, 3, 1, function(i)
      local k = floor(i + 0.5)
      return k == 2 and "English" or (k == 3 and "Espa\195\177ol" or L["opt.language.auto"])
    end, L["opt.language.t"])

    header(L["opt.hTips"])
    check("tip", L["opt.tip.l"], L["opt.tip.t"])
    check("track", L["opt.track.l"], L["opt.track.t"])
    check("crossChars", L["opt.crossChars.l"],
      L["opt.crossChars.t"])
    check("questItems", L["opt.questItems.l"],
      L["opt.questItems.t"])
    check("useSkillUp", L["opt.useSkillUp.l"],
      L["opt.useSkillUp.t"])
    number("reserve", L["opt.reserve.l"], 0, 200, 1,
      L["opt.reserve.t"])

    header(L["opt.hWindows"])
    check("nextSteps", L["opt.nextSteps.l"], L["opt.nextSteps.t"])
    -- donde va el siguiente paso: deslizador con pasos (el desplegable nativo falla en el cliente Forever)
    local MODES = { "objetivos", "flotante" }
    local mode = S.RegisterProxySetting(cat, "GoldFinderForever_trackerMode", NUM, L["opt.mode.l"], 1,
      function() return Cfg("trackerMode") == "flotante" and 2 or 1 end,
      function(i)
        GoldFinderForeverDB.trackerMode = MODES[floor((tonumber(i) or 1) + 0.5)] or "objetivos"
        applied("trackerMode")
      end)
    slider(mode, 1, 2, 1, function(i)
      return floor(i + 0.5) == 2 and L["opt.mode.float"] or L["opt.mode.tracker"]
    end, L["opt.mode.t"])
    check("gamePlan", L["opt.gamePlan.l"],
      L["opt.gamePlan.t"])
    check("trackerGather", L["opt.trackerGather.l"], L["opt.trackerGather.t"])
    check("readyAlert", L["opt.readyAlert.l"], L["opt.readyAlert.t"])
    check("shopping", L["opt.shopping.l"], L["opt.shopping.t"])
    check("mailPanel", L["opt.mailPanel.l"],
      L["opt.mailPanel.t"])
    check("bankPanel", L["opt.bankPanel.l"], L["opt.bankPanel.t"])
    check("vendorBox", L["opt.vendorBox.l"],
      L["opt.vendorBox.t"])
    check("sellPanel", L["opt.sellPanel.l"],
      L["opt.sellPanel.t"])

    header(L["opt.hProf"],
      L["opt.hProf.t"])
    check("craftTab", L["opt.craftTab.l"], L["opt.craftTab.t"])
    check("routeTab", L["opt.routeTab.l"],
      L["opt.routeTab.t"])
    check("profTabs", L["opt.profTabs.l"],
      L["opt.profTabs.t"])
    check("recipeNotes", L["opt.recipeNotes.l"],
      L["opt.recipeNotes.t"])
    check("auctionMaterials", L["opt.auctionMaterials.l"], L["opt.auctionMaterials.t"])
    check("trainerMarks", L["opt.trainerMarks.l"], L["opt.trainerMarks.t"])
    check("penguin", L["opt.penguin.l"], L["opt.penguin.t"])
    number("routeSpan", L["opt.routeSpan.l"], 5, 100, 1,
      L["opt.routeSpan.t"])
    number("sellCap", L["opt.sellCap.l"], 0, 1000, 1,
      L["opt.sellCap.t"])
    -- profesiones de este personaje que cuentan (materiales a guardar, patrones y siguiente paso)
    -- Las que aprendas despues de entrar se anaden con SKILL_LINES_CHANGED (ver Skin.OptionsSync): la API Settings no
    -- deja quitar ni mover filas, asi que una profesion nueva aparece al final de la pagina hasta el proximo /reload.
    local profSeen = {}
    local function addProfs()
      local profs = {}
      for prof in pairs(Char().prof) do if not profSeen[prof] then profs[#profs + 1] = prof end end
      table.sort(profs)
      for _, prof in ipairs(profs) do
        profSeen[prof] = true
        local setting = S.RegisterProxySetting(cat, "GoldFinderForever_prof_" .. (prof:gsub("[^%w]", "_")), BOOL,
          format(L["opt.profCount.l"], prof), true,
          function() return not Char().off[prof] end,
          function(on)
            Char().off[prof] = (not on) or nil
            tracker()
            refreshAll()
          end)
        S.RegisterInitializer(cat, S.CreateCheckboxInitializer(setting, nil,
          L["opt.profCount.t"]))
      end
    end
    addProfs()

    header(L["opt.hAuction"])
    local gain = S.RegisterProxySetting(cat, "GoldFinderForever_minGain", NUM, L["opt.minGain.l"],
      floor(DEFAULTS.minGain / 100),
      function() return floor((tonumber(Cfg("minGain")) or 0) / 100 + 0.5) end,
      function(silver)
        GoldFinderForeverDB.minGain = math.max(0, floor((tonumber(silver) or 0) + 0.5)) * 100
        refreshShown()
      end)
    slider(gain, 0, 5000, 5, function(silver) return Money(floor(silver + 0.5) * 100) end,
      L["opt.minGain.t"])
    number("minMargin", L["opt.minMargin.l"], 0, 200, 1, L["opt.minMargin.t"])
    -- boton Subastar de la lista Bolsas (como una operacion de TSM)
    number("postMinPct", L["opt.postMin.l"], 0, 100, 5,
      L["opt.postMin.t"])
    number("postMaxPct", L["opt.postMax.l"], 100, 500, 10,
      L["opt.postMax.t"])
    number("postUndercut", L["opt.postUndercut.l"], 0, 500, 1,
      L["opt.postUndercut.t"])
    number("postCapDays", L["opt.postCap.l"], 1, 14, 1,
      L["opt.postCap.t"])
    number("postRefreshMin", L["opt.postRefresh.l"], 0, 120, 1, L["opt.postRefresh.t"])
    number("postDuration", L["opt.postDuration.l"], 12, 24, 12, L["opt.postDuration.t"])
    -- banquero: se elige entre los personajes con los que ya has entrado; un deslizador con pasos en vez de un
    -- desplegable, porque el desplegable nativo falla en el cliente Forever (lo mismo hace SkillUp Forever)
    -- La lista se rehace (misma tabla) al abrir el panel de opciones: recoge fichas nuevas y nombres ya completos.
    local names, seen, bankerOpts = {}, {}, nil
    local function addName(n)
      if n and n ~= "" and not seen[n:lower()] then seen[n:lower()] = true; names[#names + 1] = n end
    end
    local function buildNames()
      for i = #names, 1, -1 do names[i] = nil end
      for k in pairs(seen) do seen[k] = nil end
      for key in pairs(GoldFinderForeverDB.chars or {}) do addName(ResolveFullName(key:match("^([^-]+)") or key)) end
      addName(BankerName())
      table.sort(names)
      table.insert(names, 1, "")   -- "" = ninguno
      if bankerOpts then bankerOpts.maxValue = math.max(2, #names) end
    end
    buildNames()
    local function bankerIndex()
      local cur = BankerName()
      if not cur then return 1 end
      for i, name in ipairs(names) do
        if name ~= "" and (name:lower() == cur:lower()
            or (not cur:find(" ", 1, true) and FirstName(name):lower() == cur:lower())) then
          return i
        end
      end
      return 1
    end
    local banker = S.RegisterProxySetting(cat, "GoldFinderForever_banker", NUM, L["opt.banker.l"], 1, bankerIndex,
      function(i)
        GoldFinderForeverDB.banker = ResolveFullName(names[floor((tonumber(i) or 1) + 0.5)] or "") or ""
        refreshAll()
      end)
    bankerOpts = slider(banker, 1, math.max(2, #names), 1, function(i)
      local n = names[floor(i + 0.5)]
      return (n and n ~= "") and n or L["opt.none"]
    end, L["opt.banker.t"])

    S.RegisterAddOnCategory(cat)
    optionsCategory = cat

    -- filas por personaje al dia: profesiones nuevas (fuera de combate) y lista de banqueros
    Skin.OptionsSync = function(onlyNames)
      if not onlyNames and not (InCombatLockdown and InCombatLockdown()) then addProfs() end
      buildNames()
    end
    if type(SettingsPanel) == "table" and SettingsPanel.HookScript then
      SettingsPanel:HookScript("OnShow", function() pcall(Skin.OptionsSync, true) end)
    end
  end

  -- fallback (opcional): se llama si un frame despues el panel de opciones no se ve (el abridor no hizo nada)
  local OpenOptions = function(fallback)
    if not optionsCategory then return false end
    if InCombatLockdown and InCombatLockdown() then
      Print(L["opt.combat"])
      return false
    end
    local id = optionsCategory.GetID and optionsCategory:GetID()
    -- el abridor del cliente, llamado de forma segura (como SkillUp Forever); si no esta, el de la API Settings
    local open = C_SettingsUtil and C_SettingsUtil.OpenSettingsPanel
    local called = false
    if type(open) == "function" and type(securecallfunction) == "function" then
      called = pcall(securecallfunction, open, id)
    end
    if not called and Settings and type(Settings.OpenToCategory) == "function" then
      called = pcall(Settings.OpenToCategory, id)
    end
    if not called then return false end
    C_Timer.After(0, function()
      local sp = rawget(_G, "SettingsPanel")
      if not (type(sp) == "table" and sp.IsShown and sp:IsShown()) and fallback then
        xpcall(fallback, geterrorhandler())
      end
    end)
    return true
  end

  -- Cambia una opcion por la API Settings (asi la pagina de opciones y sus efectos quedan al dia) o, sin ella,
  -- directamente en GoldFinderForeverDB.
  local function SetOption(key, value)
    if optionsCategory and Settings.SetValue and pcall(Settings.SetValue, "GoldFinderForever_" .. key, value)
        and GoldFinderForeverDB[key] == value then
      return
    end
    GoldFinderForeverDB[key] = value
    for _, u in ipairs(uiInstances) do pcall(u.refresh) end
  end

  return { Register = RegisterOptions, Open = OpenOptions, Set = SetOption }
end
