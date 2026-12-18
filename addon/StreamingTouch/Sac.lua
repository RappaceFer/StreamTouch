-- Sac tactile : tous les sacs dans une grande fenêtre faite pour le doigt.
--   Grandes cases, bord à la couleur de la qualité, onglets (Tout, Équipement, Consommables, Quête,
--   Métiers, Camelote), place libre et or en haut, boutons « Trier » et « Vendre le gris » (chez un marchand).
--   Chaque case est une vraie case de sac du jeu : les clics sont exactement ceux de Blizzard.
-- 3.0.1 : la banque a sa propre fenêtre, à gauche du sac (les deux ouverts côte à côte chez le banquier), et
--   les deux fenêtres sont en verre fumé : fond sombre très transparent, on voit le jeu derrière.
-- En combat, les sacs du jeu s'ouvrent comme d'habitude (un addon ne peut pas ouvrir sa fenêtre sécurisée).
local _, addon = ...
local pcall = addon.pcall or pcall
if not addon or not addon.enabled then return end

local K = {SIZE = 50, GAP = 7, COLS = 10, PAD = 16}
addon.sac = K

local WHITE, CIRCLE = "Interface\\Buttons\\WHITE8X8", (addon.CIRCLE or "Interface\\CharacterFrame\\TempPortraitAlphaMask")
local function Say(text) addon.Say(text) end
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
-- La banque : sa grande case (-1), puis ses sacs (juste après ceux qu'on porte).
local function BankBags()
    local list = {BANK_CONTAINER or -1}
    local first = (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) + 1
    for bag = first, first + (NUM_BANKBAGSLOTS or 6) - 1 do list[#list + 1] = bag end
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
        if t.SetSnapToPixelGrid then pcall(t.SetSnapToPixelGrid, t, false) end
        if t.SetTexelSnappingBias then pcall(t.SetTexelSnappingBias, t, 0) end
        box.parts[#box.parts + 1] = t
        return t
    end
    local mid = piece(WHITE)
    mid:SetPoint("TOPLEFT", inset + radius - 1, -inset)
    mid:SetPoint("BOTTOMRIGHT", -inset - radius + 1, inset)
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
local function TC(key) return addon.TC(key) end

-- Verre fumé : les couleurs des deux fenêtres.
local GLASS = {
    -- 4.0.1 : plus opaque (avant .46) : le chat et le décor ne se lisent plus à travers la fenêtre.
    shadow = {0, 0, 0, .35}, edge = {.92, .78, .5, .6}, back = {.015, .02, .035, .9}, head = {.05, .06, .1, .75},
    cell = {.12, .13, .19, .55}, cellIn = {.02, .025, .04, .7}, emptyEdge = {.75, .7, .6, .3},
}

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

-- 4.1.0 : les couleurs du verre selon le style des cadres.
function K.Peindre(f)
    if not f then return end
    local U = addon.unites
    local fond = U and U.Fond and U.Fond() or "dore"
    local op = (U and U.Config and math.max(.1, math.min(1, tonumber(U.Config().opacite) or .5))) or 1
    local sh, ed, bk, hd = GLASS.shadow, GLASS.edge, GLASS.back, GLASS.head
    if fond == "pixel" then
        sh, ed, bk, hd = {0, 0, 0, 0}, {0, 0, 0, 1}, {.03, .035, .05, .92}, {.08, .09, .12, .9}
    elseif fond == "transparent" then
        -- Le fond s'efface, mais pas trop : les objets du sac doivent rester lisibles.
        local a = math.max(.3, op)
        sh, ed, bk, hd = {0, 0, 0, 0}, {ed[1], ed[2], ed[3], .3}, {bk[1], bk[2], bk[3], .9 * a}, {hd[1], hd[2], hd[3], .75 * a}
    end
    if f.gShadow then f.gShadow:SetColor(unpack(sh)) end
    if f.gEdge then f.gEdge:SetColor(unpack(ed)) end
    if f.gBack then f.gBack:SetColor(unpack(bk)) end
    if f.gHead then f.gHead:SetColor(unpack(hd)) end
end

-- ===== Une fenêtre (le sac, ou la banque) =========================================================
local W = {}
W.__index = W
local function NewWindow(kind)
    local w = setmetatable({kind = kind, buttons = {}, parents = {}, filter = "all"}, W)
    w.prefix = kind == "bank" and "StreamingTouchBanque" or "StreamingTouchSac"
    return w
end
function W:Bags() return self.kind == "bank" and BankBags() or Bags() end

-- Chaque case est une vraie case de sac du jeu (le modèle de Blizzard), rangée sous un cadre qui porte le
-- numéro du sac : clic = prendre / poser, clic droit = utiliser / équiper / vendre / ranger à la banque.
function W:BagParent(bag)
    local p = self.parents[bag]
    if not p then
        p = CreateFrame("Frame", nil, self.grid)
        p:SetID(bag)
        p:SetAllPoints(self.grid)
        p.IsCombinedBagContainer = function() return false end
        p.GetBagID = function(s) return s:GetID() end
        self.parents[bag] = p
    end
    return p
end
local BLIZZ_ART = {"IconBorder", "IconOverlay", "IconOverlay2", "NewItemTexture", "BattlepayItemTexture", "flash",
    "JunkIcon", "UpgradeIcon", "Count", "searchOverlay", "ExtendedSlot", "ItemContextOverlay", "BagIndicator",
    "IconQuestTexture", "Stock", "Cooldown"}
function W:BlizzButton(n)
    local name = self.prefix .. "Case" .. n
    local parent = self:BagParent(self.kind == "bank" and (BANK_CONTAINER or -1) or 0)
    for _, kind in ipairs({"ItemButton", "Button"}) do
        local ok, b = pcall(CreateFrame, kind, name, parent, "ContainerFrameItemButtonTemplate")
        if ok and b then
            for _, key in ipairs(BLIZZ_ART) do
                local r = b[key] or _G[name .. key]
                if r and r.SetAlpha then pcall(r.SetAlpha, r, 0) end
            end
            local icon = b.icon or _G[name .. "IconTexture"]
            if icon then icon:SetAlpha(0) end
            local nt = b.GetNormalTexture and b:GetNormalTexture()
            if nt then nt:SetAlpha(0) end
            local count = _G[name .. "Count"]
            if count then count:SetAlpha(0) end
            b.stBlizz = true
            b:HookScript("OnEnter", function(s)
                if s.bag ~= (BANK_CONTAINER or -1) or not BankButtonIDToInvSlotID then return end
                local ok2, inv = pcall(BankButtonIDToInvSlotID, s.slot)
                if not ok2 or not inv then return end
                GameTooltip:SetOwner(s, "ANCHOR_LEFT")
                pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", inv)
                GameTooltip:Show()
            end)
            return b
        end
    end
end
function W:NewButton(n)
    local b = self:BlizzButton(n)
    if not b then
        b = CreateFrame("Button", self.prefix .. "Case" .. n, self.grid, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp")
        b:RegisterForDrag("LeftButton")
        b:SetAttribute("type2", "item")
        b:SetScript("OnEnter", function(s) K.Tip(s) end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() if ShoppingTooltip1 then ShoppingTooltip1:Hide() end end)
        b:SetScript("OnDragStart", function(s) K.Pickup(s) end)
        b:SetScript("OnReceiveDrag", function(s) K.Pickup(s) end)
        b:HookScript("OnClick", function(s, button) if button == "LeftButton" then K.Pickup(s) end end)
    end
    b:SetSize(K.SIZE, K.SIZE)
    b.back = RoundBox(b, "BACKGROUND", 0, 9, 0)
    b.back:SetColor(unpack(GLASS.cell))
    b.edge = RoundBox(b, "BACKGROUND", 1, 9, 0)
    b.edge:SetColor(0, 0, 0, 0)
    b.inner = RoundBox(b, "BACKGROUND", 2, 7.5, 2)
    b.inner:SetColor(unpack(GLASS.cellIn))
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
    b:HookScript("OnMouseDown", function(s) s.icon:SetVertexColor(.6, .6, .6) end)
    b:HookScript("OnMouseUp", function(s) K.Tint(s) end)
    self.buttons[n] = b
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
        b:SetAlpha(.7)
    end
    b.count:SetText((count and count > 1) and count or "")
    local r, g, bl = QualityColor(quality)
    if r then b.edge:SetColor(r, g, bl, .95)
    elseif icon then b.edge:SetColor(.35, .33, .3, .45)
    else b.edge:SetColor(unpack(GLASS.emptyEdge)) end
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

function W:Build()
    if self.frame or InCombatLockdown() then return end
    local G = addon.settings
    local bank = self.kind == "bank"
    local f = CreateFrame("Frame", self.prefix, UIParent, "SecureHandlerShowHideTemplate")
    self.frame = f
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:Hide()
    -- 4.1.0 : gardés pour être repeints selon le style des cadres (Doré, Pixel, Transparent).
    f.gShadow = RoundBox(f, "BACKGROUND", -8, 26, -6)
    f.gEdge = RoundBox(f, "BACKGROUND", -7, 22, 0)
    f.gBack = RoundBox(f, "BACKGROUND", -6, 20.5, 1.5)
    K.Peindre(f)
    f:HookScript("OnShow", function(self) K.Peindre(self) end)

    -- Bandeau : titre, place libre, or. On le glisse pour déplacer la fenêtre.
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", 8, -8)
    head:SetPoint("TOPRIGHT", -8, -8)
    head:SetHeight(50)
    head:EnableMouse(true)
    head:RegisterForDrag("LeftButton")
    local win = self
    local function DragStart()
        if InCombatLockdown() then return end
        f:StartMoving()
        if addon.Grille then pcall(addon.Grille, true) end
    end
    local function DragStop()
        f:StopMovingOrSizing()
        f:SetUserPlaced(false)
        if addon.Grille then pcall(addon.Grille, false) end
        local x, y = f:GetCenter()
        -- 4.1.0 : aimant au lâcher (en points de l'écran, puis remis dans l'échelle du sac).
        if x and addon.Coller then
            local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local sx, sy = addon.Coller(f, x * k, y * k)
            x, y = sx / k, sy / k
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
        end
        local key = bank and "banquePos" or (K.bankOpen and "sacBanquePos" or "sacPos")
        if x then DB()[key] = {x = x, y = y} end
        win.moved = true
    end
    if addon.Aimant then addon.Aimant(f) end
    head:SetScript("OnDragStart", DragStart)
    head:SetScript("OnDragStop", DragStop)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", DragStart)
    f:SetScript("OnDragStop", DragStop)
    f.gHead = RoundBox(head, "BACKGROUND", 0, 16, 0)
    K.Peindre(f)
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(bank and "Interface\\Icons\\INV_Misc_Bag_10_Blue" or "Interface\\Icons\\INV_Misc_Bag_08")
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
    f.title:SetText(bank and "Banque" or "Sacs")
    f.title:SetTextColor(unpack(th.title))
    f.title:SetShadowOffset(1, -1)
    f.title:SetPoint("TOPLEFT", 52, -8)
    f.free = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.free:SetTextColor(unpack(th.sub))
    f.free:SetShadowOffset(1, -1)
    f.free:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
    f.money = head:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.money:SetShadowOffset(1, -1)
    f.money:SetPoint("RIGHT", -150, 0)
    f.money:SetShown(not bank)

    -- Croix : sécurisée, elle ferme aussi en combat. Échap aussi.
    local close = CreateFrame("Button", self.prefix .. "Fermer", head, "SecureHandlerClickTemplate")
    close:SetSize(32, 32)
    close:SetPoint("RIGHT", -8, 0)
    close:RegisterForClicks("AnyUp")
    close:SetFrameRef("sac", f)
    close:SetAttribute("_onclick", [=[ self:GetFrameRef("sac"):Hide() ]=])
    RoundBox(close, "BACKGROUND", 1, 16, 0):SetColor(unpack(GLASS.edge))
    RoundBox(close, "BACKGROUND", 2, 14.5, 1.5):SetColor(.38, .07, .07, .85)
    close.x = close:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    close.x:SetText("X")
    close.x:SetTextColor(1, .9, .8)
    close.x:SetPoint("CENTER", 0, 1)
    f:SetAttribute("_onshow", ([=[
        self:ClearBindings()
        self:SetBindingClick(true, "ESCAPE", "%s")
    ]=]):format(self.prefix .. "Fermer"))
    f:SetAttribute("_onhide", [=[ self:ClearBindings() ]=])

    f.sort = G.Pill(head, 92, 30, "Trier", function() win:Sort() end, "Interface\\Icons\\INV_Misc_Note_04")
    f.sort:SetPoint("RIGHT", close, "LEFT", -8, 0)
    if not bank then
        f.sell = G.Pill(head, 150, 30, "Vendre le gris", function() K.SellJunk() end, "Interface\\Icons\\INV_Misc_Coin_02")
        f.sell:SetPoint("RIGHT", f.sort, "LEFT", -8, 0)
        f.sell:Hide()
    end

    -- Onglets.
    f.tabs = {}
    local x = 0
    for i, flt in ipairs(K.FILTERS) do
        local w = #flt[2] * 7 + 46
        local b = G.Pill(f, w, 32, flt[2], function() win:SetFilter(flt[1]) end, "Interface\\Icons\\" .. flt[3])
        b:SetPoint("TOPLEFT", K.PAD + x, -66)
        b.key = flt[1]
        f.tabs[i] = b
        x = x + w + 6
    end
    f.tabsWidth = x - 6

    local grid = CreateFrame("Frame", nil, f)
    grid:SetPoint("TOPLEFT", K.PAD, -110)
    self.grid = grid
    if bank then
        -- 3.0.2 : sous les cases, les emplacements de sacs de la banque (ceux du jeu, posés ici) et l'achat.
        f.slotsTitle = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.slotsTitle:SetText("Sacs de la banque")
        f.slotsTitle:SetShadowOffset(1, -1)
        f.slotsRow = CreateFrame("Frame", nil, f)
        f.slotsRow:SetSize(10, 44)
        f.buy = G.Pill(f, 260, 34, "Acheter un emplacement", function() K.BuySlot() end, "Interface\\Icons\\INV_Misc_Coin_01")
        f.buyCost = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.buyCost:SetShadowOffset(1, -1)
    end
    f.empty = f:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    f.empty:SetPoint("TOP", grid, "TOP", 0, -20)

    f:SetScript("OnShow", function()
        win:Layout()
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_OPEN then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_OPEN) end
    end)
    f:SetScript("OnHide", function()
        GameTooltip:Hide()
        -- Fermer l'une des deux fenêtres chez le banquier ferme la banque.
        if K.bankOpen and CloseBankFrame then pcall(CloseBankFrame) end
        if PlaySound and SOUNDKIT and SOUNDKIT.IG_BACKPACK_CLOSE then pcall(PlaySound, SOUNDKIT.IG_BACKPACK_CLOSE) end
    end)
end

-- Où se met la fenêtre : chez le banquier, la banque à gauche du milieu et le sac à droite ;
-- sinon à la place où on l'a glissée, ou au centre.
function W:Place()
    local f = self.frame
    f:ClearAllPoints()
    local moved = DB()[self.kind == "bank" and "banquePos" or (K.bankOpen and "sacBanquePos" or "sacPos")]
    if K.bankOpen and moved then
        f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", moved.x, moved.y)
        return
    end
    if K.bankOpen then
        if self.kind == "bank" then f:SetPoint("RIGHT", UIParent, "CENTER", -8 / f:GetScale(), 10)
        else f:SetPoint("LEFT", UIParent, "CENTER", 8 / f:GetScale(), 10) end
        return
    end
    local pos = DB()[self.kind == "bank" and "banquePos" or "sacPos"]
    if pos then f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos.x, pos.y)
    else f:SetPoint("CENTER", UIParent, "CENTER", 0, 10) end
end

-- Place des cases selon l'onglet. Hors combat (cases sécurisées) ; en combat, seulement l'image.
function W:Layout()
    local f = self.frame
    if not f then return end
    if InCombatLockdown() then
        self.pending = true
        self:Refresh()
        return
    end
    self.pending = nil
    local n = 0
    local cols = K.COLS
    local step = K.SIZE + K.GAP
    local total, free = 0, 0
    for _, bag in ipairs(self:Bags()) do
        local slots = NumSlots(bag)
        total = total + slots
        free = free + Free(bag)
        for slot = 1, slots do
            local _, _, quality, itemID = Info(bag, slot)
            local fam = itemID and Family(itemID, quality) or nil
            if self.filter == "all" or fam == self.filter then
                n = n + 1
                local b = self.buttons[n] or self:NewButton(n)
                b.bag, b.slot = bag, slot
                if b.stBlizz then
                    b:SetParent(self:BagParent(bag))
                    b:SetID(slot)
                else
                    b:SetAttribute("item", bag .. " " .. slot)
                end
                b:ClearAllPoints()
                b:SetPoint("TOPLEFT", self.grid, "TOPLEFT", ((n - 1) % cols) * step, -math.floor((n - 1) / cols) * step)
                b:Show()
                K.Paint(b)
            end
        end
    end
    for i = n + 1, #self.buttons do
        self.buttons[i]:Hide()
        self.buttons[i].bag = nil
    end
    self.shown = n
    local rows = math.max(1, math.ceil(n / cols))
    local gridW = cols * step - K.GAP
    self.grid:SetSize(gridW, rows * step)
    local width = math.max(gridW, f.tabsWidth or 0) + K.PAD * 2
    local extra = (self.kind == "bank") and K.BankSlots(self, rows * step) or K.BagSlots(self, rows * step)
    f:SetSize(width, 110 + rows * step + K.PAD + extra)
    f.empty:SetText(n == 0 and "Rien ici." or "")
    -- Toujours entière à l'écran ; chez le banquier, chacune tient dans une moitié.
    local maxW = K.bankOpen and .48 or .9
    local taille = math.max(.6, math.min(1.4, tonumber(DB().sacTaille) or 1))
    local scale = math.min(taille, UIParent:GetHeight() * .9 / f:GetHeight(), UIParent:GetWidth() * maxW / width)
    f:SetScale(scale)
    self:Place()
    f.free:SetText(string.format("%d places libres sur %d", free, total))
    self:Money()
    for _, t in ipairs(f.tabs) do t:Paint(t.key == self.filter) end
    if f.sell then f.sell:SetShown(MerchantFrame and MerchantFrame:IsShown() or false) end
end

-- Ce qui change souvent (nombre, recharge, objet pris) : seulement l'image des cases.
function W:Refresh()
    if not self.frame or not self.frame:IsShown() then return end
    for i = 1, self.shown or 0 do
        local b = self.buttons[i]
        if b and b.bag then K.Paint(b) end
    end
    self:Money()
end
function W:Money()
    local f = self.frame
    if f and f.money and GetMoney and self.kind ~= "bank" then
        local m = GetMoney()
        if GetCoinTextureString then f.money:SetText(GetCoinTextureString(m)) else f.money:SetText(math.floor(m / 10000) .. " po") end
    end
end
function W:SetFilter(key)
    if InCombatLockdown() then Say("les onglets du sac changent hors combat.") return end
    self.filter = key
    self:Layout()
end
function W:Sort()
    local f = CC.SortBags or SortBags
    if self.kind == "bank" then f = CC.SortBankBags or SortBankBags end
    if f then pcall(f) else Say("ce jeu ne sait pas trier les sacs.") end
end

-- La banque : ses emplacements de sacs (les vrais boutons du jeu, déplacés dans notre fenêtre le temps de la
-- banque) et le bouton d'achat d'un emplacement, qui disparaît quand tout est acheté. Rend la hauteur ajoutée.
local function BankBagButtons()
    local list = {}
    for i = 1, (NUM_BANKBAGSLOTS or 6) do
        local b = _G["BankFrameBag" .. i]
            or (_G.BankSlotsFrame and _G.BankSlotsFrame["Bag" .. i])
        if b then list[#list + 1] = b end
    end
    return list
end
local function TabBank()
    return C_Bank and C_Bank.FetchNextPurchasableBankTabData and Enum and Enum.BankType and Enum.BankType.Character
end
function K.BankTabs(w, gridH)
    local f = w.frame
    local bt = Enum.BankType.Character
    local top = -110 - gridH - 10
    f.slotsTitle:SetText("Onglets de la banque")
    f.slotsTitle:ClearAllPoints()
    f.slotsTitle:SetPoint("TOPLEFT", K.PAD, top)
    f.slotsRow:ClearAllPoints()
    f.slotsRow:SetPoint("TOPLEFT", K.PAD, top - 20)
    -- 3.0.16 : les onglets comme la rangée « Sacs équipés » : case, icône, nombre de places, nom au toucher.
    f.tabIcons = f.tabIcons or {}
    local ok, data = pcall(C_Bank.FetchPurchasedBankTabData, bt)
    data = ok and type(data) == "table" and data or {}
    local first = (Enum.BagIndex and Enum.BagIndex.CharacterBankTab_1) or 6
    for i = 1, math.max(#data, #f.tabIcons) do
        local b = f.tabIcons[i]
        if not b and data[i] then
            b = CreateFrame("Button", nil, f.slotsRow)
            b:SetSize(42, 42)
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            b.bg:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")
            b.bg:SetTexCoord(.15, .85, .15, .85)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetPoint("TOPLEFT", 3, -3)
            b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
            b.icon:SetTexCoord(.07, .93, .07, .93)
            b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            b.count:SetPoint("BOTTOMRIGHT", -2, 2)
            b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(self.name or "Onglet")
                if self.slots then GameTooltip:AddLine(self.slots .. " places", 1, 1, 1) end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.tabIcons[i] = b
        end
        if b then
            local d = data[i]
            if d then
                b:ClearAllPoints()
                b:SetPoint("LEFT", f.slotsRow, "LEFT", (i - 1) * 50, 0)
                -- 4.0.1 : un onglet sans icône choisie (point d'interrogation du jeu) prend celle d'un sac.
            local ic = d.icon
            if not ic or ic == 0 or ic == 134400 or ic == "" then ic = "Interface\\Icons\\INV_Misc_Bag_08" end
            b.icon:SetTexture(ic)
                b.name = d.name
                local bag = d.ID or (first + i - 1)
                local okN, n = pcall((C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots, bag)
                b.slots = okN and n or nil
                b.count:SetText(b.slots and b.slots > 0 and b.slots or "")
                b:Show()
            else
                b:Hide()
            end
        end
    end
    local full = false
    if C_Bank.HasMaxBankTabs then
        local ok2, v = pcall(C_Bank.HasMaxBankTabs, bt)
        full = ok2 and v and true or false
    end
    f.buy:ClearAllPoints()
    f.buy:SetPoint("TOPLEFT", K.PAD + #data * 50 + 12, top - 22)
    f.buyCost:ClearAllPoints()
    f.buyCost:SetPoint("LEFT", f.buy, "RIGHT", 10, 0)
    local nextTab
    if not full then
        local ok3, d = pcall(C_Bank.FetchNextPurchasableBankTabData, bt)
        nextTab = ok3 and type(d) == "table" and d or nil
    end
    if nextTab then
        if f.buy.text then f.buy.text:SetText("Acheter un onglet (" .. (#data + 1) .. ")") end
        local cost = nextTab.tabCost
        f.buyCost:SetText(cost and GetCoinTextureString and GetCoinTextureString(cost) or "")
        f.buy:Show()
        f.buyCost:Show()
    else
        f.buy:Hide()
        f.buyCost:Hide()
    end
    return 72
end
function K.BankSlots(w, gridH)
    local f = w.frame
    if not f.slotsRow then return 0 end
    if TabBank() then return K.BankTabs(w, gridH) end
    local top = -110 - gridH - 10
    f.slotsTitle:ClearAllPoints()
    f.slotsTitle:SetPoint("TOPLEFT", K.PAD, top)
    f.slotsRow:ClearAllPoints()
    f.slotsRow:SetPoint("TOPLEFT", K.PAD, top - 20)
    local buttons = BankBagButtons()
    for i, b in ipairs(buttons) do
        if not b.stHome then b.stHome = {b:GetParent(), {b:GetPoint(1)}} end
        pcall(function()
            b:SetParent(f.slotsRow)
            b:ClearAllPoints()
            b:SetPoint("LEFT", f.slotsRow, "LEFT", (i - 1) * 46, 0)
            b:SetSize(40, 40)
            b:SetFrameLevel(f:GetFrameLevel() + 5)
            b:Show()
        end)
    end
    local slots, full = 0, true
    if GetNumBankSlots then
        local ok, n, isFull = pcall(GetNumBankSlots)
        if ok then slots, full = n or 0, isFull and true or false end
    end
    f.buy:ClearAllPoints()
    f.buy:SetPoint("TOPLEFT", K.PAD + math.max(1, #buttons) * 46 + 12, top - 22)
    f.buyCost:ClearAllPoints()
    f.buyCost:SetPoint("LEFT", f.buy, "RIGHT", 10, 0)
    if not full and GetBankSlotCost then
        local ok, cost = pcall(GetBankSlotCost, slots)
        f.buyCost:SetText(ok and cost and GetCoinTextureString and GetCoinTextureString(cost) or "")
        f.buy:Show()
        f.buyCost:Show()
    else
        f.buy:Hide()
        f.buyCost:Hide()
    end
    return 72
end
-- Les boutons de sacs de la banque retournent dans la fenêtre du jeu quand la banque se ferme.
function K.BankSlotsHome()
    for _, b in ipairs(BankBagButtons()) do
        if b.stHome then
            pcall(function()
                b:SetParent(b.stHome[1])
                b:ClearAllPoints()
                local pt = b.stHome[2]
                if pt[1] then b:SetPoint(unpack(pt)) end
            end)
            b.stHome = nil
        end
    end
end
function K.BuySlot()
    if InCombatLockdown() then addon.CombatHint() return end
    if TabBank() then
        local bt = Enum.BankType.Character
        if StaticPopupDialogs and StaticPopupDialogs.CONFIRM_BUY_BANK_TAB and StaticPopup_Show then
            StaticPopup_Show("CONFIRM_BUY_BANK_TAB", nil, nil, {bankType = bt})
        elseif C_Bank.PurchaseBankTab then
            pcall(C_Bank.PurchaseBankTab, bt)
        end
        return
    end
    if StaticPopupDialogs and StaticPopupDialogs.CONFIRM_BUY_BANK_SLOT and StaticPopup_Show then
        StaticPopup_Show("CONFIRM_BUY_BANK_SLOT")
    elseif PurchaseSlot then
        pcall(PurchaseSlot)
    end
end

-- Les deux fenêtres.
local bags, bankWin = NewWindow("bags"), NewWindow("bank")
K.bags, K.bank = bags, bankWin
function K.Build()
    bags:Build()
    K.frame = bags.frame
end
function K.Layout() bags:Layout() end
function K.Refresh() bags:Refresh() bankWin:Refresh() end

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
-- want : true ouvrir, false fermer, nil basculer. Le jeu appelle plusieurs de ces fonctions d'un coup :
-- on note les demandes et on décide une seule fois, à l'image suivante. Une bascule l'emporte.
function K.Want(want)
    if not K.On() then return end
    HideBlizzard()
    if InCombatLockdown() then
        -- Le bouton Sacs du jeu (micro-menu) : en combat, seule la touche (bouton sécurisé) ouvre le nôtre.
        if not K.toggle then addon.CombatHint("Streaming Touch : sac hors combat") end
        return
    end
    K.req = K.req or {}
    if want == nil then K.req.toggle = true elseif want then K.req.open = true else K.req.close = true end
    if K.reqPending then return end
    K.reqPending = true
    C_Timer.After(0, function() pcall(K.Resolve) end)
end
function K.Resolve()
    K.reqPending = nil
    local r = K.req or {}
    K.req = nil
    if not K.On() or InCombatLockdown() then return end
    K.Build()
    if not K.frame then return end
    HideBlizzard()
    local want
    if r.toggle then want = not K.frame:IsShown()
    elseif r.close then want = false
    elseif r.open then want = true
    else return end
    -- Chez le banquier, le sac ne se ferme pas tout seul (le jeu ferme les sacs en ouvrant la banque).
    if not want and K.bankOpen and not r.toggle then return end
    if want then K.frame:Show() else K.frame:Hide() end
end

function K.HideBlizzBank()
    local bf = _G.BankFrame
    if not bf or not K.bankOpen or InCombatLockdown() then return end
    pcall(function()
        bf:SetAlpha(0)
        bf:ClearAllPoints()
        bf:SetPoint("TOPRIGHT", UIParent, "TOPLEFT", -4000, 0)
    end)
end

function K.Hook()
    if type(UpdateUIPanelPositions) == "function" then
        hooksecurefunc("UpdateUIPanelPositions", function() if K.bankOpen then pcall(K.HideBlizzBank) end end)
    end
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
                if K.bankOpen then return end
                if K.frame and K.frame:IsShown() and not InCombatLockdown() then K.frame:Hide() end
            end)
        end
    end
end


-- 4.0.0 : la touche Sacs (et Sac à dos) ouvre et ferme le sac tactile même en combat : un bouton sécurisé
-- prend ces touches (raccourci prioritaire posé hors combat) et montre ou cache la fenêtre lui-même.
function K.SecureToggle()
    if K.toggle or InCombatLockdown() or not bags.frame then return end
    local t = CreateFrame("Button", "StreamingTouchSacBascule", UIParent, "SecureHandlerClickTemplate")
    t:RegisterForClicks("AnyDown")
    t:SetFrameRef("sac", bags.frame)
    t:SetAttribute("_onclick", [=[
        local f = self:GetFrameRef("sac")
        if f:IsShown() then f:Hide() else f:Show() end
    ]=])
    K.toggle = t
    K.BindToggle()
end
function K.BindToggle()
    local t = K.toggle
    if not t then return end
    if InCombatLockdown() then addon.AfterCombat("sacTouches", K.BindToggle) return end
    ClearOverrideBindings(t)
    if not K.On() then return end
    for _, action in ipairs({"OPENALLBAGS", "TOGGLEBACKPACK"}) do
        for _, key in ipairs({GetBindingKey(action)}) do
            if key then SetOverrideBindingClick(t, true, key, t:GetName()) end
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
        K.BindToggle()
        Say("sacs du jeu remis. /stsac on pour le sac tactile.")
    elseif arg:find("on") then
        DB().sacOff = nil
        K.BindToggle()
        Say("sac tactile activé.")
    elseif arg:find("reset") then
        DB().sacPos, DB().banquePos, DB().sacBanquePos = nil, nil, nil
        if not InCombatLockdown() then bags:Layout() bankWin:Layout() end
        Say("sac et banque remis au centre.")
    else
        if InCombatLockdown() then Say("le sac tactile s'ouvre hors combat.") return end
        DB().sacOff = nil
        K.Want(nil)
    end
end

K.events = CreateFrame("Frame")
for _, ev in ipairs({"PLAYER_LOGIN", "BAG_UPDATE", "BAG_UPDATE_DELAYED", "BAG_UPDATE_COOLDOWN", "ITEM_LOCK_CHANGED",
    "PLAYER_MONEY", "MERCHANT_SHOW", "MERCHANT_CLOSED", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "BANKFRAME_OPENED", "BANKFRAME_CLOSED", "PLAYERBANKSLOTS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED", "UPDATE_BINDINGS"}) do
    pcall(K.events.RegisterEvent, K.events, ev)
end
pcall(K.events.RegisterEvent, K.events, "PLAYERBANKBAGSLOTS_CHANGED")
pcall(K.events.RegisterEvent, K.events, "BANK_TABS_CHANGED")
pcall(K.events.RegisterEvent, K.events, "BANK_TAB_SETTINGS_UPDATED")
local function Shown(w) return w.frame and w.frame:IsShown() end
function K.BankOpened()
    K.Build()
    bankWin:Build()
    K.HideBlizzBank()
    C_Timer.After(0, function() pcall(K.HideBlizzBank) end)
    K.bagsByBank = not Shown(bags)
    if Shown(bankWin) then bankWin:Layout() else bankWin.frame:Show() end
    if Shown(bags) then bags:Layout() else bags.frame:Show() end
end
K.events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        if not DB().sacBackV319 then
            DB().sacBackV319 = true
            DB().sacOff = nil
        end
        K.Hook()
        C_Timer.After(1, function()
            addon.AfterCombat("sacConstruit", function() K.Build() K.SecureToggle() end)
        end)
    elseif event == "BAG_UPDATE_DELAYED" or event == "BAG_UPDATE" then
        for _, w in ipairs({bags, bankWin}) do
            if Shown(w) then
                if w.filter ~= "all" or event == "BAG_UPDATE_DELAYED" then w:Layout() else w:Refresh() end
            end
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        for _, w in ipairs({bags, bankWin}) do if w.pending and Shown(w) then w:Layout() end end
    elseif event == "UPDATE_BINDINGS" then
        K.BindToggle()
    elseif event == "BANKFRAME_OPENED" then
        if not K.On() then return end
        K.bankOpen = true
        if InCombatLockdown() then
            addon.AfterCombat("banque", function() if K.bankOpen then K.BankOpened() end end, "Streaming Touch : banque après le combat")
            return
        end
        K.BankOpened()
    elseif event == "BANKFRAME_CLOSED" then
        if not InCombatLockdown() then pcall(K.BankSlotsHome) end
        local was = K.bankOpen
        K.bankOpen = nil
        if _G.BankFrame then pcall(_G.BankFrame.SetAlpha, _G.BankFrame, 1) end
        if was and not InCombatLockdown() then
            if Shown(bankWin) then bankWin.frame:Hide() end
            if Shown(bags) then
                if K.bagsByBank then bags.frame:Hide() else bags:Layout() end
            end
        end
        K.bagsByBank = nil
    elseif event == "PLAYERBANKSLOTS_CHANGED" or event == "PLAYERBANKBAGSLOTS_CHANGED"
        or event == "BANK_TABS_CHANGED" or event == "BANK_TAB_SETTINGS_UPDATED" then
        if Shown(bankWin) then
            if InCombatLockdown() then bankWin:Refresh() else bankWin:Layout() end
        end
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" then
        if bags.frame and bags.frame.sell then bags.frame.sell:SetShown(event == "MERCHANT_SHOW") end
    else
        K.Refresh()
    end
end)

-- ===================================================================================================
-- Composer la barre « Divers » au doigt (3.2). Plus besoin de glisser depuis le grimoire :
--   en haut, ta barre (8 cases) : touche un bouton pour le choisir, puis « ◀ », « ▶ » ou « Retirer » ;
--   en dessous, tes sorts par onglet du grimoire, tes macros et tes objets : touche-en un pour l'ajouter
--   (ou pour remplacer le bouton choisi). Un bouton « + » au bout de la barre ouverte ouvre cette fenêtre.
--   Aussi : /stdivers, ou /stouch, onglet Barre, « Composer au doigt ». Hors combat.
-- ===================================================================================================
local P = {COLS = 9, ROWS = 3, SIZE = 54, GAP = 8, slots = {}, tiles = {}, chips = {}, cat = 1, page = 1}
addon.composer = P
local KEEP = {SPELL = true, FLYOUT = true, ITEM = true, MACRO = true, PETBAR = true}

local function Ic(icon)
    if type(icon) == "string" and not icon:find("\\") then return "Interface\\Icons\\" .. icon end
    return icon
end
local function IconOf(item)
    if not item then return end
    if item.icon then return Ic(item.icon) end
    if item.a == "SPELL" and item.spell then
        if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(item.spell) end
        if GetSpellTexture then return GetSpellTexture(item.spell) end
    elseif item.a == "ITEM" and item.item then
        if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(item.item) end
        if GetItemIcon then return GetItemIcon(item.item) end
    elseif item.a == "MACRO" and item.macro then
        local _, icon = GetMacroInfo(item.macro)
        return icon
    elseif item.a == "PETBAR" then
        return "Interface\\Icons\\Ability_Hunter_BeastCall"
    end
    return "Interface\\Icons\\INV_Misc_QuestionMark"
end
local function Same(a, b)
    if not a or not b or a.a ~= b.a then return false end
    if a.a == "SPELL" then return a.spell == b.spell or (a.label ~= nil and a.label == b.label) end
    if a.a == "ITEM" then return a.item == b.item end
    if a.a == "MACRO" then return a.macro == b.macro end
    if a.a == "FLYOUT" then return a.flyout == b.flyout end
    return a.a == "PETBAR"
end

-- Les onglets : ceux de l'éditeur de l'arc (grimoire, familier, macros et sacs), sans ce que la barre ne prend pas.
function P.Categories()
    local S = addon.spells
    local list = {}
    if not (S and S.opts and S.opts.categoryNames and S.opts.choices) then return list end
    -- Récents : les derniers sorts appris (chez le maître, en montant de niveau).
    local recent = {}
    for _, id in ipairs(DB().recentSpells or {}) do
        local name = (C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)) or (GetSpellInfo and GetSpellInfo(id))
        if name then recent[#recent + 1] = {a = "SPELL", spell = id, label = name} end
    end
    if #recent > 0 then list[#list + 1] = {name = "Récents", items = recent} end
    local okNames, names = pcall(S.opts.categoryNames)
    for i, name in ipairs(okNames and names or {}) do
        local okList, raw = pcall(S.opts.choices, i)
        local items = {}
        if name == "Mon familier" then items[1] = {a = "PETBAR", label = "Barre du familier", icon = "Interface\\Icons\\Ability_Hunter_BeastCall"} end
        for _, it in ipairs(okList and raw or {}) do
            if KEEP[it.a] then items[#items + 1] = it end
        end
        if #items > 0 then list[#list + 1] = {name = name, items = items} end
    end
    return list
end

local function Tile(parent, size, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    b.back = RoundBox(b, "BACKGROUND", 0, 10, 0)
    b.back:SetColor(.12, .13, .19, .95)
    b.edge = RoundBox(b, "BACKGROUND", 1, 10, 0)
    b.edge:SetColor(0, 0, 0, 0)
    b.inner = RoundBox(b, "BACKGROUND", 2, 8.5, 2)
    b.inner:SetColor(.06, .065, .1, 1)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("TOPLEFT", 4, -4)
    b.icon:SetPoint("BOTTOMRIGHT", -4, 4)
    b.icon:SetTexCoord(.08, .92, .08, .92)
    b.check = b:CreateTexture(nil, "OVERLAY")
    b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    b.check:SetSize(24, 24)
    b.check:SetPoint("TOPRIGHT", 4, 4)
    b.check:Hide()
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -2)
    b.label:SetWidth(size + 8)
    b.label:SetWordWrap(false)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnMouseDown", function(self) self.icon:SetVertexColor(.6, .6, .6) end)
    b:SetScript("OnMouseUp", function(self) self.icon:SetVertexColor(self.dim or 1, self.dim or 1, self.dim or 1) end)
    b:SetScript("OnEnter", function(self)
        if not self.item then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        local it = self.item
        if it.a == "SPELL" and it.spell and GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, it.spell)
        elseif it.a == "ITEM" and it.item and GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, it.item)
        else GameTooltip:SetText(it.label or "?") end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

function P.Build()
    if P.frame then return end
    local G = addon.settings
    local cols = P.COLS
    local step = P.SIZE + P.GAP
    local width = cols * step - P.GAP + 32
    local f = CreateFrame("Frame", "StreamingTouchComposer", UIParent)
    P.frame = f
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetSize(width, 470)
    f:SetPoint("CENTER")
    f:Hide()
    tinsert(UISpecialFrames, "StreamingTouchComposer")
    RoundBox(f, "BACKGROUND", -8, 26, -6):SetColor(0, 0, 0, .45)
    RoundBox(f, "BACKGROUND", -7, 22, 0):SetColor(TC("panelEdge"))
    RoundBox(f, "BACKGROUND", -6, 20.5, 1.5):SetColor(TC("panel"))
    local th = addon.Theme()
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT", 8, -8)
    head:SetPoint("TOPRIGHT", -8, -8)
    head:SetHeight(50)
    RoundBox(head, "BACKGROUND", 0, 16, 0):SetColor(TC("head"))
    local title = head:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetText("Composer la barre")
    title:SetTextColor(unpack(th.title))
    title:SetPoint("TOPLEFT", 16, -8)
    f.hint = head:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.hint:SetTextColor(unpack(th.sub))
    f.hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
    local close = G.Pill(head, 34, 32, "X", function() f:Hide() end)
    close:SetPoint("RIGHT", -8, 0)

    -- Ta barre.
    for i = 1, (addon.barre and addon.barre.MAX or 8) do
        local s = Tile(f, P.SIZE, function() P.Pick(i) end)
        s:SetPoint("TOPLEFT", 16 + (i - 1) * step, -70)
        P.slots[i] = s
    end
    local y = -70 - P.SIZE - 24
    f.before = G.Pill(f, 56, 30, "<", function() P.Move(-1) end)
    f.before:SetPoint("TOPLEFT", 16, y)
    f.after = G.Pill(f, 56, 30, ">", function() P.Move(1) end)
    f.after:SetPoint("LEFT", f.before, "RIGHT", 6, 0)
    f.remove = G.Pill(f, 110, 30, "Retirer", function() P.Remove() end, "Interface\\Icons\\Spell_Shadow_SacrificialShield")
    f.remove:SetPoint("LEFT", f.after, "RIGHT", 6, 0)
    -- 3.3 : renommer le bouton choisi, ou lui donner l'icône d'un sort de la grille.
    f.rename = G.Pill(f, 120, 30, "Renommer", function() P.Rename() end, "Interface\\Icons\\INV_Misc_Note_05")
    f.rename:SetPoint("LEFT", f.remove, "RIGHT", 6, 0)
    f.iconB = G.Pill(f, 130, 30, "Icône", function()
        P.iconMode = not P.iconMode
        P.Refresh()
    end, "Interface\\Icons\\INV_Misc_Gem_Variety_02")
    f.iconB:SetPoint("LEFT", f.rename, "RIGHT", 6, 0)
    f.count = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.count:SetPoint("LEFT", f.iconB, "RIGHT", 12, 0)
    -- Zone de saisie du nom (dans le bandeau).
    local box = CreateFrame("EditBox", nil, head, "InputBoxTemplate")
    box:SetSize(230, 26)
    box:SetPoint("RIGHT", close, "LEFT", -12, 0)
    box:SetAutoFocus(false)
    box:SetMaxLetters(24)
    box:Hide()
    box:SetScript("OnEnterPressed", function(self)
        local Q = addon.barre
        local it = P.sel and Q.Config().items[P.sel]
        if it then
            local text = strtrim and strtrim(self:GetText() or "") or (self:GetText() or "")
            it.label = text ~= "" and text or nil
            if not InCombatLockdown() then Q.Layout() end
        end
        self:ClearFocus()
        self:Hide()
        P.Refresh()
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() self:Hide() end)
    f.nameBox = box
    P.chipsY = y - 44
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(TC("section"))
    line:SetAlpha(.3)
    line:SetSize(width - 32, 1)
    line:SetPoint("TOPLEFT", 16, y - 38)

    -- Le choix : une grille, page par page.
    f.grid = CreateFrame("Frame", nil, f)
    for i = 1, P.COLS * P.ROWS do
        local t = Tile(f.grid, P.SIZE, function(self) P.Choose(self.item) end)
        t:SetPoint("TOPLEFT", ((i - 1) % P.COLS) * step, -math.floor((i - 1) / P.COLS) * (step + 16))
        P.tiles[i] = t
    end
    f.prev = G.Pill(f, 50, 30, "<", function() P.page = P.page - 1 P.Refresh() end)
    f.next = G.Pill(f, 50, 30, ">", function() P.page = P.page + 1 P.Refresh() end)
    f.pageText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
end

-- Les onglets (en lignes qui passent à la ligne si besoin), puis la grille dessous.
function P.Chips()
    local f, G = P.frame, addon.settings
    for _, c in ipairs(P.chips) do c:Hide() end
    local x, y = 16, P.chipsY
    local maxW = f:GetWidth() - 16
    for i, cat in ipairs(P.cats) do
        local w = #cat.name * 7 + 30
        if x + w > maxW then
            x, y = 16, y - 36
        end
        local c = P.chips[i]
        if not c then
            c = G.Pill(f, w, 30, cat.name, function() P.cat = i P.page = 1 P.Refresh() end)
            P.chips[i] = c
        end
        c:SetSize(w, 30)
        c.text:SetText(cat.name)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", x, y)
        c:Show()
        c:Paint(i == P.cat)
        x = x + w + 6
    end
    return y - 42
end

function P.Refresh()
    local f = P.frame
    local Q = addon.barre
    if not f or not Q then return end
    local items = Q.Config().items
    for i, s in ipairs(P.slots) do
        local it = items[i]
        s.item = it
        if it then
            s.icon:SetTexture(IconOf(it))
            s.icon:Show()
            s.label:SetText(it.label or "")
        else
            s.icon:Hide()
            s.label:SetText("")
        end
        if P.sel == i then s.edge:SetColor(1, .86, .5, 1) else s.edge:SetColor(.35, .33, .3, it and .5 or .2) end
    end
    local chosen = P.sel and items[P.sel]
    f.before:SetEnabled(chosen ~= nil and P.sel > 1)
    f.after:SetEnabled(chosen ~= nil and items[P.sel + 1] ~= nil)
    f.remove:SetEnabled(chosen ~= nil)
    f.rename:SetEnabled(chosen ~= nil)
    f.iconB:SetEnabled(chosen ~= nil)
    if not chosen then P.iconMode = nil end
    f.iconB:Paint(P.iconMode and true or false)
    f.count:SetText(#items .. " / " .. Q.MAX)
    local name = chosen and (chosen.label or select(1, addon.barre.Look(chosen))) or nil
    if P.iconMode then
        f.hint:SetText("Touche une icône en dessous pour « " .. (name or "?") .. " ».")
    elseif chosen then
        f.hint:SetText("« " .. (name or "?") .. " » : touche un sort pour le remplacer.")
    else
        f.hint:SetText("Touche un sort pour l'ajouter. Touche ta barre pour la ranger.")
    end
    -- Onglets et grille.
    P.cats = P.Categories()
    if P.cat > #P.cats then P.cat = 1 end
    local gridY = P.Chips()
    f.grid:ClearAllPoints()
    f.grid:SetPoint("TOPLEFT", 16, gridY)
    f.grid:SetSize(f:GetWidth() - 32, P.ROWS * (P.SIZE + P.GAP + 16))
    local list = (P.cats[P.cat] or {}).items or {}
    local per = P.COLS * P.ROWS
    local pages = math.max(1, math.ceil(#list / per))
    P.page = math.max(1, math.min(pages, P.page))
    for i, t in ipairs(P.tiles) do
        local it = list[(P.page - 1) * per + i]
        t.item = it
        if it then
            t.icon:SetTexture(IconOf(it))
            t.label:SetText(it.label or "")
            local have = false
            for _, old in ipairs(items) do if Same(old, it) then have = true break end end
            t.check:SetShown(have)
            t.dim = have and .45 or 1
            t.icon:SetVertexColor(t.dim, t.dim, t.dim)
            t.edge:SetColor(have and .4 or .55, have and .7 or .5, have and .4 or .35, have and .8 or .35)
            t:Show()
        else
            t:Hide()
        end
    end
    -- Juste la hauteur qu'il faut : peu de sorts, petite fenêtre.
    local rows = math.max(1, math.min(P.ROWS, math.ceil(#list / P.COLS)))
    local bottom = gridY - rows * (P.SIZE + P.GAP + 16)
    f.prev:ClearAllPoints()
    f.prev:SetPoint("TOPLEFT", 16, bottom - 4)
    f.pageText:ClearAllPoints()
    f.pageText:SetPoint("LEFT", f.prev, "RIGHT", 10, 0)
    f.pageText:SetText("page " .. P.page .. " / " .. pages)
    f.next:ClearAllPoints()
    f.next:SetPoint("LEFT", f.pageText, "RIGHT", 10, 0)
    f.prev:SetEnabled(P.page > 1)
    f.next:SetEnabled(P.page < pages)
    f:SetHeight(-(bottom - 4) + 30 + 16)
    local scale = math.min(1, UIParent:GetHeight() * .94 / f:GetHeight(), UIParent:GetWidth() * .94 / f:GetWidth())
    f:SetScale(scale)
end

function P.Pick(i)
    local items = addon.barre.Config().items
    if not items[i] then P.sel = nil elseif P.sel == i then P.sel = nil else P.sel = i end
    P.Refresh()
end

function P.Rename()
    local Q = addon.barre
    local it = P.sel and Q.Config().items[P.sel]
    if not it or not P.frame then return end
    local box = P.frame.nameBox
    box:SetText(it.label or select(1, Q.Look(it)) or "")
    box:Show()
    box:SetFocus()
    box:HighlightText()
end

function P.Choose(item)
    if not item then return end
    if InCombatLockdown() then Say("la barre se compose hors combat.") return end
    local Q = addon.barre
    local items = Q.Config().items
    -- Mode icône : la case choisie prend l'icône touchée.
    if P.iconMode and P.sel and items[P.sel] then
        items[P.sel].icon = IconOf(item)
        P.iconMode = nil
        Q.Layout()
        P.Refresh()
        return
    end
    -- Déjà dans la barre : on le choisit plutôt (pour le déplacer ou le retirer).
    for i, old in ipairs(items) do
        if Same(old, item) then
            P.sel = i
            P.Refresh()
            return
        end
    end
    local copy = {}
    for k, v in pairs(item) do copy[k] = v end
    if P.sel and items[P.sel] then Q.Add({copy}, P.sel) else Q.Add({copy}) end
    P.sel = nil
    P.Refresh()
end

function P.Move(step)
    if InCombatLockdown() then addon.CombatHint() return end
    local Q = addon.barre
    Q.sel = P.sel
    Q.MoveSel(step)
    P.sel = Q.sel
    P.Refresh()
end

function P.Remove()
    if InCombatLockdown() then addon.CombatHint() return end
    local Q = addon.barre
    Q.sel = P.sel
    Q.RemoveSel()
    P.sel = nil
    P.Refresh()
end

function P.Open()
    if InCombatLockdown() then Say("la barre se compose hors combat.") return end
    if not addon.barre then return end
    P.Build()
    P.sel = nil
    P.frame:Show()
    P.Refresh()
end

-- Le « + » au bout de la barre ouverte : dans le prolongement des boutons.
function P.PlacePlus()
    local Q = addon.barre
    if not (Q and Q.bar) then return end
    if not P.plus then
        local b = CreateFrame("Button", nil, Q.bar)
        b:SetSize(40, 40)
        local edge = RoundBox(b, "BACKGROUND", 0, 20, 0)
        edge:SetColor(TC("panelEdge"))
        local fill = RoundBox(b, "BACKGROUND", 1, 18.5, 1.5)
        fill:SetColor(TC("panel"))
        b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
        b.text:SetText("+")
        b.text:SetTextColor(1, .88, .6)
        b.text:SetPoint("CENTER", 0, 1)
        b:SetScript("OnClick", function() P.Open() end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Composer la barre")
            GameTooltip:AddLine("Ajouter, ranger ou retirer des sorts, au doigt.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        P.plus = b
    end
    local shown = {}
    for _, b in ipairs(Q.buttons or {}) do
        if b:IsShown() and b:GetParent() == Q.bar then shown[#shown + 1] = b end
    end
    local function center(fr)
        local x, y = fr:GetCenter()
        if not x then return end
        local s = fr:GetEffectiveScale()
        return x * s, y * s
    end
    local x, y
    local last = shown[#shown]
    if last then
        local lx, ly = center(last)
        local px, py
        if shown[#shown - 1] then px, py = center(shown[#shown - 1]) elseif Q.handle then px, py = center(Q.handle) end
        if lx and px then
            x, y = lx + (lx - px), ly + (ly - py)
        end
    elseif Q.handle then
        local hx, hy = center(Q.handle)
        if hx then x, y = hx + (Q.Config().dir or -1) * 60 * Q.handle:GetEffectiveScale(), hy end
    end
    if not x then P.plus:Hide() return end
    local bs = Q.bar:GetEffectiveScale()
    local left, bottom = Q.bar:GetLeft(), Q.bar:GetBottom()
    if not left then P.plus:Hide() return end
    P.plus:ClearAllPoints()
    P.plus:SetPoint("CENTER", Q.bar, "BOTTOMLEFT", x / bs - left, y / bs - bottom)
    P.plus:SetShown(#(Q.Config().items) < Q.MAX)
end

local hooked = CreateFrame("Frame")
hooked:RegisterEvent("PLAYER_LOGIN")
pcall(hooked.RegisterEvent, hooked, "LEARNED_SPELL_IN_TAB")
pcall(hooked.RegisterEvent, hooked, "LEARNED_SPELL_IN_SKILL_LINE")
hooked:SetScript("OnEvent", function(_, event, id, tab)
    if event ~= "PLAYER_LOGIN" then
        -- Un sort appris : en tête de l'onglet « Récents » (12 au plus, pas les passifs).
        if type(id) ~= "number" then return end
        if IsPassiveSpell and select(2, pcall(IsPassiveSpell, id)) == true then return end
        local list = DB().recentSpells or {}
        for i = #list, 1, -1 do if list[i] == id then table.remove(list, i) end end
        table.insert(list, 1, id)
        while #list > 12 do table.remove(list) end
        DB().recentSpells = list
        return
    end
    local Q = addon.barre
    if Q and Q.Layout then
        hooksecurefunc(Q, "Layout", function() C_Timer.After(0, function() pcall(P.PlacePlus) end) end)
        C_Timer.After(1.5, function() pcall(P.PlacePlus) end)
    end
end)

SLASH_STREAMINGTOUCHDIVERS1 = "/stdivers"
SlashCmdList.STREAMINGTOUCHDIVERS = function() P.Open() end

-- 3.0.15 : « Sacs équipés », une rangée à nous en bas de la fenêtre Sacs. On y lâche un nouveau sac : il va
-- dans un emplacement libre, sinon il remplace le plus petit sac (s'il est plus grand que lui). Toucher un
-- sac équipé le prend au doigt (pour le ranger dans une case ou l'échanger).
local function InvID(bag)
    if C_Container and C_Container.ContainerIDToInventoryID then
        local ok, id = pcall(C_Container.ContainerIDToInventoryID, bag)
        if ok then return id end
    end
    return ContainerIDToInventoryID and ContainerIDToInventoryID(bag)
end
local function BagSize(bag)
    local f = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
    local ok, n = pcall(f, bag)
    return ok and n or 0
end
local function LinkSlots(link)
    if not link or not C_TooltipInfo or not C_TooltipInfo.GetHyperlink then return nil end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not ok or not data or not data.lines then return nil end
    for _, line in ipairs(data.lines) do
        local s = line.leftText
        if type(s) == "string" and not (issecretvalue and issecretvalue(s)) then
            local n = s:match("(%d+)%s*[Ee]mplacement") or s:match("(%d+) [Ss]lot")
            if n then return tonumber(n) end
        end
    end
end
local BAGS = {1, 2, 3, 4}
function K.EquipBag(wanted)
    if InCombatLockdown() or not GetCursorInfo then return end
    local kind, itemID, link = GetCursorInfo()
    if kind ~= "item" then return end
    local reagent = (NUM_BAG_SLOTS or 4) + 1
    if wanted == reagent then
        local inv = InvID(reagent)
        if inv then PutItemInBag(inv) end
        return
    end
    local size = LinkSlots(link)
    local target
    for _, bag in ipairs(BAGS) do
        if BagSize(bag) == 0 then target = bag break end
    end
    if not target then
        local small, smallSize
        for _, bag in ipairs(BAGS) do
            local n = BagSize(bag)
            if not smallSize or n < smallSize then small, smallSize = bag, n end
        end
        if size and smallSize and size <= smallSize then
            if addon.Note then addon.Note("ce sac (" .. size .. " places) n'est pas plus grand que tes sacs.") end
            return
        end
        target = small
    end
    local inv = target and InvID(target)
    if inv then PutItemInBag(inv) end
end
function K.BagSlots(w, gridH)
    local f = w.frame
    if not f then return 0 end
    if not f.equip then
        f.equip = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        f.equip:SetText("Sacs équipés")
        f.equip:SetShadowOffset(1, -1)
        f.equipRow = CreateFrame("Frame", nil, f)
        f.equipRow:SetSize(10, 44)
        f.equipBtns = {}
        local reagent = (NUM_BAG_SLOTS or 4) + 1
        for i, bag in ipairs({1, 2, 3, 4, reagent}) do
            local b = CreateFrame("Button", nil, f.equipRow)
            b:SetSize(42, 42)
            b:SetPoint("LEFT", (i - 1) * 50 + (i == 5 and 14 or 0), 0)
            b.bag = bag
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            b.bg:SetTexture("Interface\\Buttons\\UI-EmptySlot-Disabled")
            b.bg:SetTexCoord(.15, .85, .15, .85)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetPoint("TOPLEFT", 3, -3)
            b.icon:SetPoint("BOTTOMRIGHT", -3, 3)
            b.icon:SetTexCoord(.07, .93, .07, .93)
            b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            b.count:SetPoint("BOTTOMRIGHT", -2, 2)
            b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnReceiveDrag", function(self) K.EquipBag(self.bag) end)
            b:SetScript("OnClick", function(self)
                if InCombatLockdown() then addon.CombatHint() return end
                if GetCursorInfo and GetCursorInfo() then K.EquipBag(self.bag)
                else
                    local inv = InvID(self.bag)
                    if inv and PickupBagFromSlot then PickupBagFromSlot(inv) end
                end
            end)
            b:SetScript("OnDragStart", function(self)
                local inv = InvID(self.bag)
                if inv and PickupBagFromSlot and not InCombatLockdown() then PickupBagFromSlot(inv) end
            end)
            b:SetScript("OnEnter", function(self)
                local inv = InvID(self.bag)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                if inv and GetInventoryItemTexture("player", inv) then GameTooltip:SetInventoryItem("player", inv)
                else GameTooltip:SetText(self.bag == reagent and "Sac de composants : vide" or "Emplacement de sac vide") end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            f.equipBtns[i] = b
        end
    end
    local top = -110 - gridH - 10
    f.equip:ClearAllPoints()
    f.equip:SetPoint("TOPLEFT", K.PAD, top)
    f.equipRow:ClearAllPoints()
    f.equipRow:SetPoint("TOPLEFT", K.PAD, top - 20)
    for _, b in ipairs(f.equipBtns) do
        local inv = InvID(b.bag)
        local tex = inv and GetInventoryItemTexture("player", inv)
        b.icon:SetTexture(tex)
        b.icon:SetShown(tex ~= nil)
        local n = tex and BagSize(b.bag) or 0
        b.count:SetText(n > 0 and n or "")
    end
    return 72
end
do
    local ev = CreateFrame("Frame")
    pcall(ev.RegisterEvent, ev, "BAG_CONTAINER_UPDATE")
    pcall(ev.RegisterEvent, ev, "PLAYER_EQUIPMENT_CHANGED")
    ev:SetScript("OnEvent", function()
        local w = K.bags
        if w and w.frame and w.frame:IsShown() and not InCombatLockdown() then C_Timer.After(.1, function() pcall(w.Layout, w) end) end
    end)
end
