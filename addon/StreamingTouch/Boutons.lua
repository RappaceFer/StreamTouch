-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- L'apparence des boutons du jeu (ancienne partie de Radial.lua).
local _, addon = ...
if not addon or not addon.enabled or not addon.U then return end
local U = addon.U
local pcall = addon.pcall or pcall
local WHITE = U.WHITE
local CIRCLE = U.CIRCLE
local Capsule = U.Capsule

-- ==== CH : boutons du jeu (ancien Boutons.lua) ====
-- Dans Radial.lua pour qu'un /reload suffise : WoW ne charge un nouveau fichier qu'au redémarrage du jeu.
do
-- Streaming Touch, CH : apparence des boutons du jeu, groupe par groupe.
-- Barre principale, familier, postures et autres barres : forme (origine, carré, rond),
-- couleur du bord, taille, transparence, raccourci et nom des macros. /stboutons ou bouton
-- « Boutons du jeu » dans l'éditeur du menu rond. Les positions restent au mode édition du jeu.

local S = {styled = {}, group = 1}
addon.skin = S

local function Named(prefix, count)
    return function()
        local list = {}
        for i = 1, count do
            local b = _G[prefix .. i]
            if b then list[#list + 1] = b end
        end
        return list
    end
end

S.GROUPS = {
    {key = "main", name = "Barre principale", list = Named("ActionButton", 12)},
    {key = "pet", name = "Familier", list = Named("PetActionButton", 10)},
    {key = "stance", name = "Postures, aspects", list = Named("StanceButton", 10)},
    {key = "bars", name = "Autres barres", list = function()
        local list = {}
        for _, prefix in ipairs({"MultiBarBottomLeftButton", "MultiBarBottomRightButton", "MultiBarRightButton",
            "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button"}) do
            for _, b in ipairs(Named(prefix, 12)()) do list[#list + 1] = b end
        end
        return list
    end},
}
S.SHAPES = {{"origine", "Origine"}, {"carre", "Carré"}, {"rond", "Rond"}}
S.DEFAULT = {shape = "origine", color = "or", size = 1, alpha = 1, hotkey = true, name = true}

function S.Get(key)
    StreamingTouchDB = StreamingTouchDB or {}
    local db = StreamingTouchDB
    db.skin = db.skin or {}
    db.skin[key] = db.skin[key] or {}
    local c = db.skin[key]
    for k, v in pairs(S.DEFAULT) do
        if c[k] == nil then c[k] = v end
    end
    return c
end

function S.IsDefault(c)
    for k, v in pairs(S.DEFAULT) do
        if c[k] ~= v then return false end
    end
    return true
end

local function Part(b, key, suffix)
    local name = b:GetName()
    return b[key] or (name and _G[name .. suffix])
end

local function Each(list, f)
    for _, t in pairs(list) do
        if t then f(t) end
    end
end

function S.Skin(b, cfg, group)
    local icon = Part(b, "icon", "Icon")
    if not icon then return end
    local st = S.styled[b]
    if not st then
        -- Jamais touché et réglage d'origine : on laisse le bouton du jeu tranquille.
        if S.IsDefault(cfg) then return end
        st = {round = false}
        -- Tout au fond : dans les boutons du jeu, l'icône est elle-même dans la couche BACKGROUND.
        st.rim = b:CreateTexture(nil, "BACKGROUND", nil, -8)
        st.rim:SetTexture(WHITE)
        st.rim:SetPoint("TOPLEFT", icon, "TOPLEFT", -2, 2)
        st.rim:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 2, -2)
        st.rimMask = b:CreateMaskTexture()
        st.rimMask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        st.rimMask:SetAllPoints(st.rim)
        st.iconMask = b:CreateMaskTexture()
        st.iconMask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        st.iconMask:SetAllPoints(icon)
        S.styled[b] = st
    end
    if S.IsDefault(cfg) and st.clean then return end
    local custom = cfg.shape ~= "origine"
    local round = cfg.shape == "rond"
    local normal = b.GetNormalTexture and b:GetNormalTexture()
    local name = b:GetName()
    local art = {normal, b.SlotBackground, b.SlotArt, name and _G[name .. "FloatingBG"]}
    Each(art, function(t) t:SetAlpha(custom and 0 or 1) end)
    local c = addon.radial and addon.radial.COLOR[cfg.color or "or"]
    -- Case sans sort : le jeu cache son icône. On cache aussi le bord, la case reste transparente.
    local empty = not icon:IsShown() or not icon:GetTexture()
    if custom and c and c[3] and not empty then
        st.rim:SetVertexColor(c[3], c[4], c[5], 1)
        st.rim:Show()
    else
        st.rim:Hide()
    end
    if normal and not custom then
        if c and c[3] and cfg.color ~= "or" then normal:SetVertexColor(c[3], c[4], c[5]) else normal:SetVertexColor(1, 1, 1) end
    end
    if round ~= st.round then
        local blizzard = b.IconMask
        local overlays = {b.GetPushedTexture and b:GetPushedTexture(), b.GetHighlightTexture and b:GetHighlightTexture(),
            b.GetCheckedTexture and b:GetCheckedTexture()}
        if round then
            if blizzard then icon:RemoveMaskTexture(blizzard) end
            icon:AddMaskTexture(st.iconMask)
            st.rim:AddMaskTexture(st.rimMask)
            Each(overlays, function(t) t:AddMaskTexture(st.iconMask) end)
        else
            icon:RemoveMaskTexture(st.iconMask)
            if blizzard then icon:AddMaskTexture(blizzard) end
            st.rim:RemoveMaskTexture(st.rimMask)
            Each(overlays, function(t) t:RemoveMaskTexture(st.iconMask) end)
        end
        local cooldown = Part(b, "cooldown", "Cooldown")
        if cooldown and cooldown.SetSwipeTexture then
            cooldown:SetSwipeTexture(round and CIRCLE or WHITE)
            if cooldown.SetUseCircularEdge then cooldown:SetUseCircularEdge(round) end
        end
        st.round = round
    end
    local hotkey, macro = Part(b, "HotKey", "HotKey"), Part(b, "Name", "Name")
    if hotkey then hotkey:SetAlpha(cfg.hotkey and 1 or 0) end
    if macro then macro:SetAlpha(cfg.name and 1 or 0) end
    b:SetAlpha(cfg.alpha or 1)
    if not InCombatLockdown() then
        local want = math.max(.5, math.min(2, cfg.size or 1))
        if math.abs(b:GetScale() - want) > .001 then b:SetScale(want) end
    end
    -- Revenu au réglage d'origine : on ne retouche plus ce bouton tant que rien ne change.
    st.clean = S.IsDefault(cfg)
end

function S.ApplyAll()
    if not StreamingTouchDB then return end
    for _, group in ipairs(S.GROUPS) do
        local cfg = S.Get(group.key)
        for _, b in ipairs(group.list()) do S.Skin(b, cfg, group) end
    end
end

-- Un réglage a changé : on repeint les boutons, et on refait la mise en page tactile si la taille change.
function S.Changed(sizeChanged)
    for _, st in pairs(S.styled) do st.clean = nil end
    S.ApplyAll()
    if S.Refresh then S.Refresh() end
end

S.events = CreateFrame("Frame")
for _, ev in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "ACTIONBAR_SLOT_CHANGED",
    "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORMS", "PET_BAR_UPDATE", "UNIT_PET",
    "UPDATE_MULTI_ACTIONBAR", "EDIT_MODE_LAYOUTS_UPDATED", "UPDATE_BINDINGS"}) do
    pcall(S.events.RegisterEvent, S.events, ev)
end
S.events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- 4.0.0 : le jeu recrée ou repeint des boutons : on repasse quand il le signale, et une fois
        -- toutes les 30 secondes au cas où (avant : toutes les 4 secondes).
        C_Timer.NewTicker(30, function() pcall(S.ApplyAll) end)
    end
    addon.Later("boutons", .2, S.ApplyAll)
end)

function S.Current()
    local group = S.GROUPS[S.group]
    return group, S.Get(group.key)
end

function S.Set(field, value)
    local _, cfg = S.Current()
    cfg[field] = value
    S.Changed(field == "size")
end

function S.Step(field, step, low, high)
    local _, cfg = S.Current()
    local value = math.floor(((cfg[field] or 1) + step) * 10 + .5) / 10
    S.Set(field, math.max(low, math.min(high, value)))
end

-- 4.0.0 : l'ancienne fenêtre à part n'existe plus : ces réglages sont dans le menu « Réglages tactiles »,
-- onglet Boutons du jeu.
function S.Open()
    local G = addon.settings
    if G and G.Open then G.Open(4) end
end
function S.Refresh()
    local G = addon.settings
    if G and G.Refresh and G.panel then G.Refresh() end
end

SLASH_STREAMINGTOUCHSKIN1 = "/stboutons"
SlashCmdList.STREAMINGTOUCHSKIN = function() S.Open() end
end
