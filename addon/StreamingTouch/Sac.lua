-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- Sac tactile (3.1) : tous les sacs dans une seule grande fenêtre faite pour le doigt.
--   Grandes cases, bord à la couleur de la qualité, onglets (Tout, Équipement, Consommables, Quête,
--   Métiers, Camelote), place libre et or en haut, boutons « Trier » et « Vendre le gris » (chez un marchand).
--   Toucher une case : utiliser, équiper, ou vendre chez le marchand (comme un clic droit sur le sac du jeu).
--   Glisser une case : déplacer l'objet, le poser sur l'arc ou la barre, le jeter.
-- Il remplace les sacs du jeu hors combat (touche B, menu rond « Sacs », marchand, banque).
-- En combat, les sacs du jeu s'ouvrent comme d'habitude (un addon ne peut pas ouvrir sa fenêtre sécurisée).
local _, addon = ...
if not addon or not addon.enabled then return end

local K = {buttons = {}, filter = "all", SIZE = 50, GAP = 7, COLS = 10, PAD = 16}
addon.sac = K

local WHITE, CIRCLE = "Interface\\Buttons\\WHITE8X8", "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local function Say(text) print("|cffe8c46aStreaming Touch|r : " .. text) end
local function DB()
    StreamingTouchDB = StreamingTouchDB or {}
    return StreamingTouchDB
end
function K.On() return not DB().sacOff end

-- ===== Le contenu des sacs =====================================================================
local CC = C_Container or {}
local function NumSlots(bag)
    local f = CC.GetContainerNumSlots or GetContainerNumSlots
    local ok, n = pcall(f, bag)
    return ok and n or 0
end
local function Free(bag)
    local f = CC.GetContainerNumFreeSlots or GetContainerNumFreeSlots
    local ok, n = pcall(f, bag)
    return ok and n or 0
end
-- Ce qu'il y a dans une case : icône, nombre, qualité, objet, lien, verrouillé, sans valeur.
local function Info(bag, slot)
    if CC.GetContainerItemInfo then
        local ok, t = pcall(CC.GetContainerItemInfo, bag, slot)
        if ok and type(t) == "table" then
            return t.iconFileID, t.stackCount, t.quality, t.itemID, t.hyperlink, t.isLocked, t.hasNoValue
        end
        return
    end
    if GetContainerItemInfo then
        local icon, count, locked, quality, _, _, link, _, noValue, id = GetContainerItemInfo(bag, slot)
        return icon, count, quality, id, link, locked, noValue
    end
end
local function Bags()
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    local list = {}
    for bag = 0, last do list[#list + 1] = bag end
    return list
end
-- Famille d'un objet, pour les onglets.
local function Family(itemID, quality)
    if quality == 0 then return "junk" end
    if not itemID then return "other" end
    local classID
    if C_Item and C_Item.GetItemInfoInstant then
        local ok, _, _, _, _, _, c = pcall(C_Item.GetItemInfoInstant, itemID)
        if ok then classID = c end
    elseif GetItemInfoInstant then
        local _, _, _, _, _, c = GetItemInfoInstant(itemID)
        classID = c
    end
    if classID == 2 or classID == 4 then return "gear" end
    if classID == 0 or classID == 6 then return "use" end
    if classID == 12 then return "quest" end
    if classID == 5 or classID == 7 or classID == 9 then return "trade" end
    return "other"
end
K.FILTERS = {
    {"all", "Tout", "INV_Misc_Bag_08"},
    {"gear", "Équipement", "INV_Chest_Chain_05"},
    {"use", "Consommables", "INV_Potion_51"},
    {"quest", "Quête", "INV_Misc_Note_01"},
    {"trade", "Métiers", "Trade_BlackSmithing"},
    {"junk", "Camelote", "INV_Misc_Coin_02"},
}

-- ===== Formes arrondies (comme les menus) =======================================================
local function RoundBox(parent, layer, sub, radius, inset)
    inset = inset or 0
    local box = {parts = {}}
    local function piece(tex)
        local t = parent:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(tex)
        box.parts[#box.parts + 1] = t
        return t
    end
    local mid = piece(WHITE)
    mid:SetPoint("TOPLEFT", inset + radius, -inset)
    mid:SetPoint("BOTTOMRIGHT", -inset - radius, inset)
    local left = piece(WHITE)
    left:SetPoint("TOPLEFT", inset, -inset - radius)
    left:SetPoint("BOTTOMRIGHT", parent, "BOTTOMLEFT", inset + radius, inset + radius)
    local right = piece(WHITE)
    right:SetPoint("TOPRIGHT", -inset, -inset - radius)
    right:SetPoint("BOTTOMLEFT", parent, "BOTTOMRIGHT", -inset - radius, inset + radius)
    for _, c in ipairs({{"TOPLEFT", 1, -1, 0, .5, 0, .5}, {"TOPRIGHT", -1, -1, .5, 1, 0, .5},
        {"BOTTOMLEFT", 1, 1, 0, .5, .5, 1}, {"BOTTOMRIGHT", -1, 1, .5, 1, .5, 1}}) do
        local t = piece(CIRCLE)
        t:SetSize(radius, radius)
        t:SetPoint(c[1], c[2] * inset, c[3] * inset)
        t:SetTexCoord(c[4], c[5], c[6], c[7])
    end
    function box:SetColor(r, g, b, a)
        for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b, a or 1) end
    end
    return box
end

-- ===== Une case ===================================================================================
local function QualityColor(q)
    if q and q >= 2 then
        if C_Item and C_Item.GetItemQualityColor then
            local ok, r, g, b = pcall(C_Item.GetItemQualityColor, q)
            if ok and r then return r, g, b end
        end
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
        if c then return c.r, c.g, c.b end
    end
end

function K.NewButton(n)
    local b = CreateFrame("Button", "StreamingTouchSacCase" .. n, K.grid, "SecureActionButtonTemplate")
    b:SetSize(K.SIZE, K.SIZE)
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:RegisterForDrag("LeftButton")
    b:SetAttribute("type", "item")
    b.back = RoundBox(b, "BACKGROUND", 0, 9, 0)
    b.back:SetColor(.12, .13, .19, .95)
    b.edge = RoundBox(b, "BACKGROUND", 1, 9, 0)
    b.edge:SetColor(0, 0, 0, 0)
    b.inner = RoundBox(b, "BACKGROUND", 2, 7.5, 2)
    b.inner:SetColor(.06, .065, .1, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 3, -3)
    b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    if b.CreateMaskTexture then
        local mask = b:CreateMaskTexture()
        mask:SetTexture("Interface\\Common\\common-iconmask", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.icon)
        pcall(b.icon.AddMaskTexture, b.icon, mask)
    end
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -4, 4)
    b.junk = b:CreateTexture(nil, "OVERLAY")
    b.junk:SetTexture("Interface\\MoneyFrame\\UI-GoldIcon")
    b.junk:SetSize(13, 13)
    b.junk:SetPoint("TOPLEFT", 4, -4)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b.icon)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetTexture(WHITE)
    b.hl:SetVertexColor(1, .9, .6, .14)
    b.hl:SetAllPoints(b.icon)
    b:SetScript("OnEnter", function(self) K.Tip(self) end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() if ShoppingTooltip1 then ShoppingTooltip1:Hide() end end)
    b:SetScript("OnDragStart", function(self) K.Pickup(self) end)
    b:SetScript("OnReceiveDrag", function(self) K.Pickup(self) end)
    b:HookScript("OnMouseDown", function(self) self.icon:SetVertexColor(.6, .6, .6) end)
    b:HookScript("OnMouseUp", function(self) K.Tint(self) end)
    K.buttons[n] = b
    return b
end

function K.Pickup(b)
    if not b.bag then return end
    local f = CC.PickupContainerItem or PickupContainerItem
    if f then pcall(f, b.bag, b.slot) end
end

function K.Tip(b)
    if not b.bag or not b.itemID then return end
    GameTooltip:SetOwner(b, "ANCHOR_LEFT")
    pcall(GameTooltip.SetBagItem, GameTooltip, b.bag, b.slot)
    GameTooltip:Show()
    -- Équipement : comparaison avec ce qu'on porte, sans avoir à tenir Maj.
    if b.family == "gear" and GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, GameTooltip) end
end

function K.Tint(b)
    if b.locked then b.icon:SetVertexColor(.45, .45, .45) else b.icon:SetVertexColor(1, 1, 1) end
end

-- Remplit une case avec ce qu'il y a dedans (marche aussi en combat : seulement l'image).
function K.Paint(b)
    local icon, count, quality, itemID, _, locked, noValue = Info(b.bag, b.slot)
    b.itemID, b.locked, b.quality = itemID, locked, quality
    b.family = itemID and Family(itemID, quality) or nil
    if icon then
        b.icon:SetTexture(icon)
        b.icon:Show()
        b:SetAlpha(1)
    else
        b.icon:Hide()
        b:SetAlpha(.55)
    end
    b.count:SetText((count and count > 1) and count or "")
    local r, g, bl = QualityColor(quality)
    if r then b.edge:SetColor(r, g, bl, .95) else b.edge:SetColor(.35, .33, .3, .35) end
    b.junk:SetShown(quality == 0 and not noValue and itemID ~= nil)
    K.Tint(b)
    if itemID then
        local cd = CC.GetContainerItemCooldown or GetContainerItemCooldown
        local ok, start, dur = pcall(cd, b.bag, b.slot)
        if ok and start and dur and dur > 1.5 then b.cooldown:SetCooldown(start, dur) else b.cooldown:SetCooldown(0, 0) end
    else
        b.cooldown:SetCooldown(0, 0)
    end
end

-- ===== La fenêtre =================================================================================
local function TC(key) return addon.TC(key) end

function K.Build()
    if K.frame or InCombatLockdown() then return end
    local G = addon.settings
    local f = CreateFrame("Frame", "StreamingTouchSac", UIParent, "SecureHandlerShowHideTemplate")
    K.frame = f
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:Hide()
    f.shadow = RoundBox(f, "BACKGROUND", -8, 26, -6)
    f.shadow:SetColor(0, 0, 0, .45)
    f.edge = RoundBox(f, "BACKGROUND", -7, 22, 0)
    f.edge:SetColor(TC("panelEdge"))
    f.back = RoundBox(f, "BACKGROUND", -6, 20.5, 1.5)
    f.back:SetColor(TC("panel"))

    -- Bandeau : titre, place libre, or. On le glisse pour déplacer la fenêtre.
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", 8, -8)
    head:SetPoint("TOPRIGHT", -8, -8)
    head:SetHeight(50)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    head:SetScript("OnDragStart", function() if not InCombatLockdown() then f:StartMoving() end end)
    head:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        f:SetUserPlaced(false)
        local x, y = f:GetCenter()
        if x then DB().sacPos = {x = x, y = y} end
    end)
    RoundBox(head, "BACKGROUND", 0, 16, 0):SetColor(TC("head"))
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\Icons\\INV_Misc_Bag_08")
    logo:SetSize(36, 36)
    logo:SetPoint("LEFT", 8, 0)
    if head.CreateMaskTexture then
        local m = head:CreateMaskTexture()
        m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(logo)
        logo:AddMaskTexture(m)
    end
    local th = addon.Theme()
    f.title = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetText("Sacs")
    f.title:SetTextColor(unpack(th.title))
    f.title:SetPoint("TOPLEFT", 52, -8)
    f.free = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.free:SetTextColor(unpack(th.sub))
    f.free:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
    f.money = head:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.money:SetPoint("RIGHT", -150, 0)

    -- Croix : sécurisée, elle ferme aussi en combat. Échap aussi.
    local close = CreateFrame("Button", "StreamingTouchSacFermer", head, "SecureHandlerClickTemplate")
    close:SetSize(32, 32)
    close:SetPoint("RIGHT", -8, 0)
    close:RegisterForClicks("AnyUp")
    close:SetFrameRef("sac", f)
    close:SetAttribute("_onclick", [=[ self:GetFrameRef("sac"):Hide() ]=])
    close.edge = RoundBox(close, "BACKGROUND", 1, 16, 0)
    close.edge:SetColor(TC("panelEdge"))
    close.fill = RoundBox(close, "BACKGROUND", 2, 14.5, 1.5)
    close.fill:SetColor(.38, .07, .07, .95)
    close.x = close:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    close.x:SetText("X")
    close.x:SetTextColor(1, .9, .8)
    close.x:SetPoint("CENTER", 0, 1)
    f:SetAttribute("_onshow", [=[
        self:ClearBindings()
        self:SetBindingClick(true, "ESCAPE", "StreamingTouchSacFermer")
    ]=])
    f:SetAttribute("_onhide", [=[ self:ClearBindings() ]=])

    -- Trier, Vendre le gris.
    f.sort = G.Pill(head, 92, 30, "Trier", function() K.Sort() end, "Interface\\Icons\\INV_Misc_Note_04")
    f.sort:SetPoint("RIGHT", close, "LEFT", -8, 0)
    f.sell = G.Pill(head, 150, 30, "Vendre le gris", function() K.SellJunk() end, "Interface\\Icons\\INV_Misc_Coin_02")
    f.sell:SetPoint("RIGHT", f.sort, "LEFT", -8, 0)
    f.sell:Hide()

    -- Onglets.
    f.tabs = {}
    local x = 0
    for i, flt in ipairs(K.FILTERS) do
        local w = #flt[2] * 7 + 46
        local b = G.Pill(f, w, 32, flt[2], function() K.SetFilter(flt[1]) end, "Interface\\Icons\\" .. flt[3])
        b:SetPoint("TOPLEFT", K.PAD + x, -66)
        b.key = flt[1]
        f.tabs[i] = b
        x = x + w + 6
    end
    f.tabsWidth = x - 6

    local grid = CreateFrame("Frame", nil, f)
    grid:SetPoint("TOPLEFT", K.PAD, -110)
    K.grid = grid
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.empty:SetPoint("TOP", grid, "TOP", 0, -20)

    f:SetScript("OnShow", function()
        K.Layout()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_OPEN) end
    end)
    f:SetScript("OnHide", function()
        GameTooltip:Hide()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_CLOSE) end
    end)
end

-- Place des cases selon l'onglet. Hors combat (cases sécurisées) ; en combat, seulement l'image.
function K.Layout()
    local f = K.frame
    if not f then return end
    if InCombatLockdown() then
        K.pending = true
        K.Refresh()
        return
    end
    K.pending = nil
    local n = 0
    local cols = K.COLS
    local step = K.SIZE + K.GAP
    local total, free = 0, 0
    for _, bag in ipairs(Bags()) do
        local slots = NumSlots(bag)
        total = total + slots
        free = free + Free(bag)
        for slot = 1, slots do
            local _, _, quality, itemID = Info(bag, slot)
            local fam = itemID and Family(itemID, quality) or nil
            if K.filter == "all" or fam == K.filter then
                n = n + 1
                local b = K.buttons[n] or K.NewButton(n)
                b.bag, b.slot = bag, slot
                b:SetAttribute("item", bag .. " " .. slot)
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", ((n - 1) % cols) * step, -math.floor((n - 1) / cols) * step)
                b:Show()
                K.Paint(b)
            end
        end
    end
    for i = n + 1, #K.buttons do
        K.buttons[i]:Hide()
        K.buttons[i].bag = nil
    end
    K.shown = n
    local rows = math.max(1, math.ceil(n / cols))
    local gridW = cols * step - K.GAP
    K.grid:SetSize(gridW, rows * step)
    local width = math.max(gridW, f.tabsWidth or 0) + K.PAD * 2
    f:SetSize(width, 110 + rows * step + K.PAD)
    f.empty:SetText(n == 0 and "Rien ici." or "")
    -- Toujours entière à l'écran (téléphone en paysage) ; à sa place, ou au centre.
    local scale = math.min(1, UIParent:GetHeight() * .92 / f:GetHeight(), UIParent:GetWidth() * .9 / width)
    f:SetScale(scale)
    f:ClearAllPoints()
    local pos = DB().sacPos
    if pos then
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 10)
    end
    f.free:SetText(string.format("%d places libres sur %d", free, total))
    K.Money()
    for _, t in ipairs(f.tabs) do t:Paint(t.key == K.filter) end
    f.sell:SetShown(MerchantFrame and MerchantFrame:IsShown() or false)
end

-- Ce qui change souvent (nombre, recharge, objet pris) : seulement l'image des cases.
function K.Refresh()
    if not K.frame or not K.frame:IsShown() then return end
    for i = 1, K.shown or 0 do
        local b = K.buttons[i]
        if b and b.bag then K.Paint(b) end
    end
    K.Money()
end

function K.Money()
    if K.frame and GetMoney then
        local m = GetMoney()
        if GetCoinTextureString then K.frame.money:SetText(GetCoinTextureString(m)) else K.frame.money:SetText(math.floor(m / 10000) .. " po") end
    end
end

function K.SetFilter(key)
    if InCombatLockdown() then Say("les onglets du sac changent hors combat.") return end
    K.filter = key
    K.Layout()
end

function K.Sort()
    local f = CC.SortBags or SortBags
    if f then pcall(f) else Say("ce jeu ne sait pas trier les sacs.") end
end

-- Chez un marchand : vend toute la camelote grise (12 objets à la fois, comme le rachat du marchand).
function K.SellJunk()
    if not (MerchantFrame and MerchantFrame:IsShown()) then return end
    local use = CC.UseContainerItem or UseContainerItem
    local sold = 0
    for _, bag in ipairs(Bags()) do
        for slot = 1, NumSlots(bag) do
            local _, _, quality, itemID, _, locked, noValue = Info(bag, slot)
            if itemID and quality == 0 and not noValue and not locked and sold < 12 then
                pcall(use, bag, slot)
                sold = sold + 1
            end
        end
    end
    if sold == 0 then Say("pas de camelote à vendre.") else Say(sold .. " objet(s) gris vendu(s).") end
end

-- ===== À la place des sacs du jeu (hors combat) =================================================
local function BlizzardBags()
    local list = {}
    if _G.ContainerFrameCombinedBags then list[#list + 1] = _G.ContainerFrameCombinedBags end
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
        local c = _G["ContainerFrame" .. i]
        if c then list[#list + 1] = c end
    end
    return list
end
local function HideBlizzard()
    for _, c in ipairs(BlizzardBags()) do
        if c:IsShown() then pcall(c.Hide, c) end
    end
end
-- want : true ouvrir, false fermer, nil basculer. Une seule fois par image (le jeu appelle
-- plusieurs de ces fonctions d'un coup quand on ouvre tous les sacs).
function K.Want(want)
    if not K.On() or InCombatLockdown() then return end
    if not K.frame then K.Build() end
    if not K.frame then return end
    local now = GetTime()
    if K.lastAt == now and want == nil then return end
    K.lastAt = now
    HideBlizzard()
    if want == nil then want = not K.frame:IsShown() end
    if want then K.frame:Show() else K.frame:Hide() end
end

function K.Hook()
    if K.hooked then return end
    K.hooked = true
    for _, name in ipairs({"ToggleAllBags", "ToggleBackpack", "ToggleBag"}) do
        if type(_G[name]) == "function" then hooksecurefunc(name, function() K.Want(nil) end) end
    end
    for _, name in ipairs({"OpenAllBags", "OpenBackpack", "OpenBag"}) do
        if type(_G[name]) == "function" then hooksecurefunc(name, function() K.Want(true) end) end
    end
    for _, name in ipairs({"CloseAllBags", "CloseBackpack"}) do
        if type(_G[name]) == "function" then
            hooksecurefunc(name, function()
                if K.frame and K.frame:IsShown() and not InCombatLockdown() then K.frame:Hide() end
            end)
        end
    end
end

-- /stsac : ouvrir ou fermer le sac tactile ; /stsac off : revenir aux sacs du jeu.
SLASH_STREAMINGTOUCHSAC1 = "/stsac"
SlashCmdList.STREAMINGTOUCHSAC = function(arg)
    arg = (arg or ""):lower()
    if arg:find("off") then
        DB().sacOff = true
        if K.frame and not InCombatLockdown() then K.frame:Hide() end
        Say("sacs du jeu remis. /stsac on pour le sac tactile.")
    elseif arg:find("on") then
        DB().sacOff = nil
        Say("sac tactile activé.")
    else
        if InCombatLockdown() then Say("le sac tactile s'ouvre hors combat.") return end
        DB().sacOff = nil
        K.Want(nil)
    end
end

K.events = CreateFrame("Frame")
for _, ev in ipairs({"PLAYER_LOGIN", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "ITEM_LOCK_CHANGED",
    "PLAYER_MONEY", "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED"}) do
    pcall(K.events.RegisterEvent, K.events, ev)
end
K.events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        K.Hook()
        C_Timer.After(1, function() if not InCombatLockdown() then K.Build() end end)
    elseif event == "BAG_UPDATE_DELAYED" or event == "BAG_UPDATE" then
        if K.frame and K.frame:IsShown() then
            if K.filter ~= "all" or event == "BAG_UPDATE_DELAYED" then K.Layout() else K.Refresh() end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if K.pending and K.frame and K.frame:IsShown() then K.Layout() end
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" then
        if K.frame and K.frame.sell then
            K.frame.sell:SetShown(event == "MERCHANT_SHOW")
        end
    else
        K.Refresh()
    end
end)
