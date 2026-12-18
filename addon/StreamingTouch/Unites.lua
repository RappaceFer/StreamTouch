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
    -- 4.1.0 : groupe et raid (Groupe.lua).
    for _, k in ipairs({"party", "raid"}) do if type(c.units[k]) ~= "table" then c.units[k] = {} end end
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
local function Fill(fs, unit, cur, max, power, forced)
    local mode = forced or U.Config().text or "both"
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
-- 4.1.0 : f0 = un cadre déjà créé par l'en-tête de groupe ou de raid du jeu (Groupe.lua) : on l'habille
-- comme les autres ; c'est l'en-tête qui choisit son joueur, le montre et le cache.
U.groupFrames = U.groupFrames or {}
function U.Build(d, f0)
    if not f0 and U.byKey[d.key].frame then return U.byKey[d.key].frame end
    local f = f0 or CreateFrame("Button", "StreamingTouchUnite_" .. d.key, UIParent, "SecureUnitButtonTemplate")
    if f0 then
        f.groupe = true
        f.key, f.unit, f.def = d.key, f0:GetAttribute("unit"), d
    else
        d.frame = f
        f.key, f.unit, f.def = d.key, d.unit, d
        f:SetAttribute("unit", d.unit)
        f:SetAttribute("*type1", "target")
        f:SetAttribute("*type2", "togglemenu")
        f:RegisterForClicks("AnyUp")
        f:SetFrameStrata("LOW")
    end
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
    -- 4.9.0 : styles. Bord de la ressource détachée, repère du bas (ce qui se met sous le cadre),
    -- portrait à gauche du cadre.
    f.ppEdge = f.pp:CreateTexture(nil, "BACKGROUND", nil, -8)
    f.ppEdge:SetColorTexture(0, 0, 0, 1)
    f.ppEdge:SetPoint("TOPLEFT", -1, 1)
    f.ppEdge:SetPoint("BOTTOMRIGHT", 1, -1)
    f.ppEdge:Hide()
    f.dock = CreateFrame("Frame", nil, f)
    f.dock:SetPoint("TOPLEFT", f, "BOTTOMLEFT", 0, 0)
    f.dock:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", 0, 0)
    f.dock:SetHeight(1)
    f.portEdge = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    f.portEdge:SetColorTexture(0, 0, 0, 1)
    f.port = f:CreateTexture(nil, "ARTWORK")
    f.port:SetPoint("TOPRIGHT", f, "TOPLEFT", -4, 0)
    f.port:SetTexCoord(.15, .85, .15, .85)
    f.portEdge:SetPoint("TOPLEFT", f.port, "TOPLEFT", -1, 1)
    f.portEdge:SetPoint("BOTTOMRIGHT", f.port, "BOTTOMRIGHT", 1, -1)
    f.port:Hide()
    f.portEdge:Hide()
    -- Textes.
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints()
    top:SetFrameLevel(f:GetFrameLevel() + 5)
    f.top = top
    f.name = Font(top, 13, "LEFT")
    f.name:SetPoint("LEFT", f.hp, "LEFT", 6, 0)
    f.hpText = Font(top, 12, "RIGHT")
    f.hpText:SetPoint("RIGHT", f.hp, "RIGHT", -6, 0)
    -- 4.10.4 : icône d'état (combat / repos), juste avant la vie, sur le cadre du joueur.
    if d.key == "player" then
        f.state = top:CreateTexture(nil, "OVERLAY")
        f.state:SetTexture("Interface\\CharacterFrame\\UI-StateIcon")
        f.state:SetSize(18, 18)
        f.state:SetPoint("RIGHT", f.hpText, "LEFT", -3, 0)
        f.state:Hide()
    end
    f.ppText = Font(top, 10, "RIGHT")
    f.ppText:SetPoint("RIGHT", f.pp, "RIGHT", -6, 0)
    -- 4.8.3 : le niveau dans le cadre, devant le nom.
    f.level = Font(top, 12, "LEFT")
    f.level:SetPoint("LEFT", f.hp, "LEFT", 6, 0)
    f.tag = Font(top, 11, "RIGHT")
    f.tag:SetPoint("LEFT", f.pp, "LEFT", 6, 0) -- 4.8.6 : Élite / Rare / Boss dans le cadre aussi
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
    if f0 then
        U.groupFrames[#U.groupFrames + 1] = f
        return f
    end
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
            elseif kind == "aura" then -- le conteneur du jeu suit les effets lui-même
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
    if mode == "green" or not f.unit then return .2, .75, .25 end
    local tapped = false
    pcall(function() tapped = UnitIsTapDenied(f.unit) == true end)
    if tapped then return .5, .5, .5 end
    return ClassColor(f.unit)
end
-- 4.9.0 : styles des cadres (combinables). Fond : « dore » (WoW), « pixel » (ElvUI), « transparent ».
-- En plus : vie inversée, ressource détachée, portrait.
function U.Fond()
    local c = U.Config()
    if c.fond == "dore" or c.fond == "pixel" or c.fond == "transparent" then return c.fond end
    return c.border == "black" and "pixel" or "dore"
end
-- 4.9.2 : opacité du style Transparent (de 15 à 70 %, 50 % par défaut).
function U.Opacite()
    local op = math.max(.1, math.min(1, tonumber(U.Config().opacite) or .5))
    -- 4.10.2 : en combat, les cadres transparents redeviennent bien visibles (sauf si on le coupe).
    if U.inCombat and U.Config().combatPlein ~= false then op = math.max(op, .85) end
    return op
end
function U.PaintHealth(f)
    local r, g, b = HealthColor(f)
    local clear = U.Fond() == "transparent"
    local op = clear and U.Opacite() or 1
    -- 4.10.2 : en combat, la partie colorée reste bien visible (on voit la vie bouger).
    -- 4.10.4 : hors combat, elle suit l'opacité choisie (vraiment transparent).
    local fill = clear and (U.inCombat and math.max(.7, op) or op) or 1
    if U.Config().inverse then
        -- Inversé : la vie restante discrète, la vie perdue en couleur bien visible.
        f.hp:SetStatusBarColor(.13, .13, .14, clear and math.max(.25, op * .5) or 1)
        f.hp.bg:SetColorTexture(r, g, b, fill)
    else
        f.hp:SetStatusBarColor(r, g, b, fill)
        f.hp.bg:SetColorTexture(0, 0, 0, clear and op * .25 or .55)
    end
end
-- 4.10.2 : entrée et sortie de combat : seulement des couleurs (permis en combat).
function U.CombatLook()
    if U.Fond() ~= "transparent" then return end
    local op = U.Opacite()
    for _, list in ipairs({U.frames or {}, U.groupFrames or {}}) do
        for _, f in ipairs(list) do
            pcall(U.PaintHealth, f)
            pcall(f.back.SetVertexColor, f.back, .03, .035, .05, op * .3)
            pcall(f.pp.SetAlpha, f.pp, math.min(1, op + .15))
            pcall(f.edge.SetAlpha, f.edge, math.min(1, op + .3))
        end
    end
    if U.xp and U.xp:IsShown() then
        pcall(U.xp.back.SetVertexColor, U.xp.back, .03, .035, .05, op * .3)
        pcall(U.xp.edge.SetAlpha, U.xp.edge, math.min(1, op + .3))
    end
end
do
    local e = CreateFrame("Frame")
    e:RegisterEvent("PLAYER_REGEN_DISABLED")
    e:RegisterEvent("PLAYER_REGEN_ENABLED")
    e:RegisterEvent("PLAYER_UPDATE_RESTING")
    e:RegisterEvent("PLAYER_ENTERING_WORLD")
    e:SetScript("OnEvent", function(_, ev)
        if ev == "PLAYER_REGEN_DISABLED" or ev == "PLAYER_REGEN_ENABLED" then
            U.inCombat = ev == "PLAYER_REGEN_DISABLED"
            pcall(U.CombatLook)
        end
        pcall(U.StateIcon)
    end)
end
-- 4.10.4 : petite icône d'état dans le cadre du joueur : épées en combat, « Zzz » au repos.
function U.StateIcon()
    local d = U.byKey and U.byKey.player
    local f = d and d.frame
    if not f or not f.state then return end
    local fight = U.inCombat or (UnitAffectingCombat and UnitAffectingCombat("player") == true)
    local rest = not fight and IsResting and IsResting()
    if fight then
        f.state:SetTexCoord(.5, 1, 0, .49)
        f.state:Show()
    elseif rest then
        f.state:SetTexCoord(0, .5, 0, .421875)
        f.state:Show()
    else
        f.state:Hide()
    end
end
function U.Portrait(f)
    if not (U.Config().portrait and f.port:IsShown()) then return end
    if not pcall(SetPortraitTexture, f.port, f.unit) then f.port:SetColorTexture(.2, .2, .2, 1) end
end
do
    local e = CreateFrame("Frame")
    pcall(e.RegisterEvent, e, "UNIT_PORTRAIT_UPDATE")
    pcall(e.RegisterEvent, e, "UNIT_MODEL_CHANGED")
    e:SetScript("OnEvent", function(_, _, unit)
        if not U.Config().portrait then return end
        for _, d in ipairs(U.UNITS) do
            if d.frame and d.frame.unit == unit then pcall(U.Portrait, d.frame) end
        end
    end)
end

function U.Health(f)
    local unit = f.unit
    if not UnitExists(unit) then return end
    local cur, max = UnitHealth(unit), UnitHealthMax(unit)
    -- 4.10.3 : la barre suit le pourcentage donné par le jeu (0 à 100), la voie prévue pour les valeurs
    -- secrètes en combat ; sinon la vie et la vie maximum.
    local pct = Percent(unit, false)
    local done = false
    if pct ~= nil then
        done = pcall(f.hp.SetMinMaxValues, f.hp, 0, 100) and pcall(f.hp.SetValue, f.hp, pct)
    end
    if not done then
        pcall(f.hp.SetMinMaxValues, f.hp, 0, max)
        pcall(f.hp.SetValue, f.hp, cur)
    end
    local dead, ghost, off = false, false, false
    pcall(function() dead = UnitIsDead(unit) == true end)
    pcall(function() ghost = UnitIsGhost(unit) == true end)
    pcall(function() off = UnitIsConnected(unit) == false end)
    if dead or ghost or off then
        f.hpText:SetText("")
        f.status:SetText(off and "Déconnecté" or ghost and "Fantôme" or "Mort")
    else
        f.status:SetText("")
        Fill(f.hpText, unit, cur, max, false, f.key == "raid" and (UC("raid").texte or "none") or nil)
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
    U.PaintHealth(f)
    U.Portrait(f)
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
    -- 4.8.4 : pas de niveau sur la cible de la cible (sauf si on le demande).
    local showLv = cfg.level ~= false and (f.key ~= "targettarget" and f.key ~= "raid" or cfg.level == true)
    f.level:SetShown(showLv)
    -- Le nom se met juste après le niveau (ou au bord si le niveau est caché), et s'arrête avant
    -- la vie : un nom trop long est coupé au lieu de passer sous les chiffres.
    f.name:ClearAllPoints()
    if showLv then f.name:SetPoint("LEFT", f.level, "RIGHT", 5, 0)
    else f.name:SetPoint("LEFT", f.hp, "LEFT", 6, 0) end
    f.name:SetPoint("RIGHT", f.state or f.hpText, "LEFT", f.state and -3 or -6, 0)
    if f.state then pcall(U.StateIcon) end
    pcall(f.name.SetWordWrap, f.name, false)
    pcall(f.name.SetJustifyH, f.name, "LEFT")
    if f.name.GetFont then
        local font, size, flags = f.name:GetFont()
        if font and size then pcall(f.level.SetFont, f.level, font, size, flags) end
    end
    -- Élite, rare, boss : étiquette et liseré de couleur.
    local kind
    pcall(function() local c = UnitClassification(unit) if not Secret(c) then kind = c end end)
    local look = kind and LOOK[kind]
    local gold = U.Fond() == "dore"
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
    if f.groupe and U.GroupeExtra then pcall(U.GroupeExtra, f) end
end

-- Taille, bordure, texture, place.
function U.Style(f)
    if InCombatLockdown() then addon.AfterCombat("unites", U.ApplyAll) return end
    local c, cfg, d = U.Config(), UC(f.key), f.def
    local w = d.w * (tonumber(cfg.width) or 1)
    local h = d.h * (tonumber(cfg.height) or 1)
    f:SetSize(w, h)
    -- 4.1.0 : groupe et raid : la taille se règle sur l'en-tête entier.
    if not f.groupe then f:SetScale(math.max(.5, math.min(2, tonumber(cfg.scale) or 1))) end
    local fond = U.Fond()
    local gold, clear = fond == "dore", fond == "transparent"
    local op = clear and U.Opacite() or 1
    f.back:SetVertexColor(.03, .035, .05, clear and op * .3 or .85)
    f.edge:SetBackdrop({edgeFile = gold and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE,
        edgeSize = gold and 12 or 1, insets = {left = 0, right = 0, top = 0, bottom = 0}})
    f.edge:ClearAllPoints()
    if gold then f.edge:SetPoint("TOPLEFT", -4, 4) f.edge:SetPoint("BOTTOMRIGHT", 4, -4)
    else f.edge:SetPoint("TOPLEFT", -1, 1) f.edge:SetPoint("BOTTOMRIGHT", 1, -1) end
    local tex = Texture()
    f.hp:SetStatusBarTexture(tex)
    f.pp:SetStatusBarTexture(tex)
    -- Transparent : les barres laissent voir le jeu (le texte, lui, reste net).
    f.hp:SetAlpha(1)
    f.pp:SetAlpha(clear and math.min(1, op + .15) or 1)
    f.pp.bg:SetColorTexture(0, 0, 0, clear and op * .25 or .55)
    -- Le bord aussi s'efface un peu en transparent.
    f.edge:SetAlpha(clear and math.min(1, op + .3) or 1)
    local power = cfg.power ~= false
    local detach = power and c.detache == true
    local ph = power and math.max(6, math.floor(h * .26)) or 0
    f.pp:ClearAllPoints()
    f.hp:ClearAllPoints()
    f.hp:SetPoint("TOPLEFT", 2, -2)
    f.hp:SetPoint("TOPRIGHT", -2, -2)
    if detach then
        -- Ressource détachée : plus fine, sous le cadre, un peu rentrée ; la vie prend tout le cadre.
        local thin = math.max(5, math.floor(ph * .7))
        local inset = math.floor(w * .08)
        f.pp:SetPoint("TOPLEFT", f, "BOTTOMLEFT", inset, -3)
        f.pp:SetPoint("TOPRIGHT", f, "BOTTOMRIGHT", -inset, -3)
        f.pp:SetHeight(thin)
        f.hp:SetPoint("BOTTOMLEFT", 2, 2)
        f.hp:SetPoint("BOTTOMRIGHT", -2, 2)
        f.dock:SetHeight(thin + 4)
        f.big = false
    else
        f.pp:SetPoint("BOTTOMLEFT", 2, 2)
        f.pp:SetPoint("BOTTOMRIGHT", -2, 2)
        f.pp:SetHeight(math.max(1, ph))
        f.hp:SetPoint("BOTTOMLEFT", 2, power and (ph + 3) or 2)
        f.hp:SetPoint("BOTTOMRIGHT", -2, power and (ph + 3) or 2)
        f.dock:SetHeight(1)
        f.big = power and ph >= 11
    end
    f.ppEdge:SetShown(detach)
    f.pp:SetShown(power)
    -- Portrait : carré de la hauteur du cadre, à gauche.
    local port = c.portrait == true and f.key ~= "targettarget" and not f.groupe -- 4.9.3 : pas sur la cible de la cible
    f.port:SetSize(h, h)
    f.port:ClearAllPoints()
    f.port:SetPoint("TOPRIGHT", f, "TOPLEFT", gold and -6 or -3, 0)
    f.port:SetShown(port)
    f.portEdge:SetShown(port)
    pcall(U.PaintHealth, f)
    pcall(U.Portrait, f)
    local fs = math.max(9, math.min(16, math.floor(h * .3)))
    f.name:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", fs, "OUTLINE")
    f.hpText:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, fs - 1), "OUTLINE")
    if not f.groupe then U.Place(f) end
    pcall(U.PlaceCast, f)
    pcall(U.Auras, f)
    -- Caché à la demande : plus surveillé (le joueur et les autres).
    if f.groupe then
        -- 4.1.0 : groupe et raid : l'en-tête du jeu montre et cache ces cadres lui-même.
    elseif cfg.off then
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
    -- 4.6.0 : sans place choisie, la cible de la cible se met au-dessus de la cible (hors de la zone du pouce).
    local tgt = U.byKey.target and U.byKey.target.frame
    if f.key == "targettarget" and not pos and tgt then
        f:ClearAllPoints()
        f:SetPoint("BOTTOMRIGHT", tgt, "TOPRIGHT", 0, 84)
        return
    end
    local x = pos and tonumber(pos.x) or W * d.pos[1]
    local y = pos and tonumber(pos.y) or H * d.pos[2]
    local s = f:GetScale() or 1
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end

-- Les cadres du jeu : rangés dans un cadre caché (ils reviennent en rechargeant l'interface).
U.hidden = CreateFrame("Frame")
U.hidden:Hide()
-- 4.8.2 : les améliorations et affaiblissements du jeu (en haut à droite) : cachés à la demande.
U.BLIZZ_AURAS = {"BuffFrame", "DebuffFrame", "TemporaryEnchantFrame"}
function U.BlizzAuras()
    if InCombatLockdown() then addon.AfterCombat("unitesAuras", U.BlizzAuras) return end
    local hide = U.On() and U.Config().blizzAurasOff == true
    for _, name in ipairs(U.BLIZZ_AURAS) do
        local f = _G[name]
        if f then
            if hide then
                if not f.stAuraParent then f.stAuraParent = f:GetParent() or UIParent end
                pcall(f.SetParent, f, U.hidden)
            elseif f.stAuraParent then
                pcall(f.SetParent, f, f.stAuraParent)
                f.stAuraParent = nil
                pcall(f.Show, f)
            end
        end
    end
end
function U.HideBlizzard()
    pcall(U.BlizzAuras)
    if U.CastWhere({key = "player"}) ~= "non" and U.Config().blizzCast ~= true then
        for _, name in ipairs({"PlayerCastingBarFrame", "CastingBarFrame"}) do
            local f = _G[name]
            if f and not f.stUnite then
                f.stUnite = true
                pcall(f.UnregisterAllEvents, f)
                pcall(f.Hide, f)
                pcall(f.SetParent, f, U.hidden)
            end
        end
    end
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
    -- La cible de la cible suit la cible : replacée une fois la cible placée.
    local tot = U.byKey.targettarget and U.byKey.targettarget.frame
    if tot then pcall(U.Place, tot) end
    if addon.PlacerJcJ then pcall(addon.PlacerJcJ) end
    if U.GroupeApply then pcall(U.GroupeApply) end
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
    player = {buffs = "dessus", debuffs = "dessus"}, -- 4.8.1 : améliorations (et poisons) affichées
    target = {buffs = "dessous", debuffs = "dessus"},
    pet = {buffs = "non", debuffs = "dessous"},
    targettarget = {buffs = "non", debuffs = "non"},
}
-- 4.6.0 : la liste des effets, comme oUF : d'abord la liste donnée par le jeu (permise en combat), sinon
-- par numéros d'effet, et en dernier un par un (hors combat seulement : le jeu le refuse en combat).
function U.AuraList(unit, filter, max)
    local C = C_UnitAuras
    if C.GetUnitAuras then
        local ok, t = pcall(C.GetUnitAuras, unit, filter, max)
        if ok and type(t) == "table" then return t end
    end
    local list = {}
    if C.GetUnitAuraInstanceIDs and C.GetAuraDataByAuraInstanceID then
        local ok, ids = pcall(C.GetUnitAuraInstanceIDs, unit, filter)
        if ok and type(ids) == "table" then
            for _, id in ipairs(ids) do
                if #list >= max then break end
                local ok2, a = pcall(C.GetAuraDataByAuraInstanceID, unit, id)
                if ok2 and a then list[#list + 1] = a end
            end
            return list
        end
    end
    if InCombatLockdown() then return list end
    for i = 1, 40 do
        if #list >= max then break end
        local ok, a = pcall(C.GetAuraDataByIndex, unit, i, filter)
        if not ok or not a then break end
        list[#list + 1] = a
    end
    return list
end
-- Couleur du bord selon le type d'affaiblissement (la table du jeu n'existe pas dans ce client).
U.DISPEL = {Magic = {r = .2, g = .6, b = 1}, Curse = {r = .6, g = 0, b = 1}, Disease = {r = .6, g = .4, b = 0},
    Poison = {r = 0, g = .6, b = 0}, none = {r = .8, g = 0, b = 0}}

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
        if not (self.id and GameTooltip.SetUnitAuraByAuraInstanceID
            and pcall(GameTooltip.SetUnitAuraByAuraInstanceID, GameTooltip, self.unit, self.id)) then
            pcall(GameTooltip.SetUnitAura, GameTooltip, self.unit, self.index, self.filter)
        end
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
    local low = f.dock or f
    if f.key == "player" then
        if U.cp and U.cp:IsShown() then low = U.cp end
        if U.dm and U.dm:IsShown() then low = U.dm end
    end
    return low
end
-- 4.6.1 : un conteneur d'effets du jeu par rangée. Le jeu choisit, dessine et met à jour les icônes
-- (temps restant, charges, description au toucher), même en combat et sur les ennemis. On choisit le filtre,
-- le nombre, la taille et la place ; on habille chaque icône à sa création.
-- 4.8.0 : réglé comme ElvUI (Modules/Auras/Containers.lua) : rangées « flow » de la largeur du cadre,
-- qui montent (dessus) ou descendent (dessous), temps par un Cooldown (SetDurationCooldown), charges
-- (SetApplicationCount), bord coloré selon le type (AddDispelTypeTexture) et enchantements d'arme
-- (poisons…) intégrés au conteneur des améliorations du joueur.
local FLOWDIR = AnchorUtil and AnchorUtil.FlowDirection
local FLOWAXIS = AnchorUtil and AnchorUtil.FlowLayoutAxis
local ENCHSLOT = _G.AuraContainerItemEnchantmentSlot
local ENCHPLACE = _G.CustomAuraContainerItemEnchantmentPlacement
local DISPELSTYLE = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle
U.DISPEL_CFG = {style = DISPELSTYLE and DISPELSTYLE.PreserveAsset or nil, showWhenHarmful = true,
    showWhenHelpful = false, showWithoutDispelType = true}
local function AuraButton(size, which, ench)
    return function(btn)
        pcall(btn.SetSize, btn, size, size)
        local back = btn:CreateTexture(nil, "BACKGROUND", nil, -3)
        back:SetColorTexture(0, 0, 0, 1)
        back:SetAllPoints()
        local border = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
        border:SetTexture(WHITE)
        border:SetAllPoints()
        if ench then
            border:SetVertexColor(.6, .2, .8) -- enchantement d'arme : violet
        else
            border:SetVertexColor(0, 0, 0)
            if which == "debuffs" then pcall(btn.AddDispelTypeTexture, btn, border, U.DISPEL_CFG) end
        end
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetPoint("TOPLEFT", 1, -1)
        icon:SetPoint("BOTTOMRIGHT", -1, 1)
        icon:SetTexCoord(.08, .92, .08, .92)
        pcall(btn.SetIcon, btn, icon)
        local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
        cd:SetAllPoints(icon)
        pcall(cd.SetReverse, cd, true)
        pcall(cd.SetDrawEdge, cd, false)
        pcall(cd.SetHideCountdownNumbers, cd, false)
        pcall(btn.SetDurationCooldown, btn, cd)
        local tf = CreateFrame("Frame", nil, btn)
        tf:SetAllPoints()
        tf:SetFrameLevel(cd:GetFrameLevel() + 2)
        local count = tf:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        count:SetPoint("BOTTOMRIGHT", 1, 0)
        pcall(btn.SetApplicationCount, btn, count)
        -- Temps restant écrit sur l'icône (les chiffres du cercle dépendent d'une option du jeu).
        local time = tf:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
        time:SetPoint("CENTER", btn, "CENTER", 0, 0)
        count:ClearAllPoints()
        count:SetPoint("TOPRIGHT", 1, 1)
        if btn.SetDurationText and pcall(btn.SetDurationText, btn, time) then
            pcall(cd.SetHideCountdownNumbers, cd, true)
        end
        pcall(btn.SetMouseMotionEnabled, btn, true)
    end
end
local function Container(f, which, filter, max, size, where)
    local key = "c_" .. which
    -- En combat, la taille d'un conteneur (et parfois du cadre) est secrète : on la calcule nous-mêmes.
    local d = f.def or {}
    local w = math.floor((tonumber(d.w) or 200) * (tonumber(UC(f.key).width) or 1) + .5)
    local sig = table.concat({filter, max, size, where, w}, ":")
    local c = f[key]
    if c and c.sig == sig then return c end
    if c then
        pcall(c.SetEnabled, c, false)
        c:Hide()
        f[key] = nil
    end
    local ok, cont = pcall(CreateFrame, "AuraContainer", nil, f, "CustomAuraContainerTemplate, DisableUntrustedLayoutScriptsTemplate")
    if not ok or type(cont) ~= "table" then
        ok, cont = pcall(CreateFrame, "AuraContainer", nil, f, "CustomAuraContainerTemplate")
    end
    if not ok or type(cont) ~= "table" or not cont.AddAuraGroup then return nil end
    cont.sig, cont.w = sig, w
    cont:SetSize(w, size)
    cont.unit = f.unit
    pcall(cont.SetUnit, cont, f.unit or "")
    cont:Show()
    -- Rangées : de gauche à droite, vers le haut (dessus) ou vers le bas (dessous), largeur du cadre.
    if FLOWDIR then
        local up = where == "dessus" or where == "dedans"
        local left = where == "dedans" and FLOWDIR.Left ~= nil -- 4.1.0 : dans le cadre, depuis la droite
        pcall(cont.SetFlowLayoutAnchorPoint, cont, left and "BOTTOMRIGHT" or (up and "BOTTOMLEFT" or "TOPLEFT"))
        pcall(cont.SetFlowLayoutGrowthDirection, cont, left and FLOWDIR.Left or FLOWDIR.Right, up and FLOWDIR.Up or FLOWDIR.Down)
        if FLOWAXIS then pcall(cont.SetFlowLayoutAxis, cont, FLOWAXIS.Horizontal) end
        pcall(cont.SetFlowLayoutPadding, cont, 0, 0, 0, 0)
        pcall(cont.SetFlowLayoutMaximumLineSize, cont, w)
    end
    local layout = {elementWidth = size, elementHeight = size, elementSpacing = 2, lineSpacing = 2, groupSpacing = 2}
    pcall(cont.AddAuraGroup, cont, "st" .. which, filter, {maxFrameCount = max, layout = layout,
        initializeFrame = AuraButton(size, which)})
    -- Améliorations du joueur : les enchantements d'arme passent devant, comme dans ElvUI.
    cont.ench = nil
    if which == "buffs" and f.key == "player" and ENCHSLOT and cont.AddItemEnchantment then
        local grp = {initializeFrame = AuraButton(size, which, true)}
        local a = pcall(cont.AddItemEnchantment, cont, ENCHSLOT.MainHand, grp)
        local b = pcall(cont.AddItemEnchantment, cont, ENCHSLOT.OffHand, grp)
        if ENCHPLACE then
            pcall(cont.SetItemEnchantmentLayout, cont, {elementSpacing = 2, placement = ENCHPLACE.BeforeAuraGroups})
        end
        cont.ench = a or b
    end
    pcall(cont.SetEnabled, cont, true)
    f[key] = cont
    return cont
end
-- 4.7.0 : enchantements d'arme temporaires (poisons du voleur, armes du chaman, huiles, pierres à aiguiser).
-- Ce ne sont pas des effets : le conteneur du jeu ne les montre pas. Comme ElvUI, on les met en tête
-- des améliorations du joueur, avec leur temps et leurs charges.
local ENCH_SLOTS = {16, 17, 18}
local function EnchFmt(ms)
    local s = (tonumber(ms) or 0) / 1000
    if s >= 3600 then return math.floor(s / 3600 + .5) .. " h" end
    if s >= 60 then return math.floor(s / 60 + .5) .. " m" end
    return math.floor(s) .. " s"
end
local function EnchRead()
    local out = {}
    local ok, a, b, c, _, d, e, g, _, h, i, j = pcall(GetWeaponEnchantInfo)
    if not ok then return out end
    local data = {{a, b, c}, {d, e, g}, {h, i, j}}
    for n, v in ipairs(data) do
        if v[1] then out[#out + 1] = {slot = ENCH_SLOTS[n], left = v[2], charges = v[3]} end
    end
    return out
end
function U.Enchants(f, size)
    local h = f.ench
    if not h then
        h = CreateFrame("Frame", nil, f)
        h.icons = {}
        f.ench = h
        h:RegisterUnitEvent("UNIT_INVENTORY_CHANGED", "player")
        h:SetScript("OnEvent", function() U.EnchUpdate(f) end)
        h.t = 0
        h:SetScript("OnUpdate", function(self, el)
            self.t = self.t + el
            if self.t < 1 then return end
            self.t = 0
            if self.n and self.n > 0 then U.EnchUpdate(f) end
        end)
    end
    h.size = size
    U.EnchUpdate(f)
    return h
end
function U.EnchUpdate(f)
    local h = f.ench
    if not h then return end
    local size = h.size or 26
    local list = (f.unit == "player") and EnchRead() or {}
    for n, e in ipairs(list) do
        local b = h.icons[n]
        if not b then
            b = CreateFrame("Button", nil, h)
            local edge = b:CreateTexture(nil, "BACKGROUND")
            edge:SetColorTexture(.6, .2, .8, .9) -- bord violet, comme les enchantements temporaires
            edge:SetPoint("TOPLEFT", -1, 1)
            edge:SetPoint("BOTTOMRIGHT", 1, -1)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetAllPoints()
            b.icon:SetTexCoord(.08, .92, .08, .92)
            b.time = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            b.time:SetPoint("BOTTOM", b, "BOTTOM", 0, -2)
            b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
            b.count:SetPoint("TOPRIGHT", b, "TOPRIGHT", 2, 2)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
                pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", self.slot)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            h.icons[n] = b
        end
        b.slot = e.slot
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("LEFT", h, "LEFT", (n - 1) * (size + 3), 0)
        b.icon:SetTexture(GetInventoryItemTexture("player", e.slot) or 134400)
        b.time:SetText(e.left and EnchFmt(e.left) or "")
        b.count:SetText((tonumber(e.charges) or 0) > 1 and e.charges or "")
        b:Show()
    end
    for n = #list + 1, #h.icons do h.icons[n]:Hide() end
    h.n = #list
    h:SetSize(math.max(1, #list * (size + 3)), size)
end
function U.Auras(f)
    if not f or not f.unit then return end
    local cfg = UC(f.key)
    local size = tonumber(cfg.auraSize) or ((f.key == "player" or f.key == "target") and 26 or 20)
    local max = tonumber(cfg.auraMax) or 8
    local top = 5
    local castWhere = U.CastWhere and U.CastWhere(f) or "non"
    if castWhere == "dessus" then top = top + U.CastHeight(f) + 5 end
    local below
    -- 4.8.2 : les améliorations collées au cadre, les affaiblissements au-delà (dessus comme dessous).
    for _, which in ipairs({"buffs", "debuffs"}) do
        local where = Where(f, which)
        -- 4.1.0 : dans le cadre (raid) : petites icônes, trois au plus.
        local size = where == "dedans" and math.max(10, math.floor((tonumber(f.def and f.def.h) or 36) * (tonumber(cfg.height) or 1) * .45)) or size
        local max = where == "dedans" and math.min(max, 3) or max
        local c = f["c_" .. which]
        if where == "non" then
            if c then pcall(c.SetEnabled, c, false) c:Hide() end
            if which == "buffs" and f.ench then f.ench:Hide() end
        else
            local filter = which == "buffs" and "HELPFUL" or "HARMFUL"
            if which == "debuffs" and f.key == "target" and cfg.mine ~= false then filter = "HARMFUL|PLAYER" end
            c = Container(f, which, filter, max, size, where)
            if c then
                -- L'aperçu change l'unité montrée : le conteneur suit.
                if c.unit ~= f.unit then
                    c.unit = f.unit
                    pcall(c.SetUnit, c, f.unit or "")
                end
                pcall(c.SetEnabled, c, true)
                c:Show()
                c:ClearAllPoints()
                -- Place réservée : autant de lignes qu'il en faut pour le nombre maximum d'icônes.
                local perLine = math.max(1, math.floor(((c.w or 200) + 2) / (size + 2)))
                local lines = math.ceil((max + (c.ench and 2 or 0)) / perLine)
                local hgt = lines * (size + 2) - 2
                c:SetHeight(hgt)
                local a = c
                -- Ancien client sans enchantements dans le conteneur : nos icônes à nous, devant.
                if which == "buffs" and f.key == "player" and not c.ench then
                    a = U.Enchants(f, size)
                    a:Show()
                    a:ClearAllPoints()
                    if where == "dessus" then c:SetPoint("BOTTOMLEFT", a, "BOTTOMRIGHT", 0, 0)
                    else c:SetPoint("TOPLEFT", a, "TOPRIGHT", 0, 0) end
                elseif f.ench then
                    f.ench:Hide()
                end
                if where == "droite" then
                    a:SetPoint("LEFT", f, "RIGHT", 4, 0)
                elseif where == "dedans" then
                    a:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
                    pcall(c.SetFrameLevel, c, f:GetFrameLevel() + 8)
                elseif where == "dessus" then
                    a:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, top)
                    top = top + hgt + 4
                elseif below then
                    a:SetPoint("TOPLEFT", below, "BOTTOMLEFT", 0, -4)
                elseif castWhere == "dessous" and f.cast then
                    a:SetPoint("TOPLEFT", f.cast.slot, "BOTTOMLEFT", 0, -5)
                else
                    a:SetPoint("TOPLEFT", Bottom(f), "BOTTOMLEFT", 0, -5)
                end
                if where == "dessous" then below = a end
                pcall(c.UpdateAllAuras, c)
            end
        end
        -- Les anciennes rangées d'icônes à nous ne servent plus.
        if f[which] then f[which]:Hide() end
    end
end

-- ===== 4.6.0 : barres d'incantation (joueur et cible), comme ElvUI ================================
-- Réglages par cadre : cast = "dessus", "dessous" ou "non" ; castH (hauteur), castW (largeur, part du
-- cadre), castIcon, castName, castTime (oui par défaut). En combat les temps peuvent être secrets :
-- le jeu fait alors avancer la barre lui-même (minuteur de la barre).
U.CAST_UNITS = {player = true, target = true}
function U.CastWhere(f)
    if not U.CAST_UNITS[f.key] then return "non" end
    return UC(f.key).cast or "dessous"
end
function U.CastHeight(f) return math.max(8, math.min(40, tonumber(UC(f.key).castH) or 18)) end
local function CastBuild(f)
    if f.cast then return f.cast end
    -- Une place réservée (slot), et la barre dedans : les effets « dessous » restent au même endroit.
    local slot = CreateFrame("Frame", nil, f)
    local cb = CreateFrame("StatusBar", nil, slot)
    cb.slot = slot
    cb.bg = cb:CreateTexture(nil, "BACKGROUND")
    cb.bg:SetAllPoints()
    cb.bg:SetColorTexture(0, 0, 0, .7)
    cb.edge = CreateFrame("Frame", nil, cb, "BackdropTemplate")
    cb.edge:SetPoint("TOPLEFT", -1, 1)
    cb.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    cb.edge:SetBackdrop({edgeFile = WHITE, edgeSize = 1})
    cb.edge:SetBackdropBorderColor(0, 0, 0, 1)
    cb.icon = cb:CreateTexture(nil, "ARTWORK")
    cb.icon:SetTexCoord(.08, .92, .08, .92)
    cb.text = Font(cb, 11, "LEFT")
    cb.time = Font(cb, 11, "RIGHT")
    cb.text:SetPoint("LEFT", 4, 0)
    cb.text:SetPoint("RIGHT", cb.time, "LEFT", -4, 0)
    cb.time:SetPoint("RIGHT", -4, 0)
    cb.shield = cb:CreateTexture(nil, "OVERLAY")
    cb.shield:SetTexture("Interface\\CastingBar\\UI-CastingBar-Small-Shield")
    cb.shield:SetSize(16, 16)
    cb.shield:SetPoint("CENTER", cb.icon, "CENTER")
    cb.shield:Hide()
    cb:Hide()
    cb:SetScript("OnUpdate", function(self, elapsed)
        self.wait = (self.wait or 0) - elapsed
        if self.wait > 0 then return end
        self.wait = .05
        if self.fade then
            self.fade = self.fade - .05
            self:SetAlpha(math.max(0, self.fade / .5))
            if self.fade <= 0 then self.fade = nil self:Hide() self:SetAlpha(1) end
            return
        end
        -- 4.9.3 : temps « 1.2 » ou « 1.2 / 3.0 » (restant / total), au choix.
        local both = self.owner and UC(self.owner.key).castTotal == true
        if self.dur and self.dur.GetRemainingDuration then
            local ok, left = pcall(self.dur.GetRemainingDuration, self.dur)
            local okT, total
            if both and self.dur.GetTotalDuration then okT, total = pcall(self.dur.GetTotalDuration, self.dur) end
            if ok and left ~= nil then
                if okT and total ~= nil then pcall(self.time.SetFormattedText, self.time, "%.1f / %.1f", left, total)
                else pcall(self.time.SetFormattedText, self.time, "%.1f", left) end
            end
        elseif self.endt then
            local now = GetTime()
            local total = self.endt - self.start
            local done = now - self.start
            if total > 0 then self:SetValue(self.channel and (total - done) / total or done / total) end
            if both then self.time:SetFormattedText("%.1f / %.1f", math.max(0, self.endt - now), total)
            else self.time:SetFormattedText("%.1f", math.max(0, self.endt - now)) end
            if now >= self.endt then self:Hide() end
        end
    end)
    cb.owner = f
    f.cast = cb
    return cb
end
function U.PlaceCast(f)
    local where = U.CastWhere(f)
    if where == "non" then
        if f.cast then f.cast:Hide() f.cast.slot:Hide() end
        return
    end
    local cb = CastBuild(f)
    local cfg = UC(f.key)
    local h = U.CastHeight(f)
    local w = f:GetWidth() * math.max(.5, math.min(2, tonumber(cfg.castW) or 1))
    local icon = cfg.castIcon ~= false
    local right = cfg.castIconSide == "droite"
    local slot = cb.slot
    slot:Show()
    slot:ClearAllPoints()
    slot:SetFrameLevel(f:GetFrameLevel() + (where == "dedans" and 8 or 1))
    if where == "dedans" then
        -- 4.9.3 : dans le cadre : la barre recouvre la vie le temps de l'incantation, puis disparaît.
        slot:SetAllPoints(f.hp)
        local ok, hh = pcall(f.hp.GetHeight, f.hp)
        h = (ok and not Secret(hh) and hh and hh > 0) and hh or h
        w = (f.def.w * (tonumber(cfg.width) or 1)) - 4
    else
        slot:SetSize(w, h)
        -- 4.8.6 : collée au cadre (le niveau est maintenant dedans, plus besoin de lui laisser la place).
        if where == "dessus" then slot:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 5)
        else slot:SetPoint("TOPRIGHT", Bottom(f), "BOTTOMRIGHT", 0, -5) end
    end
    cb:ClearAllPoints()
    cb.icon:SetSize(h, h)
    cb.icon:ClearAllPoints()
    if right then
        cb:SetPoint("TOPLEFT")
        cb:SetPoint("BOTTOMLEFT")
        cb.icon:SetPoint("LEFT", cb, "RIGHT", 3, 0)
    else
        cb:SetPoint("TOPRIGHT")
        cb:SetPoint("BOTTOMRIGHT")
        cb.icon:SetPoint("RIGHT", cb, "LEFT", -3, 0)
    end
    cb:SetWidth(icon and (w - h - 3) or w)
    cb.icon:SetShown(icon)
    cb:SetStatusBarTexture(Texture())
    local fs = math.max(9, math.min(15, h - 6))
    cb.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", fs, "OUTLINE")
    cb.time:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", fs, "OUTLINE")
    cb.text:SetShown(cfg.castName ~= false)
    cb.time:SetShown(cfg.castTime ~= false)
end
function U.CastStart(f, channel)
    if U.CastWhere(f) == "non" or not UnitExists(f.unit) then return end
    U.PlaceCast(f)
    local cb = CastBuild(f)
    local name, _, tex, startMS, endMS, notInt
    if channel then
        name, _, tex, startMS, endMS, _, notInt = UnitChannelInfo(f.unit)
    else
        local _
        name, _, tex, startMS, endMS, _, _, notInt = UnitCastingInfo(f.unit)
    end
    if not name then return end
    cb.fade, cb.channel, cb.dur, cb.start, cb.endt = nil, channel, nil, nil, nil
    cb:SetAlpha(1)
    pcall(cb.icon.SetTexture, cb.icon, tex)
    pcall(cb.text.SetText, cb.text, name)
    cb:SetStatusBarColor(channel and .3 or 1, channel and .7 or .7, channel and 1 or .2)
    -- Ne peut pas être interrompu : bouclier (le jeu décide, même si la valeur est secrète).
    if Secret(notInt) then
        cb.shield:Show()
        if cb.shield.SetAlphaFromBoolean then pcall(cb.shield.SetAlphaFromBoolean, cb.shield, notInt, 1, 0) end
    else
        cb.shield:SetShown(notInt and true or false)
        if notInt then cb:SetStatusBarColor(.6, .6, .6) end
    end
    -- Le minuteur du jeu (marche même avec des temps secrets), sinon nos calculs.
    local fn = channel and UnitChannelDuration or UnitCastingDuration
    local okDur, dur = false, nil
    if fn and cb.SetTimerDuration then okDur, dur = pcall(fn, f.unit) end
    local timed = false
    if okDur and dur then
        local dir = Enum and Enum.StatusBarTimerDirection
        timed = pcall(cb.SetTimerDuration, cb, dur, nil, dir and (channel and dir.RemainingTime or dir.ElapsedTime) or nil)
        if timed then cb.dur = dur end
    end
    if not timed then
        if Secret(startMS) or Secret(endMS) then
            cb:SetMinMaxValues(0, 1)
            cb:SetValue(1)
        else
            cb:SetMinMaxValues(0, 1)
            cb.start, cb.endt = startMS / 1000, endMS / 1000
        end
    end
    cb:Show()
end
function U.CastStop(f, why)
    local cb = f.cast
    if not cb or not cb:IsShown() then return end
    if why == "interrupt" then
        cb:SetStatusBarColor(.9, .15, .1)
        cb:SetMinMaxValues(0, 1)
        cb:SetValue(1)
        cb.text:SetText("Interrompu")
        cb.time:SetText("")
        cb.dur, cb.endt = nil, nil
        cb.fade = .6
    elseif why == "done" then
        cb.dur, cb.endt = nil, nil
        cb:SetMinMaxValues(0, 1)
        cb:SetValue(1)
        cb.fade = .4
    else
        cb.dur, cb.endt = nil, nil
        cb:Hide()
    end
end
do
    local CASTEV = {UNIT_SPELLCAST_START = "start", UNIT_SPELLCAST_DELAYED = "start",
        UNIT_SPELLCAST_CHANNEL_START = "channel", UNIT_SPELLCAST_CHANNEL_UPDATE = "channel",
        UNIT_SPELLCAST_STOP = "stop", UNIT_SPELLCAST_CHANNEL_STOP = "stop", UNIT_SPELLCAST_FAILED = "stop",
        UNIT_SPELLCAST_INTERRUPTED = "interrupt", UNIT_SPELLCAST_SUCCEEDED = "done"}
    local e = CreateFrame("Frame")
    for ev in pairs(CASTEV) do pcall(e.RegisterEvent, e, ev) end
    pcall(e.RegisterEvent, e, "PLAYER_TARGET_CHANGED")
    e:SetScript("OnEvent", function(_, ev, unit)
        if not U.On() then return end
        if ev == "PLAYER_TARGET_CHANGED" then
            local d = U.byKey.target
            local f = d and d.frame
            if not f then return end
            if f.cast then f.cast:Hide() end
            if UnitChannelInfo("target") then pcall(U.CastStart, f, true)
            elseif UnitCastingInfo("target") then pcall(U.CastStart, f, false) end
            return
        end
        local what = CASTEV[ev]
        for _, f in ipairs(U.frames) do
            if f.unit == unit and U.CAST_UNITS[f.key] then
                if what == "start" then pcall(U.CastStart, f, false)
                elseif what == "channel" then pcall(U.CastStart, f, true)
                elseif what == "done" then
                    -- Une canalisation continue après « réussi » : on ne coupe que les sorts à incantation.
                    if f.cast and not f.cast.channel then pcall(U.CastStop, f, "done") end
                else pcall(U.CastStop, f, what) end
            end
        end
    end)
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
        cp:SetPoint("TOPLEFT", f.dock or f, "BOTTOMLEFT", 0, -4)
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
        else dm:SetPoint("TOPLEFT", f.dock or f, "BOTTOMLEFT", 0, -4) end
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
        if d and d.frame then pcall(U.PlaceCast, d.frame) pcall(U.Auras, d.frame) end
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

-- ===== 4.9.4 : grille et aimant (comme Bartender4) ===============================================
-- Grille : des lignes tous les N points, le milieu de l'écran en rouge. Aimant : un cadre qu'on
-- déplace se colle aux bords et au milieu des autres cadres, au milieu de l'écran, puis à la grille.
function U.GridSize() return tonumber(U.Config().grilleTaille) or 32 end
function U.ShowGrid(show)
    local g = U.grid
    if not show then if g then g:Hide() end return end
    if not g then
        g = CreateFrame("Frame", nil, UIParent)
        g:SetAllPoints(UIParent)
        g:SetFrameStrata("FULLSCREEN")
        g:EnableMouse(false)
        g.lines = {}
        U.grid = g
    end
    for _, l in ipairs(g.lines) do l:Hide() end
    local W, H, step = UIParent:GetWidth(), UIParent:GetHeight(), U.GridSize()
    local n = 0
    local function Line(vertical, pos, center)
        n = n + 1
        local l = g.lines[n]
        if not l then l = g:CreateTexture(nil, "BACKGROUND") g.lines[n] = l end
        l:ClearAllPoints()
        if center then l:SetColorTexture(1, .2, .15, .7) else l:SetColorTexture(1, 1, 1, .12) end
        if vertical then
            l:SetPoint("TOPLEFT", g, "TOPLEFT", pos, 0)
            l:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", pos, 0)
            l:SetWidth(center and 2 or 1)
        else
            l:SetPoint("BOTTOMLEFT", g, "BOTTOMLEFT", 0, pos)
            l:SetPoint("BOTTOMRIGHT", g, "BOTTOMRIGHT", 0, pos)
            l:SetHeight(center and 2 or 1)
        end
        l:Show()
    end
    -- Les lignes partent du milieu de l'écran, pour que le milieu tombe toujours sur une ligne.
    local cx, cy = W / 2, H / 2
    for x = cx % step, W, step do Line(true, x, math.abs(x - cx) < 1) end
    for y = cy % step, H, step do Line(false, y, math.abs(y - cy) < 1) end
    g:SetShown(U.Config().grille ~= false)
end
-- Les bords d'un cadre, en points de l'écran (UIParent).
local function Rect(f)
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local l, b, w, h = f:GetRect()
    if not l then return nil end
    return l * k, b * k, w * k, h * k
end
-- 4.10.0 : ce qui se déplace avec la grille : les cadres, et la barre d'expérience.
function U.Movables()
    local list = {}
    for _, f in ipairs(U.frames) do list[#list + 1] = f end
    if U.xp and U.xp:IsShown() then list[#list + 1] = U.xp end
    for _, h in ipairs(U.holders or {}) do if U.On() and not UC(h.key).off then list[#list + 1] = h end end
    return list
end
-- 4.1.0 : tout ce qui se déplace dans l'addon (sacs, banque, Divers, arc, menu rond, mini-carte) s'inscrit ici :
-- il sert de repère à l'aimant des autres, et profite lui-même de la grille et de l'aimant.
addon.aimants = addon.aimants or {}
function addon.Aimant(frame)
    if not frame then return end
    for _, f in ipairs(addon.aimants) do if f == frame then return end end
    addon.aimants[#addon.aimants + 1] = frame
end
-- Les repères de l'aimant : nos cadres, la barre d'XP et tout ce qui est inscrit (s'il est affiché).
function U.Cibles()
    local list = U.Movables()
    for _, f in ipairs(addon.aimants) do
        local ok, shown = pcall(f.IsVisible, f)
        if ok and shown then list[#list + 1] = f end
    end
    return list
end
-- Pour les autres modules : la grille (et ses boutons) pendant un déplacement, et la place collée.
function addon.Grille(show) pcall(U.ShowGrid, show) pcall(U.GrilleOutils, show) end
function addon.Coller(frame, x, y)
    local ok, sx, sy = pcall(U.Snap, frame, x, y)
    if ok and sx then return sx, sy end
    return x, y
end
local function PosCfg(f) return f.key == "xp" and U.XC() or UC(f.key) end
local function PlaceAny(f) if f.key == "xp" then U.XPPlace() else U.Place(f) end end
function U.Snap(f, x, y)
    local c = U.Config()
    local _, _, w, h = Rect(f)
    if not w then return x, y end
    local hw, hh = w / 2, h / 2
    local TH = 10 -- distance d'attraction
    local bestX, bestY, dx, dy = nil, nil, TH + 1, TH + 1
    local function TryX(target, offset) -- offset : centre -> bord qui s'aligne
        local d = math.abs((x + offset) - target)
        if d < dx then dx, bestX = d, target - offset end
    end
    local function TryY(target, offset)
        local d = math.abs((y + offset) - target)
        if d < dy then dy, bestY = d, target - offset end
    end
    if c.aimant ~= false then
        local W, H = UIParent:GetWidth(), UIParent:GetHeight()
        TryX(W / 2, 0) TryY(H / 2, 0)
        for _, g in ipairs(U.Cibles()) do
            if g ~= f and (g:IsShown() or (g.mover and g.mover:IsShown())) then
                local gl, gb, gw, gh = Rect(g)
                if gl then
                    local gr, gt, gcx, gcy = gl + gw, gb + gh, gl + gw / 2, gb + gh / 2
                    -- Alignés : bord gauche, bord droit, milieu.
                    TryX(gl, -hw) TryX(gr, hw) TryX(gcx, 0)
                    TryY(gb, -hh) TryY(gt, hh) TryY(gcy, 0)
                    -- Collés : côte à côte ou l'un sur l'autre (2 points d'écart).
                    TryX(gr + 2, -hw) TryX(gl - 2, hw)
                    TryY(gt + 2, -hh) TryY(gb - 2, hh)
                end
            end
        end
    end
    -- Sinon la grille (bord gauche et bas sur une ligne).
    if c.grille ~= false then
        local step, W, H = U.GridSize(), UIParent:GetWidth(), UIParent:GetHeight()
        local ox, oy = (W / 2) % step, (H / 2) % step
        if not bestX then
            local left = x - hw
            local snapped = math.floor((left - ox) / step + .5) * step + ox
            if math.abs(snapped - left) <= step / 2 then bestX = snapped + hw end
        end
        if not bestY then
            local bottom = y - hh
            local snapped = math.floor((bottom - oy) / step + .5) * step + oy
            if math.abs(snapped - bottom) <= step / 2 then bestY = snapped + hh end
        end
    end
    return bestX or x, bestY or y
end

-- ===== Déplacer au doigt =========================================================================
function U.StartMove(done)
    if InCombatLockdown() then addon.CombatHint() return end
    U.moving = true
    for _, f in ipairs(U.Movables()) do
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
                local nx = math.max(0, math.min(W, g[3] + x / s - g[1]))
                local ny = math.max(0, math.min(H, g[4] + y / s - g[2]))
                nx, ny = U.Snap(f, nx, ny)
                PosCfg(f).pos = {x = nx, y = ny}
                PlaceAny(f)
            end)
            f.mover = o
        end
        o:ClearAllPoints()
        -- Au moins 60 x 44 pour le doigt, même sur un petit cadre.
        o:SetPoint("CENTER", f, "CENTER")
        local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
        o:SetSize(math.max(60, f:GetWidth() * k), math.max(44, f:GetHeight() * k))
        o:SetFrameLevel(9000)
        o:SetShown(not PosCfg(f).off)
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
    U.GrilleOutils(true, fin)
end
function U.EndMove()
    U.moving = nil
    for _, f in ipairs(U.frames) do if f.mover then f.mover:Hide() end end
    for _, f in ipairs(U.holders or {}) do if f.mover then f.mover:Hide() end end
    if U.xp and U.xp.mover then U.xp.mover:Hide() end
    if U.finish then U.finish:Hide() end
    U.ShowGrid(false)
    U.GrilleOutils(false)
    local done = U.moveDone
    U.moveDone = nil
    if done then pcall(done) end
end

-- 4.9.4 / 4.1.0 : grille, aimant et taille des cases, pendant n'importe quel déplacement. À côté du bouton
-- « Terminé » donné (ancre), sinon en haut de l'écran, sous les explications du déplacement.
function U.GrilleOutils(show, ancre)
    if not show then
        if U.moveOpts then for _, b in pairs(U.moveOpts) do if type(b) == "table" then b:Hide() end end end
        return
    end
    if not U.moveOpts then
        local o = {}
        local function Refresh()
            local c = U.Config()
            o.grid.text:SetText(c.grille == false and "Grille : non" or "Grille : oui")
            o.grid:Paint(c.grille ~= false)
            o.mag.text:SetText(c.aimant == false and "Aimant : non" or "Aimant : oui")
            o.mag:Paint(c.aimant ~= false)
            o.size.text:SetText("Cases : " .. U.GridSize())
            U.ShowGrid(true)
        end
        o.grid = addon.UI.Button(UIParent, 150, 44, "", function()
            local c = U.Config() c.grille = c.grille == false and nil or false Refresh()
        end)
        o.mag = addon.UI.Button(UIParent, 150, 44, "", function()
            local c = U.Config() c.aimant = c.aimant == false and nil or false Refresh()
        end)
        o.size = addon.UI.Button(UIParent, 130, 44, "", function()
            local c, nxt = U.Config(), 32
            local cur = U.GridSize()
            if cur == 16 then nxt = 32 elseif cur == 32 then nxt = 64 else nxt = 16 end
            c.grilleTaille = nxt
            Refresh()
        end)
        for _, b in pairs(o) do b:SetFrameStrata("TOOLTIP") b:SetFrameLevel(9500) end
        o.Refresh = Refresh
        U.moveOpts = o
    end
    local o = U.moveOpts
    o.grid:ClearAllPoints() o.mag:ClearAllPoints() o.size:ClearAllPoints()
    if ancre then
        o.grid:SetPoint("RIGHT", ancre, "LEFT", -8, 0)
        o.mag:SetPoint("LEFT", ancre, "RIGHT", 8, 0)
    else
        o.mag:SetPoint("TOP", UIParent, "TOP", 0, -240)
        o.grid:SetPoint("RIGHT", o.mag, "LEFT", -8, 0)
    end
    o.size:SetPoint("LEFT", o.mag, "RIGHT", 8, 0)
    for _, b in pairs(o) do if type(b) == "table" then b:Show() end end
    o.Refresh()
end
-- 4.1.0 : un point seul (le coin du chat) : la ligne de grille la plus proche.
function U.SnapPoint(x, y)
    local c = U.Config()
    if c.grille == false then return x, y end
    local step, W, H = U.GridSize(), UIParent:GetWidth(), UIParent:GetHeight()
    local ox, oy = (W / 2) % step, (H / 2) % step
    return math.floor((x - ox) / step + .5) * step + ox, math.floor((y - oy) / step + .5) * step + oy
end
function addon.CollerPoint(x, y)
    local ok, sx, sy = pcall(U.SnapPoint, x, y)
    if ok and sx then return sx, sy end
    return x, y
end

-- ===== 4.10.0 : barre d'expérience à nous =======================================================
-- En long ou en hauteur, stylée (20 cases, comme celle du jeu) ou simple (fine et unie), avec le
-- repos en bleu clair derrière. Au niveau maximum : la réputation suivie. Elle prend le style des
-- cadres (doré, pixel, transparent) et se déplace avec la grille et l'aimant.
U.XPDEF = {on = true, orient = "h", len = .5, thick = 14, style = "stylee", text = "both", blizz = false}
function U.XC()
    local c = U.Config()
    if type(c.xp) ~= "table" then c.xp = {} end
    for k, v in pairs(U.XPDEF) do if c.xp[k] == nil then c.xp[k] = v end end
    return c.xp
end
U.BLIZZ_XP = {"MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer", "StatusTrackingBarManager",
    "MainMenuExpBar", "ReputationWatchBar", "MainMenuBarMaxLevelBar"}
function U.XPBlizz()
    if InCombatLockdown() then addon.AfterCombat("unitesXP", U.XPBlizz) return end
    local x = U.XC()
    local hide = (x.on and not x.blizz) or x.aucune == true -- 4.10.1 : « Aucune » cache aussi celle du jeu
    for _, name in ipairs(U.BLIZZ_XP) do
        local f = _G[name]
        if f then
            if hide then
                if not f.stXPParent then f.stXPParent = f:GetParent() or UIParent end
                pcall(f.SetParent, f, U.hidden)
            elseif f.stXPParent then
                pcall(f.SetParent, f, f.stXPParent)
                f.stXPParent = nil
            end
        end
    end
end
function U.XPBuild()
    if U.xp then return U.xp end
    local x = CreateFrame("Frame", "StreamingTouchXP", UIParent)
    x.key, x.def = "xp", {label = "Expérience"}
    x:SetFrameStrata("LOW")
    x.back = x:CreateTexture(nil, "BACKGROUND", nil, -2)
    x.back:SetTexture(WHITE)
    x.back:SetAllPoints()
    x.edge = CreateFrame("Frame", nil, x, "BackdropTemplate")
    x.edge:SetFrameLevel(x:GetFrameLevel() + 3)
    x.rest = CreateFrame("StatusBar", nil, x)
    x.bar = CreateFrame("StatusBar", nil, x)
    x.bar:SetFrameLevel(x.rest:GetFrameLevel() + 1)
    x.ticks = {}
    local over = CreateFrame("Frame", nil, x)
    over:SetAllPoints()
    over:SetFrameLevel(x:GetFrameLevel() + 5)
    x.over = over
    for i = 1, 19 do
        local t = over:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(0, 0, 0, .75)
        x.ticks[i] = t
    end
    x.text = Font(over, 11)
    -- Toucher la barre : le détail (niveau, restant, repos).
    x:EnableMouse(true)
    x:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.tip1 or "", 1, .82, 0)
        if self.tip2 then GameTooltip:AddLine(self.tip2, 1, 1, 1) end
        if self.tip3 then GameTooltip:AddLine(self.tip3, .4, .7, 1) end
        GameTooltip:Show()
    end)
    x:SetScript("OnLeave", function() GameTooltip:Hide() end)
    for _, ev in ipairs({"PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING",
        "PLAYER_ENTERING_WORLD", "UPDATE_FACTION"}) do pcall(x.RegisterEvent, x, ev) end
    x:SetScript("OnEvent", function() pcall(U.XPUpdate) end)
    U.xp = x
    return x
end
function U.XPPlace()
    local x = U.xp
    if not x or InCombatLockdown() then return end
    local pos = U.XC().pos
    x:ClearAllPoints()
    if pos and pos.x then
        x:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        x:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 4)
    end
end
function U.XPStyle()
    local c = U.XC()
    if not c.on then
        if U.xp then U.xp:Hide() end
        pcall(U.XPBlizz)
        return
    end
    if InCombatLockdown() then addon.AfterCombat("unitesXP2", U.XPStyle) return end
    local x = U.XPBuild()
    local vert = c.orient == "v"
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local len = math.max(.1, math.min(1, tonumber(c.len) or .5))
    local thick = math.max(4, math.min(40, tonumber(c.thick) or 14))
    if vert then x:SetSize(thick, H * len) else x:SetSize(W * len, thick) end
    local fond = U.Fond()
    local gold, clear = fond == "dore", fond == "transparent"
    local op = clear and U.Opacite() or 1
    x.back:SetVertexColor(.03, .035, .05, clear and op * .3 or .85)
    x.edge:SetBackdrop({edgeFile = gold and "Interface\\Tooltips\\UI-Tooltip-Border" or WHITE,
        edgeSize = gold and 12 or 1})
    x.edge:ClearAllPoints()
    local e = gold and 4 or 1
    x.edge:SetPoint("TOPLEFT", -e, e)
    x.edge:SetPoint("BOTTOMRIGHT", e, -e)
    if gold then x.edge:SetBackdropBorderColor(.85, .7, .4, .9) else x.edge:SetBackdropBorderColor(0, 0, 0, 1) end
    x.edge:SetAlpha(clear and math.min(1, op + .3) or 1)
    local tex = Texture()
    for _, b in ipairs({x.rest, x.bar}) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 1, -1)
        b:SetPoint("BOTTOMRIGHT", -1, 1)
        b:SetStatusBarTexture(tex)
        b:SetOrientation(vert and "VERTICAL" or "HORIZONTAL")
        b:SetAlpha(clear and math.min(1, op + .2) or 1)
    end
    -- Stylée : 20 cases. Simple : sans cases.
    local cases = c.style == "stylee"
    for i, t in ipairs(x.ticks) do
        t:ClearAllPoints()
        if vert then
            t:SetSize(thick, 1)
            t:SetPoint("BOTTOM", x, "BOTTOM", 0, (H * len) * i / 20)
        else
            t:SetSize(1, thick)
            t:SetPoint("LEFT", x, "LEFT", (W * len) * i / 20, 0)
        end
        t:SetShown(cases)
    end
    x.text:ClearAllPoints()
    if vert then x.text:SetPoint("BOTTOM", x, "TOP", 0, 3) else x.text:SetPoint("CENTER", x, "CENTER", 0, 0) end
    x.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(9, math.min(14, vert and 11 or thick - 2)), "OUTLINE")
    -- 4.10.1 : « % seul » : pas de barre, juste « XP 33 % » (et le repos en bleu), la taille suit l'épaisseur.
    x.textOnly = c.style == "texte"
    for _, part in ipairs({x.back, x.edge, x.rest, x.bar}) do part:SetShown(not x.textOnly) end
    if x.textOnly then
        for _, t in ipairs(x.ticks) do t:Hide() end
        x.text:ClearAllPoints()
        x.text:SetPoint("CENTER", x, "CENTER", 0, 0)
        x.text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", math.max(10, math.min(32, thick + 4)), "OUTLINE")
        x:SetSize(math.max(60, (thick + 4) * 6), math.max(14, thick + 8))
    end
    x:Show()
    U.XPPlace()
    pcall(U.XPBlizz)
    pcall(U.XPUpdate)
end
local function Big(n) local ok, s = pcall(AbbreviateLargeNumbers or tostring, n) return ok and s or tostring(n) end
function U.XPUpdate()
    local x = U.xp
    if not x or not x:IsShown() then return end
    local c = U.XC()
    local cur, max = UnitXP("player") or 0, UnitXPMax("player") or 0
    local level = UnitLevel("player") or 0
    local maxed = max <= 0 or (IsPlayerAtEffectiveMaxLevel and IsPlayerAtEffectiveMaxLevel())
    local label, pct
    if maxed then
        -- Niveau maximum : la réputation suivie.
        local name, standing, low, high, value
        if C_Reputation and C_Reputation.GetWatchedFactionData then
            local ok, d = pcall(C_Reputation.GetWatchedFactionData)
            if ok and d then name, standing, low, high, value = d.name, d.reaction, d.currentReactionThreshold, d.nextReactionThreshold, d.currentStanding end
        end
        if not name and GetWatchedFactionInfo then name, standing, low, high, value = GetWatchedFactionInfo() end
        if name and high and low and high > low then
            local col = FACTION_BAR_COLORS and FACTION_BAR_COLORS[standing or 4]
            x.bar:SetMinMaxValues(0, high - low)
            x.bar:SetValue(value - low)
            x.bar:SetStatusBarColor(col and col.r or .2, col and col.g or .7, col and col.b or .3)
            pct = (value - low) / (high - low) * 100
            label = name
            x.tip1, x.tip2 = name, Big(value - low) .. " / " .. Big(high - low)
        else
            x.bar:SetMinMaxValues(0, 1) x.bar:SetValue(1) x.bar:SetStatusBarColor(.58, 0, .55)
            label, pct = "Niveau " .. level, nil
            x.tip1, x.tip2 = "Niveau maximum", nil
        end
        x.rest:Hide()
        x.tip3 = nil
    else
        local rested = GetXPExhaustion and GetXPExhaustion() or 0
        x.bar:SetMinMaxValues(0, max)
        x.bar:SetValue(cur)
        x.rest:SetMinMaxValues(0, max)
        x.rest:SetValue(math.min(max, cur + (rested or 0)))
        x.rest:SetStatusBarColor(.25, .55, 1, .45)
        x.rest:SetShown((rested or 0) > 0)
        if (rested or 0) > 0 then x.bar:SetStatusBarColor(0, .39, .88) else x.bar:SetStatusBarColor(.58, 0, .55) end
        pct = cur / max * 100
        label = "Niv " .. level
        x.tip1 = "Niveau " .. level .. " : " .. string.format("%.1f %%", pct)
        x.tip2 = Big(cur) .. " / " .. Big(max) .. " (reste " .. Big(max - cur) .. ")"
        x.tip3 = (rested or 0) > 0 and ("Reposé : " .. Big(rested) .. " (" .. math.floor(rested / max * 100 + .5) .. " %)") or nil
    end
    local mode = c.text
    if x.textOnly then
        local rest = x.tip3 and x.tip3:match("%((%d+) %%%)")
        if rest == "0" then rest = nil end -- 4.10.5 : pas de « +0 % »
        if pct then
            x.text:SetText("|cffffd100XP|r " .. string.format("%.0f", pct) .. " %" .. (rest and (" |cff4d9fff+" .. rest .. " %|r") or ""))
        else
            x.text:SetText("|cffffd100" .. (label or "") .. "|r")
        end
    elseif mode == "none" then x.text:SetText("")
    elseif c.orient == "v" or mode == "pct" then x.text:SetText(pct and (math.floor(pct + .5) .. " %") or "")
    else
        local s = label .. (pct and (" · " .. string.format("%.1f %%", pct)) or "")
        if x.tip3 then s = s .. " · repos " .. (x.tip3:match("%((%d+ %%)%)") or "") end
        x.text:SetText(s)
    end
end
do
    local e = CreateFrame("Frame")
    e:RegisterEvent("PLAYER_LOGIN")
    e:SetScript("OnEvent", function() C_Timer.After(1, function() pcall(U.XPStyle) end) end)
end

-- 4.1.0 : thème complet : après un changement de style, tout l'addon se repeint.
function U.Repeindre()
    if InCombatLockdown() then addon.AfterCombat("repeindre", U.Repeindre) return end
    for _, R in ipairs({addon.spells, addon.radial}) do
        if R and R.Apply then pcall(R.Apply) end
    end
    if addon.barre and addon.barre.Layout then pcall(addon.barre.Layout) end
    local K = addon.sac
    if K and K.Peindre then
        for _, w in ipairs({K.bags, K.bank}) do if w and w.frame then pcall(K.Peindre, w.frame) end end
    end
end

-- ===== Onglet « Cadres » des réglages ============================================================
U.sel = "player"
local function Again() if addon.settings and addon.settings.Refresh then addon.settings.Refresh() end end
local function Changed()
    if U.On() then pcall(U.ApplyAll) end
    pcall(U.XPStyle)
    pcall(U.Repeindre)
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
    -- 4.6.0 : deux pages dans l'onglet : les cadres, et les barres d'incantation.
    local s = CreateFrame("Frame", nil, page)
    s:SetAllPoints(page)
    page.main = s
    page.castPage = CreateFrame("Frame", nil, page)
    page.castPage:SetAllPoints(page)
    page.castPage:Hide()
    -- 4.9.3 : les deux sous-onglets rentrent dans la fenêtre (ils dépassaient à droite).
    page.tabMain = Pill(page, 90, 28, "Cadres", function() page.sub = nil Again() end)
    page.tabMain:SetPoint("TOPLEFT", 290, 4)
    page.tabMain:SetFrameLevel(page:GetFrameLevel() + 10)
    page.tabCast = Pill(page, 108, 28, "Incantation", function() page.sub = "cast" Again() end)
    page.tabCast:SetPoint("LEFT", page.tabMain, "RIGHT", 6, 0)
    page.tabCast:SetFrameLevel(page:GetFrameLevel() + 10)
    -- 4.10.0 : troisième page : la barre d'expérience.
    page.tabXP = Pill(page, 56, 28, "XP", function() page.sub = "xp" Again() end)
    page.tabXP:SetPoint("LEFT", page.tabCast, "RIGHT", 6, 0)
    page.tabXP:SetFrameLevel(page:GetFrameLevel() + 10)
    page.xpPage = CreateFrame("Frame", nil, page)
    page.xpPage:SetAllPoints(page)
    page.xpPage:Hide()
    U.BuildCastSettings(page.castPage, G)
    U.BuildXPSettings(page.xpPage, G)
    -- 4.1.0 : quatrième page : groupe et raid.
    page.tabGrp = Pill(page, 90, 28, "Groupe", function() page.sub = "groupe" Again() end)
    page.tabGrp:SetPoint("LEFT", page.tabXP, "RIGHT", 6, 0)
    page.tabGrp:SetFrameLevel(page:GetFrameLevel() + 10)
    page.grpPage = CreateFrame("Frame", nil, page)
    page.grpPage:SetAllPoints(page)
    page.grpPage:Hide()
    if U.BuildGroupeSettings then U.BuildGroupeSettings(page.grpPage, G) end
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
    -- 4.9.0 : styles combinables. Le fond (un seul), puis trois options en plus.
    s.fonds = {}
    for i, t in ipairs({{"dore", "Doré"}, {"pixel", "Pixel"}, {"transparent", "Transparent"}}) do
        local b = Pill(s, 94, 32, t[2], function()
            local c = U.Config()
            -- 4.9.2 : Transparent touché de nouveau : opacité suivante (70, 50, 30, 15 %).
            if t[1] == "transparent" and U.Fond() == "transparent" then
                local op, nxt = U.Opacite(), .7
                for _, v in ipairs({.7, .5, .3, .15}) do if v < op - .01 then nxt = v break end end
                c.opacite = nxt
            end
            c.fond = t[1]
            c.border = t[1] == "dore" and "gold" or "black"
            Changed()
        end)
        b:SetPoint("TOPLEFT", (i - 1) * 98, -132)
        b.value = t[1]
        s.fonds[i] = b
    end
    s.extras = {}
    for i, t in ipairs({{"inverse", "Inversé"}, {"detache", "Détaché"}, {"portrait", "Portrait"}}) do
        local b = Pill(s, 94, 32, t[2], function()
            local c = U.Config()
            c[t[1]] = not c[t[1]] or nil
            Changed()
        end)
        b:SetPoint("TOPLEFT", 304 + (i - 1) * 98, -132)
        b.value = t[1]
        s.extras[i] = b
    end
    -- 4.9.3 : le texte de la vie sur sa propre ligne (il chevauchait les styles).
    s.texts = {}
    s.textLabel = Font2(s, "GameFontNormalSmall", "Vie et ressource :")
    s.textLabel:SetPoint("TOPLEFT", 0, -180)
    for i, t in ipairs(U.TEXTS) do
        local b = Pill(s, 80, 32, t[2], function() U.Config().text = t[1] Changed() end)
        b:SetPoint("TOPLEFT", 130 + (i - 1) * 86, -170)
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
    s.move = Pill(s, 200, 38, "Déplacer les cadres", function()
        if G.panel then G.panel:Hide() end
        U.StartMove(function() if not InCombatLockdown() and G.Open then G.Open(page.tabIndex) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    s.move:SetPoint("TOPLEFT", 0, -466)
    s.back = Pill(s, 170, 38, "Remettre à sa place", function()
        UC(U.sel).pos = nil
        Changed()
    end)
    s.back:SetPoint("LEFT", s.move, "RIGHT", 6, 0)
    -- 4.8.2 : les effets du jeu (en haut à droite), cachés ou affichés.
    s.blizzAuras = Pill(s, 224, 38, "", function()
        local c = U.Config()
        c.blizzAurasOff = not c.blizzAurasOff or nil
        pcall(U.BlizzAuras)
        Changed()
    end)
    s.blizzAuras:SetPoint("LEFT", s.back, "RIGHT", 6, 0)
    -- Le menu fermé : les cadres de test redeviennent normaux.
    if G.panel and not G.panel.stUniteHook then
        G.panel.stUniteHook = true
        G.panel:HookScript("OnHide", function() pcall(U.Test, false) end)
    end
end

function U.RefreshSettings(page)
    if not page or not page.main then return end
    local s = page.main
    local cast = page.sub == "cast"
    local xp = page.sub == "xp"
    local grp = page.sub == "groupe"
    s:SetShown(not cast and not xp and not grp)
    if page.grpPage then
        page.grpPage:SetShown(grp)
        page.tabGrp:Paint(grp)
        if U.RefreshGroupeSettings then pcall(U.RefreshGroupeSettings, page.grpPage) end
    end
    page.castPage:SetShown(cast)
    page.xpPage:SetShown(xp)
    page.tabMain:Paint(not cast and not xp and not grp)
    page.tabCast:Paint(cast)
    page.tabXP:Paint(xp)
    U.RefreshCastSettings(page.castPage)
    U.RefreshXPSettings(page.xpPage)
    local c = U.Config()
    s.on:Paint(c.on and true or false)
    s.off:Paint(not c.on)
    s.reload:SetShown(U.needReload and true or false)
    for i, b in ipairs(s.textures) do b:Paint((c.texture or "lisse") == U.TEXTURES[i][1]) end
    s.colorClass:Paint(c.color ~= "green")
    s.colorGreen:Paint(c.color == "green")
    local fond = U.Fond()
    for _, b in ipairs(s.fonds) do
        b:Paint(b.value == fond)
        if b.value == "transparent" then
            b.text:SetText(fond == "transparent" and ("Transp. " .. math.floor(U.Opacite() * 100 + .5) .. " %") or "Transparent")
        end
    end
    for _, b in ipairs(s.extras) do b:Paint(c[b.value] == true) end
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
    if s.blizzAuras then
        local off = U.Config().blizzAurasOff == true
        s.blizzAuras.text:SetText(off and "Effets du jeu : cachés" or "Effets du jeu : affichés")
        s.blizzAuras:Paint(off)
    end
    s.auraSize:SetText(tostring(tonumber(cfg.auraSize) or ((U.sel == "player" or U.sel == "target") and 26 or 20)))
    -- Cet onglet est ouvert : aperçu.
    pcall(U.Test, page:IsVisible())
end

-- La page « Incantation » de l'onglet Cadres.
U.castSel = "player"
function U.BuildCastSettings(s, G)
    local Pill, Font2, Section, Stepper = G.Pill, G.Font, G.Section, G.Stepper
    Section(s, "Barre d'incantation", 0, -40, 600)
    s.who = {}
    for i, d in ipairs({{"player", "Joueur"}, {"target", "Cible"}}) do
        local b = Pill(s, 140, 34, d[2], function() U.castSel = d[1] Again() end)
        b:SetPoint("TOPLEFT", (i - 1) * 146, -64)
        b.key = d[1]
        s.who[i] = b
    end
    s.placeLabel = Font2(s, "GameFontNormalSmall", "Place")
    s.placeLabel:SetPoint("TOPLEFT", 0, -122)
    s.place = {}
    for i, w in ipairs({{"dessus", "Dessus"}, {"dedans", "Dans le cadre"}, {"dessous", "Dessous"}, {"non", "Non"}}) do
        local b = Pill(s, 120, 34, w[2], function() UC(U.castSel).cast = w[1] Changed() end)
        b:SetPoint("TOPLEFT", 60 + (i - 1) * 126, -112)
        b.value = w[1]
        s.place[i] = b
    end
    local function Num(field, delta, low, high, def)
        local cfg = UC(U.castSel)
        cfg[field] = math.max(low, math.min(high, (tonumber(cfg[field]) or def) + delta))
        Changed()
    end
    s.hLabel = Font2(s, "GameFontNormalSmall", "Hauteur")
    s.hLabel:SetPoint("TOPLEFT", 0, -172)
    s.h = Stepper(s, 90, -162, function() Num("castH", -2, 8, 40, 18) end, function() Num("castH", 2, 8, 40, 18) end)
    s.wLabel = Font2(s, "GameFontNormalSmall", "Largeur")
    s.wLabel:SetPoint("TOPLEFT", 300, -172)
    s.w = Stepper(s, 380, -162, function() Num("castW", -.1, .5, 2, 1) end, function() Num("castW", .1, .5, 2, 1) end)
    local function Flag(field)
        local cfg = UC(U.castSel)
        cfg[field] = cfg[field] == false and nil or false
        Changed()
    end
    s.icon = Pill(s, 170, 34, "", function() Flag("castIcon") end)
    s.icon:SetPoint("TOPLEFT", 0, -214)
    s.name = Pill(s, 170, 34, "", function() Flag("castName") end)
    s.name:SetPoint("LEFT", s.icon, "RIGHT", 8, 0)
    s.time = Pill(s, 170, 34, "", function() Flag("castTime") end)
    s.time:SetPoint("LEFT", s.name, "RIGHT", 8, 0)
    -- 4.9.3 : icône à gauche ou à droite ; temps restant seul ou « restant / total ».
    s.side = Pill(s, 200, 34, "", function()
        local cfg = UC(U.castSel)
        cfg.castIconSide = cfg.castIconSide ~= "droite" and "droite" or nil
        Changed()
    end)
    s.side:SetPoint("TOPLEFT", 0, -256)
    s.total = Pill(s, 240, 34, "", function()
        local cfg = UC(U.castSel)
        cfg.castTotal = not cfg.castTotal or nil
        Changed()
    end)
    s.total:SetPoint("LEFT", s.side, "RIGHT", 8, 0)
    Section(s, "Barre d'incantation du jeu (joueur)", 0, -310, 600)
    s.blizz = Pill(s, 260, 34, "", function()
        local c = U.Config()
        c.blizzCast = not c.blizzCast or nil
        U.needReload = true
        Again()
    end)
    s.blizz:SetPoint("TOPLEFT", 0, -334)
    s.help = Font2(s, "GameFontDisableSmall", "Dessus, dans le cadre (elle recouvre la vie pendant l'incantation) ou dessous. Les effets se rangent autour. Touche « Réduire » en haut pour voir le résultat.")
    s.help:SetPoint("TOPLEFT", 0, -384)
    s.help:SetWidth(600)
    s.help:SetJustifyH("LEFT")
end
function U.RefreshCastSettings(s)
    if not s or not s.who then return end
    for _, b in ipairs(s.who) do b:Paint(b.key == U.castSel) end
    local cfg = UC(U.castSel)
    local where = cfg.cast or "dessous"
    for _, b in ipairs(s.place) do b:Paint(b.value == where) end
    s.h:SetText(tostring(tonumber(cfg.castH) or 18))
    s.w:SetText(math.floor((tonumber(cfg.castW) or 1) * 100 + .5) .. " %")
    s.icon.text:SetText(cfg.castIcon == false and "Icône : non" or "Icône : oui")
    s.icon:Paint(cfg.castIcon ~= false)
    s.name.text:SetText(cfg.castName == false and "Nom : non" or "Nom : oui")
    s.name:Paint(cfg.castName ~= false)
    s.time.text:SetText(cfg.castTime == false and "Temps : non" or "Temps : oui")
    s.time:Paint(cfg.castTime ~= false)
    s.side.text:SetText(cfg.castIconSide == "droite" and "Icône à droite" or "Icône à gauche")
    s.side:Paint(true)
    s.total.text:SetText(cfg.castTotal and "Temps : 1.2 / 3.0" or "Temps : 1.2")
    s.total:Paint(cfg.castTotal == true)
    local c = U.Config()
    s.blizz.text:SetText(c.blizzCast and "Celle du jeu : affichée" or "Celle du jeu : cachée")
    s.blizz:Paint(not c.blizzCast)
end

-- La page « XP » de l'onglet Cadres (4.10.0).
function U.BuildXPSettings(s, G)
    local Pill, Font2, Section, Stepper = G.Pill, G.Font, G.Section, G.Stepper
    local function Set(k, v)
        local c = U.XC()
        if k == "choix" then
            -- La nôtre / celle du jeu / aucune (les deux cachées).
            c.on = v == "notre"
            c.aucune = v == "aucune" or nil
            if v ~= "notre" and U.xp then U.xp:Hide() end
        else
            c[k] = v
        end
        Changed()
    end
    local function Row(label, y, list, key)
        local fs = Font2(s, "GameFontNormalSmall", label)
        fs:SetPoint("TOPLEFT", 0, y - 10)
        local out = {}
        for i, t in ipairs(list) do
            local b = Pill(s, 130, 34, t[2], function() Set(key, t[1]) end)
            b:SetPoint("TOPLEFT", 110 + (i - 1) * 136, y)
            b.value = t[1]
            out[i] = b
        end
        return out
    end
    Section(s, "Barre d'expérience", 0, -40, 600)
    s.on = Row("Barre", -64, {{"notre", "La nôtre"}, {"jeu", "Celle du jeu"}, {"aucune", "Aucune"}}, "choix")
    s.orient = Row("Sens", -106, {{"h", "En long"}, {"v", "En hauteur"}}, "orient")
    s.style = Row("Style", -148, {{"stylee", "Stylée"}, {"simple", "Simple"}, {"texte", "% seul"}}, "style")
    s.text = Row("Texte", -190, {{"both", "Tout"}, {"pct", "%"}, {"none", "Rien"}}, "text")
    local function Num(k, d, low, high, def)
        local c = U.XC()
        c[k] = math.max(low, math.min(high, math.floor(((tonumber(c[k]) or def) + d) * 100 + .5) / 100))
        Changed()
    end
    s.lenLabel = Font2(s, "GameFontNormalSmall", "Longueur")
    s.lenLabel:SetPoint("TOPLEFT", 0, -242)
    s.len = Stepper(s, 110, -232, function() Num("len", -.05, .1, 1, .5) end, function() Num("len", .05, .1, 1, .5) end)
    s.thickLabel = Font2(s, "GameFontNormalSmall", "Épaisseur")
    s.thickLabel:SetPoint("TOPLEFT", 330, -242)
    s.thick = Stepper(s, 420, -232, function() Num("thick", -2, 4, 40, 14) end, function() Num("thick", 2, 4, 40, 14) end)
    Section(s, "Place", 0, -284, 600)
    s.move = Pill(s, 220, 38, "Déplacer (avec la grille)", function()
        if G.panel then G.panel:Hide() end
        U.StartMove(function() if not InCombatLockdown() and G.Open then G.Open(s:GetParent().tabIndex) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    s.move:SetPoint("TOPLEFT", 0, -308)
    s.back = Pill(s, 200, 38, "Remettre en bas", function() U.XC().pos = nil Changed() end)
    s.back:SetPoint("LEFT", s.move, "RIGHT", 8, 0)
    s.help = Font2(s, "GameFontDisableSmall", "Elle prend le style des cadres (Doré, Pixel ou Transparent) et la texture choisie. Bleu : reposé ; violet : normal. Au niveau maximum, elle montre la réputation suivie. Touche-la pour le détail.")
    s.help:SetPoint("TOPLEFT", 0, -362)
    s.help:SetWidth(600)
    s.help:SetJustifyH("LEFT")
end
function U.RefreshXPSettings(s)
    if not s or not s.on then return end
    local c = U.XC()
    local choix = c.on and "notre" or (c.aucune and "aucune" or "jeu")
    for _, b in ipairs(s.on) do b:Paint(b.value == choix) end
    for _, b in ipairs(s.orient) do b:Paint(b.value == c.orient) end
    for _, b in ipairs(s.style) do b:Paint(b.value == c.style) end
    for _, b in ipairs(s.text) do b:Paint(b.value == c.text) end
    s.len:SetText(math.floor((tonumber(c.len) or .5) * 100 + .5) .. " %")
    s.thick:SetText(tostring(tonumber(c.thick) or 14))
end

addon.extraTabs = addon.extraTabs or {}
table.insert(addon.extraTabs, 1, {
    name = "Cadres", icon = "Interface\\Icons\\Achievement_Character_Human_Male",
    build = function(page, G) U.BuildSettings(page, G) end,
    refresh = function(page) U.RefreshSettings(page) end,
})
