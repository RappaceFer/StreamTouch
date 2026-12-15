-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- 4.4.0 : nos propres cadres (joueur, cible, familier, cible de la cible), au style du jeu, réglables.
-- Boutons sécurisés : toucher un cadre cible le personnage, même en combat ; clic droit : son menu.
-- En combat, le jeu cache certaines valeurs aux addons (« secrètes ») : les barres et les chiffres les
-- affichent quand même (le jeu les écrit lui-même), mais on ne calcule rien avec.
-- Ils sont désactivés au départ : page « Cadres » des réglages, « Nos cadres ». Revenir à ceux du jeu
-- demande de recharger l'interface.
local _, addon = ...
if not addon or not addon.enabled then return end
local pcall = addon.pcall or pcall

local U = {frames = {}, byKey = {}}
addon.unites = U
local WHITE = "Interface\\Buttons\\WHITE8X8"
U.TEXTURES = {{"lisse", "Lisse", "Interface\\TargetingFrame\\UI-StatusBar"},
    {"plate", "Plate", WHITE}, {"raid", "Raid", "Interface\\RaidFrame\\Raid-Bar-Hp-Fill"}}
U.TEXTS = {{"pct", "%"}, {"val", "Valeur"}, {"both", "Les deux"}, {"none", "Rien"}}
U.UNITS = {
    {key = "player", unit = "player", label = "Joueur", pos = {.38, .17}, w = 230, h = 46, blizz = {"PlayerFrame"}},
    {key = "target", unit = "target", label = "Cible", pos = {.62, .17}, w = 230, h = 46, blizz = {"TargetFrame", "ComboFrame"}},
    {key = "pet", unit = "pet", label = "Familier", pos = {.30, .09}, w = 150, h = 30, blizz = {"PetFrame"}},
    {key = "targettarget", unit = "targettarget", label = "Cible de la cible", pos = {.80, .24}, w = 150, h = 30},
}
for _, d in ipairs(U.UNITS) do U.byKey[d.key] = d end

-- ===== Réglages enregistrés ====================================================================
function U.Config()
    StreamingTouchDB = StreamingTouchDB or {}
    local c = StreamingTouchDB.unites
    if type(c) ~= "table" then
        c = {texture = "lisse", text = "both", color = "class", border = "gold", units = {}}
        StreamingTouchDB.unites = c
    end
    if type(c.units) ~= "table" then c.units = {} end
    for _, d in ipairs(U.UNITS) do
        if type(c.units[d.key]) ~= "table" then c.units[d.key] = {} end
    end
    return c
end
function U.On() return U.Config().on and true or false end
local function UC(key) return U.Config().units[key] end

local function Texture()
    local t = U.Config().texture
    for _, x in ipairs(U.TEXTURES) do if x[1] == t then return x[3] end end
    return U.TEXTURES[1][3]
end

-- ===== Petits outils =============================================================================
local function Font(parent, size, justify)
    local f = parent:CreateFontString(nil, "OVERLAY")
    f:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "OUTLINE")
    f:SetShadowOffset(1, -1)
    if justify then f:SetJustifyH(justify) end
    return f
end
local function Bar(parent)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(Texture())
    b:SetMinMaxValues(0, 1)
    b:SetValue(1)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(0, 0, 0, .55)
    return b
end
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end

-- Un nombre (même secret) en texte court : 12,3 k.
local function Short(fs, v)
    local fn = AbbreviateLargeNumbers or AbbreviateNumbers
    if fn then
        local ok, s = pcall(fn, v)
        if ok and s then fs:SetText(s) return end
    end
    if not pcall(fs.SetFormattedText, fs, "%d", v) then fs:SetText("") end
end
-- Le pourcentage, même quand les valeurs sont secrètes (le jeu le calcule lui-même).
local function Percent(unit, power)
    local fn = power and UnitPowerPercent or UnitHealthPercent
    if fn and CurveConstants and CurveConstants.ScaleTo100 then
        local ok, v = pcall(fn, unit, true, CurveConstants.ScaleTo100)
        if ok and v ~= nil then return v end
    end
    return nil
end
local function Fill(fs, unit, cur, max, power)
    local mode = U.Config().text or "both"
    if mode == "none" then fs:SetText("") return end
    local pct = Percent(unit, power)
    if pct == nil and not Secret(cur) and not Secret(max) and max and max > 0 then pct = cur / max * 100 end
    if mode == "pct" then
        if pct == nil or not pcall(fs.SetFormattedText, fs, "%.0f %%", pct) then Short(fs, cur) end
    elseif mode == "val" then
        Short(fs, cur)
    else
        local ok, s = pcall(AbbreviateLargeNumbers or AbbreviateNumbers or tostring, cur)
        if pct ~= nil and ok and s and pcall(fs.SetFormattedText, fs, "%s · %.0f %%", s, pct) then return end
        Short(fs, cur)
    end
end

-- ===== Un cadre ==================================================================================
function U.Build(d)
    if U.byKey[d.key].frame then return U.byKey[d.key].frame end
    local f = CreateFrame("Button", "StreamingTouchUnite_" .. d.key, UIParent, "SecureUnitButtonTemplate")
    d.frame = f
    f.key, f.unit, f.def = d.key, d.unit, d
    f:SetAttribute("unit", d.unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f:RegisterForClicks("AnyUp")
    f:SetFrameStrata("LOW")
    -- Fond et bordure.
    f.back = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    f.back:SetTexture(WHITE)
    f.back:SetAllPoints()
    f.edge = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.edge:SetPoint("TOPLEFT", -3, 3)
    f.edge:SetPoint("BOTTOMRIGHT", 3, -3)
    f.edge:SetFrameLevel(f:GetFrameLevel() + 3)
    -- Vie, ressource.
    f.hp = Bar(f)
    f.hp:SetPoint("TOPLEFT", 2, -2)
    f.hp:SetPoint("TOPRIGHT", -2, -2)
    f.pp = Bar(f)
    f.pp:SetPoint("BOTTOMLEFT", 2, 2)
    f.pp:SetPoint("BOTTOMRIGHT", -2, 2)
    -- Textes.
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints()
    top:SetFrameLevel(f:GetFrameLevel() + 5)
    f.top = top
    f.name = Font(top, 13, "LEFT")
    f.name:SetPoint("LEFT", f.hp, "LEFT", 6, 0)
    f.hpText = Font(top, 12, "RIGHT")
    f.hpText:SetPoint("RIGHT", f.hp, "RIGHT", -6, 0)
    f.ppText = Font(top, 10, "RIGHT")
    f.ppText:SetPoint("RIGHT", f.pp, "RIGHT", -6, 0)
    f.level = Font(top, 12, "LEFT")
    f.level:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 2, 3)
    f.tag = Font(top, 11, "RIGHT")
    f.tag:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -2, 3)
    f.status = Font(top, 13)
    f.status:SetPoint("CENTER", f.hp, "CENTER", 0, 0)
    -- Marqueur de raid et chef de groupe.
    f.mark = top:CreateTexture(nil, "OVERLAY")
    f.mark:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcons")
    f.mark:SetSize(20, 20)
    f.mark:SetPoint("CENTER", f, "TOP", 0, 0)
    f.mark:Hide()
    f.lead = top:CreateTexture(nil, "OVERLAY")
    f.lead:SetTexture("Interface\\GroupFrame\\UI-Group-LeaderIcon")
    f.lead:SetSize(16, 16)
    f.lead:SetPoint("CENTER", f, "TOPLEFT", 2, 0)
    f.lead:Hide()
    -- La cible choisie : liseré doré qui s'allume (sauf sur le cadre de la cible lui-même).
    f.sel = f:CreateTexture(nil, "OVERLAY")
    f.sel:SetTexture(WHITE)
    f.sel:SetPoint("TOPLEFT", -4, 4)
    f.sel:SetPoint("BOTTOMRIGHT", 4, -4)
    f.sel:SetVertexColor(1, .82, .2, .35)
    f.sel:SetBlendMode("ADD")
    f.sel:Hide()
    -- Les évènements de ce personnage seulement.
    f.ev = CreateFrame("Frame", nil, f)
    for _, e in ipairs({"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER",
        "UNIT_NAME_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_CONNECTION", "UNIT_FLAGS"}) do
        pcall(f.ev.RegisterUnitEvent, f.ev, e, d.unit)
    end
    f.ev:SetScript("OnEvent", function(_, e)
        if e == "UNIT_HEALTH" or e == "UNIT_MAXHEALTH" then pcall(U.Health, f)
        elseif e == "UNIT_POWER_UPDATE" or e == "UNIT_MAXPOWER" then pcall(U.Power, f)
        else pcall(U.Full, f) end
    end)
    f:SetScript("OnShow", function(self) pcall(U.Full, self) end)
    RegisterUnitWatch(f)
    U.frames[#U.frames + 1] = f
    return f
end

-- Couleurs.
local function ClassColor(unit)
    local ok, isPlayer = pcall(UnitIsPlayer, unit)
    if ok and isPlayer then
        local _, class = UnitClass(unit)
        local c = class and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[class]
        if c then return c.r, c.g, c.b end
    end
    local okR, reaction = pcall(UnitReaction, unit, "player")
    if okR and reaction and not Secret(reaction) then
        if reaction <= 3 then return .85, .2, .15 end
        if reaction == 4 then return .95, .8, .2 end
        return .2, .75, .25
    end
    return .2, .75, .25
end
local function HealthColor(f)
    local mode = U.Config().color
    if mode == "green" then return .2, .75, .25 end
    local tapped = false
    pcall(function() tapped = UnitIsTapDenied(f.unit) == true end)
    if tapped then return .5, .5, .5 end
    return ClassColor(f.unit)
end

function U.Health(f)
    local unit = f.unit
    if not UnitExists(unit) then return end
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    pcall(f.hp.SetMinMaxValues, f.hp, 0, max)
    pcall(f.hp.SetValue, f.hp, cur)
    local dead, ghost, off = false, false, false
    pcall(function() dead = UnitIsDead(unit) == true end)
    pcall(function() ghost = UnitIsGhost(unit) == true end)
    pcall(function() off = UnitIsConnected(unit) == false end)
    if dead or ghost or off then
        f.hpText:SetText("")
        f.status:SetText(off and "Déconnecté" or ghost and "Fantôme" or "Mort")
    else
        f.status:SetText("")
        Fill(f.hpText, unit, cur, max, false)
    end
end
function U.Power(f)
    local unit = f.unit
    if not UnitExists(unit) or not f.pp:IsShown() then return end
    local cur, max = UnitPower(unit), UnitPowerMax(unit)
    pcall(f.pp.SetMinMaxValues, f.pp, 0, max)
    pcall(f.pp.SetValue, f.pp, cur)
    local _, token = UnitPowerType(unit)
    local c = token and PowerBarColor and PowerBarColor[token]
    if c then f.pp:SetStatusBarColor(c.r, c.g, c.b) else f.pp:SetStatusBarColor(.2, .4, .95) end
    if f.big then Fill(f.ppText, unit, cur, max, true) else f.ppText:SetText("") end
end
local LOOK = {elite = {"ÉLITE", 1, .82, .3}, worldboss = {"BOSS", 1, .25, .2},
    rare = {"RARE", .8, .85, .95}, rareelite = {"RARE ÉLITE", .78, .5, 1}}
function U.Full(f)
    local unit = f.unit
    if not UnitExists(unit) then return end
    local cfg = UC(f.key)
    f.hp:SetStatusBarColor(HealthColor(f))
    f.name:SetShown(cfg.name ~= false)
    pcall(f.name.SetText, f.name, UnitName(unit))
    local lv = UnitLevel(unit)
    if Secret(lv) then pcall(f.level.SetText, f.level, lv)
    else
        f.level:SetText(lv and lv > 0 and tostring(lv) or "??")
        local r, g, b = 1, .82, .3
        if unit ~= "player" and lv and lv > 0 and GetQuestDifficultyColor then
            local ok, c = pcall(GetQuestDifficultyColor, lv)
            if ok and c then r, g, b = c.r, c.g, c.b end
        end
        f.level:SetTextColor(r, g, b)
    end
    f.level:SetShown(cfg.level ~= false)
    -- Élite, rare, boss : étiquette et liseré de couleur.
    local kind
    pcall(function() local c = UnitClassification(unit) if not Secret(c) then kind = c end end)
    local look = kind and LOOK[kind]
    local gold = U.Config().border ~= "black"
    if look then
        f.tag:SetText(look[1])
        f.tag:SetTextColor(look[2], look[3], look[4])
        f.edge:SetBackdropBorderColor(look[2], look[3], look[4], 1)
    else
        f.tag:SetText("")
        if gold then f.edge:SetBackdropBorderColor(.85, .7, .4, .9) else f.edge:SetBackdropBorderColor(0, 0, 0, 1) end
    end
    -- Marqueur et chef.
    local idx = GetRaidTargetIndex and GetRaidTargetIndex(unit)
    if idx and not Secret(idx) and SetRaidTargetIconTexture then
        SetRaidTargetIconTexture(f.mark, idx)
        f.mark:Show()
    else
        f.mark:Hide()
    end
    local lead = false
    pcall(function() lead = UnitIsGroupLeader(unit) == true end)
    f.lead:SetShown(lead)
    U.Health(f)
    U.Power(f)
    if addon.JcJIcone and (f.key == "player" or f.key == "target") then pcall(addon.JcJIcone, f.unit, f) end
end

-- Taille, bordure, texture, place.
function U.Style(f)
    if InCombatLockdown() then addon.AfterCombat("unites", U.ApplyAll) return end
    local c, cfg, d = U.Config(), UC(f.key), f.def
    local w = d.w * (tonumber(cfg.width) or 1)
    local h = d.h * (tonumber(cfg.height) or 1)
    f:SetSize(w, h)
    f:SetScale(math.max(.5, math.min(2, tonumber(cfg.scale) or 1)))
    f.back:SetVertexColor(.03, .035, .05, .85)
    local gold = c.border ~= "black"
    f.edge:SetBackdrop({edgeFile = gold and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE,
        edgeSize = gold and 12 or 1, insets = {left = 0, right = 0, top = 0, bottom = 0}})
    f.edge:ClearAllPoints()
    if gold then f.edge:SetPoint("TOPLEFT", -4, 4) f.edge:SetPoint("BOTTOMRIGHT", 4, -4)
    else f.edge:SetPoint("TOPLEFT", -1, 1) f.edge:SetPoint("BOTTOMRIGHT", 1, -1) end
    local tex = Texture()
    f.hp:SetStatusBarTexture(tex)
    f.pp:SetStatusBarTexture(tex)
    local power = cfg.power ~= false
    local ph = power and math.max(6, math.floor(h * .26)) or 0
    f.pp:SetHeight(math.max(1, ph))
    f.pp:SetShown(power)
    f.hp:SetPoint("BOTTOMLEFT", 2, power and (ph + 3) or 2)
    f.hp:SetPoint("BOTTOMRIGHT", -2, power and (ph + 3) or 2)
    f.big = power and ph >= 11
    local fs = math.max(9, math.min(16, math.floor(h * .3)))
    f.name:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", fs, "OUTLINE")
    f.hpText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, fs - 1), "OUTLINE")
    U.Place(f)
    -- Caché à la demande : plus surveillé (le joueur et les autres).
    if cfg.off then
        UnregisterUnitWatch(f)
        f:Hide()
    else
        RegisterUnitWatch(f)
    end
end
function U.Place(f)
    if InCombatLockdown() then return end
    local cfg, d = UC(f.key), f.def
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local pos = cfg.pos
    local x = pos and tonumber(pos.x) or W * d.pos[1]
    local y = pos and tonumber(pos.y) or H * d.pos[2]
    local s = f:GetScale() or 1
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end

-- Les cadres du jeu : rangés dans un cadre caché (ils reviennent en rechargeant l'interface).
U.hidden = CreateFrame("Frame")
U.hidden:Hide()
function U.HideBlizzard()
    for _, d in ipairs(U.UNITS) do
        for _, name in ipairs(d.blizz or {}) do
            local f = _G[name]
            if f and not f.stUnite then
                f.stUnite = true
                pcall(f.UnregisterAllEvents, f)
                pcall(f.Hide, f)
                pcall(f.SetParent, f, U.hidden)
            end
        end
    end
end

function U.ApplyAll()
    if not U.On() then return end
    if InCombatLockdown() then addon.AfterCombat("unites", U.ApplyAll) return end
    U.HideBlizzard()
    addon.plaques = addon.plaques or {}
    for _, d in ipairs(U.UNITS) do
        local f = U.Build(d)
        pcall(U.Style, f)
        if f:IsShown() then pcall(U.Full, f) end
        if d.key == "player" or d.key == "target" then addon.plaques[d.key] = f end
    end
    if addon.PlacerJcJ then pcall(addon.PlacerJcJ) end
end

-- La cible change : son cadre, celui de la cible de la cible, et le liseré de sélection.
local ev = CreateFrame("Frame")
for _, e in ipairs({"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "UNIT_TARGET",
    "UNIT_PET", "RAID_TARGET_UPDATE", "PARTY_LEADER_CHANGED", "GROUP_ROSTER_UPDATE", "UI_SCALE_CHANGED",
    "DISPLAY_SIZE_CHANGED"}) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, arg)
    if e == "ADDON_LOADED" then
        if arg == "StreamingTouch" and U.On() then pcall(U.ApplyAll) end
        return
    end
    if not U.On() then return end
    if e == "PLAYER_LOGIN" or e == "PLAYER_ENTERING_WORLD" or e == "UI_SCALE_CHANGED" or e == "DISPLAY_SIZE_CHANGED" then
        pcall(U.ApplyAll)
        return
    end
    if e == "UNIT_TARGET" and arg ~= "target" then return end
    for _, f in ipairs(U.frames) do
        if f:IsShown() then pcall(U.Full, f) end
        local isTarget = false
        if f.key ~= "target" then pcall(function() isTarget = UnitIsUnit(f.unit, "target") == true end) end
        f.sel:SetShown(isTarget)
    end
end)
-- La cible de la cible n'a pas d'évènement quand sa vie change : une fois par demi-seconde, si elle est là.
C_Timer.NewTicker(.5, function()
    local d = U.byKey.targettarget
    local f = d and d.frame
    if f and f:IsShown() then pcall(U.Full, f) end
end)

-- ===== Déplacer au doigt =========================================================================
function U.StartMove(done)
    if InCombatLockdown() then addon.CombatHint() return end
    U.moving = true
    for _, f in ipairs(U.frames) do
        local o = f.mover
        if not o then
            o = CreateFrame("Frame", nil, UIParent)
            o:SetFrameStrata("DIALOG")
            o:EnableMouse(true)
            o.tex = o:CreateTexture(nil, "OVERLAY")
            o.tex:SetAllPoints()
            o.tex:SetColorTexture(.2, .8, .3, .35)
            o.text = Font(o, 13)
            o.text:SetPoint("CENTER")
            o.text:SetText(f.def.label)
            o:SetScript("OnMouseDown", function(self)
                local s = UIParent:GetEffectiveScale()
                local x, y = GetCursorPosition()
                local cx, cy = f:GetCenter()
                local k = f:GetEffectiveScale() / s
                self.grab = {x / s, y / s, cx * k, cy * k}
            end)
            o:SetScript("OnMouseUp", function(self) self.grab = nil end)
            o:SetScript("OnUpdate", function(self)
                local g = self.grab
                if not g or InCombatLockdown() then return end
                local s = UIParent:GetEffectiveScale()
                local x, y = GetCursorPosition()
                local W, H = UIParent:GetWidth(), UIParent:GetHeight()
                UC(f.key).pos = {x = math.max(0, math.min(W, g[3] + x / s - g[1])),
                    y = math.max(0, math.min(H, g[4] + y / s - g[2]))}
                U.Place(f)
            end)
            f.mover = o
        end
        o:ClearAllPoints()
        o:SetAllPoints(f)
        o:SetShown(not UC(f.key).off)
    end
    -- Un bouton « Terminé » au milieu de l'écran.
    local fin = U.finish
    if not fin then
        fin = addon.UI.Button(UIParent, 200, 44, "Terminé", function() U.EndMove() end)
        fin:SetFrameStrata("DIALOG")
        fin:SetPoint("TOP", UIParent, "TOP", 0, -120)
        U.finish = fin
    end
    U.moveDone = done
    fin:Show()
end
function U.EndMove()
    U.moving = nil
    for _, f in ipairs(U.frames) do if f.mover then f.mover:Hide() end end
    if U.finish then U.finish:Hide() end
    local done = U.moveDone
    U.moveDone = nil
    if done then pcall(done) end
end

-- ===== Onglet « Cadres » des réglages ============================================================
U.sel = "player"
local function Again() if addon.settings and addon.settings.Refresh then addon.settings.Refresh() end end
local function Changed()
    if U.On() then pcall(U.ApplyAll) end
    Again()
end
local function Step(field, delta, low, high)
    local cfg = UC(U.sel)
    cfg[field] = math.max(low, math.min(high, math.floor(((tonumber(cfg[field]) or 1) + delta) * 100 + .5) / 100))
    Changed()
end
local function Pct(v) return math.floor((tonumber(v) or 1) * 100 + .5) .. " %" end

function U.BuildSettings(page, G)
    local Pill, Font2, Section, Stepper = G.Pill, G.Font, G.Section, G.Stepper
    local s = page
    Section(s, "Cadres des personnages", 0, 0, 600)
    s.on = Pill(s, 170, 34, "Nos cadres", function()
        U.Config().on = true
        pcall(U.ApplyAll)
        Again()
    end)
    s.on:SetPoint("TOPLEFT", 0, -24)
    s.off = Pill(s, 170, 34, "Ceux du jeu", function()
        U.Config().on = nil
        U.needReload = true
        Again()
    end)
    s.off:SetPoint("LEFT", s.on, "RIGHT", 8, 0)
    s.reload = Pill(s, 230, 34, "Recharger l'interface", function() ReloadUI() end, "Interface\\Icons\\Spell_Holy_Resurrection")
    s.reload:SetPoint("LEFT", s.off, "RIGHT", 8, 0)

    Section(s, "Style (tous les cadres)", 0, -70, 600)
    s.textures = {}
    for i, t in ipairs(U.TEXTURES) do
        local b = Pill(s, 100, 32, t[2], function() U.Config().texture = t[1] Changed() end)
        b:SetPoint("TOPLEFT", (i - 1) * 106, -94)
        s.textures[i] = b
    end
    s.colorClass = Pill(s, 120, 32, "Couleur : classe", function() U.Config().color = "class" Changed() end)
    s.colorClass:SetPoint("TOPLEFT", 330, -94)
    s.colorGreen = Pill(s, 120, 32, "Couleur : vert", function() U.Config().color = "green" Changed() end)
    s.colorGreen:SetPoint("LEFT", s.colorClass, "RIGHT", 6, 0)
    s.borderGold = Pill(s, 140, 32, "Bord doré", function() U.Config().border = "gold" Changed() end)
    s.borderGold:SetPoint("TOPLEFT", 0, -132)
    s.borderBlack = Pill(s, 140, 32, "Bord fin", function() U.Config().border = "black" Changed() end)
    s.borderBlack:SetPoint("LEFT", s.borderGold, "RIGHT", 6, 0)
    s.texts = {}
    s.textLabel = Font2(s, "GameFontNormalSmall", "Vie et ressource :")
    s.textLabel:SetPoint("TOPLEFT", 300, -142)
    for i, t in ipairs(U.TEXTS) do
        local b = Pill(s, 72, 32, t[2], function() U.Config().text = t[1] Changed() end)
        b:SetPoint("TOPLEFT", 300 + 110 + (i - 1) * 76 - 110, -164)
        s.texts[i] = b
    end

    Section(s, "Choisis un cadre", 0, -208, 600)
    s.units = {}
    local x = 0
    for i, d in ipairs(U.UNITS) do
        local w = #d.label * 8 + 34
        local b = Pill(s, w, 32, d.label, function() U.sel = d.key Again() end)
        b:SetPoint("TOPLEFT", x, -232)
        x = x + w + 6
        s.units[i] = b
    end
    s.shown = Pill(s, 110, 32, "Affiché", function() UC(U.sel).off = nil Changed() end)
    s.shown:SetPoint("TOPLEFT", 0, -272)
    s.hiddenB = Pill(s, 100, 32, "Caché", function() UC(U.sel).off = true Changed() end)
    s.hiddenB:SetPoint("LEFT", s.shown, "RIGHT", 6, 0)
    s.power = Pill(s, 190, 32, "", function()
        local cfg = UC(U.sel)
        cfg.power = cfg.power == false and nil or false
        Changed()
    end)
    s.power:SetPoint("LEFT", s.hiddenB, "RIGHT", 6, 0)
    s.nameB = Pill(s, 150, 32, "", function()
        local cfg = UC(U.sel)
        cfg.name = cfg.name == false and nil or false
        Changed()
    end)
    s.nameB:SetPoint("LEFT", s.power, "RIGHT", 6, 0)
    s.sizeLabel = Font2(s, "GameFontNormalSmall", "Taille")
    s.sizeLabel:SetPoint("TOPLEFT", 0, -324)
    s.size = Stepper(s, 50, -314, function() Step("scale", -.05, .5, 2) end, function() Step("scale", .05, .5, 2) end)
    s.widthLabel = Font2(s, "GameFontNormalSmall", "Largeur")
    s.widthLabel:SetPoint("TOPLEFT", 220, -324)
    s.width = Stepper(s, 280, -314, function() Step("width", -.1, .5, 2) end, function() Step("width", .1, .5, 2) end)
    s.heightLabel = Font2(s, "GameFontNormalSmall", "Hauteur")
    s.heightLabel:SetPoint("TOPLEFT", 440, -324)
    s.height = Stepper(s, 500, -314, function() Step("height", -.1, .6, 2) end, function() Step("height", .1, .6, 2) end)

    Section(s, "Place", 0, -362, 600)
    s.move = Pill(s, 240, 38, "Déplacer les cadres", function()
        if G.panel then G.panel:Hide() end
        U.StartMove(function() if not InCombatLockdown() and G.Open then G.Open(page.tabIndex) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    s.move:SetPoint("TOPLEFT", 0, -386)
    s.back = Pill(s, 200, 38, "Remettre à sa place", function()
        UC(U.sel).pos = nil
        Changed()
    end)
    s.back:SetPoint("LEFT", s.move, "RIGHT", 8, 0)
    s.help = Font2(s, "GameFontDisableSmall", "Toucher un cadre cible le personnage, même en combat. Chaque appareil garde ses places et tailles.")
    s.help:SetPoint("TOPLEFT", 0, -434)
    s.help:SetWidth(600)
    s.help:SetJustifyH("LEFT")
end

function U.RefreshSettings(s)
    if not s or not s.on then return end
    local c = U.Config()
    s.on:Paint(c.on and true or false)
    s.off:Paint(not c.on)
    s.reload:SetShown(U.needReload and true or false)
    for i, b in ipairs(s.textures) do b:Paint((c.texture or "lisse") == U.TEXTURES[i][1]) end
    s.colorClass:Paint(c.color ~= "green")
    s.colorGreen:Paint(c.color == "green")
    s.borderGold:Paint(c.border ~= "black")
    s.borderBlack:Paint(c.border == "black")
    for i, b in ipairs(s.texts) do b:Paint((c.text or "both") == U.TEXTS[i][1]) end
    for i, b in ipairs(s.units) do b:Paint(U.sel == U.UNITS[i].key) end
    local cfg = UC(U.sel)
    s.shown:Paint(not cfg.off)
    s.hiddenB:Paint(cfg.off and true or false)
    s.power.text:SetText(cfg.power == false and "Ressource : non" or "Ressource : oui")
    s.power:Paint(cfg.power ~= false)
    s.nameB.text:SetText(cfg.name == false and "Nom : non" or "Nom : oui")
    s.nameB:Paint(cfg.name ~= false)
    s.size:SetText(Pct(cfg.scale))
    s.width:SetText(Pct(cfg.width))
    s.height:SetText(Pct(cfg.height))
end

addon.extraTabs = addon.extraTabs or {}
table.insert(addon.extraTabs, 1, {
    name = "Cadres", icon = "Interface\\Icons\\Achievement_Character_Human_Male",
    build = function(page, G) U.BuildSettings(page, G) end,
    refresh = function(page) U.RefreshSettings(page) end,
})
