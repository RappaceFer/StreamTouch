-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- Cadres des personnages : ceux du jeu, épurés (plus bas), avec l'icône JcJ et les points de combo à nous.
-- 4.0.0 : l'ancien système de cadres à nous (coupé depuis 3.33, environ 1 450 lignes) est retiré.
-- Les nouveaux cadres, réglables comme ElvUI, arrivent dans une prochaine étape de la 4.0.
local _, addon = ...
local pcall = addon.pcall or pcall
if not addon or not addon.enabled then return end

local C = {}
addon.cadres = C

function C.Config()
    StreamingTouchDB = StreamingTouchDB or {}
    local c = StreamingTouchDB.cadres
    if type(c) ~= "table" then
        c = {}
        StreamingTouchDB.cadres = c
    end
    if type(c.units) ~= "table" then c.units = {} end
    c.on = false
    return c
end

-- L'icône des amis du jeu : sous les boutons du chat (ou à sa place d'origine).
C.social = {}
local function SocialButton() return _G.QuickJoinToastButton or _G.FriendsMicroButton end
local CHAT_BUTTONS = {"ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton", "ChatFrameToggleVoiceMuteButton",
    "ChatFrameMenuButton"}
local function Points(f)
    local list = {}
    for i = 1, (f.GetNumPoints and f:GetNumPoints() or 0) do list[i] = {f:GetPoint(i)} end
    return list
end
local function SetPoints(f, list)
    f:ClearAllPoints()
    for _, pt in ipairs(list) do f:SetPoint(unpack(pt)) end
end
function C.MoveSocial()
    local social = SocialButton()
    if type(social) ~= "table" then return end
    if InCombatLockdown() then addon.AfterCombat("amis", C.MoveSocial) return end
    local down = C.Config().social ~= "haut"
    local S = C.social
    if not S.orig then
        S.orig = Points(social)
        S.deps = {}
        -- Les boutons accrochés sous l'icône des amis prennent sa place en haut.
        for _, name in ipairs(CHAT_BUTTONS) do
            local b = _G[name]
            if type(b) == "table" and b.GetNumPoints then
                for i = 1, b:GetNumPoints() do
                    local _, rel = b:GetPoint(i)
                    if rel == social then S.deps[#S.deps + 1] = {b, Points(b)} break end
                end
            end
        end
        if social.HookScript and hooksecurefunc then
            hooksecurefunc(social, "SetPoint", function()
                if S.busy or C.Config().social == "haut" then return end
                S.busy = true
                pcall(C.MoveSocial)
                S.busy = nil
            end)
        end
    end
    S.busy = true
    if down then
        for _, d in ipairs(S.deps) do pcall(SetPoints, d[1], S.orig) end
        local low
        for i = #CHAT_BUTTONS, 1, -1 do
            local b = _G[CHAT_BUTTONS[i]]
            if type(b) == "table" and b.IsShown and b:IsShown() then low = b break end
        end
        social:ClearAllPoints()
        if low then
            pcall(social.SetPoint, social, "TOP", low, "BOTTOM", 0, -4)
        else
            pcall(SetPoints, social, S.orig)
        end
    else
        pcall(SetPoints, social, S.orig)
        for _, d in ipairs(S.deps) do pcall(SetPoints, d[1], d[2]) end
    end
    S.busy = nil
end


do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        C.Config()
        pcall(C.MoveSocial)
        C_Timer.After(2, function() pcall(C.MoveSocial) end)
    end)
end

-- L'onglet « Carte » de /stouch (la mini-carte).
addon.extraTabs = addon.extraTabs or {}
table.insert(addon.extraTabs, 1, {
    name = "Carte", icon = "Interface\\Icons\\INV_Misc_Map_01",
    build = function(page, G)
        page.sub = "carte"
        if addon.carte and addon.carte.BuildSettings then addon.carte.BuildSettings(page, G) end
    end,
    refresh = function(page)
        if page and page.carte then page.carte:Show() end
        if addon.carte and addon.carte.RefreshSettings then addon.carte.RefreshSettings(page) end
    end,
})

-- 3.33 : cadres du jeu (joueur, cible, familier, groupe) avec la vie, le mana, l'énergie ou la rage en
-- chiffres ET en pourcentage, toujours affichés. Réglage du jeu : Options > Interface > Texte de statut.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        local db = StreamingTouchDB
        if type(db) ~= "table" or db.statusV333 or not SetCVar then return end
        db.statusV333 = true
        pcall(SetCVar, "statusText", "1")
        pcall(SetCVar, "statusTextDisplay", "BOTH")
        pcall(SetCVar, "statusTextPercentage", "1")
    end)
end

-- 3.35 : cadres du jeu épurés. Plus de ronds (portraits et anneaux du cadre) pour le joueur, la cible, le
-- familier, la cible de la cible et le groupe : seulement le nom, le niveau et les barres (chiffres et %),
-- posés sur un fond sombre au liseré fin. La cible élite, rare, rare élite ou boss : liseré et étiquette
-- de couleur (or, argent, violet, rouge).
do
    local WHITE8 = "Interface\\Buttons\\WHITE8X8"
    local ART = {"PlayerFrameTexture", "PlayerPortrait", "PlayerStatusTexture", "PlayerAttackBackground",
        "TargetFrameTextureFrameTexture", "TargetFramePortrait", "TargetFrameFlash",
        "PetFrameTexture", "PetPortrait", "PetFrameFlash",
        "TargetFrameToTTextureFrameTexture", "TargetFrameToTPortrait", "FocusFrameTextureFrameTexture", "FocusFramePortrait"}
    for i = 1, 4 do
        ART[#ART + 1] = "PartyMemberFrame" .. i .. "Texture"
        ART[#ART + 1] = "PartyMemberFrame" .. i .. "Portrait"
        ART[#ART + 1] = "PartyMemberFrame" .. i .. "Flash"
    end
    local function Zero(tex)
        if type(tex) ~= "table" or not tex.SetAlpha then return end
        tex:SetAlpha(0)
        if not tex.stZero and hooksecurefunc then
            tex.stZero = true
            hooksecurefunc(tex, "SetAlpha", function(self, a)
                if a ~= 0 and not self.stBusy then
                    self.stBusy = true
                    self:SetAlpha(0)
                    self.stBusy = nil
                end
            end)
        end
    end
    local plates = {}
    addon.plaques = plates
    local function Plate(key, top, bottom)
        local hp, mp = _G[top], _G[bottom]
        if not hp or not mp then return end
        local p = plates[key]
        if not p then
            p = CreateFrame("Frame", nil, hp:GetParent())
            p:SetFrameLevel(math.max(0, hp:GetFrameLevel() - 1))
            p.edge = p:CreateTexture(nil, "BACKGROUND", nil, -2)
            p.edge:SetTexture(WHITE8)
            p.edge:SetAllPoints()
            p.fill = p:CreateTexture(nil, "BACKGROUND", nil, -1)
            p.fill:SetTexture(WHITE8)
            p.fill:SetPoint("TOPLEFT", 1, -1)
            p.fill:SetPoint("BOTTOMRIGHT", -1, 1)
            p.fill:SetVertexColor(.03, .035, .06, .78)
            p.tag = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            p.tag:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -2, 2)
            plates[key] = p
        end
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", hp, "TOPLEFT", -3, 3)
        p:SetPoint("BOTTOMRIGHT", mp, "BOTTOMRIGHT", 3, -3)
        p.edge:SetVertexColor(.85, .7, .4, .55)
        p.tag:SetText("")
        return p
    end
    local LOOK = {
        elite = {"ÉLITE", 1, .82, .3}, worldboss = {"BOSS", 1, .25, .2},
        rare = {"RARE", .8, .85, .95}, rareelite = {"RARE ÉLITE", .78, .5, 1},
    }
    local function Classify()
        local p = plates.target
        if not p then return end
        local kind
        pcall(function()
            local c = UnitClassification and UnitClassification("target")
            if issecretvalue and issecretvalue(c) then return end
            kind = c
        end)
        local look = kind and LOOK[kind]
        if look then
            p.edge:SetVertexColor(look[2], look[3], look[4], 1)
            p.tag:SetText(look[1])
            p.tag:SetTextColor(look[2], look[3], look[4])
        else
            p.edge:SetVertexColor(.85, .7, .4, .55)
            p.tag:SetText("")
        end
    end
    -- 3.36 : ce jeu n'a pas toujours les mêmes noms selon le cadre. On parcourt donc chaque cadre : toute grande
    -- image (le dessin du cadre, l'anneau, la photo, le halo de repos ou de combat : 50 px et plus dans les deux
    -- sens) disparaît ; les barres, les textes (nom, niveau, chiffres) et les petites icônes restent.
    local function Strip(frame, depth)
        if not frame or depth > 6 then return end
        for _, r in ipairs({frame:GetRegions()}) do
            if r.GetObjectType and r:GetObjectType() == "Texture" then
                local w, h = r:GetSize()
                local parent = r:GetParent()
                local inBar = parent and parent.GetObjectType and parent:GetObjectType() == "StatusBar"
                if not inBar and (w or 0) >= 50 and (h or 0) >= 50 then Zero(r) end
            end
        end
        for _, child in ipairs({frame:GetChildren()}) do
            local kind = child.GetObjectType and child:GetObjectType()
            local name = child.GetName and child:GetName() or ""
            if kind ~= "StatusBar" and not child.stOurs and not name:find("Buff") and not name:find("Debuff")
                and name ~= "PetFrame" and name ~= "TargetFrameToT" then Strip(child, depth + 1) end
        end
    end
    -- Toutes les barres larges d'un cadre (vie, mana…).
    local function Bars(frame, list, depth)
        if not frame or depth > 6 then return list end
        for _, child in ipairs({frame:GetChildren()}) do
            local name = child.GetName and child:GetName() or ""
            if child.GetObjectType and child:GetObjectType() == "StatusBar" then
                if (child:GetWidth() or 0) >= 60 and child:IsShown() and not name:find("Spell") and not name:find("Cast") then
                    list[#list + 1] = child
                end
            elseif name ~= "PetFrame" and name ~= "TargetFrameToT" and not child.stOurs then
                Bars(child, list, depth + 1)
            end
        end
        return list
    end
    local function PlateFor(key, frame)
        if not frame then return end
        local bars = Bars(frame, {}, 0)
        -- La vie (la barre la plus haute) et, juste en dessous, le mana / l'énergie / la rage.
        local top
        for _, b in ipairs(bars) do
            if not top or (b:GetTop() or 0) > (top:GetTop() or 0) then top = b end
        end
        if not top then return end
        local bottom = top
        local tb = top:GetBottom() or 0
        for _, b in ipairs(bars) do
            local bt = b:GetTop() or 0
            if b ~= top and bt <= tb + 2 and bt >= tb - 14 then bottom = b end
        end
        if not top:GetName() then top.stPlateName = true end
        local p = plates[key]
        if not p then
            p = CreateFrame("Frame", nil, frame)
            p.stOurs = true
            p.edge = p:CreateTexture(nil, "BACKGROUND", nil, -2)
            p.edge:SetTexture(WHITE8)
            p.edge:SetAllPoints()
            p.fill = p:CreateTexture(nil, "BACKGROUND", nil, -1)
            p.fill:SetTexture(WHITE8)
            p.fill:SetPoint("TOPLEFT", 1, -1)
            p.fill:SetPoint("BOTTOMRIGHT", -1, 1)
            p.fill:SetVertexColor(.03, .035, .06, .78)
            p.tag = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            p.tag:SetPoint("BOTTOMRIGHT", p, "TOPRIGHT", -2, 2)
            plates[key] = p
        end
        p:SetFrameLevel(math.max(0, top:GetFrameLevel() - 1))
        p:ClearAllPoints()
        p:SetPoint("TOPLEFT", top, "TOPLEFT", -3, 3)
        p:SetPoint("BOTTOMRIGHT", bottom, "BOTTOMRIGHT", 3, -3)
        if key ~= "target" then p.edge:SetVertexColor(.85, .7, .4, .55) p.tag:SetText("") end
        return p
    end
    local UNITS = {player = "player", target = "target", pet = "pet", tot = "targettarget", focus = "focus",
        party1 = "party1", party2 = "party2", party3 = "party3", party4 = "party4"}
    -- Le niveau du jeu (dans son rond, maintenant vide) est caché ; le nôtre se met dans le cadre.
    -- Les petites images posées juste sous un texte (la pastille ronde du niveau) : cachées aussi.
    local function Badges(frame, cx, cy, depth)
        if not frame or depth > 6 then return end
        for _, r in ipairs({frame:GetRegions()}) do
            if r.GetObjectType and r:GetObjectType() == "Texture" then
                local x, y = r:GetCenter()
                local w, h = r:GetSize()
                if x and (w or 0) >= 8 and (w or 0) < 50 and (h or 0) < 50
                    and math.abs(x - cx) < 12 and math.abs(y - cy) < 12 then Zero(r) end
            end
        end
        for _, child in ipairs({frame:GetChildren()}) do
            local name = child.GetName and child:GetName() or ""
            if not child.stOurs and name ~= "PetFrame" and name ~= "TargetFrameToT"
                and not (child.GetObjectType and child:GetObjectType() == "StatusBar") then
                Badges(child, cx, cy, depth + 1)
            end
        end
    end
    local function HideLevel(frame, lv, depth, root)
        if not frame or depth > 6 then return end
        root = root or frame
        for _, r in ipairs({frame:GetRegions()}) do
            if r.GetObjectType and r:GetObjectType() == "FontString" then
                local ok, txt = pcall(r.GetText, r)
                if ok and type(txt) == "string" and (txt == lv or txt == "??") then
                    Zero(r)
                    local cx, cy = r:GetCenter()
                    if cx then pcall(Badges, root, cx, cy, 0) end
                end
            end
        end
        for _, child in ipairs({frame:GetChildren()}) do
            local name = child.GetName and child:GetName() or ""
            if not child.stOurs and name ~= "PetFrame" and name ~= "TargetFrameToT"
                and not (child.GetObjectType and child:GetObjectType() == "StatusBar") then
                HideLevel(child, lv, depth + 1, root)
            end
        end
    end
    local function Level(key, frame)
        local p, unit = plates[key], UNITS[key]
        if not p or not unit or not UnitExists(unit) then return end
        local lv = UnitLevel(unit)
        if issecretvalue and issecretvalue(lv) then return end
        local text = (lv and lv > 0) and tostring(lv) or "??"
        pcall(HideLevel, frame, text, 0)
        if not p.level then
            p.level = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            p.level:SetPoint("BOTTOMLEFT", p, "TOPLEFT", 2, 2)
        end
        p.level:SetText(text)
        local r, g, b = 1, .82, .3
        if unit ~= "player" and lv and lv > 0 and GetQuestDifficultyColor then
            local ok, c = pcall(GetQuestDifficultyColor, lv)
            if ok and c then r, g, b = c.r, c.g, c.b end
        elseif lv == -1 then
            r, g, b = 1, .2, .2
        end
        p.level:SetTextColor(r, g, b)
    end
    local FRAMES = {player = "PlayerFrame", target = "TargetFrame", pet = "PetFrame", tot = "TargetFrameToT",
        focus = "FocusFrame", party1 = "PartyMemberFrame1", party2 = "PartyMemberFrame2", party3 = "PartyMemberFrame3",
        party4 = "PartyMemberFrame4"}
    local function Apply()
        -- 4.4.0 : nos cadres sont là (Unites.lua) : ceux du jeu sont rangés, rien à épurer.
        if addon.unites and addon.unites.On and addon.unites.On() then pcall(addon.PlacerJcJ) return end
        for _, name in ipairs(ART) do Zero(_G[name]) end
        for key, name in pairs(FRAMES) do
            local frame = _G[name]
            if frame then
                pcall(Strip, frame, 0)
                pcall(PlateFor, key, frame)
                pcall(Level, key, frame)
            end
        end
        pcall(addon.PlacerJcJ)
        -- La photo du joueur dans les versions récentes du cadre.
        if PlayerFrame and PlayerFrame.portrait then Zero(PlayerFrame.portrait) end
        if TargetFrame and TargetFrame.portrait then Zero(TargetFrame.portrait) end
        Classify()
    end
    local f = CreateFrame("Frame")
    for _, ev in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_TARGET_CHANGED", "UNIT_PET",
        "GROUP_ROSTER_UPDATE", "UNIT_CLASSIFICATION_CHANGED", "PLAYER_LEVEL_UP", "UNIT_LEVEL"}) do pcall(f.RegisterEvent, f, ev) end
    f:SetScript("OnEvent", function(_, event)
        pcall(Apply)
        C_Timer.After(.3, function() pcall(Apply) end)
    end)
end

-- 3.45 : la barre de vie du familier (cadre Blizzard) clignote en rouge sous 40 %. Pas de bouton.
-- En combat la vie est un secret : une courbe de couleur (en escalier) donne l'alpha sans comparer.
do
    local alarm, curve
    local function Bar()
        local pf = PetFrame
        return pf and (pf.healthbar or PetFrameHealthBar or (pf.PetFrameContent and pf.PetFrameContent.HealthBar))
    end
    local function Build()
        local bar = Bar()
        if alarm or not bar then return alarm end
        alarm = CreateFrame("Frame", nil, bar)
        alarm.stOurs = true
        alarm:SetAllPoints(bar)
        alarm:SetFrameLevel(bar:GetFrameLevel() + 5)
        local tex = alarm:CreateTexture(nil, "OVERLAY")
        tex:SetPoint("TOPLEFT", -3, 3)
        tex:SetPoint("BOTTOMRIGHT", 3, -3)
        tex:SetColorTexture(1, 1, 1, 1)
        tex:SetBlendMode("ADD")
        tex:SetVertexColor(1, .1, .05, 0)
        alarm.tex = tex
        local g = alarm:CreateAnimationGroup()
        g:SetLooping("BOUNCE")
        local a = g:CreateAnimation("Alpha")
        a:SetFromAlpha(.25)
        a:SetToAlpha(.85)
        a:SetDuration(.45)
        g:Play()
        if C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor then
            pcall(function()
                curve = C_CurveUtil.CreateColorCurve()
                if Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then curve:SetType(Enum.LuaCurveType.Step) end
                curve:AddPoint(0, CreateColor(1, .1, .05, 1))
                curve:AddPoint(.4, CreateColor(1, .1, .05, 0))
            end)
        end
        return alarm
    end
    local function Update()
        if not UnitExists("pet") or UnitIsDead("pet") then
            if alarm then alarm.tex:SetVertexColor(1, .1, .05, 0) end
            return
        end
        if not Build() then return end
        local hp, max = UnitHealth("pet"), UnitHealthMax("pet")
        local secret = issecretvalue and (issecretvalue(hp) or issecretvalue(max))
        if not secret and max and max > 0 then
            alarm.tex:SetVertexColor(1, .1, .05, (hp / max < .4) and 1 or 0)
        elseif curve and UnitHealthPercent then
            local ok, col = pcall(UnitHealthPercent, "pet", true, curve)
            if ok and col and col.GetRGBA then pcall(alarm.tex.SetVertexColor, alarm.tex, col:GetRGBA()) end
        end
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("UNIT_PET")
    ev:RegisterUnitEvent("UNIT_HEALTH", "pet")
    ev:RegisterUnitEvent("UNIT_MAXHEALTH", "pet")
    ev:SetScript("OnEvent", function() pcall(Update) end)
end

-- 3.0.1 : l'icône JcJ (drapeau Alliance / Horde, JcJ libre) passe au-dessus du cadre, au milieu,
-- au lieu de couvrir les barres. Et les points de combo (voleur, druide en félin) : 5 perles dorées sous le cadre
-- de la cible, qui se remplissent même en combat (une barre par perle : le jeu la remplit sans rien comparer).
do
    local PVP = {player = {"PlayerPVPIcon"}, target = {"TargetFrameTextureFramePVPIcon", "TargetFramePVPIcon"},
        focus = {"FocusFrameTextureFramePVPIcon"}}
    for i = 1, 4 do PVP["party" .. i] = {"PartyMemberFrame" .. i .. "PVPIcon"} end
    local FRAMES = {player = "PlayerFrame", target = "TargetFrame", focus = "FocusFrame"}
    for i = 1, 4 do FRAMES["party" .. i] = "PartyMemberFrame" .. i end
    local function Has(s)
        if type(s) ~= "string" or (issecretvalue and issecretvalue(s)) then return false end
        s = s:upper()
        return s:find("PVP") ~= nil or s:find("PRESTIGE") ~= nil
    end
    local function IsPvp(tex)
        local ok, path = pcall(tex.GetTexture, tex)
        if ok and Has(path) then return true end
        if tex.GetAtlas then
            local ok2, atlas = pcall(tex.GetAtlas, tex)
            if ok2 and Has(atlas) then return true end
        end
        local ok3, name = pcall(tex.GetDebugName, tex)
        return ok3 and Has(name) or false
    end
    local function Find(frame, depth, out)
        if not frame or depth > 5 then return out end
        for _, r in ipairs({frame:GetRegions()}) do
            if r.GetObjectType and r:GetObjectType() == "Texture" and IsPvp(r) then out[#out + 1] = r end
        end
        for _, c in ipairs({frame:GetChildren()}) do
            if not c.stOurs then Find(c, depth + 1, out) end
        end
        return out
    end
    function addon.PlacerJcJ()
        local plates = addon.plaques or {}
        for key, names in pairs(PVP) do
            local p = plates[key]
            if p then
                local list = {}
                for _, n in ipairs(names) do if _G[n] then list[#list + 1] = _G[n] end end
                if _G[FRAMES[key]] then Find(_G[FRAMES[key]], 0, list) end
                -- 3.0.11 : l'icône du jeu est cachée ; on pose la nôtre, centrée au-dessus de notre cadre.
                for _, icon in ipairs(list) do
                    if not icon.stCache then
                        icon.stCache = true
                        pcall(hooksecurefunc, icon, "Show", function(self) self:Hide() end)
                        pcall(hooksecurefunc, icon, "SetShown", function(self, v) if v then self:Hide() end end)
                    end
                    pcall(icon.Hide, icon)
                    pcall(icon.SetAlpha, icon, 0)
                end
                addon.JcJIcone(key, p)
            end
        end
    end
    local icons = {}
    local function Atlas(tex, unit)
        local ffa = false
        pcall(function() ffa = UnitIsPVPFreeForAll(unit) == true end)
        local faction = UnitFactionGroup and UnitFactionGroup(unit)
        local atlas = ffa and "UI-HUD-UnitFrame-Player-PVP-FFAIcon"
            or faction == "Horde" and "UI-HUD-UnitFrame-Player-PVP-HordeIcon"
            or "UI-HUD-UnitFrame-Player-PVP-AllianceIcon"
        local ok = tex.SetAtlas and pcall(tex.SetAtlas, tex, atlas, false)
        if not ok then
            tex:SetTexture(ffa and "Interface\\TargetingFrame\\UI-PVP-FFA"
                or faction == "Horde" and "Interface\\TargetingFrame\\UI-PVP-Horde" or "Interface\\TargetingFrame\\UI-PVP-Alliance")
            tex:SetTexCoord(0, .62, 0, .62)
        end
    end
    function addon.JcJIcone(unit, plate)
        local f = icons[unit]
        if not f then
            f = CreateFrame("Frame", nil, plate)
            f.stOurs = true
            f:SetSize(34, 38)
            f.tex = f:CreateTexture(nil, "OVERLAY", nil, 7)
            f.tex:SetAllPoints()
            icons[unit] = f
        end
        f:SetParent(plate)
        f:SetFrameLevel(plate:GetFrameLevel() + 20)
        f:ClearAllPoints()
        f:SetPoint("BOTTOM", plate, "TOP", 0, -8)
        if not UnitExists(unit) then f:Hide() return end
        Atlas(f.tex, unit)
        local ok, pvp = pcall(UnitIsPVP, unit)
        local ok2, ffa = pcall(UnitIsPVPFreeForAll, unit)
        if not ok then f:Hide() return end
        if issecretvalue and (issecretvalue(pvp) or issecretvalue(ffa)) then
            f:Show()
            if f.SetAlphaFromBoolean then pcall(f.SetAlphaFromBoolean, f, pvp, 1, 0) end
            return
        end
        f:SetAlpha(1)
        f:SetShown(pvp or (ok2 and ffa) or false)
    end
    do
        local ev = CreateFrame("Frame")
        for _, e in ipairs({"PLAYER_TARGET_CHANGED", "PLAYER_FOCUS_CHANGED", "UNIT_FACTION", "PLAYER_FLAGS_CHANGED",
            "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA"}) do pcall(ev.RegisterEvent, ev, e) end
        -- 3.0.13 : le compte à rebours JcJ du jeu (« 3 m ») se range à droite de notre icône.
        local function Timers(frame, depth, out)
            if not frame or depth > 6 then return out end
            for _, r in ipairs({frame:GetRegions()}) do
                if r.GetObjectType and r:GetObjectType() == "FontString" then
                    local ok, name = pcall(r.GetDebugName, r)
                    if ok and type(name) == "string" and not (issecretvalue and issecretvalue(name))
                        and name:upper():find("PVPTIMER") then out[#out + 1] = r end
                end
            end
            for _, c in ipairs({frame:GetChildren()}) do if not c.stOurs then Timers(c, depth + 1, out) end end
            return out
        end
        function addon.JcJTemps()
            local icon = icons.player
            if not icon then return end
            local list = {}
            if _G.PlayerPVPTimerText then list[1] = _G.PlayerPVPTimerText end
            Timers(_G.PlayerFrame, 0, list)
            for _, fs in ipairs(list) do
                pcall(function()
                    fs:SetParent(icon)
                    fs:ClearAllPoints()
                    fs:SetPoint("LEFT", icon, "RIGHT", 2, -4)
                    fs:SetDrawLayer("OVERLAY", 7)
                end)
            end
        end
        ev:SetScript("OnEvent", function()
            pcall(addon.PlacerJcJ)
            C_Timer.After(0, function() pcall(addon.JcJTemps) end)
            local plates = addon.plaques or {}
            for unit in pairs(PVP) do
                if plates[unit] then pcall(addon.JcJIcone, unit, plates[unit]) end
            end
        end)
    end

    -- Points de combo.
    local COMBO = Enum and Enum.PowerType and Enum.PowerType.ComboPoints or 4
    local orbs
    local function Build()
        if orbs then return orbs end
        local p = addon.plaques and addon.plaques.player
        if not p then return end
        orbs = CreateFrame("Frame", nil, p)
        orbs.stOurs = true
        orbs:SetSize(5 * 18 + 4 * 5, 18)
        orbs:SetPoint("TOP", p, "BOTTOM", 0, -4)
        orbs.list = {}
        local CIRCLE = addon.CIRCLE or "Interface\\CharacterFrame\\TempPortraitAlphaMask"
        for i = 1, 5 do
            local o = CreateFrame("StatusBar", nil, orbs)
            o:SetSize(18, 18)
            o:SetPoint("LEFT", (i - 1) * 23, 0)
            o:SetMinMaxValues(i - 1, i)
            o:SetStatusBarTexture(CIRCLE)
            o:SetStatusBarColor(1, .78, .25, 1)
            o:SetOrientation("HORIZONTAL")
            local bg = o:CreateTexture(nil, "BACKGROUND")
            bg:SetTexture(CIRCLE)
            bg:SetPoint("TOPLEFT", -2, 2)
            bg:SetPoint("BOTTOMRIGHT", 2, -2)
            bg:SetVertexColor(.05, .04, .02, .85)
            local rim = o:CreateTexture(nil, "BACKGROUND", nil, -1)
            rim:SetTexture(CIRCLE)
            rim:SetPoint("TOPLEFT", -3, 3)
            rim:SetPoint("BOTTOMRIGHT", 3, -3)
            rim:SetVertexColor(.85, .7, .4, .7)
            local shine = o:CreateTexture(nil, "OVERLAY")
            shine:SetTexture(CIRCLE)
            shine:SetSize(7, 7)
            shine:SetPoint("TOPLEFT", 3, -3)
            shine:SetVertexColor(1, 1, .9, .55)
            orbs.list[i] = o
        end
        return orbs
    end
    local function Wanted()
        local _, class = UnitClass("player")
        if class ~= "ROGUE" and class ~= "DRUID" then return false end
        if not UnitExists("target") or (UnitCanAttack and not UnitCanAttack("player", "target")) then return false end
        if class == "DRUID" then
            local ok, form = pcall(GetShapeshiftFormID)
            if ok and form ~= 1 then return false end -- félin seulement
        end
        return true
    end
    local function Update()
        if addon.unites and addon.unites.On and addon.unites.On() then
            if orbs then orbs:Hide() end
            return
        end
        local o = Build()
        if not o then return end
        if not Wanted() then o:Hide() return end
        local points
        if GetComboPoints then
            local ok, v = pcall(GetComboPoints, "player", "target")
            if ok then points = v end
        end
        if points == nil and UnitPower then
            local ok, v = pcall(UnitPower, "player", COMBO)
            if ok then points = v end
        end
        if points == nil then o:Hide() return end
        for _, bar in ipairs(o.list) do pcall(bar.SetValue, bar, points) end
        o:Show()
        -- Les points du jeu (petits ronds près de l'ancien portrait) : cachés, les nôtres les remplacent.
        if ComboFrame then pcall(ComboFrame.SetAlpha, ComboFrame, 0) end
    end
    local ev = CreateFrame("Frame")
    for _, e in ipairs({"PLAYER_LOGIN", "PLAYER_TARGET_CHANGED", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT",
        "PLAYER_COMBO_POINTS", "UPDATE_SHAPESHIFT_FORM", "UNIT_COMBO_POINTS"}) do pcall(ev.RegisterEvent, ev, e) end
    ev:SetScript("OnEvent", function(_, e, unit)
        if (e == "UNIT_POWER_UPDATE" or e == "UNIT_POWER_FREQUENT") and unit ~= "player" then return end
        pcall(Update)
        if e == "PLAYER_TARGET_CHANGED" then C_Timer.After(.35, function() pcall(Update) pcall(addon.PlacerJcJ) end) end
    end)
end
