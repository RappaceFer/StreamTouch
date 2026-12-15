-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- L'apparence des boutons du jeu (ancienne partie de Radial.lua).
local _, addon = ...
if not addon or not addon.enabled or not addon.U then return end
local U = addon.U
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
S.events:RegisterEvent("PLAYER_LOGIN")
S.events:RegisterEvent("PLAYER_REGEN_ENABLED")
S.events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        -- Le jeu recrée ou repeint des boutons : on repasse régulièrement.
        C_Timer.NewTicker(4, function() pcall(S.ApplyAll) end)
    end
    pcall(S.ApplyAll)
end)

-- ===================================================================================
-- Fenêtre de réglages : un groupe à gauche, ses réglages à droite. Hors combat.
-- ===================================================================================
local function Text(parent, template, value)
    local f = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
    f:SetText(value or "")
    return f
end
local function Push(parent, width, height, value, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Capsule(b, height)
    local label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER")
    b:SetFontString(label)
    b:SetText(value)
    b:SetScript("OnEnter", function(self) self:Look(false, true) end)
    b:SetScript("OnLeave", function(self) self:Look(false) end)
    b:SetScript("OnMouseDown", function(self) self:Look(false, true, true) end)
    b:SetScript("OnMouseUp", function(self) self:Look(false, self.IsMouseOver and self:IsMouseOver()) end)
    b:SetScript("OnClick", onClick)
    b:Look(false)
    return b
end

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

function S.Build()
    local e = CreateFrame("Frame", "StreamingTouchSkinEditor", UIParent, "BackdropTemplate")
    S.editor = e
    e:SetSize(600, 380)
    e:SetPoint("CENTER")
    e:SetFrameStrata("FULLSCREEN_DIALOG")
    e:SetToplevel(true)
    e:EnableMouse(true)
    e:SetMovable(true)
    e:SetClampedToScreen(true)
    e:RegisterForDrag("LeftButton")
    e:SetScript("OnDragStart", e.StartMoving)
    e:SetScript("OnDragStop", e.StopMovingOrSizing)
    e:SetBackdrop({bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 14,
        insets = {left = 3, right = 3, top = 3, bottom = 3}})
    e:SetBackdropColor(.03, .05, .09, .97)
    e:SetBackdropBorderColor(1, .82, .32, 1)
    tinsert(UISpecialFrames, "StreamingTouchSkinEditor")
    Text(e, "GameFontNormalLarge", "Boutons du jeu — apparence et taille"):SetPoint("TOPLEFT", 14, -12)
    CreateFrame("Button", nil, e, "UIPanelCloseButton"):SetPoint("TOPRIGHT", -2, -2)
    local back = Push(e, 120, 22, "< Menu rond", function()
        e:Hide()
        if addon.radial and addon.radial.OpenEditor then addon.radial.OpenEditor() end
    end)
    back:SetPoint("TOPRIGHT", -34, -10)
    local hint = Text(e, "GameFontDisableSmall", "Les positions se règlent avec le mode édition du jeu.")
    hint:SetPoint("TOPLEFT", 14, -34)

    e.groups = {}
    for i, group in ipairs(S.GROUPS) do
        local b = Push(e, 160, 30, group.name, function()
            S.group = i
            S.Refresh()
        end)
        b:SetPoint("TOPLEFT", 14, -58 - (i - 1) * 36)
        e.groups[i] = b
    end

    local right = CreateFrame("Frame", nil, e)
    right:SetPoint("TOPLEFT", 190, -56)
    right:SetSize(396, 280)
    e.previews = {}
    for i = 1, 3 do
        local tile = CreateFrame("Button", nil, right)
        addon.radial.Visual(tile)
        tile:EnableMouse(false)
        tile:SetPoint("TOPLEFT", (i - 1) * 60, 0)
        e.previews[i] = tile
    end
    e.title = Text(right, "GameFontNormalLarge")
    e.title:SetPoint("TOPLEFT", 190, -6)
    e.count = Text(right, "GameFontDisableSmall")
    e.count:SetPoint("TOPLEFT", 190, -28)

    local function Row(label, y)
        Text(right, "GameFontNormalSmall", label):SetPoint("TOPLEFT", 0, y)
    end
    Row("Forme", -70)
    e.shapes = {}
    for i, shape in ipairs(S.SHAPES) do
        local b = Push(right, 92, 24, shape[2], function() S.Set("shape", shape[1]) end)
        b:SetPoint("TOPLEFT", 90 + (i - 1) * 98, -64)
        e.shapes[i] = b
    end
    Row("Bord", -106)
    e.swatches = {}
    for i, c in ipairs(addon.radial.COLORS) do
        local s = CreateFrame("Button", nil, right)
        s:SetSize(22, 22)
        s:SetPoint("TOPLEFT", 90 + (i - 1) * 27, -100)
        s.sel = s:CreateTexture(nil, "BACKGROUND")
        s.sel:SetColorTexture(1, 1, 1, 1)
        s.sel:SetPoint("TOPLEFT", -3, 3)
        s.sel:SetPoint("BOTTOMRIGHT", 3, -3)
        s.tex = s:CreateTexture(nil, "ARTWORK")
        s.tex:SetAllPoints()
        if c[3] then s.tex:SetColorTexture(c[3], c[4], c[5], 1) else s.tex:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up") end
        s.key = c[1]
        s:SetScript("OnClick", function() S.Set("color", c[1]) end)
        e.swatches[i] = s
    end
    local function Stepper(label, y, field, low, high)
        Row(label, y)
        local minus = Push(right, 30, 24, "-", function() S.Step(field, -.1, low, high) end)
        minus:SetPoint("TOPLEFT", 90, y + 6)
        local value = Text(right, "GameFontHighlight", "")
        value:SetWidth(60)
        value:SetPoint("LEFT", minus, "RIGHT", 4, 0)
        local plus = Push(right, 30, 24, "+", function() S.Step(field, .1, low, high) end)
        plus:SetPoint("LEFT", value, "RIGHT", 4, 0)
        return value
    end
    e.size = Stepper("Taille", -142, "size", .5, 2)
    e.alpha = Stepper("Opacité", -176, "alpha", .2, 1)
    Row("Textes", -210)
    e.hotkey = Push(right, 140, 24, "", function()
        local _, cfg = S.Current()
        S.Set("hotkey", not cfg.hotkey)
    end)
    e.hotkey:SetPoint("TOPLEFT", 90, -204)
    e.name = Push(right, 150, 24, "", function()
        local _, cfg = S.Current()
        S.Set("name", not cfg.name)
    end)
    e.name:SetPoint("LEFT", e.hotkey, "RIGHT", 6, 0)

    local copy = Push(e, 170, 24, "Copier sur tous", function()
        local _, cfg = S.Current()
        for _, group in ipairs(S.GROUPS) do
            local target = S.Get(group.key)
            for k in pairs(S.DEFAULT) do target[k] = cfg[k] end
        end
        S.Changed(true)
    end)
    copy:SetPoint("BOTTOMLEFT", 190, 16)
    local resetOne = Push(e, 150, 24, "Remettre ce groupe", function()
        local group = S.Current()
        StreamingTouchDB.skin[group.key] = nil
        S.Changed(true)
    end)
    resetOne:SetPoint("LEFT", copy, "RIGHT", 6, 0)
    local resetAll
    resetAll = Push(e, 110, 24, "Tout remettre", function()
        if not resetAll.armed then
            resetAll.armed = true
            resetAll:SetText("Confirmer ?")
            C_Timer.After(3, function() resetAll.armed = nil resetAll:SetText("Tout remettre") end)
            return
        end
        resetAll.armed = nil
        resetAll:SetText("Tout remettre")
        StreamingTouchDB.skin = nil
        S.Changed(true)
    end)
    resetAll:SetPoint("LEFT", resetOne, "RIGHT", 6, 0)
end

function S.Refresh()
    local e = S.editor
    if not e or not e:IsShown() then return end
    local group, cfg = S.Current()
    for i, b in ipairs(e.groups) do b:SetEnabled(i ~= S.group) end
    local list = group.list()
    e.title:SetText(group.name)
    e.count:SetText(#list == 0 and "Pas affichés en ce moment" or (#list .. " boutons"))
    for i, tile in ipairs(e.previews) do
        local b = list[i]
        local icon = b and Part(b, "icon", "Icon")
        local texture = icon and icon:GetTexture() or "Interface\\Icons\\INV_Misc_QuestionMark"
        local shape = cfg.shape == "rond" and "round" or "square"
        addon.radial.Paint(tile, 50, texture, cfg.shape == "origine" and "aucun" or cfg.color, shape, "")
        tile:SetAlpha(cfg.alpha or 1)
    end
    for i, b in ipairs(e.shapes) do b:SetEnabled(S.SHAPES[i][1] ~= cfg.shape) end
    for _, s in ipairs(e.swatches) do s.sel:SetShown(s.key == cfg.color) end
    e.size:SetText(math.floor((cfg.size or 1) * 100 + .5) .. " %")
    e.alpha:SetText(math.floor((cfg.alpha or 1) * 100 + .5) .. " %")
    e.hotkey:SetText(cfg.hotkey and "Raccourci : oui" or "Raccourci : non")
    e.name:SetText(cfg.name and "Nom macro : oui" or "Nom macro : non")
end

function S.Open()
    if InCombatLockdown() then addon.Say("réglages hors combat.") return end
    if not addon.radial then return end
    if not S.editor then S.Build() end
    local e = S.editor
    e:SetScale(math.min(1, UIParent:GetHeight() * .96 / 380, UIParent:GetWidth() * .96 / 600))
    e:Show()
    S.Refresh()
end

SLASH_STREAMINGTOUCHSKIN1 = "/stboutons"
SlashCmdList.STREAMINGTOUCHSKIN = function() S.Open() end
end
