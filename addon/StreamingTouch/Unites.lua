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
    if not (CurveConstants and CurveConstants.ScaleTo100) then return nil end
    local ok, v
    if power then
        if not UnitPowerPercent then return nil end
        ok, v = pcall(UnitPowerPercent, unit, UnitPowerType(unit), false, CurveConstants.ScaleTo100)
    else
        if not UnitHealthPercent then return nil end
        ok, v = pcall(UnitHealthPercent, unit, true, CurveConstants.ScaleTo100)
    end
    if ok and v ~= nil then return v end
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
    f:SetScript("OnShow", function(self) pcall(U.Full, self) end)
    RegisterUnitWatch(f)
    U.frames[#U.frames + 1] = f
    return f
end

-- 4.5.2 : un seul écouteur (comme oUF dans ElvUI) : chaque évènement va au cadre qui montre cette unité
-- (aussi pendant l'aperçu, où la cible montre le joueur). Les évènements « rapides » arrivent à chaque coup.
local KIND = {UNIT_HEALTH = "hp", UNIT_HEALTH_FREQUENT = "hp", UNIT_MAXHEALTH = "hp",
    UNIT_POWER_UPDATE = "pp", UNIT_POWER_FREQUENT = "pp", UNIT_MAXPOWER = "pp", UNIT_DISPLAYPOWER = "full",
    UNIT_NAME_UPDATE = "full", UNIT_LEVEL = "full", UNIT_FACTION = "full", UNIT_CONNECTION = "full",
    UNIT_FLAGS = "full", UNIT_AURA = "aura"}
U.disp = CreateFrame("Frame")
for e in pairs(KIND) do pcall(U.disp.RegisterEvent, U.disp, e) end
U.disp:SetScript("OnEvent", function(_, e, unit)
    if not unit or not U.On() then return end
    local kind = KIND[e]
    for _, f in ipairs(U.frames) do
        if f.unit == unit and f:IsShown() then
            if kind == "hp" then pcall(U.Health, f)
            elseif kind == "pp" then
                pcall(U.Power, f)
                if f.key == "player" then pcall(U.ClassPower) end
            elseif kind == "aura" then pcall(U.Auras, f)
            else pcall(U.Full, f) end
        end
    end
end)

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
    local none = not Secret(max) and (max or 0) <= 0
    if f.big and not none then Fill(f.ppText, unit, cur, max, true) else f.ppText:SetText("") end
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
    pcall(U.Auras, f)
    if f.key == "player" then pcall(U.ClassPower) end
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
    pcall(U.Auras, f)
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

-- ===== 4.5.0 : effets au-dessus ou au-dessous du cadre (comme ElvUI) ==============================
-- Réglages par cadre : buffs / debuffs = "dessus", "dessous" ou "non" ; taille des icônes ; nombre ;
-- sur la cible, seulement les affaiblissements posés par toi (oui par défaut).
U.AURA_DEFAULT = {
    player = {buffs = "non", debuffs = "dessus"},
    target = {buffs = "dessous", debuffs = "dessus"},
    pet = {buffs = "non", debuffs = "dessous"},
    targettarget = {buffs = "non", debuffs = "non"},
}
local function Where(f, which)
    local cfg = UC(f.key)
    return cfg[which] or (U.AURA_DEFAULT[f.key] or {})[which] or "non"
end
local function NewIcon(row, i, size)
    local b = CreateFrame("Frame", nil, row)
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 1, -1)
    b.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    b.border = b:CreateTexture(nil, "BACKGROUND")
    b.border:SetTexture(WHITE)
    b.border:SetAllPoints()
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints(b.icon)
    pcall(b.cd.SetReverse, b.cd, true)
    pcall(b.cd.SetDrawEdge, b.cd, false)
    pcall(b.cd.SetHideCountdownNumbers, b.cd, false)
    b.count = Font(b, 11, "RIGHT")
    b.count:SetPoint("BOTTOMRIGHT", 1, 0)
    b.count:SetDrawLayer("OVERLAY", 7)
    b:EnableMouse(true)
    b:SetScript("OnEnter", function(self)
        if not self.index then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        pcall(GameTooltip.SetUnitAura, GameTooltip, self.unit, self.index, self.filter)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.icons[i] = b
    return b
end
local function Row(f, which)
    local row = f[which]
    if not row then
        row = CreateFrame("Frame", nil, f)
        row.icons = {}
        f[which] = row
    end
    return row
end
-- Le bas du cadre, ressources de classe comprises (les effets « dessous » se mettent sous elles).
local function Bottom(f)
    local low = f
    if f.key == "player" then
        if U.cp and U.cp:IsShown() then low = U.cp end
        if U.dm and U.dm:IsShown() then low = U.dm end
    end
    return low
end
function U.Auras(f)
    if not f or not f.unit then return end
    local cfg = UC(f.key)
    local size = tonumber(cfg.auraSize) or ((f.key == "player" or f.key == "target") and 26 or 20)
    local max = tonumber(cfg.auraMax) or 8
    local top = 18
    for _, which in ipairs({"debuffs", "buffs"}) do
        local where = Where(f, which)
        local row = Row(f, which)
        if where == "non" or not f:IsShown() or not UnitExists(f.unit) or not C_UnitAuras then
            row:Hide()
        else
            local filter = which == "buffs" and "HELPFUL" or "HARMFUL"
            if which == "debuffs" and f.key == "target" and cfg.mine ~= false then filter = "HARMFUL|PLAYER" end
            local n = 0
            for i = 1, 40 do
                if n >= max then break end
                local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, f.unit, i, filter)
                if not ok or not a then break end
                n = n + 1
                local b = row.icons[n] or NewIcon(row, n, size)
                b:SetSize(size, size)
                b.unit, b.index, b.filter = f.unit, i, filter
                pcall(b.icon.SetTexture, b.icon, a.icon)
                -- Le nombre de charges (le jeu l'écrit lui-même, même secret).
                local shown = false
                if C_UnitAuras.GetAuraApplicationDisplayCount and a.auraInstanceID then
                    local ok2, txt = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, f.unit, a.auraInstanceID, 2, 99)
                    if ok2 then shown = pcall(b.count.SetText, b.count, txt) end
                end
                if not shown and not pcall(function() b.count:SetText((a.applications or 0) > 1 and a.applications or "") end) then
                    b.count:SetText("")
                end
                -- Le temps qui reste : la roue du jeu (et ses chiffres).
                local done = false
                if C_UnitAuras.GetAuraDuration and b.cd.SetCooldownFromDurationObject and a.auraInstanceID then
                    local ok3, d = pcall(C_UnitAuras.GetAuraDuration, f.unit, a.auraInstanceID)
                    if ok3 and d then done = pcall(b.cd.SetCooldownFromDurationObject, b.cd, d) end
                end
                if not done then
                    if not pcall(function()
                        if a.duration and a.duration > 0 then b.cd:SetCooldown(a.expirationTime - a.duration, a.duration)
                        else b.cd:Clear() end
                    end) then pcall(b.cd.Clear, b.cd) end
                end
                -- Bord : la couleur du type de l'affaiblissement (magie bleu, poison vert…).
                local c
                if which == "debuffs" then pcall(function() c = DebuffTypeColor[a.dispelName or "none"] end) end
                c = c or (which == "debuffs" and {r = .8, g = 0, b = 0} or {r = .35, g = .35, b = .35})
                b.border:SetVertexColor(c.r, c.g, c.b, 1)
                b:ClearAllPoints()
                b:SetPoint("LEFT", row, "LEFT", (n - 1) * (size + 3), 0)
                b:Show()
            end
            for j = n + 1, #row.icons do row.icons[j]:Hide() end
            row:SetSize(math.max(1, n * (size + 3)), size)
            row:ClearAllPoints()
            if where == "dessus" then
                row:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, top)
                top = top + size + 4
            else
                row:SetPoint("TOPLEFT", Bottom(f), "BOTTOMLEFT", 0, -5)
            end
            row:SetShown(n > 0)
        end
    end
    -- Deux rangées « dessous » : la seconde sous la première.
    if Where(f, "buffs") == "dessous" and Where(f, "debuffs") == "dessous" and f.debuffs and f.debuffs:IsShown() then
        f.buffs:ClearAllPoints()
        f.buffs:SetPoint("TOPLEFT", f.debuffs, "BOTTOMLEFT", 0, -4)
    end
end

-- ===== 4.5.0 : ressources de classe sous le joueur (comme ElvUI) =================================
-- Points de combo (voleur, druide en félin) : 5 cases qui se remplissent, même en combat (une barre par
-- case, le jeu la remplit sans rien comparer). Druide en ours ou en félin : une fine barre de mana.
local COMBO = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 4
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
function U.ClassPower()
    local d = U.byKey.player
    local f = d and d.frame
    if not f then return end
    local _, class = UnitClass("player")
    if not U.cp then
        local cp = CreateFrame("Frame", nil, f)
        cp.list = {}
        for i = 1, 5 do
            local b = CreateFrame("StatusBar", nil, cp)
            b:SetMinMaxValues(i - 1, i)
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            b.bg:SetColorTexture(0, 0, 0, .7)
            cp.list[i] = b
        end
        U.cp = cp
        local dm = CreateFrame("StatusBar", nil, f)
        dm.bg = dm:CreateTexture(nil, "BACKGROUND")
        dm.bg:SetAllPoints()
        dm.bg:SetColorTexture(0, 0, 0, .7)
        U.dm = dm
    end
    local cp, dm = U.cp, U.dm
    local w = f:GetWidth()
    local tex = Texture()
    -- Points de combo.
    local want = (class == "ROGUE" or class == "DRUID") and UnitExists("target")
    if want and class == "DRUID" then
        local ok, form = pcall(GetShapeshiftFormID)
        want = ok and form == 1
    end
    if want and UnitCanAttack and not UnitCanAttack("player", "target") then want = false end
    if want then
        local points
        if GetComboPoints then
            local ok, v = pcall(GetComboPoints, "player", "target")
            if ok then points = v end
        end
        if points == nil then
            local ok, v = pcall(UnitPower, "player", COMBO)
            if ok then points = v end
        end
        local gap = 3
        local bw = (w - 4 * gap) / 5
        cp:SetSize(w, 9)
        cp:ClearAllPoints()
        cp:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4)
        for i, b in ipairs(cp.list) do
            b:SetStatusBarTexture(tex)
            b:SetStatusBarColor(1, .78, .25)
            b:SetSize(bw, 9)
            b:ClearAllPoints()
            b:SetPoint("LEFT", (i - 1) * (bw + gap), 0)
            if points ~= nil then pcall(b.SetValue, b, points) end
        end
        cp:Show()
        if ComboFrame then pcall(ComboFrame.SetAlpha, ComboFrame, 0) end
    else
        cp:Hide()
    end
    -- Mana du druide quand une forme utilise la rage ou l'énergie.
    local showMana = false
    if class == "DRUID" then
        local ok, pt = pcall(UnitPowerType, "player")
        showMana = ok and not Secret(pt) and pt ~= MANA
    end
    if showMana then
        dm:SetStatusBarTexture(tex)
        local c = PowerBarColor and PowerBarColor.MANA
        dm:SetStatusBarColor(c and c.r or .2, c and c.g or .4, c and c.b or .95)
        dm:SetSize(w, 6)
        dm:ClearAllPoints()
        if cp:IsShown() then dm:SetPoint("TOPLEFT", cp, "BOTTOMLEFT", 0, -3)
        else dm:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, -4) end
        pcall(dm.SetMinMaxValues, dm, 0, UnitPowerMax("player", MANA))
        pcall(dm.SetValue, dm, UnitPower("player", MANA))
        dm:Show()
    else
        dm:Hide()
    end
end
do
    local e = CreateFrame("Frame")
    for _, ev in ipairs({"PLAYER_TARGET_CHANGED", "UPDATE_SHAPESHIFT_FORM", "UNIT_POWER_FREQUENT",
        "PLAYER_COMBO_POINTS", "UNIT_COMBO_POINTS"}) do pcall(e.RegisterEvent, e, ev) end
    e:SetScript("OnEvent", function(_, ev, unit)
        if not U.On() then return end
        if ev == "UNIT_POWER_FREQUENT" and unit ~= "player" then return end
        pcall(U.ClassPower)
        local d = U.byKey.player
        if d and d.frame then pcall(U.Auras, d.frame) end
    end)
end

-- ===== 4.5.0 : aperçu pendant les réglages ======================================================
-- Onglet « Cadres » ouvert : la cible, le familier et la cible de la cible montrent ton personnage
-- (pour voir chaque réglage), et tous les cadres passent devant le menu. Menu fermé : tout redevient normal.
function U.Test(on)
    if InCombatLockdown() then
        -- Fermé en combat : l'aperçu se termine dès la fin du combat.
        if not on then addon.AfterCombat("unitesTest", function() U.Test(false) end) end
        return
    end
    on = on and U.On() and true or false
    if (U.testing or false) == on then return end
    U.testing = on
    for _, f in ipairs(U.frames) do
        local d = f.def
        if on then
            f:SetFrameStrata("TOOLTIP")
            if d.unit ~= "player" and not UC(f.key).off then
                UnregisterUnitWatch(f)
                f:SetAttribute("unit", "player")
                f.unit = "player"
                f:Show()
            end
        else
            f:SetFrameStrata("LOW")
            if f.unit ~= d.unit then
                f:SetAttribute("unit", d.unit)
                f.unit = d.unit
                if not UC(f.key).off then RegisterUnitWatch(f) end
            end
        end
        if f:IsShown() then pcall(U.Full, f) end
    end
end

-- ===== Déplacer au doigt =========================================================================
function U.StartMove(done)
    if InCombatLockdown() then addon.CombatHint() return end
    U.moving = true
    for _, f in ipairs(U.frames) do
        local o = f.mover
        if not o then
            o = CreateFrame("Frame", nil, UIParent)
            o:SetFrameStrata("TOOLTIP")
            o:SetToplevel(true)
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
        -- Au moins 60 x 44 pour le doigt, même sur un petit cadre.
        o:SetPoint("CENTER", f, "CENTER")
        local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        o:SetSize(math.max(60, f:GetWidth() * k), math.max(44, f:GetHeight() * k))
        o:SetFrameLevel(9000)
        o:SetShown(not UC(f.key).off)
    end
    -- Un bouton « Terminé » au milieu de l'écran.
    local fin = U.finish
    if not fin then
        fin = addon.UI.Button(UIParent, 200, 44, "Terminé", function() U.EndMove() end)
        fin:SetFrameStrata("TOOLTIP")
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

    -- 4.5.0 : les effets du cadre choisi.
    s.buffsLabel = Font2(s, "GameFontNormalSmall", "Améliorations")
    s.buffsLabel:SetPoint("TOPLEFT", 0, -366)
    s.debuffsLabel = Font2(s, "GameFontNormalSmall", "Affaiblissements")
    s.debuffsLabel:SetPoint("TOPLEFT", 0, -406)
    s.aura = {}
    for r, which in ipairs({"buffs", "debuffs"}) do
        s.aura[which] = {}
        for i, w in ipairs({{"dessus", "Dessus"}, {"dessous", "Dessous"}, {"non", "Non"}}) do
            local b = Pill(s, 96, 32, w[2], function() UC(U.sel)[which] = w[1] Changed() end)
            b:SetPoint("TOPLEFT", 120 + (i - 1) * 100, -356 - (r - 1) * 40)
            b.value = w[1]
            s.aura[which][i] = b
        end
    end
    s.mine = Pill(s, 200, 32, "", function()
        local cfg = UC(U.sel)
        cfg.mine = cfg.mine == false and nil or false
        Changed()
    end)
    s.mine:SetPoint("TOPLEFT", 430, -396)
    s.auraSizeLabel = Font2(s, "GameFontNormalSmall", "Icônes")
    s.auraSizeLabel:SetPoint("TOPLEFT", 430, -366)
    s.auraSize = Stepper(s, 480, -356, function()
        local cfg = UC(U.sel)
        cfg.auraSize = math.max(14, (tonumber(cfg.auraSize) or 24) - 2)
        Changed()
    end, function()
        local cfg = UC(U.sel)
        cfg.auraSize = math.min(48, (tonumber(cfg.auraSize) or 24) + 2)
        Changed()
    end)
    Section(s, "Place", 0, -442, 600)
    s.move = Pill(s, 240, 38, "Déplacer les cadres", function()
        if G.panel then G.panel:Hide() end
        U.StartMove(function() if not InCombatLockdown() and G.Open then G.Open(page.tabIndex) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    s.move:SetPoint("TOPLEFT", 0, -466)
    s.back = Pill(s, 200, 38, "Remettre à sa place", function()
        UC(U.sel).pos = nil
        Changed()
    end)
    s.back:SetPoint("LEFT", s.move, "RIGHT", 8, 0)
    -- Le menu fermé : les cadres de test redeviennent normaux.
    if G.panel and not G.panel.stUniteHook then
        G.panel.stUniteHook = true
        G.panel:HookScript("OnHide", function() pcall(U.Test, false) end)
    end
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
    local f = U.byKey[U.sel] and U.byKey[U.sel].frame
    for _, which in ipairs({"buffs", "debuffs"}) do
        local where = f and Where(f, which) or "non"
        for _, b in ipairs(s.aura[which]) do b:Paint(b.value == where) end
    end
    s.mine:SetShown(U.sel == "target")
    s.mine.text:SetText(cfg.mine == false and "Tous les affaiblissements" or "Seulement les miens")
    s.mine:Paint(cfg.mine ~= false)
    s.auraSize:SetText(tostring(tonumber(cfg.auraSize) or ((U.sel == "player" or U.sel == "target") and 26 or 20)))
    -- Cet onglet est ouvert : aperçu.
    pcall(U.Test, s:IsVisible())
end

addon.extraTabs = addon.extraTabs or {}
table.insert(addon.extraTabs, 1, {
    name = "Cadres", icon = "Interface\\Icons\\Achievement_Character_Human_Male",
    build = function(page, G) U.BuildSettings(page, G) end,
    refresh = function(page) U.RefreshSettings(page) end,
})
