-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- 4.1.0 : nos cadres de groupe (5 joueurs) et de raid (40), comme ElvUI. Ils prennent le style des autres
-- cadres (Doré, Pixel, Transparent, texture, couleurs), montrent les affaiblissements (à droite pour le
-- groupe, dans le cadre pour le raid), le rôle, le chef, la cible choisie, et pâlissent hors de portée.
-- Ils se placent avec la grille et l'aimant, et suivent le passage smartphone / tablette.
-- Les cadres sont créés par un en-tête sécurisé du jeu (SecureGroupHeaderTemplate) : c'est lui qui met les
-- joueurs dans les cadres, aussi en combat. Toucher un cadre cible ce joueur ; clic droit : son menu.
local _, addon = ...
if not addon or not addon.enabled then return end
local pcall = addon.pcall or pcall
local U = addon.unites
if not U then return end

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Dire(msg) if ChatFrame2 then ChatFrame2:AddMessage("|cffd8b26eStreaming Touch|r : " .. tostring(msg)) end end

U.groupFrames = U.groupFrames or {}
U.holders = U.holders or {}
U.GROUPES = {
    party = {key = "party", label = "Groupe", pos = {.11, .62}, w = 170, h = 40, max = 5, gap = 8,
        drv = "[group:raid] hide; [group:party] show; hide"},
    raid = {key = "raid", label = "Raid", pos = {.27, .66}, w = 80, h = 36, max = 40, gap = 3,
        drv = "[group:raid] show; hide"},
}
U.AURA_DEFAULT.party = {buffs = "non", debuffs = "droite"}
U.AURA_DEFAULT.raid = {buffs = "non", debuffs = "dedans"}
U.gsel = U.gsel or "party"

-- Réglages communs : sens, « moi dans le groupe », garder ceux du jeu.
function U.GC()
    local c = U.Config()
    if type(c.groupe) ~= "table" then c.groupe = {} end
    return c.groupe
end
local function GU(kind) return U.Config().units[kind] end

-- ===== Les cadres créés par l'en-tête ============================================================
local function Decorer(kind, b)
    if not b or b.stDeco then return end
    if InCombatLockdown() then
        -- Créé en combat (rare : ils sont créés d'avance) : habillé dès la fin du combat.
        U.groupeAttente = U.groupeAttente or {}
        U.groupeAttente[#U.groupeAttente + 1] = {kind, b}
        addon.AfterCombat("groupeAttente", function()
            local list = U.groupeAttente or {}
            U.groupeAttente = nil
            for _, p in ipairs(list) do Decorer(p[1], p[2]) end
            pcall(U.GroupeApply)
        end)
        return
    end
    b.stDeco = true
    pcall(b.RegisterForClicks, b, "AnyUp")
    local ok, f = pcall(U.Build, U.GROUPES[kind], b)
    if not ok or not f then Dire("cadre de " .. kind .. " : " .. tostring(f)) return end
    f.unit = b:GetAttribute("unit")
    -- L'en-tête change le joueur du cadre (aussi en combat) : on suit.
    b:HookScript("OnAttributeChanged", function(self, name, value)
        if name ~= "unit" then return end
        self.unit = value
        if value and self:IsVisible() then pcall(U.Full, self) end
    end)
    pcall(U.Style, f)
end

-- Code sécurisé lancé par l'en-tête pour chaque nouveau cadre (permis en combat).
local INIT = [[
    local header = self:GetParent()
    self:SetWidth(header:GetAttribute("stLarg") or 120)
    self:SetHeight(header:GetAttribute("stHaut") or 36)
    self:SetAttribute("*type1", "target")
    self:SetAttribute("*type2", "togglemenu")
    header:CallMethod("initialConfigFunction", self:GetName())
]]
local function Entete(kind)
    local d = U.GROUPES[kind]
    if d.header then return d.header end
    -- La place (ce qui se déplace avec la grille) ; l'en-tête s'y accroche par son coin haut gauche.
    local holder = CreateFrame("Frame", "StreamingTouchGroupe_" .. kind, UIParent)
    holder.key, holder.def = kind, d
    holder:SetSize(d.w, d.h)
    holder:SetPoint("CENTER")
    d.holder = holder
    U.holders[#U.holders + 1] = holder
    local h = CreateFrame("Frame", "StreamingTouchEntete_" .. kind, UIParent, "SecureGroupHeaderTemplate")
    h:SetFrameStrata("LOW")
    h:SetAttribute("template", "SecureUnitButtonTemplate")
    h:SetAttribute("templateType", "Button")
    h.initialConfigFunction = function(_, x)
        Decorer(kind, type(x) == "table" and x or (type(x) == "string" and _G[x]) or nil)
    end
    h:SetAttribute("initialConfigFunction", INIT)
    h:SetPoint("TOPLEFT", holder, "TOPLEFT", 0, 0)
    d.header = h
    return h
end

-- Taille, sens et filtres de l'en-tête ; taille de la place.
local function Configurer(kind)
    local d, h, cfg, g = U.GROUPES[kind], U.GROUPES[kind].header, GU(kind), U.GC()
    local w = math.floor(d.w * (tonumber(cfg.width) or 1) + .5)
    local hh = math.floor(d.h * (tonumber(cfg.height) or 1) + .5)
    local sc = math.max(.5, math.min(2, tonumber(cfg.scale) or 1))
    local gap = d.gap
    h:SetScale(sc)
    h:SetAttribute("stLarg", w)
    h:SetAttribute("stHaut", hh)
    local W, H
    if kind == "party" then
        local line = g.sens == "h"
        local n = g.moi and 5 or 4
        h:SetAttribute("showRaid", false)
        h:SetAttribute("showParty", true)
        h:SetAttribute("showPlayer", g.moi == true)
        h:SetAttribute("showSolo", false)
        h:SetAttribute("sortMethod", "INDEX")
        h:SetAttribute("maxColumns", 1)
        h:SetAttribute("unitsPerColumn", 5)
        h:SetAttribute("point", line and "LEFT" or "TOP")
        h:SetAttribute("xOffset", line and gap or 0)
        h:SetAttribute("yOffset", line and 0 or -gap)
        if line then W, H = n * w + (n - 1) * gap, hh else W, H = w, n * hh + (n - 1) * gap end
    else
        local rows = g.raidSens == "ligne"
        h:SetAttribute("showRaid", true)
        h:SetAttribute("showParty", false)
        h:SetAttribute("showPlayer", true)
        h:SetAttribute("showSolo", false)
        h:SetAttribute("groupFilter", "1,2,3,4,5,6,7,8")
        h:SetAttribute("groupingOrder", "1,2,3,4,5,6,7,8")
        h:SetAttribute("groupBy", "GROUP")
        h:SetAttribute("sortMethod", "INDEX")
        h:SetAttribute("maxColumns", 8)
        h:SetAttribute("unitsPerColumn", 5)
        h:SetAttribute("columnSpacing", gap)
        -- En colonnes : un groupe par colonne, de gauche à droite. En lignes : un groupe par ligne.
        h:SetAttribute("point", rows and "LEFT" or "TOP")
        h:SetAttribute("xOffset", rows and gap or 0)
        h:SetAttribute("yOffset", rows and 0 or -gap)
        h:SetAttribute("columnAnchorPoint", rows and "TOP" or "LEFT")
        if rows then W, H = 5 * w + 4 * gap, 8 * hh + 7 * gap else W, H = 8 * w + 7 * gap, 5 * hh + 4 * gap end
    end
    d.holder:SetSize(W * sc, H * sc)
    pcall(U.Place, d.holder)
end

-- Les cadres sont créés d'avance, hors combat (comme ElvUI) : l'en-tête n'a plus qu'à les remplir.
local function Precreer(d, h)
    if d.cree then return end
    d.cree = true
    pcall(UnregisterAttributeDriver, h, "state-visibility")
    local sp, ss = h:GetAttribute("showPlayer"), h:GetAttribute("showSolo")
    -- Affiché pendant l'opération : l'en-tête ne se met à jour que s'il est visible.
    h:Show()
    h:SetAttribute("showPlayer", true)
    h:SetAttribute("showSolo", true)
    h:SetAttribute("startingIndex", -d.max + 1)
    h:SetAttribute("startingIndex", 1)
    h:SetAttribute("showPlayer", sp)
    h:SetAttribute("showSolo", ss)
    h:Hide()
end

-- Les cadres du jeu (groupe et raid) : rangés dans un cadre caché ; ils reviennent en rechargeant.
local function Cacher(name)
    local f = _G[name]
    if not f or f.stGroupe then return end
    f.stGroupe = true
    pcall(f.UnregisterAllEvents, f)
    pcall(f.Hide, f)
    pcall(f.SetParent, f, U.hidden)
end
function U.GroupeBlizz()
    if InCombatLockdown() or U.GC().blizzGarder then return end
    if not GU("party").off then
        Cacher("PartyFrame")
        Cacher("CompactPartyFrame")
        for i = 1, 4 do Cacher("PartyMemberFrame" .. i) end
    end
    if not GU("raid").off then
        Cacher("CompactRaidFrameManager")
        Cacher("CompactRaidFrameContainer")
    end
end

function U.GroupeApply()
    if InCombatLockdown() then addon.AfterCombat("groupe", U.GroupeApply) return end
    local on = U.On()
    if on then pcall(U.GroupeBlizz) end
    for kind, d in pairs(U.GROUPES) do
        if not on or GU(kind).off then
            if d.header then
                pcall(UnregisterAttributeDriver, d.header, "state-visibility")
                d.header:Hide()
            end
        else
            local h = Entete(kind)
            Configurer(kind)
            Precreer(d, h)
            for _, f in ipairs(U.groupFrames) do
                if f.key == kind then pcall(U.Style, f) end
            end
            -- Les cadres ont changé de taille : l'en-tête les range de nouveau.
            h:SetAttribute("stMaj", (tonumber(h:GetAttribute("stMaj")) or 0) + 1)
            RegisterAttributeDriver(h, "state-visibility", d.drv)
            for _, f in ipairs(U.groupFrames) do
                if f.key == kind and f:IsVisible() then pcall(U.Full, f) end
            end
        end
    end
end

-- ===== Rôle, cible choisie, portée ===============================================================
local function Portee(f)
    local unit = f.unit
    if not unit then return end
    local me = false
    pcall(function() me = UnitIsUnit(unit, "player") == true end)
    if me then f:SetAlpha(1) return end
    local ok, inRange, checked = pcall(UnitInRange, unit)
    if not ok then return end
    if Secret(inRange) or Secret(checked) then
        -- En combat la portée peut être secrète : le jeu applique lui-même la transparence.
        if f.SetAlphaFromBoolean and not Secret(checked) and checked == false then f:SetAlpha(1) return end
        if f.SetAlphaFromBoolean then pcall(f.SetAlphaFromBoolean, f, inRange, 1, .45) end
        return
    end
    if checked == false then f:SetAlpha(1) return end
    f:SetAlpha(inRange and 1 or .45)
end
function U.GroupeExtra(f)
    if not f.role then
        f.role = f.top:CreateTexture(nil, "OVERLAY")
        f.role:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
        f.role:SetSize(14, 14)
        f.role:SetPoint("CENTER", f, "TOPRIGHT", -6, 0)
        f.role:Hide()
    end
    local role
    pcall(function() local r = UnitGroupRolesAssigned(f.unit) if not Secret(r) then role = r end end)
    if role and role ~= "NONE" and GetTexCoordsForRoleSmallCircle and U.GC().role ~= false then
        pcall(f.role.SetTexCoord, f.role, GetTexCoordsForRoleSmallCircle(role))
        f.role:Show()
    else
        f.role:Hide()
    end
    local isTarget = false
    pcall(function() isTarget = UnitIsUnit(f.unit, "target") == true end)
    f.sel:SetShown(isTarget)
    pcall(Portee, f)
end

-- ===== Évènements : chaque évènement va au cadre qui montre cette unité ===========================
local KIND = {UNIT_HEALTH = "hp", UNIT_HEALTH_FREQUENT = "hp", UNIT_MAXHEALTH = "hp",
    UNIT_POWER_UPDATE = "pp", UNIT_POWER_FREQUENT = "pp", UNIT_MAXPOWER = "pp", UNIT_DISPLAYPOWER = "full",
    UNIT_NAME_UPDATE = "full", UNIT_LEVEL = "full", UNIT_FACTION = "full", UNIT_CONNECTION = "full",
    UNIT_FLAGS = "full"}
local ev = CreateFrame("Frame")
for e in pairs(KIND) do pcall(ev.RegisterEvent, ev, e) end
for _, e in ipairs({"PLAYER_TARGET_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_ROLES_ASSIGNED",
    "PARTY_LEADER_CHANGED", "RAID_TARGET_UPDATE", "PLAYER_ENTERING_WORLD"}) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, unit)
    if #U.groupFrames == 0 or not U.On() then return end
    local kind = KIND[e]
    if kind then
        if not unit then return end
        for _, f in ipairs(U.groupFrames) do
            if f.unit == unit and f:IsVisible() then
                if kind == "hp" then pcall(U.Health, f)
                elseif kind == "pp" then pcall(U.Power, f)
                else pcall(U.Full, f) end
            end
        end
        return
    end
    for _, f in ipairs(U.groupFrames) do
        if f:IsVisible() then
            if e == "PLAYER_TARGET_CHANGED" then pcall(U.GroupeExtra, f) else pcall(U.Full, f) end
        end
    end
end)
-- La portée n'a pas d'évènement : deux fois par seconde.
C_Timer.NewTicker(.5, function()
    if #U.groupFrames == 0 then return end
    for _, f in ipairs(U.groupFrames) do
        if f:IsVisible() then pcall(Portee, f) end
    end
end)

-- ===== Page « Groupe » de l'onglet Cadres ========================================================
local AIDE = "Le groupe s'affiche quand tu es en groupe, le raid quand tu es en raid. Touche un cadre pour "
    .. "cibler ce joueur, clic droit pour son menu. Hors de portée, le cadre pâlit. Ils prennent le style "
    .. "choisi dans la page Cadres. « Ceux du jeu » : les cadres du jeu reviennent après Recharger."
local function Pct(v) return math.floor((tonumber(v) or 1) * 100 + .5) .. " %" end
function U.BuildGroupeSettings(s, G)
    local Pill, Font2, Section, Stepper = G.Pill, G.Font, G.Section, G.Stepper
    local function Again() if addon.settings and addon.settings.Refresh then addon.settings.Refresh() end end
    local function Changed() pcall(U.GroupeApply) Again() end
    local function Row(label, y, list, fn, w)
        local fs = Font2(s, "GameFontNormalSmall", label)
        fs:SetPoint("TOPLEFT", 0, y - 10)
        local out = {}
        w = w or 130
        for i, t in ipairs(list) do
            local b = Pill(s, w, 34, t[2], function() fn(t[1]) Changed() end)
            b:SetPoint("TOPLEFT", 110 + (i - 1) * (w + 6), y)
            b.value = t[1]
            out[i] = b
        end
        return out
    end
    Section(s, "Cadres de groupe et de raid", 0, -40, 600)
    s.sel = Row("Régler", -64, {{"party", "Groupe (5)"}, {"raid", "Raid (40)"}}, function(v) U.gsel = v end)
    s.choix = Row("Cadres", -106, {{"notre", "Les nôtres"}, {"jeu", "Ceux du jeu"}}, function(v)
        local cfg = GU(U.gsel)
        if v == "jeu" then cfg.off = true U.needReload = true else cfg.off = nil end
    end)
    s.reload = Pill(s, 200, 34, "Recharger l'interface", function() ReloadUI() end, "Interface\\Icons\\Spell_Holy_Resurrection")
    s.reload:SetPoint("TOPLEFT", 392, -106)
    s.sens = Row("Sens", -148, {{"v", "Vers le bas"}, {"h", "En ligne"}}, function(v)
        local g = U.GC()
        if U.gsel == "raid" then g.raidSens = v == "h" and "ligne" or nil
        else g.sens = v == "h" and "h" or nil end
    end)
    s.extra = Pill(s, 196, 34, "", function()
        if U.gsel == "raid" then
            local c = GU("raid")
            c.texte = c.texte ~= "pct" and "pct" or nil
        else
            local g = U.GC()
            g.moi = not g.moi or nil
        end
        Changed()
    end)
    s.extra:SetPoint("TOPLEFT", 392, -148)
    s.aura = Row("Affaibl.", -190, {{"droite", "À droite"}, {"dedans", "Dedans"}, {"dessous", "Dessous"}, {"non", "Non"}},
        function(v) GU(U.gsel).debuffs = v end, 100)
    local function Num(k, delta, low, high)
        local c = GU(U.gsel)
        c[k] = math.max(low, math.min(high, math.floor(((tonumber(c[k]) or 1) + delta) * 100 + .5) / 100))
        Changed()
    end
    s.wLabel = Font2(s, "GameFontNormalSmall", "Largeur")
    s.wLabel:SetPoint("TOPLEFT", 0, -242)
    s.width = Stepper(s, 110, -232, function() Num("width", -.05, .5, 2) end, function() Num("width", .05, .5, 2) end)
    s.hLabel = Font2(s, "GameFontNormalSmall", "Hauteur")
    s.hLabel:SetPoint("TOPLEFT", 330, -242)
    s.height = Stepper(s, 420, -232, function() Num("height", -.05, .5, 2) end, function() Num("height", .05, .5, 2) end)
    s.sLabel = Font2(s, "GameFontNormalSmall", "Taille")
    s.sLabel:SetPoint("TOPLEFT", 0, -284)
    s.scale = Stepper(s, 110, -274, function() Num("scale", -.05, .5, 2) end, function() Num("scale", .05, .5, 2) end)
    s.power = Pill(s, 196, 34, "", function()
        local c = GU(U.gsel)
        c.power = c.power == false and nil or false
        Changed()
    end)
    s.power:SetPoint("TOPLEFT", 392, -274)
    s.move = Pill(s, 220, 38, "Déplacer (avec la grille)", function()
        if InCombatLockdown() then if addon.CombatHint then addon.CombatHint() end return end
        if G.panel then G.panel:Hide() end
        pcall(U.GroupeApply)
        U.StartMove(function() if not InCombatLockdown() and G.Open then G.Open(s:GetParent().tabIndex) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    s.move:SetPoint("TOPLEFT", 0, -322)
    s.back = Pill(s, 200, 38, "Remettre à sa place", function() GU(U.gsel).pos = nil Changed() end)
    s.back:SetPoint("LEFT", s.move, "RIGHT", 8, 0)
    s.help = Font2(s, "GameFontDisableSmall", AIDE)
    s.help:SetPoint("TOPLEFT", 0, -372)
    s.help:SetWidth(600)
    s.help:SetJustifyH("LEFT")
end
function U.RefreshGroupeSettings(s)
    if not s or not s.sel then return end
    local kind = U.gsel or "party"
    local cfg, g = GU(kind), U.GC()
    for _, b in ipairs(s.sel) do b:Paint(b.value == kind) end
    for _, b in ipairs(s.choix) do b:Paint((b.value == "jeu") == (cfg.off == true)) end
    s.reload:SetShown(U.needReload and true or false)
    local raid = kind == "raid"
    local line = (raid and g.raidSens == "ligne") or (not raid and g.sens == "h")
    s.sens[1].text:SetText(raid and "En colonnes" or "Vers le bas")
    s.sens[2].text:SetText(raid and "En lignes" or "En ligne")
    for _, b in ipairs(s.sens) do b:Paint((b.value == "h") == (line and true or false)) end
    if raid then
        s.extra.text:SetText(cfg.texte == "pct" and "Vie en % : oui" or "Vie en % : non")
        s.extra:Paint(cfg.texte == "pct")
    else
        s.extra.text:SetText(g.moi and "Moi dedans : oui" or "Moi dedans : non")
        s.extra:Paint(g.moi and true or false)
    end
    local where = cfg.debuffs or (U.AURA_DEFAULT[kind] or {}).debuffs or "non"
    for _, b in ipairs(s.aura) do b:Paint(b.value == where) end
    s.width:SetText(Pct(cfg.width))
    s.height:SetText(Pct(cfg.height))
    s.scale:SetText(Pct(cfg.scale))
    s.power.text:SetText(cfg.power == false and "Ressource : non" or "Ressource : oui")
    s.power:Paint(cfg.power ~= false)
    s.help:SetText(U.On() and AIDE or "Choisis d'abord « Nos cadres » dans la page Cadres : le groupe et le raid en font partie.")
end
