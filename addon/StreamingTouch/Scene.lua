-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- Ambiance (3.0) : l'écran s'adapte au moment.
--   Mode combat : dès qu'un ennemi est ciblé ou que le combat commence, le chat, le guide RestedXP et le
--   suivi des quêtes s'effacent en douceur ; il ne reste que l'arc de sorts, les cadres et la cible.
--   Un léger halo rouge borde l'écran. Le compteur de dégâts, lui, n'apparaît qu'en combat.
--   Mode calme : quelques secondes après le combat, tout revient.
-- Et aussi : les sacs ne passent plus sous l'arc de sorts, les sorts « en alerte » (procs) brillent
-- sur l'arc, et l'onglet « Ambiance » de /stouch règle tout (avec le thème de l'interface).
-- Rien de tout ça ne touche aux boutons sécurisés : marche aussi en plein combat.
local _, addon = ...
if not addon or not addon.enabled then return end

local Sc = {fade = {}, hid = {}, procs = {}}
addon.scene = Sc

local function Say(text) addon.Say(text) end
local function DB()
    StreamingTouchDB = StreamingTouchDB or {}
    return StreamingTouchDB
end

Sc.DEFAULT = {on = true, delay = 3, chat = true, guide = true, quests = true, minimap = false,
    meterPeace = true, vignette = true, procs = true, bags = false, under = true, keepStep = true, recap = true, wave = true,
    ammo = true, session = true, guideTop = true}

function Sc.Config()
    local db = DB()
    if type(db.scene) ~= "table" then db.scene = {} end
    -- 3.0.1 : les fenêtres du jeu passent au-dessus de l'arc ; le décalage des sacs devient facultatif.
    -- 3.5 : plus de grand voile rouge sur tout l'écran en combat (trop fort) ; l'onde reste.
    if not db.scene.v35 then
        db.scene.v35 = true
        db.scene.vignette = false
    end
    -- 3.19 : RestedXP n'est plus touché du tout (ni rangée en haut, ni effacement en combat).
    if not db.scene.v319 then
        db.scene.v319 = true
        db.scene.guideTop = false
        db.scene.guide = false
        Sc.guideReset = true
    end
    if not db.scene.v301 then
        db.scene.v301 = true
        db.scene.bags = false
        db.scene.under = true
    end
    for k, v in pairs(Sc.DEFAULT) do
        if db.scene[k] == nil then db.scene[k] = v end
    end
    return db.scene
end

-- ===== Ce qui s'efface : par groupe ==========================================================
local function Add(list, f)
    if type(f) == "string" then f = _G[f] end
    if f and type(f) == "table" and f.SetAlpha and f.IsShown then list[#list + 1] = f end
end

Sc.GROUPS = {
    chat = function()
        local list = {}
        for i = 1, (NUM_CHAT_WINDOWS or 10) do
            Add(list, "ChatFrame" .. i)
            Add(list, "ChatFrame" .. i .. "Tab")
            Add(list, "ChatFrame" .. i .. "ButtonFrame")
        end
        Add(list, "GeneralDockManager")
        Add(list, "ChatFrameMenuButton")
        Add(list, "ChatFrameChannelButton")
        Add(list, "ChatFrameToggleVoiceDeafenButton")
        Add(list, "ChatFrameToggleVoiceMuteButton")
        Add(list, addon.chatSizeKey)
        return list
    end,
    guide = function()
        local list = {}
        local rxp = _G.RXPFrame
        -- Garder l'étape en cours : seule la liste des étapes, le titre du guide et le pied s'effacent ;
        -- la case « Étape n » (ce qu'il faut faire maintenant) reste à sa place.
        if rxp and Sc.Config().keepStep and not Sc.Config().guideTop and rxp.CurrentStepFrame and rxp.CurrentStepFrame:IsShown() then
            Add(list, rxp.BottomFrame)
            Add(list, rxp.GuideName)
            Add(list, rxp.Footer)
        else
            Add(list, rxp)
        end
        return list
    end,
    quests = function()
        local list = {}
        for _, name in ipairs({"Questie_BaseFrame", "QuestWatchFrame", "WatchFrame", "ObjectiveTrackerFrame"}) do Add(list, name) end
        return list
    end,
    minimap = function()
        local list = {}
        Add(list, "MinimapCluster")
        if #list == 0 then Add(list, "Minimap") end
        return list
    end,
    meter = function()
        local list = {}
        for _, name in ipairs({"DamageMeter", "DamageMeterSessionWindow1", "DetailsBaseFrame1", "DetailsBaseFrame2",
            "SkadaBarWindowSkada", "Recount_MainWindow"}) do Add(list, name) end
        return list
    end,
}
-- Groupes qu'on peut cacher pour de vrai (Hide) hors combat : leurs fenêtres ne prennent plus le doigt.
-- Le chat, lui, devient seulement transparent (sa ligne de saisie doit pouvoir s'ouvrir à tout moment).
Sc.HIDE_OK = {guide = true, quests = true, meter = true}

-- ===== Fondu : on vise une transparence, elle y va en douceur (0,35 s) ======================
local DURATION = .35
function Sc.Want(frame, alpha, group)
    local f = Sc.fade[frame]
    if not f then
        f = {}
        Sc.fade[frame] = f
    end
    -- Au repos, le jeu ou l'addon a pu changer sa transparence : on repart de la vraie valeur.
    if f.want == nil or f.a == nil then f.a = frame:GetAlpha() or 1 end
    f.want, f.group = alpha, group
    Sc.ticker:Show()
end

local function CanHide(frame)
    if not InCombatLockdown() then return true end
    local ok, protected = pcall(frame.IsProtected, frame)
    return ok and not protected
end

function Sc.Step(elapsed)
    local busy = false
    local speed = (elapsed or 0) / DURATION
    for frame, f in pairs(Sc.fade) do
        if f.want then
            local a = f.a
            if a < f.want then a = math.min(f.want, a + speed) elseif a > f.want then a = math.max(f.want, a - speed) end
            f.a = a
            pcall(frame.SetAlpha, frame, a)
            if a ~= f.want then
                busy = true
            elseif a == 0 and Sc.HIDE_OK[f.group] and frame:IsShown() and CanHide(frame) then
                -- Effacé : on le cache vraiment, pour qu'il ne prenne plus les appuis.
                if pcall(frame.Hide, frame) then Sc.hid[frame] = true end
            elseif a >= 1 then
                f.want = nil
            end
        end
    end
    -- Le halo de combat suit le même rythme.
    local v = Sc.vignette
    if v and v.want then
        local a = v:GetAlpha()
        if a < v.want then a = math.min(v.want, a + speed * .8) elseif a > v.want then a = math.max(v.want, a - speed * .6) end
        v:SetAlpha(a)
        if a ~= v.want then busy = true else v:SetShown(a > 0) end
    end
    if not busy then Sc.ticker:Hide() end
end

-- ===== Combat ou calme ? =====================================================================
local CRITTER = {Critter = true, Bestiole = true, ["Alimaña"] = true, Kleintier = true, Animale = true, Animal = true}
function Sc.Hostile()
    if not UnitExists("target") then return false end
    local ok, can = pcall(UnitCanAttack, "player", "target")
    if not ok or not can then return false end
    if UnitIsDead("target") then return false end
    local okType, kind = pcall(UnitCreatureType, "target")
    if okType and kind and CRITTER[kind] then return false end
    return true
end
function Sc.Fighting()
    if UnitAffectingCombat and (UnitAffectingCombat("player") or (UnitExists("pet") and UnitAffectingCombat("pet"))) then return true end
    if InCombatLockdown() then return true end
    return Sc.Hostile()
end
local function Typing()
    local ok, box = pcall(function() return ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow() end)
    return ok and box ~= nil
end

-- Applique l'état voulu à chaque groupe. fight : mode combat.
function Sc.Apply(fight)
    local cfg = Sc.Config()
    if not cfg.on then fight = false end
    Sc.fight = fight
    for key, get in pairs(Sc.GROUPS) do
        local target
        if key == "meter" then
            target = (cfg.on and cfg.meterPeace and not fight) and 0 or 1
        elseif key == "minimap" then
            target = (fight and cfg.minimap) and .35 or 1
        elseif key == "chat" then
            target = (fight and cfg.chat and not Typing()) and 0 or 1
        else
            target = (fight and cfg[key]) and 0 or 1
        end
        local ok, list = pcall(get)
        for _, frame in ipairs(ok and list or {}) do
            if target < 1 then
                -- Une fenêtre déjà fermée par le joueur n'est pas touchée (elle ne reviendra pas toute seule).
                if frame:IsShown() or Sc.hid[frame] then Sc.Want(frame, target, key) end
            elseif Sc.fade[frame] or Sc.hid[frame] then
                if Sc.hid[frame] and CanHide(frame) then
                    Sc.hid[frame] = nil
                    pcall(frame.Show, frame)
                end
                Sc.Want(frame, 1, key)
            end
        end
    end
    -- Retour au calme : tout ce qu'on a effacé revient, même si la liste a changé entre-temps.
    if not fight then
        for frame, f in pairs(Sc.fade) do
            if f.group ~= "meter" and f.group ~= nil and f.want ~= nil and f.want < 1 then
                if Sc.hid[frame] and CanHide(frame) then
                    Sc.hid[frame] = nil
                    pcall(frame.Show, frame)
                end
                Sc.Want(frame, 1, f.group)
            end
        end
    end
    if Sc.vignette then
        Sc.vignette.want = (fight and cfg.vignette) and .55 or 0
        if Sc.vignette.want > 0 then Sc.vignette:Show() end
        Sc.ticker:Show()
    end
end

-- Entrée en combat : tout de suite. Sortie : après le délai, s'il n'y a plus rien.
function Sc.Check()
    local fight = Sc.Fighting()
    if fight then
        Sc.leaveAt = nil
        if not Sc.fight then Sc.Apply(true) end
    elseif Sc.fight then
        if not Sc.leaveAt then Sc.leaveAt = GetTime() + (Sc.Config().delay or 3) end
        if GetTime() >= Sc.leaveAt then
            Sc.leaveAt = nil
            Sc.Apply(false)
        end
    end
end

-- Pendant le combat, une fenêtre que son addon remontre (guide qui change d'étape…) reste effacée.
function Sc.Guard()
    if not Sc.fight then return end
    for frame, f in pairs(Sc.fade) do
        if f.want == 0 and frame:IsShown() and frame:GetAlpha() > .01 and f.a == 0 then pcall(frame.SetAlpha, frame, 0) end
    end
    -- On écrit dans le chat : il revient le temps d'écrire.
    local cfg = Sc.Config()
    if cfg.chat then
        local typing = Typing()
        if typing ~= Sc.typing then
            Sc.typing = typing
            local ok, list = pcall(Sc.GROUPS.chat)
            for _, frame in ipairs(ok and list or {}) do Sc.Want(frame, typing and 1 or 0, "chat") end
        end
    end
end

-- Essai : 6 secondes de mode combat, depuis les réglages.
function Sc.Preview()
    Sc.preview = GetTime() + 6
    Sc.Apply(true)
    pcall(Sc.Wave, 1, .25, .15)
    -- Et le bilan, pour le voir (avec des chiffres d'exemple).
    C_Timer.After(6.2, function()
        pcall(Sc.Wave, 1, .82, .4)
        if Sc.Config().recap then
            Sc.recapStats = {at = GetTime() - 6, length = 6, money = (GetMoney and GetMoney() or 0), items = 0,
                shownUntil = GetTime() + 6}
            pcall(Sc.ShowRecap)
        end
    end)
    Say("aperçu du mode combat (6 secondes).")
end

-- ===== Halo de combat =========================================================================
function Sc.BuildVignette()
    if Sc.vignette then return end
    local v = CreateFrame("Frame", nil, UIParent)
    v:SetAllPoints(UIParent)
    v:SetFrameStrata("BACKGROUND")
    v:SetFrameLevel(0)
    v:EnableMouse(false)
    local t = v:CreateTexture(nil, "BACKGROUND")
    t:SetAllPoints()
    t:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    t:SetVertexColor(.75, .12, .08)
    if t.SetBlendMode then t:SetBlendMode("ADD") end
    v.tex = t
    v:SetAlpha(0)
    v:Hide()
    Sc.vignette = v
end

-- ===== 3.4 : l'onde de combat et le bilan ======================================================
-- Le combat commence : une onde rouge part de ton pouce (le centre de l'arc de sorts).
-- Il finit : une onde dorée, puis un petit bilan en haut de l'écran (durée, expérience, or, objets),
-- qui se remplit encore quelques secondes pendant que tu fouilles les corps.
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function Num(f, ...)
    local ok, v = pcall(f, ...)
    if ok and type(v) == "number" and not Secret(v) then return v end
end
function Sc.Wave(r, g, b, strength)
    if not Sc.Config().wave then return end
    if not Sc.wave then
        local f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("BACKGROUND")
        f:SetSize(10, 10)
        f:EnableMouse(false)
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture("Interface\\Cooldown\\star4")
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:SetAllPoints()
        local grp = f:CreateAnimationGroup()
        local s = grp:CreateAnimation("Scale")
        if s.SetScaleFrom then s:SetScaleFrom(.2, .2) s:SetScaleTo(1, 1) elseif s.SetScale then s:SetScale(5, 5) end
        s:SetDuration(.6)
        if s.SetSmoothing then s:SetSmoothing("OUT") end
        local a = grp:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(1) a:SetToAlpha(0) elseif a.SetChange then a:SetChange(-1) end
        a:SetDuration(.6)
        grp:SetScript("OnFinished", function() f:Hide() end)
        f.tex, f.anim = t, grp
        Sc.wave = f
    end
    local w = Sc.wave
    local S = addon.spells
    local x, y
    if S and S.main and S.main:IsVisible() then
        local cx, cy = S.main:GetCenter()
        if cx then
            local k = S.main:GetEffectiveScale() / UIParent:GetEffectiveScale()
            x, y = cx * k, cy * k
        end
    end
    x, y = x or UIParent:GetWidth() * .82, y or UIParent:GetHeight() * .3
    local size = UIParent:GetHeight() * .9
    w:SetSize(size, size)
    w:ClearAllPoints()
    w:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
    w.tex:SetVertexColor(r, g, b, strength or .6)
    w:Show()
    w.anim:Stop()
    w.anim:Play()
end

function Sc.FightStart()
    local level = Num(UnitLevel, "player")
    Sc.stats = {at = GetTime(), xp = Num(UnitXP, "player"), max = Num(UnitXPMax, "player"), level = level,
        money = GetMoney and GetMoney() or 0, items = 0}
    Sc.Wave(1, .3, .2, .4)
end

-- Expérience gagnée depuis le début du combat (même avec un niveau gagné entre-temps).
function Sc.Gained(st)
    st = st or Sc.stats
    if not st or not st.xp then return 0 end
    local xp, level = Num(UnitXP, "player"), Num(UnitLevel, "player")
    if not xp then return 0 end
    if level and st.level and level > st.level then return (st.max or 0) - st.xp + xp end
    return math.max(0, xp - st.xp)
end

function Sc.FightEnd()
    local st = Sc.stats
    if not st then return end
    st.length = GetTime() - st.at
    st.shownUntil = GetTime() + 7
    Sc.Wave(1, .82, .4, .7)
    if Sc.Config().recap and st.length >= 2 then
        Sc.recapStats = st
        C_Timer.After(.4, function() pcall(Sc.ShowRecap) end)
    end
end

function Sc.BuildRecap()
    if Sc.recap then return end
    local TC = addon.TC
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetFrameStrata("MEDIUM")
    f:SetSize(360, 58)
    f:SetPoint("TOP", UIParent, "TOP", UIParent:GetWidth() * .09, -96)
    -- 3.47 : les objets ramassés, en icônes (bord de la couleur de rareté, quantité dans le coin).
    f.icons = {}
    f:EnableMouse(false)
    local function disc(layer, r, g, b, a, inset)
        local t = f:CreateTexture(nil, "BACKGROUND", nil, layer)
        t:SetTexture("Interface\\Buttons\\WHITE8X8")
        t:SetVertexColor(r, g, b, a)
        t:SetPoint("TOPLEFT", inset, -inset)
        t:SetPoint("BOTTOMRIGHT", -inset, inset)
        return t
    end
    local er, eg, eb = TC("panelEdge")
    local pr, pg, pb = TC("panel")
    f.edge = disc(-6, er, eg, eb, .7, 0)
    f.back = disc(-5, pr, pg, pb, .92, 1.5)
    -- Liseré doré en haut, qui part du centre.
    f.shine = f:CreateTexture(nil, "ARTWORK")
    f.shine:SetTexture("Interface\\Buttons\\WHITE8X8")
    f.shine:SetHeight(2)
    f.shine:SetPoint("TOPLEFT", 12, -1.5)
    f.shine:SetPoint("TOPRIGHT", -12, -1.5)
    if f.shine.SetGradient and CreateColor then
        pcall(f.shine.SetGradient, f.shine, "HORIZONTAL", CreateColor(1, .85, .5, 0), CreateColor(1, .85, .5, 1))
    else
        f.shine:SetVertexColor(1, .85, .5, .8)
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", 0, -9)
    f.title:SetTextColor(1, .88, .6)
    f.line = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.line:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
    -- 3.49 : le total de la session (depuis la connexion), en bas du bilan.
    f.session = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.session:SetPoint("BOTTOM", 0, 8)
    f.session:SetTextColor(.8, .75, .6)
    local grp = f:CreateAnimationGroup()
    local a = grp:CreateAnimation("Alpha")
    if a.SetFromAlpha then a:SetFromAlpha(0) a:SetToAlpha(1) elseif a.SetChange then a:SetChange(1) end
    a:SetDuration(.35)
    local tr = grp:CreateAnimation("Translation")
    if tr.SetOffset then tr:SetOffset(0, -10) end
    tr:SetDuration(.35)
    if tr.SetSmoothing then tr:SetSmoothing("OUT") end
    f.anim = grp
    f:Hide()
    f:SetScript("OnUpdate", function(self, elapsed)
        self.wait = (self.wait or 0) - elapsed
        if self.wait <= 0 then
            self.wait = .25
            pcall(Sc.FillRecap)
        end
        local st = Sc.recapStats
        local left = st and (st.shownUntil - GetTime()) or 0
        if left <= 0 then self:Hide() elseif left < .6 then self:SetAlpha(left / .6) end
    end)
    Sc.recap = f
end

function Sc.FillRecap()
    local f, st = Sc.recap, Sc.recapStats
    if not f or not st then return end
    local secs = math.floor((st.length or 0) + .5)
    f.title:SetText(st.butin and "Butin" or string.format("Combat terminé  ·  %d s", secs))
    local parts = {}
    local xp = Sc.Gained(st)
    if xp > 0 then parts[#parts + 1] = "|cffb48cff+" .. (BreakUpLargeNumbers and BreakUpLargeNumbers(xp) or xp) .. " XP|r" end
    local money = (GetMoney and GetMoney() or 0) - (st.money or 0)
    if money > 0 and GetCoinTextureString then parts[#parts + 1] = "+" .. GetCoinTextureString(money) end
    if xp > 0 then
        local max = Num(UnitXPMax, "player")
        if max and max > 0 then
            parts[#parts] = parts[#parts] .. string.format(" |cff9aa0b4(%.1f %%)|r", xp * 100 / max):gsub("%.", ",", 1)
        end
    end
    local loot = st.loot or {}
    if #loot == 0 and (st.items or 0) > 0 then
        parts[#parts + 1] = "|cff8fe08f" .. st.items .. (st.items > 1 and " objets" or " objet") .. "|r"
    end
    f.line:SetText(#parts > 0 and table.concat(parts, "     ") or (#loot > 0 and "" or "|cff9aa0b4Rien de gagné cette fois.|r"))
    -- Icônes du butin.
    local size, gap = 30, 6
    local shown = math.min(#loot, 8)
    for i = 1, shown do
        local e = loot[i]
        local b = f.icons[i]
        if not b then
            b = CreateFrame("Frame", nil, f)
            b:SetSize(size, size)
            b.border = b:CreateTexture(nil, "BORDER")
            b.border:SetTexture("Interface\\Buttons\\WHITE8X8")
            b.border:SetAllPoints()
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetPoint("TOPLEFT", 2, -2)
            b.icon:SetPoint("BOTTOMRIGHT", -2, 2)
            b.icon:SetTexCoord(.08, .92, .08, .92)
            b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            b.count:SetPoint("BOTTOMRIGHT", 1, -1)
            f.icons[i] = b
        end
        b.icon:SetTexture(e.icon or 134400)
        local r, g, bl = 1, 1, 1
        if e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[e.quality] then
            local c = ITEM_QUALITY_COLORS[e.quality]
            r, g, bl = c.r, c.g, c.b
        end
        b.border:SetVertexColor(r, g, bl, .9)
        b.count:SetText((e.count or 1) > 1 and e.count or "")
        b:ClearAllPoints()
        b:SetPoint("TOP", f, "TOP", (i - (shown + 1) / 2) * (size + gap), parts[1] and -50 or -30)
        b:Show()
    end
    for i = shown + 1, #f.icons do f.icons[i]:Hide() end
    local iconsW = shown > 0 and (shown * (size + gap) + 40) or 0
    local se = Sc.session
    local sline = ""
    if se then
        local gold = (GetMoney and GetMoney() or 0) - (se.money or 0)
        local bits = {}
        if gold > 0 and GetCoinTextureString then bits[#bits + 1] = GetCoinTextureString(gold) end
        if (se.xp or 0) > 0 then
            local mins = math.max(1, (GetTime() - (se.at or GetTime())) / 60)
            bits[#bits + 1] = "|cffb48cff" .. (BreakUpLargeNumbers and BreakUpLargeNumbers(se.xp) or se.xp) .. " XP|r"
            if mins >= 5 then
                bits[#bits + 1] = "|cff9aa0b4" .. (BreakUpLargeNumbers and BreakUpLargeNumbers(math.floor(se.xp * 60 / mins)) or math.floor(se.xp * 60 / mins)) .. " XP/h|r"
            end
        end
        if (se.items or 0) > 0 then bits[#bits + 1] = "|cff8fe08f" .. se.items .. " objets|r" end
        if #bits > 0 then sline = "Session :  " .. table.concat(bits, "   ") end
    end
    f.session:SetText(sline)
    local extra = sline ~= "" and 18 or 0
    f:SetWidth(math.max(300, f.line:GetStringWidth() + 60, f.title:GetStringWidth() + 60, iconsW, f.session:GetStringWidth() + 40))
    f:SetHeight((shown > 0 and (parts[1] and 90 or 70) or 58) + extra)
end

function Sc.ShowRecap()
    Sc.BuildRecap()
    local f = Sc.recap
    Sc.FillRecap()
    f:SetAlpha(1)
    f:Show()
    f.anim:Stop()
    f.anim:Play()
end

-- Un objet ramassé pendant que le bilan est à l'écran : il compte.
local LOOT_PREFIX
function Sc.Loot(msg)
    if type(msg) ~= "string" or Secret(msg) then return end
    if not LOOT_PREFIX then
        local pattern = LOOT_ITEM_SELF or "Vous recevez le butin : %s."
        LOOT_PREFIX = pattern:match("^(.-)%%s") or "Vous recevez le butin"
    end
    if msg:sub(1, #LOOT_PREFIX) == LOOT_PREFIX then
        -- 3.52 : chaque objet compte pour la session. Ramassé après la fin du bilan (corps fouillé plus tard) :
        -- un nouveau bilan « Butin » s'ouvre avec ses icônes.
        if Sc.session then Sc.session.items = (Sc.session.items or 0) + 1 end
        local st
        if Sc.stats and not Sc.stats.length then
            st = Sc.stats
        else
            st = Sc.recapStats
            if not st or not st.shownUntil or GetTime() > st.shownUntil then
                if not Sc.Config().recap then return end
                st = {at = GetTime(), length = 0, xp = Num(UnitXP, "player"), max = Num(UnitXPMax, "player"),
                    level = Num(UnitLevel, "player"), money = GetMoney and GetMoney() or 0, items = 0, butin = true,
                    shownUntil = GetTime() + 5}
                Sc.recapStats = st
                C_Timer.After(0, function() pcall(Sc.ShowRecap) end)
            end
        end
        st.items = (st.items or 0) + 1
        pcall(function()
            local link = msg:match("|c.-|H(item:[^|]+)|h.-|h|r") or msg:match("|H(item:[^|]+)|h")
            local id = link and tonumber(link:match("item:(%d+)"))
            if not id then return end
            local count = tonumber(msg:match("x(%d+)%.?%s*$")) or 1
            st.loot = st.loot or {}
            for _, e in ipairs(st.loot) do
                if e.id == id then
                    e.count = e.count + count
                    return
                end
            end
            local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id))
            local quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
            if not quality and GetItemInfo then quality = select(3, GetItemInfo(id)) end
            st.loot[#st.loot + 1] = {id = id, icon = icon, quality = quality, count = count}
        end)
        if st.shownUntil then st.shownUntil = math.max(st.shownUntil, GetTime() + 3) end
    end
end

-- ===== 3.6 : le compagnon du chasseur ==========================================================
-- 3. Munitions : le nombre de flèches / balles sur le bouton Tir automatique (orange sous 200, rouge sous 50).
-- 4. Session : XP par heure et temps avant le prochain niveau, au centre du menu rond (et /stsession).
local function SpellNameOf(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end
local function IsHunter() return select(2, UnitClass("player")) == "HUNTER" end
-- Tous les boutons de l'arc et de la barre Divers (et de leurs groupes).
local function EachButton(f)
    local S = addon.spells
    if S and S.pool then
        for i = 1, S.used or 0 do if S.pool[i] then f(S.pool[i]) end end
        for _, pop in ipairs(S.flyPool or {}) do for _, b in ipairs(pop.buttons or {}) do f(b) end end
    end
    local Q = addon.barre
    if Q then
        for _, b in ipairs(Q.buttons or {}) do f(b) end
        for _, pop in pairs(Q.pops or {}) do
            if type(pop) == "table" then for _, b in ipairs(pop.buttons or {}) do f(b) end end
        end
    end
end
-- Un halo qui respire autour d'un bouton (couleur au choix).
local function Pulse(b, key, on, r, g, bl)
    local t = b[key]
    if not on then
        if t then t.anim:Stop() t:Hide() end
        return t
    end
    if not t then
        t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:SetPoint("CENTER")
        local grp = t:CreateAnimationGroup()
        grp:SetLooping("BOUNCE")
        local a = grp:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(.3) a:SetToAlpha(1) elseif a.SetChange then a:SetChange(.7) end
        a:SetDuration(.45)
        t.anim = grp
        b[key] = t
    end
    t:SetVertexColor(r, g, bl)
    local w = (b:GetWidth() or 50) * 1.9
    t:SetSize(w, w)
    t:Show()
    if not t.anim:IsPlaying() then t.anim:Play() end
    return t
end
-- 3. Munitions sur le bouton Tir automatique.
function Sc.Ammo()
    local cfg = Sc.Config()
    local shot = SpellNameOf(75)
    local count
    if cfg.ammo and IsHunter() and GetInventoryItemCount then
        local slot = 0
        if GetInventorySlotInfo then
            local okSlot, s = pcall(GetInventorySlotInfo, "AmmoSlot")
            if okSlot and type(s) == "number" then slot = s end
        end
        local ok, n = pcall(GetInventoryItemCount, "player", slot)
        if ok and type(n) == "number" and not Secret(n) and n > 0 then count = n end
    end
    local found = false
    EachButton(function(b)
        local mine = shot and b.spell == shot and count
        if mine then found = true end
        if mine then
            if not b.stAmmo then
                b.stAmmo = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
                b.stAmmo:SetPoint("BOTTOM", b, "BOTTOM", 0, 3)
                if STANDARD_TEXT_FONT then pcall(b.stAmmo.SetFont, b.stAmmo, STANDARD_TEXT_FONT, 13, "THICKOUTLINE") end
            end
            b.stAmmo:SetText(count)
            if count < 50 then b.stAmmo:SetTextColor(1, .3, .25)
            elseif count < 200 then b.stAmmo:SetTextColor(1, .65, .2)
            else b.stAmmo:SetTextColor(.95, .95, .9) end
            b.stAmmo:Show()
        elseif b.stAmmo then
            b.stAmmo:Hide()
        end
    end)
    -- Tir automatique n'est ni sur l'arc ni sur la barre : une petite pastille « flèches » à gauche de Divers.
    local badge = Sc.ammoBadge
    if count and not found then
        if not badge then
            badge = CreateFrame("Frame", nil, UIParent)
            badge:SetFrameStrata("LOW")
            badge:SetSize(96, 30)
            badge:EnableMouse(false)
            local back = badge:CreateTexture(nil, "BACKGROUND")
            back:SetTexture("Interface\\Buttons\\WHITE8X8")
            back:SetAllPoints()
            back:SetVertexColor(.035, .04, .07, .85)
            badge.icon = badge:CreateTexture(nil, "ARTWORK")
            badge.icon:SetSize(24, 24)
            badge.icon:SetPoint("LEFT", 4, 0)
            badge.icon:SetTexCoord(.08, .92, .08, .92)
            badge.text = badge:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            badge.text:SetPoint("LEFT", badge.icon, "RIGHT", 6, 0)
            if STANDARD_TEXT_FONT then pcall(badge.text.SetFont, badge.text, STANDARD_TEXT_FONT, 15, "OUTLINE") end
            Sc.ammoBadge = badge
        end
        local slot = 0
        if GetInventorySlotInfo then
            local okSlot, s = pcall(GetInventorySlotInfo, "AmmoSlot")
            if okSlot and type(s) == "number" then slot = s end
        end
        local tex = GetInventoryItemTexture and GetInventoryItemTexture("player", slot)
        badge.icon:SetTexture(tex or "Interface\\Icons\\INV_Ammo_Arrow_02")
        badge.text:SetText(count)
        if count < 50 then badge.text:SetTextColor(1, .3, .25)
        elseif count < 200 then badge.text:SetTextColor(1, .65, .2)
        else badge.text:SetTextColor(.95, .95, .9) end
        badge:SetWidth(40 + (badge.text:GetStringWidth() or 30))
        badge:ClearAllPoints()
        local Q = addon.barre
        if Q and Q.handle and Q.handle:IsVisible() then
            badge:SetPoint("RIGHT", Q.handle, "LEFT", -10, 0)
        else
            badge:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -260, UIParent:GetHeight() * .55)
        end
        badge:Show()
    elseif badge then
        badge:Hide()
    end
end

-- 4. Session : XP gagnée depuis la connexion, XP par heure, temps avant le niveau suivant.
function Sc.SessionStart()
    Sc.session = {at = GetTime(), gained = 0, xp = Num(UnitXP, "player"), max = Num(UnitXPMax, "player")}
end
function Sc.SessionXP()
    local s = Sc.session
    if not s then return end
    local xp, max = Num(UnitXP, "player"), Num(UnitXPMax, "player")
    if not xp or not s.xp then s.xp, s.max = xp, max return end
    if xp >= s.xp then s.gained = s.gained + (xp - s.xp) else s.gained = s.gained + ((s.max or 0) - s.xp) + xp end
    s.xp, s.max = xp, max
end
local function Duration(sec)
    sec = math.floor(sec + .5)
    if sec >= 3600 then return string.format("%d h %02d", math.floor(sec / 3600), math.floor(sec % 3600 / 60)) end
    return string.format("%d min", math.max(1, math.floor(sec / 60)))
end
function Sc.SessionText()
    local s = Sc.session
    if not s then return end
    local hours = (GetTime() - s.at) / 3600
    if hours < 1 / 60 or s.gained <= 0 then return "Session : pas encore d'XP" end
    local rate = s.gained / hours
    local xp, max = Num(UnitXP, "player"), Num(UnitXPMax, "player")
    local big = BreakUpLargeNumbers or tostring
    local line = big(math.floor(rate + .5)) .. " XP/h"
    if xp and max and rate > 0 then line = line .. "  ·  niveau dans " .. Duration((max - xp) / rate * 3600) end
    return line
end
-- Au centre du menu rond, sous « Menu ».
function Sc.SessionOnMenu()
    local M = addon.radial
    local ring = M and M.ring
    if not ring then return end
    if not Sc.sessionText then
        local pill = CreateFrame("Frame", nil, ring)
        pill:SetHeight(30)
        pill:SetPoint("TOP", ring, "BOTTOM", 0, -10)
        local back = pill:CreateTexture(nil, "BACKGROUND")
        back:SetTexture("Interface\\Buttons\\WHITE8X8")
        back:SetAllPoints()
        back:SetVertexColor(.035, .04, .07, .92)
        local edge = pill:CreateTexture(nil, "BORDER")
        edge:SetTexture("Interface\\Buttons\\WHITE8X8")
        edge:SetPoint("TOPLEFT", 0, 0)
        edge:SetPoint("TOPRIGHT", 0, 0)
        edge:SetHeight(1.5)
        edge:SetVertexColor(.93, .8, .55, .7)
        Sc.sessionText = pill:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        Sc.sessionText:SetPoint("CENTER")
        Sc.sessionText:SetTextColor(.85, .8, 1)
        Sc.sessionPill = pill
        ring:HookScript("OnShow", function() pcall(Sc.SessionOnMenu) end)
    end
    local text = Sc.Config().session and Sc.SessionText() or nil
    Sc.sessionText:SetText(text or "")
    Sc.sessionPill:SetWidth((Sc.sessionText:GetStringWidth() or 100) + 32)
    Sc.sessionPill:SetShown(text ~= nil and text ~= "")
end
SLASH_STREAMINGTOUCHSESSION1 = "/stsession"
SlashCmdList.STREAMINGTOUCHSESSION = function()
    local s = Sc.session
    Say((Sc.SessionText() or "?") .. (s and ("  (" .. (BreakUpLargeNumbers or tostring)(s.gained) .. " XP en " .. Duration(GetTime() - s.at) .. ")") or ""))
end

function Sc.Companion() end

-- ===== 3.8 : disposition « guide en haut, personnages en bas » ===================================
-- Le guide RestedXP devient une bande large en haut de l'écran (entre le chat et le bouton Menu),
-- les cadres du joueur, du familier et de la cible descendent en bas, au milieu.
-- Les cadres ne sont placés qu'une fois (tu peux encore les déplacer) ; le guide, à chaque chargement.
-- 3.9 : les étapes en cours côte à côte, en une rangée en haut de l'écran (au lieu d'une colonne).
-- Astuce : la fenêtre RestedXP reçoit la largeur d'UNE colonne ; RestedXP calcule donc chaque case à la
-- bonne hauteur, puis on pose les cases l'une à côté de l'autre. La liste du guide (en dessous) est
-- rangée ; le titre du guide reste sous la rangée (il ouvre le choix du guide).
function Sc.GuideTop()
    if Sc.rowBusy or not Sc.Config().guideTop then return end
    local rxp = _G.RXPFrame
    local csf = rxp and rxp.CurrentStepFrame
    if not (csf and csf.framePool) then return end
    Sc.rowBusy = true
    pcall(function()
        local list = {}
        for i = 1, #csf.framePool do
            local f = csf.framePool[i]
            if f and f:IsShown() and (f:GetAlpha() or 0) > 0 and (f:GetHeight() or 0) > 4 then list[#list + 1] = f end
        end
        local n = math.max(1, #list)
        local W = UIParent:GetWidth()
        local s = rxp:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local k = Sc.GUIDE_K
        if math.abs((csf:GetScale() or 1) - k) > .001 then csf:SetScale(k) end
        local gap = 6
        local col = math.floor(math.max(175, math.min(255, (W * .42) / n - gap)) / (s * k))
        Sc.rowList = list
        -- Largeur d'une colonne : RestedXP recalculera ses cases à cette largeur (une seule fois par nombre de cases).
        if Sc.rowCol ~= col and not InCombatLockdown() then
            Sc.rowCol = col
            rxp:SetWidth(col * k)
            if csf.UpdateText then C_Timer.After(0, function() pcall(csf.UpdateText) end) end
        end
        -- La rangée.
        local high = 0
        for i, f in ipairs(list) do
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", csf, "TOPLEFT", (i - 1) * (col + gap), 0)
            f:SetWidth(col)
            high = math.max(high, f:GetHeight() or 0)
        end
        csf:SetHeight(math.max(10, high))
        -- La liste du guide et son pied : rangés (le titre reste, pour changer de guide).
        for _, part in ipairs({rxp.BottomFrame, rxp.Footer}) do
            if part then
                if part:GetAlpha() ~= 0 then part:SetAlpha(0) end
                if not part.stHooked then
                    part.stHooked = true
                    part:HookScript("OnShow", function(self)
                        if Sc.Config().guideTop then self:SetAlpha(0) end
                    end)
                end
                if part.EnableMouse and not InCombatLockdown() then pcall(part.EnableMouse, part, false) end
            end
        end
        if not InCombatLockdown() then
            if math.abs((rxp:GetHeight() or 0) - 30) > 1 then rxp:SetHeight(30) end
            -- Place : la rangée centrée en haut (entre le chat et le bouton Menu), collée au bord.
            local rowW = (n * (col + gap) - gap) * s * k
            local left = math.floor(W * .51 - rowW / 2 + .5)
            local top = math.floor(8 + high * s * k + 32 + .5)
            if Sc.rowLeft ~= left or Sc.rowTop ~= top then
                Sc.rowLeft, Sc.rowTop = left, top
                rxp:ClearAllPoints()
                rxp:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left / s, -top / s)
            end
        end
        Sc.GuideSkin(Sc.guideHot, true)
    end)
    Sc.rowBusy = nil
end
-- Transparent et sans cadre au repos ; le doigt (ou la souris) dessus : fond sombre, liseré doré, tout net.
Sc.GUIDE_K = .82
local function Shadow(frame)
    if not frame or not frame.GetRegions then return end
    for _, r in ipairs({frame:GetRegions()}) do
        if r.GetObjectType and r:GetObjectType() == "FontString" and r.SetShadowOffset then
            r:SetShadowColor(0, 0, 0, 1)
            r:SetShadowOffset(1, -1)
        end
    end
end
function Sc.GuideSkin(hot, force)
    local rxp = _G.RXPFrame
    local csf = rxp and rxp.CurrentStepFrame
    if not (csf and csf.framePool) then return end
    if hot == Sc.guideHot and not force then return end
    Sc.guideHot = hot
    for _, f in ipairs(csf.framePool) do
        for _, box in ipairs({f, f.number}) do
            if box and box.SetBackdropColor then
                if hot then
                    pcall(box.SetBackdropColor, box, .04, .045, .07, .86)
                    pcall(box.SetBackdropBorderColor, box, 1, .82, .45, .95)
                else
                    pcall(box.SetBackdropColor, box, 0, 0, 0, 0)
                    pcall(box.SetBackdropBorderColor, box, 0, 0, 0, 0)
                end
            end
        end
        if f.number then Shadow(f.number) end
        for _, el in ipairs(f.elements or {}) do Shadow(el) end
    end
    csf:SetAlpha(hot and 1 or .8)
    if rxp.GuideName then rxp.GuideName:SetAlpha(hot and 1 or 0) end
end
function Sc.GuideHover()
    if Sc.hoverFrame then return end
    Sc.hoverFrame = CreateFrame("Frame")
    local wait = 0
    local function Over(f)
        if not (f and f.IsVisible and f:IsVisible() and f.IsMouseOver) then return false end
        local ok, over = pcall(f.IsMouseOver, f)
        return ok and over == true
    end
    local function Tick()
        if not Sc.Config().guideTop then return end
        local rxp = _G.RXPFrame
        if not (rxp and rxp:IsVisible()) then return end
        local hot = false
        for _, f in ipairs(Sc.rowList or {}) do
            if Over(f) then hot = true break end
        end
        if not hot and Sc.guideHot and Over(rxp.GuideName) then hot = true end
        Sc.GuideSkin(hot)
    end
    Sc.hoverFrame:SetScript("OnUpdate", function(_, e)
        wait = wait + e
        if wait < .12 then return end
        wait = 0
        pcall(Tick)
    end)
end
function Sc.HookGuide()
    if Sc.guideHooked then return end
    local rxp = _G.RXPFrame
    local csf = rxp and rxp.CurrentStepFrame
    if not (csf and csf.UpdateText) then return end
    Sc.guideHooked = true
    Sc.GuideHover()
    -- Tout de suite après RestedXP (même image) : on ne voit jamais la colonne d'origine.
    hooksecurefunc(csf, "UpdateText", function() pcall(Sc.GuideTop) end)
end
-- Retour à la fenêtre normale de RestedXP (réglage coupé).
function Sc.GuideNormal()
    local rxp = _G.RXPFrame
    if not rxp or InCombatLockdown() then return end
    for _, part in ipairs({rxp.BottomFrame, rxp.Footer}) do
        if part then part:SetAlpha(1) pcall(part.EnableMouse, part, true) end
    end
    Sc.rowCol, Sc.rowLeft, Sc.rowTop = nil, nil, nil
    local csf = rxp.CurrentStepFrame
    if csf then
        csf:SetScale(1)
        csf:SetAlpha(1)
        -- RestedXP repeint ses cadres d'origine à la prochaine mise à jour.
        for _, f in ipairs(csf.framePool or {}) do f.theme = nil end
    end
    if rxp.GuideName then rxp.GuideName:SetAlpha(1) end
    Sc.guideHot = nil
    rxp:SetSize(235, 125)
    if rxp.CurrentStepFrame and rxp.CurrentStepFrame.UpdateText then pcall(rxp.CurrentStepFrame.UpdateText) end
    Say("guide RestedXP remis en fenêtre : place-le où tu veux.")
end
function Sc.FramesBottom()
    local db = StreamingTouchDB
    if not db or (db.scene and db.scene.framesBottomV1) then return end
    local C = addon.cadres
    if not (C and C.Config) or InCombatLockdown() then return end
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local spots = {player = {.42, .15}, pet = {.30, .15}, target = {.60, .15}, targettarget = {.60, .26}}
    local cfg = C.Config()
    for key, p in pairs(spots) do
        cfg.units[key] = cfg.units[key] or {}
        cfg.units[key].pos = {x = W * p[1], y = H * p[2]}
        if C.Place then pcall(C.Place, key) end
    end
    Sc.Config().framesBottomV1 = true
end

-- ===== Sacs : jamais sous l'arc de sorts ======================================================
-- Après que le jeu a placé les sacs, s'ils mordent sur l'arc (ou la barre « Divers »), on les décale
-- vers la gauche, juste ce qu'il faut. Hors combat seulement (fenêtres du jeu).
local function ScreenLeft(f)
    local l = f and f.GetLeft and f:GetLeft()
    if not l then return end
    return l * f:GetEffectiveScale()
end
function Sc.ArcLeft()
    local left
    local function take(b)
        if b and b.IsVisible and b:IsVisible() and (b:GetAlpha() or 0) > .05 then
            local l = ScreenLeft(b)
            if l then left = left and math.min(left, l) or l end
        end
    end
    local S = addon.spells
    if S and S.pool then
        for i = 1, S.used or 0 do take(S.pool[i]) end
        for _, a in ipairs(S.arrows or {}) do take(a) end
    end
    local Q = addon.barre
    if Q then
        take(Q.handle)
        for _, b in ipairs(Q.buttons or {}) do take(b) end
    end
    return left
end
local function BagFrames()
    local list = {}
    local combined = _G.ContainerFrameCombinedBags
    if combined and combined:IsShown() then list[#list + 1] = combined end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f:IsShown() then list[#list + 1] = f end
    end
    return list
end
function Sc.PlaceBags()
    -- 3.17 : plus de placement automatique, les sacs restent là où le jeu (ou toi) les met.
    do return end
    if not Sc.Config().bags or InCombatLockdown() then return end
    local frames = BagFrames()
    if #frames == 0 then return end
    local arc = Sc.ArcLeft()
    if not arc then return end
    local right
    for _, f in ipairs(frames) do
        local r = f:GetRight()
        if r then
            r = r * f:GetEffectiveScale()
            right = right and math.max(right, r) or r
        end
    end
    local gap = 14 * UIParent:GetEffectiveScale()
    if not right or right <= arc - gap then return end
    local shift = right - (arc - gap)
    for _, f in ipairs(frames) do
        local s = f:GetEffectiveScale()
        local l, b = f:GetLeft(), f:GetBottom()
        if l and b then
            local newLeft = math.max(8, l * s - shift) / s
            pcall(function()
                f:ClearAllPoints()
                f:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", newLeft * s / UIParent:GetEffectiveScale(), b * s / UIParent:GetEffectiveScale())
            end)
        end
    end
end
function Sc.HookBags()
    if Sc.bagsHooked then return end
    Sc.bagsHooked = true
    if type(UpdateContainerFrameAnchors) == "function" then
        hooksecurefunc("UpdateContainerFrameAnchors", function() pcall(Sc.PlaceBags) end)
    end
    local function later() C_Timer.After(0, function() pcall(Sc.PlaceBags) end) end
    local combined = _G.ContainerFrameCombinedBags
    if combined then combined:HookScript("OnShow", later) end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f then f:HookScript("OnShow", later) end
    end
end

-- ===== Fenêtres du jeu au-dessus de l'arc =====================================================
-- L'arc de sorts et la barre « Divers » passent dans la couche basse de l'interface : sacs, carte,
-- talents, grimoire, marchand… s'ouvrent par-dessus et prennent le doigt. Le menu rond reste devant.
-- Hors combat seulement (boutons sécurisés) : en combat, on attend la fin.
function Sc.Layers()
    if InCombatLockdown() then Sc.layersPending = true return end
    Sc.layersPending = nil
    local low = Sc.Config().under
    local S = addon.spells
    if S and S.main then
        S.main:SetFrameStrata(low and "LOW" or "HIGH")
        if S.ring then S.ring:SetFrameStrata(low and "LOW" or "DIALOG") end
        for _, pop in ipairs(S.flyPool or {}) do pcall(pop.SetFrameStrata, pop, low and "LOW" or "DIALOG") end
    end
    local Q = addon.barre
    if Q and Q.frame then
        Q.frame:SetFrameStrata(low and "LOW" or "HIGH")
        for _, f in ipairs({Q.handle, Q.bar}) do
            if f and f.SetFrameStrata then pcall(f.SetFrameStrata, f, low and "LOW" or "HIGH") end
        end
        for _, pop in pairs(Q.pops or {}) do
            if type(pop) == "table" and pop.SetFrameStrata then pcall(pop.SetFrameStrata, pop, low and "LOW" or "HIGH") end
        end
    end
end

-- ===== Sorts en alerte (procs) : un halo doré qui respire sur l'arc ===========================
local BORDER = "Interface\\Buttons\\UI-ActionButton-Border"
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end
local function Halo(b, on)
    if not on then
        if b.stProc then
            b.stProc.anim:Stop()
            b.stProc:Hide()
        end
        return
    end
    if not b.stProc then
        local t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture(BORDER)
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:SetVertexColor(1, .86, .5)
        t:SetPoint("CENTER")
        local g = t:CreateAnimationGroup()
        g:SetLooping("BOUNCE")
        local a = g:CreateAnimation("Alpha")
        if a.SetFromAlpha then
            a:SetFromAlpha(.35)
            a:SetToAlpha(1)
        elseif a.SetChange then
            a:SetChange(.65)
        end
        a:SetDuration(.6)
        if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
        t.anim = g
        b.stProc = t
    end
    local w = (b:GetWidth() or 50) * 1.85
    b.stProc:SetSize(w, w)
    b.stProc:Show()
    if not b.stProc.anim:IsPlaying() then b.stProc.anim:Play() end
end
local function Matches(b, id, name)
    if not b or not b:IsShown() then return false end
    if b.spellID and b.spellID == id then return true end
    return name ~= nil and b.spell == name
end
function Sc.Glows()
    local on = Sc.Config().procs
    local names = {}
    for id in pairs(Sc.procs) do names[id] = SpellName(id) end
    local function each(b)
        if not b then return end
        local lit = false
        if on then
            for id, name in pairs(names) do
                if Matches(b, id, name) then lit = true break end
            end
        end
        Halo(b, lit)
    end
    local S = addon.spells
    if S and S.pool then
        for i = 1, #S.pool do each(S.pool[i]) end
        for _, pop in ipairs(S.flyPool or {}) do
            for _, btn in ipairs(pop.buttons or {}) do each(btn) end
        end
    end
    local Q = addon.barre
    if Q then for _, b in ipairs(Q.buttons or {}) do each(b) end end
end

-- ===== Événements ============================================================================
Sc.ticker = CreateFrame("Frame")
Sc.ticker:Hide()
Sc.ticker:SetScript("OnUpdate", function(_, elapsed) Sc.Step(elapsed) end)

Sc.clock = CreateFrame("Frame")
Sc.clock:SetScript("OnUpdate", function(self, elapsed)
    self.wait = (self.wait or 0) - (elapsed or 0)
    if self.wait > 0 then return end
    self.wait = .25
    if Sc.preview then
        if GetTime() < Sc.preview then return end
        Sc.preview = nil
        Sc.fight = true
    end
    pcall(Sc.Check)
    pcall(Sc.Guard)
    pcall(Sc.Companion)
end)

Sc.events = CreateFrame("Frame")
for _, ev in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
    "PLAYER_TARGET_CHANGED", "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "BAG_OPEN",
    "CHAT_MSG_LOOT", "PLAYER_XP_UPDATE", "UNIT_INVENTORY_CHANGED", "BAG_UPDATE_DELAYED"}) do
    pcall(Sc.events.RegisterEvent, Sc.events, ev)
end
Sc.events:SetScript("OnEvent", function(_, event, arg)
    if event == "PLAYER_LOGIN" then
        Sc.Config()
        Sc.BuildVignette()
        pcall(Sc.HookBags)
        -- L'arc se refait : les halos suivent les nouveaux boutons.
        if addon.spells and addon.spells.Layout then
            hooksecurefunc(addon.spells, "Layout", function()
                pcall(Sc.Glows)
                pcall(Sc.Layers)
                -- 3.7 : la barre Divers qui suit l'arc se recale à chaque changement de l'arc.
                local Q = addon.barre
                if Q and Q.Follows and Q.Follows() and not InCombatLockdown() and not Sc.followBusy then
                    Sc.followBusy = true
                    pcall(Q.Layout)
                    Sc.followBusy = nil
                end
            end)
        end
        if addon.barre and addon.barre.Layout then
            hooksecurefunc(addon.barre, "Layout", function() pcall(Sc.Layers) end)
        end
        C_Timer.After(.5, function() pcall(Sc.Layers) end)
        pcall(Sc.SessionStart)
        C_Timer.After(2.5, function()
            if Sc.guideReset and not InCombatLockdown() then
                Sc.guideReset = nil
                pcall(Sc.GuideNormal)
            end
            pcall(Sc.HookGuide)
            pcall(Sc.GuideTop)
        end)
        C_Timer.After(6, function() pcall(Sc.HookGuide) pcall(Sc.GuideTop) end)
        C_Timer.After(2, function() pcall(Sc.Ammo) pcall(Sc.SessionOnMenu) end)
        if addon.spells and addon.spells.Layout then
            hooksecurefunc(addon.spells, "Layout", function() pcall(Sc.Ammo) end)
        end
        if addon.barre and addon.barre.Layout then
            hooksecurefunc(addon.barre, "Layout", function() pcall(Sc.Ammo) end)
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if Sc.layersPending then pcall(Sc.Layers) end
        pcall(Sc.FightEnd)
    elseif event == "CHAT_MSG_LOOT" then
        pcall(Sc.Loot, arg)
    elseif event == "PLAYER_XP_UPDATE" then
        pcall(Sc.SessionXP)
    elseif event == "UNIT_INVENTORY_CHANGED" or event == "BAG_UPDATE_DELAYED" then
        pcall(Sc.Ammo)
    elseif event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(3, function() pcall(Sc.GuideTop) end)
        Sc.fight = nil
        C_Timer.After(1, function() pcall(Sc.Apply, Sc.Fighting()) end)
    elseif event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_TARGET_CHANGED" then
        if event == "PLAYER_REGEN_DISABLED" then pcall(Sc.FightStart) end
        pcall(Sc.Check)
    elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" then
        if arg then Sc.procs[arg] = true end
        pcall(Sc.Glows)
    elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
        if arg then Sc.procs[arg] = nil end
        pcall(Sc.Glows)
    elseif event == "BAG_OPEN" then
        C_Timer.After(0, function() pcall(Sc.PlaceBags) end)
    end
end)

-- ===== Onglet « Ambiance » de /stouch ==========================================================
local function Refresh()
    if addon.settings and addon.settings.Refresh then addon.settings.Refresh() end
end
function Sc.Toggle(key)
    local cfg = Sc.Config()
    cfg[key] = not cfg[key]
    if key == "bags" and cfg.bags then pcall(Sc.PlaceBags) end
    if key == "procs" then pcall(Sc.Glows) end
    if key == "under" then pcall(Sc.Layers) end
    if key == "guideTop" then
        if Sc.Config().guideTop then pcall(Sc.HookGuide) pcall(Sc.GuideTop) else pcall(Sc.GuideNormal) end
    end
    pcall(Sc.Apply, Sc.Fighting())
    Refresh()
end

addon.extraTabs = addon.extraTabs or {}
table.insert(addon.extraTabs, {
    name = "Ambiance", icon = "Interface\\Icons\\Spell_Holy_MindVision",
    build = function(page, G) Sc.BuildSettings(page, G) end,
    refresh = function(page) Sc.RefreshSettings(page) end,
})

function Sc.BuildSettings(page, G)
    local Pill, Font, Section, Stepper = G.Pill, G.Font, G.Section, G.Stepper
    local s = page
    s.toggles = {}
    local function Toggle(key, label, x, y, w, icon)
        local b = Pill(s, w or 150, 30, label, function() Sc.Toggle(key) end, icon)
        b:SetPoint("TOPLEFT", x, y)
        s.toggles[key] = b
        return b
    end

    Section(s, "Mode combat / mode calme", 0, 0, 668)
    s.on = Pill(s, 120, 30, "Activé", function() Sc.Config().on = true pcall(Sc.Apply, Sc.Fighting()) Refresh() end)
    s.on:SetPoint("TOPLEFT", 0, -22)
    s.off = Pill(s, 120, 30, "Coupé", function() Sc.Config().on = false pcall(Sc.Apply, false) Refresh() end)
    s.off:SetPoint("LEFT", s.on, "RIGHT", 6, 0)
    s.delayLabel = Font(s, "GameFontNormalSmall", "Retour au calme après")
    s.delayLabel:SetPoint("TOPLEFT", 270, -31)
    s.delay = Stepper(s, 410, -22, function()
        local c = Sc.Config() c.delay = math.max(1, (c.delay or 3) - 1) Refresh()
    end, function()
        local c = Sc.Config() c.delay = math.min(15, (c.delay or 3) + 1) Refresh()
    end)
    s.try = Pill(s, 100, 30, "Essayer", function() Sc.Preview() end, "Interface\\Icons\\Ability_Hunter_SniperShot")
    s.try:SetPoint("TOPLEFT", 568, -22)
    s.help = Font(s, "GameFontHighlightSmall", "Démarre dès qu'un ennemi est ciblé. L'arc, Tir et les cadres restent toujours là.")
    s.help:SetPoint("TOPLEFT", 0, -62)
    s.help:SetWidth(660)
    s.help:SetJustifyH("LEFT")

    Section(s, "En combat, effacer", 0, -92, 668)
    Toggle("chat", "Le chat", 0, -114, 120, "Interface\\Icons\\INV_Letter_15")
    Toggle("guide", "Guide RestedXP", 126, -114, 160, "Interface\\Icons\\INV_Misc_Book_09")
    Toggle("keepStep", "Garder l'étape", 292, -114, 180, "Interface\\Icons\\INV_Misc_Note_02")
    Toggle("quests", "Suivi des quêtes", 478, -114, 190, "Interface\\Icons\\INV_Misc_Note_01")

    Section(s, "Effets", 0, -160, 668)
    Toggle("wave", "Onde", 0, -182, 120, "Interface\\Icons\\Spell_Fire_SealOfFire")
    Toggle("recap", "Bilan", 126, -182, 100, "Interface\\Icons\\INV_Misc_Coin_01")
    Toggle("procs", "Alertes", 232, -182, 110, "Interface\\Icons\\Spell_Holy_SurgeOfLight")
    Toggle("meterPeace", "Dégâts en combat", 348, -182, 168, "Interface\\Icons\\Ability_Warrior_BattleShout")
    Toggle("minimap", "Carte pâle", 522, -182, 146, "Interface\\Icons\\INV_Misc_Map_01")

    Section(s, "Écran", 0, -228, 668)
    Toggle("under", "Fenêtres du jeu devant l'arc", 0, -250, 250, "Interface\\Icons\\INV_Misc_Book_09")
    Toggle("bags", "Sacs décalés", 256, -250, 150, "Interface\\Icons\\INV_Misc_Bag_08")
    s.ringCenter = Pill(s, 250, 30, "Menu rond au centre", function()
        local db = DB()
        db.ringAtKey = not db.ringAtKey or nil
        Refresh()
    end, "Interface\\Icons\\INV_Misc_Gem_Variety_01")
    s.ringCenter:SetPoint("TOPLEFT", 412, -250)

    s.sac = Pill(s, 250, 30, "Sac tactile", function()
        local db = DB()
        db.sacOff = not db.sacOff or nil
        if db.sacOff and addon.sac and addon.sac.frame and not InCombatLockdown() then addon.sac.frame:Hide() end
        Refresh()
    end, "Interface\\Icons\\INV_Misc_Bag_10")
    s.sac:SetPoint("TOPLEFT", 0, -286)

    Toggle("ammo", "Munitions sur Tir", 0, -322, 250, "Interface\\Icons\\INV_Ammo_Arrow_02")
    Toggle("session", "XP par heure (menu rond)", 256, -322, 260, "Interface\\Icons\\INV_Misc_PocketWatch_01")
    Toggle("guideTop", "Guide en haut", 522, -322, 146, "Interface\\Icons\\INV_Misc_Book_09")

    Section(s, "Thème de l'interface", 0, -362, 668)
    s.themes = {}
    local x = 0
    for _, key in ipairs({"velours", "classique"}) do
        local t = addon.THEMES[key]
        local b = Pill(s, 140, 30, t.name, function()
            DB().theme = key
            Refresh()
        end)
        b:SetPoint("TOPLEFT", x, -384)
        b.key = key
        s.themes[#s.themes + 1] = b
        x = x + 146
    end
    s.reload = Pill(s, 210, 30, "Recharger pour voir", function() if ReloadUI then ReloadUI() end end, "Interface\\Icons\\Spell_Holy_Resurrection")
    s.reload:SetPoint("TOPLEFT", 300, -384)
    s.themeHelp = Font(s, "GameFontHighlightSmall", "Le thème change les menus, les boutons et cette fenêtre (après « Recharger »).")
    s.themeHelp:SetPoint("TOPLEFT", 0, -420)
    s.themeHelp:SetWidth(660)
    s.themeHelp:SetJustifyH("LEFT")
end

function Sc.RefreshSettings(page)
    if not page or not page.toggles then return end
    local cfg = Sc.Config()
    page.on:Paint(cfg.on)
    page.off:Paint(not cfg.on)
    page.delay:SetText((cfg.delay or 3) .. " s")
    for key, b in pairs(page.toggles) do b:Paint(cfg[key] and true or false) end
    page.ringCenter:Paint(not DB().ringAtKey)
    page.sac:Paint(not DB().sacOff)
    local current = DB().theme or "velours"
    for _, b in ipairs(page.themes) do b:Paint(b.key == current) end
end

-- /stcombat : essai du mode combat.
SLASH_STREAMINGTOUCHCOMBAT1 = "/stcombat"
SlashCmdList.STREAMINGTOUCHCOMBAT = function() Sc.Preview() end


-- ===== 3.17 : toutes les fenêtres du jeu se déplacent au doigt =================================
-- On glisse une fenêtre (par son titre ou une partie vide) : elle suit, et garde sa place à chaque
-- ouverture. /stfenetres reset : toutes reviennent à la place du jeu (après /reload).
Sc.MOVE_NAMES = {"CharacterFrame", "SpellBookFrame", "PlayerTalentFrame", "TalentFrame", "QuestLogFrame",
    "QuestLogDetailFrame", "QuestFrame", "GossipFrame", "MerchantFrame", "FriendsFrame", "GuildFrame",
    "CommunitiesFrame", "MailFrame", "OpenMailFrame", "TradeFrame", "BankFrame", "LootFrame", "TaxiFrame",
    "ClassTrainerFrame", "TradeSkillFrame", "CraftFrame", "AuctionFrame", "AuctionHouseFrame", "PVPFrame",
    "PVPUIFrame", "BattlefieldFrame", "LFGParentFrame", "PVEFrame", "DressUpFrame", "ItemTextFrame",
    "TabardFrame", "GuildRegistrarFrame", "PetitionFrame", "PetStableFrame", "WorldMapFrame", "InspectFrame",
    "KeyBindingFrame", "MacroFrame", "AchievementFrame", "CollectionsJournal", "EncounterJournal",
    "ContainerFrameCombinedBags", "SettingsPanel", "GameMenuFrame", "HelpFrame", "ChannelFrame",
    "WhoFrame", "RaidParentFrame", "ItemSocketingFrame", "ReforgingFrame", "TimeManagerFrame"}
local function MoveDB()
    local db = StreamingTouchDB
    if type(db) ~= "table" then return nil end
    db.movers = db.movers or {}
    return db.movers
end
local function Locked(f)
    if not InCombatLockdown() then return false end
    local ok, p = pcall(f.IsProtected, f)
    return not ok or p
end
function Sc.ApplyPos(f)
    local m = MoveDB()
    local p = m and f and f.stMoveName and m[f.stMoveName]
    if not p or Locked(f) or f.stMoving then return end
    pcall(function()
        f:ClearAllPoints()
        f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end)
end
function Sc.Movable(f, name)
    if not f or f.stMoveName or type(f.SetMovable) ~= "function" or Locked(f) then return end
    local ok = pcall(function()
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        if not f:IsMouseEnabled() then f:EnableMouse(true) end
        f:RegisterForDrag("LeftButton")
    end)
    if not ok then return end
    f.stMoveName = name
    f:HookScript("OnDragStart", function(self)
        if Locked(self) then return end
        self.stMoving = true
        pcall(self.StartMoving, self)
    end)
    f:HookScript("OnDragStop", function(self)
        if not self.stMoving then return end
        self.stMoving = nil
        pcall(self.StopMovingOrSizing, self)
        pcall(self.SetUserPlaced, self, false)
        local m = MoveDB()
        local point, _, rel, x, y = self:GetPoint(1)
        if m and point then m[self.stMoveName] = {point, rel or point, x or 0, y or 0} end
    end)
    f:HookScript("OnShow", function(self)
        Sc.ApplyPos(self)
        C_Timer.After(0, function() Sc.ApplyPos(self) end)
    end)
    if f:IsShown() then Sc.ApplyPos(f) end
end
function Sc.MoveAll()
    for _, name in ipairs(Sc.MOVE_NAMES) do
        local f = _G[name]
        if f then pcall(Sc.Movable, f, name) end
    end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local name = "ContainerFrame" .. i
        if _G[name] then pcall(Sc.Movable, _G[name], name) end
    end
end
function Sc.ReapplyAll()
    for _, name in ipairs(Sc.MOVE_NAMES) do
        local f = _G[name]
        if f and f.stMoveName and f:IsShown() then Sc.ApplyPos(f) end
    end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local f = _G["ContainerFrame" .. i]
        if f and f.stMoveName and f:IsShown() then Sc.ApplyPos(f) end
    end
end
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:RegisterEvent("ADDON_LOADED")
    ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, event)
        C_Timer.After(0, function() pcall(Sc.MoveAll) end)
        if event == "PLAYER_LOGIN" and not Sc.moveHooked then
            Sc.moveHooked = true
            -- Le jeu replace ses fenêtres quand une autre s'ouvre : on remet aussitôt les tiennes.
            for _, fn in ipairs({"UpdateUIPanelPositions", "UpdateContainerFrameAnchors"}) do
                if type(_G[fn]) == "function" then
                    hooksecurefunc(fn, function() pcall(Sc.ReapplyAll) end)
                end
            end
        end
    end)
end
SLASH_STREAMINGTOUCHFENETRES1 = "/stfenetres"
SlashCmdList.STREAMINGTOUCHFENETRES = function(arg)
    if (arg or ""):lower():find("reset") then
        local db = StreamingTouchDB
        if type(db) == "table" then db.movers = {} end
        addon.Say("fenêtres remises à la place du jeu. Fais /reload.")
    else
        addon.Say("glisse une fenêtre du jeu par son titre pour la déplacer. /stfenetres reset pour tout remettre.")
    end
end


-- ===== 3.22 : marche ou course, pour StreamTouch ===============================================
-- Un petit carré tout en haut à gauche de l'écran : vert = tu cours, rouge = tu marches, bleu = immobile
-- ou pas sûr (ralenti, à reculons…). L'appli le lit dans l'image et remet la bonne allure si elle s'est
-- décalée (une touche « marcher / courir » perdue). /stmarche off pour l'enlever.
do
    local mk = CreateFrame("Frame", "StreamingTouchAllure", UIParent)
    mk:SetFrameStrata("TOOLTIP")
    mk:SetFrameLevel(9999)
    mk:SetSize(10, 10)
    mk:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 0, 0)
    mk:EnableMouse(false)
    local tex = mk:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints()
    tex:SetTexture("Interface\\Buttons\\WHITE8X8")
    tex:SetVertexColor(0, 0, 1, 1)
    local wait, last = 0, nil
    local function Near(a, b, tol) return a and b and math.abs(a - b) <= tol end
    mk:SetScript("OnUpdate", function(_, e)
        wait = wait + e
        if wait < .15 then return end
        wait = 0
        -- En combat, le jeu peut rendre la vitesse « secrète » (illisible) : alors, bleu (pas sûr).
        local state = "idle"
        pcall(function()
            local cur, run = GetUnitSpeed("player")
            if issecretvalue and (issecretvalue(cur) or issecretvalue(run)) then return end
            if type(cur) ~= "number" or type(run) ~= "number" or cur <= .1 then return end
            if Near(cur, 2.5, .06) and run > 4 then state = "walk"
            elseif run > 3 and Near(cur, run, run * .04) then state = "run" end
        end)
        if state ~= last then
            last = state
            if state == "walk" then tex:SetVertexColor(1, 0, 0, 1)
            elseif state == "run" then tex:SetVertexColor(0, 1, 0, 1)
            else tex:SetVertexColor(0, 0, 1, 1) end
        end
    end)
    local function Apply()
        local db = StreamingTouchDB
        mk:SetShown(not (type(db) == "table" and db.allureOff))
    end
    mk:RegisterEvent("PLAYER_LOGIN")
    mk:SetScript("OnEvent", Apply)
    SLASH_STREAMINGTOUCHMARCHE1 = "/stmarche"
    SlashCmdList.STREAMINGTOUCHMARCHE = function(arg)
        local db = StreamingTouchDB
        if type(db) ~= "table" then return end
        db.allureOff = (arg or ""):lower():find("off") and true or nil
        Apply()
        addon.Say(db.allureOff and "point marche / course enlevé." or "point marche / course remis.")
    end
end

-- 3.48 : la caméra peut reculer au maximum que le jeu permet (à chaque connexion).
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function()
        if not SetCVar then return end
        if not pcall(SetCVar, "cameraDistanceMaxZoomFactor", "2.6") then pcall(SetCVar, "cameraDistanceMaxZoomFactor", "2") end
    end)
end

-- 3.49 : butin automatique sans fenêtre. Toucher un corps ramasse tout d'un coup (« butin automatique » du jeu) ;
-- la fenêtre de butin de Blizzard reste invisible. Elle ne réapparaît que s'il reste quelque chose (sacs pleins,
-- objet à jet de dés...). Le bilan du combat montre ce qu'on a ramassé. Et le total de la session (or, XP, objets).
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:RegisterEvent("PLAYER_XP_UPDATE")
    f:RegisterEvent("LOOT_OPENED")
    f:RegisterEvent("LOOT_CLOSED")
    local lastXP, lastLevel
    f:SetScript("OnEvent", function(_, event)
        pcall(function()
            if event == "PLAYER_ENTERING_WORLD" then
                if not Sc.session then
                    Sc.session = {at = GetTime(), money = GetMoney and GetMoney() or 0, xp = 0, items = 0}
                end
                lastXP, lastLevel = UnitXP("player"), UnitLevel("player")
                if SetCVar then pcall(SetCVar, "autoLootDefault", "1") end
            elseif event == "PLAYER_XP_UPDATE" then
                local xp, lvl = UnitXP("player"), UnitLevel("player")
                if issecretvalue and (issecretvalue(xp) or issecretvalue(lvl)) then return end
                if lastXP and Sc.session then
                    local gain = (lvl > (lastLevel or lvl)) and ((UnitXPMax("player") or 0) * 0 + xp) or (xp - lastXP)
                    if gain > 0 then Sc.session.xp = Sc.session.xp + gain end
                end
                lastXP, lastLevel = xp, lvl
            elseif event == "LOOT_OPENED" and LootFrame then
                Sc.CacherButin()
            elseif event == "LOOT_CLOSED" and LootFrame then
                Sc.butinCache = nil
                Sc.RemettreButin()
                LootFrame:SetAlpha(1)
            end
        end)
    end)
end

-- 3.50 : la fenêtre de butin se refaisait voir (son animation d'ouverture remet l'opacité). On la tient
-- invisible pendant tout le ramassage, quoi qu'elle fasse ; elle ne revient que s'il reste un objet.
function Sc.CacherButin()
    local lf = LootFrame
    if not lf then return end
    if not lf.stButinHook then
        lf.stButinHook = true
        hooksecurefunc(lf, "SetAlpha", function(self, a)
            if Sc.butinCache and a and a > 0 and not self.stButinMoi then
                self.stButinMoi = true
                self:SetAlpha(0)
                self.stButinMoi = nil
            end
        end)
        lf:HookScript("OnShow", function(self)
            if (GetCVarBool and GetCVarBool("autoLootDefault")) and not IsModifiedClick("AUTOLOOTTOGGLE") then Sc.CacherButin() end
        end)
    end
    Sc.butinCache = true
    lf.stButinMoi = true
    lf:SetAlpha(0)
    lf.stButinMoi = nil
    if not Sc.butinPoints then
        Sc.butinPoints = {}
        for i = 1, lf:GetNumPoints() do Sc.butinPoints[i] = {lf:GetPoint(i)} end
        lf:ClearAllPoints()
        lf:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -4000, 0)
    end
    local jeton = {}
    Sc.butinJeton = jeton
    C_Timer.After(.6, function()
        if Sc.butinJeton ~= jeton then return end
        if lf:IsShown() and GetNumLootItems and GetNumLootItems() > 0 then
            Sc.butinCache = nil
            Sc.RemettreButin()
            lf:SetAlpha(1)
        end
    end)
end
function Sc.RemettreButin()
    local lf, pts = LootFrame, Sc.butinPoints
    Sc.butinPoints = nil
    if not lf or not pts then return end
    lf:ClearAllPoints()
    for _, pt in ipairs(pts) do pcall(lf.SetPoint, lf, unpack(pt)) end
    if #pts == 0 then lf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 16, -116) end
end
