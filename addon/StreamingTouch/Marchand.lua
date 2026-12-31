-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- 4.1.7 : le panier du marchand. Chez un marchand, le bouton « Panier » ouvre une colonne à droite de sa fenêtre :
--   toucher un article l'ajoute (par 1, 5 ou 20), appui long (clic droit) l'enlève, « Acheter » prend tout d'un coup.
-- Rien n'est acheté sans toucher « Acheter » : le total est affiché avant. Panier fermé : le marchand marche comme d'habitude.
local _, addon = ...
if not addon or not addon.enabled then return end
local pcall = addon.pcall or pcall

local P = {lots = {}, pas = 1, actif = false, voiles = {}}
addon.marchand = P
local FR = GetLocale and GetLocale() == "frFR"
local function T(fr, en) return FR and fr or en end
local function Dire(t) addon.Say(t) end
P.MAX = 200          -- lots par article
P.ECART = .25        -- secondes entre deux achats

-- Un article du marchand, avec l'ancienne ou la nouvelle fonction du jeu.
function P.Article(i)
    if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local ok, t = pcall(C_MerchantFrame.GetItemInfo, i)
        if ok and type(t) == "table" and t.name then
            return {nom = t.name, prix = t.price or 0, lot = t.stackCount or 1, reste = t.numAvailable or -1,
                achetable = t.isPurchasable ~= false, special = t.hasExtendedCost}
        end
        if ok then return end
    end
    if GetMerchantItemInfo then
        local nom, _, prix, lot, reste, achetable, _, special = GetMerchantItemInfo(i)
        if nom then
            return {nom = nom, prix = prix or 0, lot = lot or 1, reste = reste or -1, achetable = achetable ~= false, special = special}
        end
    end
end
function P.Ouvert() return MerchantFrame and MerchantFrame:IsShown() and true or false end
local function Pile(i)
    local ok, n = pcall(GetMerchantItemMaxStack, i)
    return ok and tonumber(n) and n > 0 and n or 1
end

function P.Total()
    local or_, n = 0, 0
    for i, q in pairs(P.lots) do
        local a = P.Article(i)
        if a then or_, n = or_ + a.prix * q, n + q end
    end
    return or_, n
end

-- ×1, ×5, ×20 comptent des objets : un article vendu par 5 passe à 1 lot pour ×5 et à 4 lots pour ×20.
local function Lots(a, objets) return math.max(1, math.ceil(objets / math.max(1, a.lot))) end

-- Changer ×1 / ×5 / ×20 met tout de suite à jour l'article choisi (le dernier touché, en surbrillance).
function P.Regler(pas)
    P.pas = pas
    local i = P.choisi
    local a = not P.file and i and P.lots[i] and P.Article(i)
    if a then
        local q = Lots(a, pas)
        if a.reste and a.reste >= 0 then q = math.min(q, a.reste) end
        P.lots[i] = q > 0 and math.min(P.MAX, q) or nil
    end
    P.Peindre()
end
function P.Ajouter(i, objets)
    if P.file then return end
    local a = P.Article(i)
    if not a then return end
    local combien = (objets < 0 and -1 or 1) * Lots(a, math.abs(objets))
    if combien > 0 and (not a.achetable or a.special) then
        Dire(T("cet article s'achète un par un, hors du panier.", "this item can only be bought one by one, outside the basket."))
        return
    end
    local q = (P.lots[i] or 0) + combien
    if a.reste and a.reste >= 0 then q = math.min(q, a.reste) end
    q = math.max(0, math.min(P.MAX, q))
    P.lots[i] = q > 0 and q or nil
    P.choisi = q > 0 and i or nil
    P.Peindre()
end
function P.Vider()
    P.lots = {}
    P.Peindre()
end

-- La file d'achats : les objets vendus à l'unité partent par piles, ceux vendus par lots un lot à la fois.
function P.Preparer()
    local file, index = {}, {}
    for i in pairs(P.lots) do index[#index + 1] = i end
    table.sort(index)
    for _, i in ipairs(index) do
        local a, q = P.Article(i), P.lots[i]
        if a then
            if a.lot > 1 then
                for _ = 1, q do file[#file + 1] = {i = i, nom = a.nom, prix = a.prix, lots = 1} end
            else
                local pile = Pile(i)
                while q > 0 do
                    local n = math.min(q, pile)
                    file[#file + 1] = {i = i, nom = a.nom, prix = a.prix * n, lots = n, nombre = n}
                    q = q - n
                end
            end
        end
    end
    return file
end
local function Libre()
    local f = C_Container and C_Container.GetContainerNumFreeSlots or GetContainerNumFreeSlots
    local n = 0
    for sac = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        local ok, l, famille = pcall(f, sac)
        if ok and l and (famille or 0) == 0 then n = n + l end
    end
    return n
end
function P.Fin(message)
    P.file, P.rang = nil, nil
    if message then Dire(message) end
    P.Peindre()
end
function P.Suivant()
    if not P.file then return end
    if not P.Ouvert() then P.lots = {} return P.Fin(T("achat arrêté : le marchand est fermé.", "purchase stopped: the merchant is closed.")) end
    -- Le jeu a refusé l'achat précédent : il retourne dans le panier et tout s'arrête.
    if P.erreur then
        local d = P.file[P.rang - 1]
        if d then P.lots[d.i] = (P.lots[d.i] or 0) + d.lots end
        P.erreur = nil
        return P.Fin(T("achat arrêté : le jeu a refusé (sacs pleins ?). Le reste est encore dans le panier.", "purchase stopped: the game refused (bags full?). The rest is still in the basket."))
    end
    local e = P.file[P.rang]
    if not e then
        P.lots = {}
        return P.Fin(T("panier acheté.", "basket bought."))
    end
    local a = P.Article(e.i)
    -- La liste du marchand a changé (page, filtre, rupture) : on n'achète jamais autre chose que prévu.
    if not a or a.nom ~= e.nom then
        P.lots = {}
        return P.Fin(T("achat arrêté : la liste du marchand a changé.", "purchase stopped: the merchant's list changed."))
    end
    if GetMoney() < e.prix then return P.Fin(T("achat arrêté : pas assez d'or. Le reste est encore dans le panier.", "purchase stopped: not enough gold. The rest is still in the basket.")) end
    if e.nombre then BuyMerchantItem(e.i, e.nombre) else BuyMerchantItem(e.i) end
    local reste = (P.lots[e.i] or 0) - e.lots
    P.lots[e.i] = reste > 0 and reste or nil
    P.rang = P.rang + 1
    P.Peindre()
    C_Timer.After(P.ECART, function() pcall(P.Suivant) end)
end
function P.Acheter()
    if P.file or not P.Ouvert() then return end
    local total, n = P.Total()
    if n == 0 then return end
    if total > GetMoney() then Dire(T("pas assez d'or pour tout le panier.", "not enough gold for the whole basket.")) return end
    if Libre() == 0 then Dire(T("tes sacs sont pleins.", "your bags are full.")) return end
    P.erreur = nil
    P.file, P.rang = P.Preparer(), 1
    P.Suivant()
end

-- ===== À l'écran =================================================================================
local function Argent(c)
    local piece = "|TInterface\\MoneyFrame\\UI-%sIcon:14:14:2:0|t"
    local po, pa, pc = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if po > 0 then t[#t + 1] = po .. piece:format("Gold") end
    if pa > 0 then t[#t + 1] = pa .. piece:format("Silver") end
    if pc > 0 or #t == 0 then t[#t + 1] = pc .. piece:format("Copper") end
    return table.concat(t, " ")
end
local function Bouton(parent, l, h, texte, clic, icone) return addon.UI.Button(parent, l, h, texte, clic, icone) end

-- Un voile transparent par article : il prend le toucher à la place du jeu tant que le panier est ouvert.
local function Voile(n)
    local v = P.voiles[n]
    if v then return v end
    local ligne = _G["MerchantItem" .. n]
    if not ligne then return end
    v = CreateFrame("Button", nil, MerchantFrame)
    v:SetPoint("TOPLEFT", ligne, "TOPLEFT", -4, 4)
    v:SetPoint("BOTTOMRIGHT", ligne, "BOTTOMRIGHT", 4, -4)
    v:SetFrameLevel((ligne:GetFrameLevel() or 1) + 20)
    v:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    v.fond = v:CreateTexture(nil, "BACKGROUND")
    v.fond:SetAllPoints()
    v.fond:SetColorTexture(1, .82, .2, .16)
    v.nombre = v:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
    v.nombre:SetPoint("BOTTOMRIGHT", -4, 4)
    v.nombre:SetTextColor(1, .92, .45)
    v.nombre:SetShadowOffset(2, -2)
    v:SetScript("OnClick", function(self, bouton)
        if self.index then P.Ajouter(self.index, bouton == "RightButton" and -P.pas or P.pas) end
    end)
    P.voiles[n] = v
    return v
end

function P.Peindre()
    if not P.colonne then return end
    local vente = P.Ouvert() and (MerchantFrame.selectedTab or 1) == 1
    P.ouvrir:SetShown(vente)
    P.colonne:SetShown(vente and P.actif)
    P.ouvrir:Paint(P.actif)
    for n = 1, (MERCHANT_ITEMS_PER_PAGE or 10) do
        local b = _G["MerchantItem" .. n .. "ItemButton"]
        local i = b and b:IsShown() and b:GetID() or 0
        local v = vente and P.actif and i > 0 and P.Article(i) and Voile(n) or P.voiles[n]
        if v then
            local montrer = vente and P.actif and i > 0
            v:SetShown(montrer)
            v.index = montrer and i or nil
            local a, q = montrer and P.Article(i), montrer and P.lots[i] or 0
            v.fond:SetShown(q > 0)
            v.fond:SetColorTexture(1, .82, .2, i == P.choisi and .34 or .13)
            v.nombre:SetText(q > 0 and ("×" .. q * (a and a.lot or 1)) or "")
        end
    end
    for _, b in ipairs(P.boutonsPas) do b:Paint(b.pas == P.pas) end
    local total, n = P.Total()
    local c = P.choisi and P.lots[P.choisi] and P.Article(P.choisi)
    local ligne = c and ("|cffffd100%s|r\n×%d\n\n"):format(c.nom, P.lots[P.choisi] * c.lot) or ""
    P.total:SetText(n > 0 and (ligne .. "Total : " .. Argent(total)) or T("Touche un article\npour l'ajouter.\nAppui long :\nl'enlever.", "Tap an item\nto add it.\nLong press:\nremove it."))
    local cher = total > GetMoney()
    P.total:SetTextColor(1, cher and .3 or .95, cher and .25 or .8)
    P.acheter:SetEnabled(n > 0 and not cher and not P.file)
    P.acheter:SetText(P.file and T("Achat…", "Buying…") or T("Acheter", "Buy"))
    P.vider:SetEnabled(n > 0 and not P.file)
end

function P.Construire()
    if P.colonne or not MerchantFrame then return end
    P.ouvrir = Bouton(MerchantFrame, 122, 36, T("Panier", "Basket"), function()
        P.actif = not P.actif
        if not P.actif and not P.file then P.lots = {} end
        P.Peindre()
    end, "Interface\\Icons\\INV_Misc_Bag_10")
    P.ouvrir:SetPoint("TOPLEFT", MerchantFrame, "TOPRIGHT", 8, -26)
    local c = CreateFrame("Frame", nil, MerchantFrame)
    c:SetSize(150, 262)
    c:SetPoint("TOPLEFT", P.ouvrir, "BOTTOMLEFT", 0, -6)
    c:EnableMouse(true)
    -- Devant le sac s'ils se touchent : on doit toujours voir le total et « Acheter ».
    P.ouvrir:SetFrameStrata("HIGH") P.ouvrir:SetFrameLevel(400)
    c:SetFrameStrata("HIGH") c:SetFrameLevel(400)
    local bord = c:CreateTexture(nil, "BACKGROUND", nil, 0)
    bord:SetAllPoints() bord:SetColorTexture(.72, .55, .25, .9)
    local fond = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    fond:SetPoint("TOPLEFT", 1.5, -1.5) fond:SetPoint("BOTTOMRIGHT", -1.5, 1.5) fond:SetColorTexture(.03, .035, .06, .94)
    P.colonne, P.boutonsPas = c, {}
    for k, pas in ipairs({1, 5, 20}) do
        local b = Bouton(c, 42, 34, "×" .. pas, function(self) P.Regler(self.pas) end)
        b.pas = pas
        b.check:SetAlpha(0)
        b:SetPoint("TOPLEFT", 8 + (k - 1) * 46, -10)
        P.boutonsPas[k] = b
    end
    P.total = c:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    P.total:SetPoint("TOP", 0, -56)
    P.total:SetSize(136, 84)
    P.total:SetJustifyH("CENTER")
    P.acheter = Bouton(c, 134, 46, T("Acheter", "Buy"), function() P.Acheter() end)
    P.acheter:SetPoint("TOP", 0, -148)
    P.vider = Bouton(c, 134, 36, T("Vider", "Clear"), function() P.Vider() end)
    P.vider:SetPoint("TOP", 0, -206)
    if type(MerchantFrame_Update) == "function" then hooksecurefunc("MerchantFrame_Update", function() pcall(P.Peindre) end) end
end

local f = CreateFrame("Frame")
f:RegisterEvent("MERCHANT_SHOW")
f:RegisterEvent("MERCHANT_CLOSED")
f:RegisterEvent("MERCHANT_UPDATE")
f:RegisterEvent("PLAYER_MONEY")
f:RegisterEvent("UI_ERROR_MESSAGE")
f:SetScript("OnEvent", function(_, e, _, message)
    if e == "UI_ERROR_MESSAGE" then
        if P.file and message and (message == ERR_INV_FULL or message == ERR_NOT_ENOUGH_MONEY or message == ERR_ITEM_MAX_COUNT
            or message == ERR_VENDOR_SOLD_OUT or message == ERR_BAG_FULL) then P.erreur = message end
        return
    end
    if e == "MERCHANT_SHOW" then
        pcall(P.Construire)
        P.lots, P.file, P.actif, P.erreur = {}, nil, false, nil
        if C_Timer then C_Timer.After(0, function() pcall(P.Peindre) end) end
    elseif e == "MERCHANT_CLOSED" then
        P.actif = false
        if not P.file then P.lots = {} end
    end
    pcall(P.Peindre)
end)
