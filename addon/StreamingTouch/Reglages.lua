-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- Le menu « Réglages tactiles » (ancienne partie de Radial.lua).
local _, addon = ...
if not addon or not addon.enabled or not addon.U then return end
local U = addon.U
local pcall = addon.pcall or pcall
local DISC = U.DISC
local Chat = U.Chat
local RoundBox = U.RoundBox
local Capsule = U.Capsule

-- ==== CH : nouveau menu « Réglages tactiles » (/stouch, /reglages, bouton de la mini-carte) ====
-- Onglets : Commandes (ce que l'addon ajoute au jeu), Boutons du jeu, Menu rond, Rond de sorts, Chat.
do
local BORDER = "Interface\\Tooltips\\UI-Tooltip-Border"
local G = {tab = 1, sub = {}}
addon.settings = G
-- Onglets qui contiennent un éditeur : 3 = menu rond, 4 = sorts.
G.editors = {[3] = addon.radial, [4] = addon.spells}
local S = addon.skin

local function Font(parent, template, text, r, g, b)
    local f = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    f:SetText(text or "")
    if r then f:SetTextColor(r, g, b) end
    return f
end

-- Bouton arrondi : bleu nuit, doré quand il est choisi, plus clair sous le doigt.
local function Pill(parent, width, height, text, onClick, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Capsule(b, height)
    b.text = Font(b, "GameFontHighlight", text)
    if icon then
        -- Icône ronde au bout gauche de la pilule.
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(icon)
        b.icon:SetTexCoord(.08, .92, .08, .92)
        b.icon:SetSize(height - 10, height - 10)
        b.icon:SetPoint("LEFT", 5, 0)
        if b.CreateMaskTexture then
            local mask = b:CreateMaskTexture()
            mask:SetTexture(DISC, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(b.icon)
            b.icon:AddMaskTexture(mask)
        end
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
    else
        b.text:SetPoint("CENTER")
    end
    function b:Paint(on)
        self.on = on
        self:Look(on)
        local t = addon.Theme()
        if on then self.text:SetTextColor(unpack(t.onText)) else self.text:SetTextColor(unpack(t.text)) end
    end
    b:SetScript("OnMouseDown", function(self) self:Look(self.on, true, true) end)
    b:SetScript("OnMouseUp", function(self) self:Paint(self.on) end)
    b:SetScript("OnEnter", function(self) self:Look(self.on, true) end)
    b:SetScript("OnLeave", function(self) self:Paint(self.on) end)
    b:SetScript("OnClick", onClick)
    b:Paint(false)
    return b
end

local function Section(parent, text, x, y, width)
    local w = width or 300
    local band = parent:CreateTexture(nil, "BACKGROUND", nil, 2)
    band:SetColorTexture(1, 1, 1, 1)
    band:SetPoint("TOPLEFT", x - 2, y + 3)
    band:SetSize(w + 4, 21)
    if band.SetGradient and CreateColor then
        band:SetGradient("HORIZONTAL", CreateColor(.55, .38, .08, .45), CreateColor(.1, .07, .02, 0))
    else
        band:SetVertexColor(.4, .28, .06, .3)
    end
    local mark = parent:CreateTexture(nil, "ARTWORK")
    mark:SetColorTexture(1, .82, .1, 1)
    mark:SetPoint("TOPLEFT", x - 2, y + 3)
    mark:SetSize(3, 21)
    local f = Font(parent, "GameFontNormal", text, 1, .82, 0)
    f:SetPoint("TOPLEFT", x + 8, y)
    if f.SetShadowOffset then f:SetShadowOffset(1, -1) end
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 1)
    line:SetSize(w, 1)
    line:SetPoint("TOPLEFT", x, y - 18)
    if line.SetGradient and CreateColor then
        line:SetGradient("HORIZONTAL", CreateColor(1, .82, .2, .7), CreateColor(1, .82, .2, 0))
    else
        line:SetVertexColor(1, .82, .2, .35)
    end
    return f
end

local function Stepper(parent, x, y, onMinus, onPlus, extra, onExtra)
    local minus = Pill(parent, 32, 32, "-", onMinus)
    minus:SetPoint("TOPLEFT", x, y)
    local value = Font(parent, "GameFontHighlightLarge", "")
    value:SetWidth(70)
    value:SetPoint("LEFT", minus, "RIGHT", 4, 0)
    local plus = Pill(parent, 32, 32, "+", onPlus)
    plus:SetPoint("LEFT", value, "RIGHT", 4, 0)
    if extra then
        local reset = Pill(parent, 70, 30, extra, onExtra)
        reset:SetPoint("LEFT", plus, "RIGHT", 8, 0)
    end
    value.minus, value.plus = minus, plus
    return value
end

G.Pill, G.Font, G.Section, G.Stepper = Pill, Font, Section, Stepper

local function Percent(v) return math.floor((v or 1) * 100 + .5) .. " %" end

function G.Build()
    local p = CreateFrame("Frame", "StreamingTouchSettings", UIParent, "BackdropTemplate")
    G.panel = p
    p:SetSize(700, 580)
    p:SetPoint("CENTER")
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:SetToplevel(true)
    p:EnableMouse(true)
    p:SetMovable(true)
    p:SetClampedToScreen(true)
    p:RegisterForDrag("LeftButton")
    p:SetScript("OnDragStart", p.StartMoving)
    p:SetScript("OnDragStop", p.StopMovingOrSizing)
    -- Fond aux coins arrondis : un liseré or, puis le fond bleu nuit.
    p.edge = RoundBox(p, "BACKGROUND", -8, 24, 0)
    p.edge:SetColor(addon.TC("panelEdge"))
    p.back = RoundBox(p, "BACKGROUND", -7, 22.5, 1.5)
    p.back:SetColor(addon.TC("panel"))
    tinsert(UISpecialFrames, "StreamingTouchSettings")
    -- Bandeau du haut : logo rond, nom de l'addon, sous-titre, croix ronde.
    local head = CreateFrame("Frame", nil, p)
    head:SetPoint("TOPLEFT", 8, -8)
    head:SetPoint("TOPRIGHT", -8, -8)
    head:SetHeight(56)
    RoundBox(head, "BACKGROUND", 0, 18, 0):SetColor(addon.TC("head"))
    -- Logo : l'icône de Streaming Touch (téléphone, joystick, toucher), déjà ronde et bordée d'or.
    local logo = head:CreateTexture(nil, "ARTWORK")
    logo:SetTexture("Interface\\AddOns\\StreamingTouch\\Media\\Icon")
    logo:SetSize(46, 46)
    logo:SetPoint("LEFT", 6, 0)
    p.logo = logo
    local th = addon.Theme()
    p.title = Font(head, "GameFontNormalLarge", "Streaming Touch", unpack(th.title))
    p.title:SetPoint("TOPLEFT", 60, -11)
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local version = meta and meta("StreamingTouch", "Version") or "?"
    p.subtitle = Font(head, "GameFontHighlightSmall", "Réglages · " .. version, unpack(th.sub))
    p.subtitle:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -4)
    local close = CreateFrame("Button", nil, head)
    close:SetSize(32, 32)
    close:SetPoint("RIGHT", -12, 0)
    close.edge = RoundBox(close, "BACKGROUND", 1, 16, 0)
    close.fill = RoundBox(close, "BACKGROUND", 2, 14.5, 1.5)
    close.edge:SetColor(addon.TC("panelEdge"))
    close.fill:SetColor(.38, .07, .07, .95)
    close.x = Font(close, "GameFontNormalLarge", "X", 1, .9, .8)
    close.x:SetPoint("CENTER", 0, 1)
    close:SetScript("OnEnter", function(self) self.fill:SetColor(.58, .12, .1, 1) end)
    close:SetScript("OnLeave", function(self) self.fill:SetColor(.38, .07, .07, .95) end)
    close:SetScript("OnClick", function() p:Hide() end)
    p.close = close

    -- Onglets.
    p.tabs = {}
    local tabs = {{"Commandes", "Interface\\Icons\\INV_Misc_Spyglass_03"},
        {"Boutons", "Interface\\Icons\\Ability_Marksmanship"},
        {"Menu rond", "Interface\\Icons\\INV_Misc_Gem_Variety_01"},
        {"Sorts", "Interface\\Icons\\Spell_Nature_RavenForm"},
        {"Chat", "Interface\\Icons\\INV_Letter_15"},
        {"Barre", "Interface\\Icons\\Ability_Hunter_AspectOfTheMonkey"}}
    -- Onglets ajoutés par les autres fichiers (Cadres.lua : cadres et mini-carte).
    for _, extra in ipairs(addon.extraTabs or {}) do tabs[#tabs + 1] = {extra.name, extra.icon} end
    local visible = #tabs - 1
    local tabW = math.floor((668 - (visible - 1) * 6) / visible)
    for i, t in ipairs(tabs) do
        local b = Pill(p, tabW, 38, t[1], function() G.Open(i) end, t[2])
        -- Beaucoup d'onglets (3.0 : Ambiance en plus) : texte plus petit pour qu'il tienne.
        if tabW < 104 then
            if GameFontHighlightSmall then b.text:SetFontObject(GameFontHighlightSmall) end
            if b.icon then b.icon:Hide() end
            b.text:ClearAllPoints()
            b.text:SetPoint("CENTER")
        end
        local shown = i == 1 and 0 or i - 2
        b:SetPoint("TOPLEFT", 16 + shown * (tabW + 6), -72)
        b:SetShown(i ~= 2)
        p.tabs[i] = b
    end
    p.pages, p.edits, p.subbars = {}, {}, {}
    for i = 1, #tabs do
        local page = CreateFrame("Frame", nil, p)
        page:SetPoint("TOPLEFT", 16, G.editors[i] and -158 or -122)
        page:SetSize(668, 380)
        page:Hide()
        p.pages[i] = page
        if G.editors[i] then
            -- Sous-onglets : les réglages, ou l'éditeur directement ici.
            local bar = CreateFrame("Frame", nil, p)
            bar:SetPoint("TOPLEFT", 16, -122)
            bar:SetSize(668, 30)
            bar:SetFrameLevel(p:GetFrameLevel() + 20)
            bar.view = Pill(bar, 150, 28, "Réglages", function()
                G.sub[i] = "view"
                G.Refresh()
            end)
            bar.view:SetPoint("TOPLEFT", 0, 0)
            bar.edit = Pill(bar, 230, 28, i == 3 and "Modifier le menu rond" or "Modifier les sorts", function()
                G.sub[i] = "edit"
                G.Refresh()
            end)
            bar.edit:SetPoint("LEFT", bar.view, "RIGHT", 8, 0)
            bar:Hide()
            p.subbars[i] = bar
            local edit = CreateFrame("Frame", nil, p)
            edit:SetPoint("TOPLEFT", 16, -158)
            edit:SetSize(668, 410)
            edit:Hide()
            p.edits[i] = edit
        end
    end
    -- Fermer les réglages ferme aussi l'éditeur logé dedans (et remet le rond fixe en place).
    p:SetScript("OnHide", function()
        for _, R in pairs(G.editors) do
            if R.editor and R.editor.dock and R.editor:IsShown() then R.editor:Hide() end
        end
    end)

    -- 1. Commandes : ce que l'addon ajoute au jeu ; chaque chose se coupe ici.
    local a = p.pages[1]
    local function Toggle(field, after)
        local db = StreamingTouchDB
        db[field] = not db[field] or nil
        if after then pcall(after) end
        G.Refresh()
    end
    local function Line(y, title, label, field, after, note)
        Section(a, title, 0, y, 600)
        local b = Pill(a, 300, 28, label, function() Toggle(field, after) end)
        b:SetPoint("TOPLEFT", 0, y - 18)
        b.label, b.field = label, field
        local text = Font(a, "GameFontDisableSmall", note)
        text:SetPoint("TOPLEFT", 312, y - 22)
        text:SetWidth(290)
        text:SetJustifyH("LEFT")
        return b
    end
    -- Les sorts de l'addon se refont avec le nouveau réglage (hors combat).
    local function Respells()
        for _, R in pairs(G.editors or {}) do
            if R.Layout and not InCombatLockdown() then pcall(R.Layout) end
        end
        if addon.barre and addon.barre.Layout and not InCombatLockdown() then pcall(addon.barre.Layout) end
    end
    a.toggles = {
        Line(0, "Joystick de déplacement", "Pas de côté", "strafeOff", addon.ApplyKeys,
            "Gauche et droite décalent ton personnage au lieu de le faire tourner."),
        Line(-50, "Cadavre", "Target maintenu", "corpseOff", addon.ApplyKeys,
            "Maintenir Target dans l'appli vise le cadavre à fouiller devant toi."),
        Line(-100, "Sorts offensifs", "Ciblage auto", "autoTargetOff", Respells,
            "Sans cible ennemie, le sort prend l'ennemi le plus proche devant toi et part."),
        Line(-150, "Chat", "Saisie au-dessus du clavier", "chatRaiseOff", nil,
            "Quand tu écris, la ligne du chat monte en haut de l'écran."),
        Line(-200, "Mini-carte", "Bouton de la mini-carte", "minimapOff", addon.ShowMinimapButton,
            "Sinon, /stouch ouvre aussi ces réglages."),
    }
    -- Barres du jeu : cachées au choix (l'arc de sorts et le menu rond les remplacent).
    Section(a, "Barres du jeu", 0, -248, 600)
    for i, d in ipairs({{"Barres d'action cachées", "barsShown"}, {"Familier et postures cachés", "petStanceShown"},
        {"Micro-menu caché", "microShown"}, {"Sacs cachés", "bagsShown"}}) do
        local field = d[2]
        local b = Pill(a, 300, 30, d[1], function() Toggle(field, addon.ApplyBars) end)
        b:SetPoint("TOPLEFT", ((i - 1) % 2) * 310, -270 - math.floor((i - 1) / 2) * 36)
        b.label, b.field = d[1], field
        a.toggles[#a.toggles + 1] = b
    end
    a.note = Font(a, "GameFontDisableSmall", "Pour déplacer ce qui reste à l'écran : mode Édition du jeu (Échap).")
    a.note:SetPoint("TOPLEFT", 0, -344)
    a.note:SetWidth(600)
    a.note:SetJustifyH("LEFT")
    -- Profil du compte : les réglages de ce personnage servent de base aux autres.
    Section(a, "Profil du compte (tous tes personnages)", 0, -366, 600)
    a.modele = Font(a, "GameFontDisableSmall", "")
    a.modele:SetPoint("TOPLEFT", 312, -368)
    local garder = Pill(a, 300, 30, "Enregistrer comme modèle", function()
        addon.EnregistrerModele()
        G.Refresh()
    end)
    garder:SetPoint("TOPLEFT", 0, -388)
    local prendre = Pill(a, 300, 30, "Prendre mes réglages de compte", function()
        if addon.Modele() then StaticPopup_Show("STREAMINGTOUCH_PRENDRE_MODELE")
        else addon.Note("aucun modèle : enregistre d'abord tes réglages sur ton personnage principal.") end
    end)
    prendre:SetPoint("TOPLEFT", 310, -388)
    -- Partage en texte : une fenêtre avec une zone de texte, pour copier (Exporter) ou coller (Importer).
    local function Fenetre()
        if G.texte then return G.texte end
        local f = CreateFrame("Frame", "StreamingTouchTexte", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
        f:SetSize(580, 360)
        f:SetPoint("CENTER")
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:EnableMouse(true)
        if f.SetBackdrop then
            f:SetBackdrop({bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", tile = true, tileSize = 32, edgeSize = 32,
                insets = {left = 8, right = 8, top = 8, bottom = 8}})
        end
        f.titre = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        f.titre:SetPoint("TOP", 0, -18)
        f.aide = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        f.aide:SetPoint("TOP", 0, -44)
        f.aide:SetWidth(530)
        local zone = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        zone:SetPoint("TOPLEFT", 22, -78)
        zone:SetPoint("BOTTOMRIGHT", -42, 56)
        local eb = CreateFrame("EditBox", nil, zone)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(0)
        eb:SetFontObject(ChatFontNormal)
        eb:SetWidth(500)
        eb:SetScript("OnEscapePressed", function() f:Hide() end)
        zone:SetScrollChild(eb)
        f.eb = eb
        f.ok = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        f.ok:SetSize(170, 26)
        f.ok:SetPoint("BOTTOMRIGHT", -26, 20)
        local fermer = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
        fermer:SetSize(120, 26)
        fermer:SetPoint("BOTTOMLEFT", 26, 20)
        fermer:SetText("Fermer")
        fermer:SetScript("OnClick", function() f:Hide() end)
        if UISpecialFrames then table.insert(UISpecialFrames, "StreamingTouchTexte") end
        G.texte = f
        return f
    end
    local exporter = Pill(a, 300, 30, "Exporter mes réglages (texte)", function()
        local f = Fenetre()
        f.titre:SetText("Exporter mes réglages")
        f.aide:SetText("Tout le texte est sélectionné : Ctrl+C pour le copier, puis colle-le où tu veux."
            .. " Sur un autre personnage ou un autre PC : « Importer des réglages ».")
        f.eb:SetText(addon.Exporter())
        f.ok:SetText("Tout sélectionner")
        f.ok:SetScript("OnClick", function() f.eb:SetFocus() f.eb:HighlightText() end)
        f:Show()
        f.eb:SetFocus()
        f.eb:HighlightText()
    end)
    exporter:SetPoint("TOPLEFT", 0, -424)
    local importer = Pill(a, 300, 30, "Importer des réglages (texte)", function()
        local f = Fenetre()
        f.titre:SetText("Importer des réglages")
        f.aide:SetText("Colle le texte (Ctrl+V), puis « Importer ». Les réglages de Streaming Touch de ce personnage"
            .. " sont remplacés et l'interface se recharge. Texte d'une autre classe : les sorts de ta classe sont gardés.")
        f.eb:SetText("")
        f.ok:SetText("Importer")
        f.ok:SetScript("OnClick", function()
            if InCombatLockdown() then addon.Note("pas pendant un combat.") return end
            local ok, info = addon.Importer(f.eb:GetText())
            if ok then
                f:Hide()
                addon.Note("réglages importés" .. (info and (" (de " .. tostring(info) .. ")") or "") .. " : rechargement.")
                ReloadUI()
            else
                addon.Note("import impossible : " .. tostring(info) .. ".")
            end
        end)
        f:Show()
        f.eb:SetFocus()
    end)
    importer:SetPoint("TOPLEFT", 310, -424)
    if StaticPopupDialogs then StaticPopupDialogs["STREAMINGTOUCH_PRENDRE_MODELE"] = {
        text = "Remplacer les réglages de Streaming Touch de ce personnage par ceux de ton modèle ?\n\nL'interface va se recharger.",
        button1 = "Oui", button2 = "Annuler", timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
        OnAccept = function() if addon.PrendreModele() then ReloadUI() end end,
    } end

    -- 2. Boutons du jeu : un groupe à gauche, ses réglages à droite.
    local s = p.pages[2]
    s.groups = {}
    for i, group in ipairs(S.GROUPS) do
        local b = Pill(s, 170, 34, group.name, function()
            S.group = i
            G.Refresh()
        end)
        b:SetPoint("TOPLEFT", 0, -(i - 1) * 40)
        s.groups[i] = b
    end
    local r = CreateFrame("Frame", nil, s)
    r:SetPoint("TOPLEFT", 186, 0)
    r:SetSize(420, 296)
    s.previews = {}
    for i = 1, 3 do
        local tile = CreateFrame("Button", nil, r)
        addon.radial.Visual(tile)
        tile:EnableMouse(false)
        tile:SetPoint("TOPLEFT", (i - 1) * 58, 0)
        s.previews[i] = tile
    end
    s.title = Font(r, "GameFontNormalLarge", "", 1, .86, .45)
    s.title:SetPoint("TOPLEFT", 186, -4)
    s.count = Font(r, "GameFontDisableSmall")
    s.count:SetPoint("TOPLEFT", 186, -26)
    local function Row(text, y) Font(r, "GameFontNormalSmall", text, 1, .82, .32):SetPoint("TOPLEFT", 0, y) end
    Row("Forme", -72)
    s.shapes = {}
    for i, shape in ipairs(S.SHAPES) do
        local b = Pill(r, 96, 30, shape[2], function() S.Set("shape", shape[1]) end)
        b:SetPoint("TOPLEFT", 84 + (i - 1) * 102, -64)
        s.shapes[i] = b
    end
    Row("Bord", -110)
    s.swatches = {}
    for i, c in ipairs(addon.radial.COLORS) do
        local w = CreateFrame("Button", nil, r)
        w:SetSize(24, 24)
        w:SetPoint("TOPLEFT", 84 + (i - 1) * 30, -104)
        w.sel = w:CreateTexture(nil, "BACKGROUND")
        w.sel:SetColorTexture(1, .9, .55, 1)
        w.sel:SetPoint("TOPLEFT", -3, 3)
        w.sel:SetPoint("BOTTOMRIGHT", 3, -3)
        w.tex = w:CreateTexture(nil, "ARTWORK")
        w.tex:SetAllPoints()
        if c[3] then w.tex:SetColorTexture(c[3], c[4], c[5], 1) else w.tex:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up") end
        w.key = c[1]
        w:SetScript("OnClick", function() S.Set("color", c[1]) end)
        s.swatches[i] = w
    end
    Row("Taille", -148)
    s.size = Stepper(r, 84, -140, function() S.Step("size", -.1, .5, 2) end, function() S.Step("size", .1, .5, 2) end)
    Row("Opacité", -186)
    s.alpha = Stepper(r, 84, -178, function() S.Step("alpha", -.1, .2, 1) end, function() S.Step("alpha", .1, .2, 1) end)
    Row("Textes", -224)
    s.hotkey = Pill(r, 150, 30, "", function()
        local _, cfg = S.Current()
        S.Set("hotkey", not cfg.hotkey)
    end)
    s.hotkey:SetPoint("TOPLEFT", 84, -216)
    s.name = Pill(r, 160, 30, "", function()
        local _, cfg = S.Current()
        S.Set("name", not cfg.name)
    end)
    s.name:SetPoint("LEFT", s.hotkey, "RIGHT", 8, 0)
    local copy = Pill(s, 170, 30, "Copier sur tous", function()
        local _, cfg = S.Current()
        for _, group in ipairs(S.GROUPS) do
            local target = S.Get(group.key)
            for k in pairs(S.DEFAULT) do target[k] = cfg[k] end
        end
        S.Changed(true)
    end)
    copy:SetPoint("TOPLEFT", 0, -220)
    local resetOne = Pill(s, 170, 30, "Remettre ce groupe", function()
        local group = S.Current()
        if StreamingTouchDB.skin then StreamingTouchDB.skin[group.key] = nil end
        S.Changed(true)
    end)
    resetOne:SetPoint("TOPLEFT", 0, -256)
    local resetAll
    resetAll = Pill(r, 170, 30, "Tout remettre", function()
        if not resetAll.armed then
            resetAll.armed = true
            resetAll.text:SetText("Confirmer ?")
            C_Timer.After(3, function() resetAll.armed = nil resetAll.text:SetText("Tout remettre") end)
            return
        end
        resetAll.armed = nil
        resetAll.text:SetText("Tout remettre")
        StreamingTouchDB.skin = nil
        S.Changed(true)
    end)
    resetAll:SetPoint("TOPLEFT", 84, -256)

    -- 3. Menu rond : éditeur, affichage, taille.
    local m = p.pages[3]
    Section(m, "Menu rond", 0, 0, 600)
    local open = Pill(m, 300, 40, "Modifier le menu rond", function()
        G.sub[3] = "edit"
        G.Refresh()
    end, "Interface\\Icons\\INV_Misc_Gem_Variety_01")
    open:SetPoint("TOPLEFT", 0, -26)
    m.help = Font(m, "GameFontHighlightSmall", "Pages, boutons, icônes, couleurs, formes et noms : sous-onglet « Modifier le menu rond ».")
    m.help:SetPoint("TOPLEFT", 0, -76)
    Section(m, "Bouton Menu à l'écran", 0, -104, 600)
    m.show = Pill(m, 140, 32, "Affiché", function()
        StreamingTouchDB.radialOff = nil
        addon.radial.Build()
        addon.radial.Apply()
        G.Refresh()
    end)
    m.show:SetPoint("TOPLEFT", 0, -128)
    m.hide = Pill(m, 140, 32, "Masqué", function()
        StreamingTouchDB.radialOff = true
        addon.radial.Apply()
        G.Refresh()
    end)
    m.hide:SetPoint("LEFT", m.show, "RIGHT", 8, 0)
    local home = Pill(m, 200, 32, "Remettre à sa place", function()
        addon.radial.Config().pos = nil
        addon.radial.Apply()
    end)
    home:SetPoint("LEFT", m.hide, "RIGHT", 8, 0)
    Section(m, "Taille du menu rond (ouvert)", 0, -176, 600)
    m.size = Stepper(m, 0, -200, function()
        local cfg = addon.radial.Config()
        cfg.scale = math.max(.5, (cfg.scale or 1) - .1)
        addon.radial.Apply()
        G.Refresh()
    end, function()
        local cfg = addon.radial.Config()
        cfg.scale = math.min(2, (cfg.scale or 1) + .1)
        addon.radial.Apply()
        G.Refresh()
    end, "100 %", function()
        addon.radial.Config().scale = 1
        addon.radial.Apply()
        G.Refresh()
    end)
    -- 3.27 : la taille du petit bouton « Menu », à part.
    Section(m, "Taille du bouton Menu", 0, -246, 600)
    m.keySize = Stepper(m, 0, -270, function()
        local cfg = addon.radial.Config()
        cfg.keyScale = math.max(.4, (tonumber(cfg.keyScale) or cfg.scale or 1) - .1)
        addon.radial.Apply()
        G.Refresh()
    end, function()
        local cfg = addon.radial.Config()
        cfg.keyScale = math.min(2, (tonumber(cfg.keyScale) or cfg.scale or 1) + .1)
        addon.radial.Apply()
        G.Refresh()
    end, "100 %", function()
        addon.radial.Config().keyScale = 1
        addon.radial.Apply()
        G.Refresh()
    end)

    -- 4. Sorts : le rond de sorts (affiché ou masqué), sa façon de s'ouvrir et sa place.
    local z = p.pages[4]
    local spells = addon.spells
    local function Armed(button, label, action)
        if not button.armed then
            button.armed = true
            button.text:SetText("Confirmer ?")
            C_Timer.After(3, function() button.armed = nil button.text:SetText(label) end)
            return
        end
        button.armed = nil
        button.text:SetText(label)
        action()
        G.Refresh()
    end
    Section(z, "Rond de sorts", 0, 0, 600)
    local function Place(place)
        local db = StreamingTouchDB
        if place == "off" then
            db.spellRingOff = true
        else
            db.spellRingOff = nil
            spells.Build()
        end
        spells.Apply()
        G.Refresh()
    end
    z.free = Pill(z, 170, 32, "Affiché", function() Place("on") end, "Interface\\Icons\\Spell_Nature_RavenForm")
    z.free:SetPoint("TOPLEFT", 0, -24)
    z.off = Pill(z, 130, 32, "Masqué", function() Place("off") end)
    z.off:SetPoint("LEFT", z.free, "RIGHT", 8, 0)
    local function Mode(open)
        StreamingTouchDB.spellRingOff = nil
        spells.Config().open = open
        spells.Build()
        spells.Apply()
        G.Refresh()
    end
    z.touch = Pill(z, 150, 28, "S'ouvre au toucher", function() Mode("key") end)
    z.touch:SetPoint("TOPLEFT", 0, -62)
    z.fixed = Pill(z, 150, 28, "Toujours affiché", function() Mode("fixed") end)
    z.fixed:SetPoint("LEFT", z.touch, "RIGHT", 8, 0)
    local function Layout(kind)
        spells.Config().layout = kind
        spells.Apply()
        G.Refresh()
    end
    z.mobile = Pill(z, 160, 28, "Autour du joystick", function() Layout("joystick") end)
    z.fan = Pill(z, 90, 28, "Éventail", function() Layout("fan") end)
    z.fan:SetPoint("LEFT", z.mobile, "RIGHT", 6, 0)
    z.round = Pill(z, 90, 28, "En rond", function() Layout("round") end)
    z.round:SetPoint("LEFT", z.fan, "RIGHT", 6, 0)
    z.note = Font(z, "GameFontDisableSmall", "")
    z.note:SetPoint("TOPLEFT", 0, -98)
    z.note:SetWidth(600)
    z.note:SetJustifyH("LEFT")
    local edit = Pill(z, 250, 30, "Modifier les sorts", function()
        G.sub[4] = "edit"
        G.Refresh()
    end, "Interface\\Icons\\Spell_Nature_RavenForm")
    edit:SetPoint("TOPLEFT", 0, -120)
    z.size = Stepper(z, 262, -120, function()
        local cfg = spells.Config()
        cfg.scale = math.max(.5, (cfg.scale or 1) - .1)
        spells.Apply()
        G.Refresh()
    end, function()
        local cfg = spells.Config()
        cfg.scale = math.min(2, (cfg.scale or 1) + .1)
        spells.Apply()
        G.Refresh()
    end, "100 %", function()
        spells.Config().scale = 1
        spells.Apply()
        G.Refresh()
    end)
    local back = Pill(z, 250, 28, "Remettre à sa place", function()
        local cfg = spells.Config()
        cfg.pos, cfg.stickR, cfg.gap, cfg.arrowPos, cfg.arcFrom, cfg.arcTo = nil, nil, nil, nil, nil, nil
        spells.Apply()
        G.Refresh()
    end)
    back:SetPoint("TOPLEFT", 0, -158)
    z.ringAdvice = Pill(z, 200, 28, "Sorts conseillés", function(self)
        Armed(self, "Sorts conseillés", function()
            local cfg = spells.Config()
            local fresh = spells.Fresh()
            cfg.pages, cfg.v = fresh.pages, fresh.v
            spells.ed = {kind = "page", page = 1, mode = "props", cat = 1, actStart = 0, iconStart = 0}
            spells.Apply()
        end)
    end)
    z.ringAdvice:SetPoint("LEFT", back, "RIGHT", 8, 0)
    -- Autour du joystick : caler l'arc sur le joystick CAM, et son écart.
    z.calib = Pill(z, 250, 32, "Caler sur le joystick", function()
        p:Hide()
        spells.Calibrate(function() if not InCombatLockdown() then G.Open(4) end end)
    end, "Interface\\Icons\\Ability_Hunter_SniperShot")
    z.calib:SetPoint("TOPLEFT", 0, -198)
    z.gapLabel = Font(z, "GameFontNormalSmall", "Écart", 1, .82, .32)
    z.gapLabel:SetPoint("TOPLEFT", 270, -207)
    z.gap = Stepper(z, 316, -198, function()
        local cfg = spells.Config()
        cfg.gap = math.max(-40, (tonumber(cfg.gap) or 0) - 8)
        spells.Apply()
        G.Refresh()
    end, function()
        local cfg = spells.Config()
        cfg.gap = math.min(160, (tonumber(cfg.gap) or 0) + 8)
        spells.Apply()
        G.Refresh()
    end)
    -- Début et fin de l'arc : « + » fait glisser le sort dans le sens des aiguilles d'une montre.
    local function Arc(field, delta)
        local cfg = spells.Config()
        local from = tonumber(cfg.arcFrom) or spells.ARC_FROM
        local to = tonumber(cfg.arcTo) or spells.ARC_TO
        if field == "arcFrom" then from = from + delta else to = to + delta end
        if math.abs(to - from) < 20 or math.abs(to - from) > 300 then return end
        cfg.arcFrom, cfg.arcTo = from, to
        spells.Apply()
        G.Refresh()
    end
    z.fromLabel = Font(z, "GameFontNormalSmall", "Début", 1, .82, .32)
    z.fromLabel:SetPoint("TOPLEFT", 0, -247)
    z.from = Stepper(z, 60, -238, function() Arc("arcFrom", 5) end, function() Arc("arcFrom", -5) end)
    z.toLabel = Font(z, "GameFontNormalSmall", "Fin", 1, .82, .32)
    z.toLabel:SetPoint("TOPLEFT", 270, -247)
    z.to = Stepper(z, 316, -238, function() Arc("arcTo", 5) end, function() Arc("arcTo", -5) end)
    z.move = Pill(z, 250, 32, "Déplacer l'arc", function()
        p:Hide()
        spells.StartMove(function() if not InCombatLockdown() then G.Open(4) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    z.move:SetPoint("TOPLEFT", 0, -278)
    -- Flèches de page (à côté de l'arc) : affichées ou non. Sans elles : Couche 2 et page de combat.
    z.arrows = Pill(z, 230, 32, "Flèches de page : oui", function()
        local cfg = spells.Config()
        cfg.arrowsOff = not cfg.arrowsOff or nil
        spells.Apply()
        G.Refresh()
    end)
    z.arrows:SetPoint("TOPLEFT", 270, -278)

    -- 5. Chat : place, largeur, lignes, taille du texte, fond.
    local c = p.pages[5]
    local function Chat()
        if addon.PositionChat and not InCombatLockdown() then addon.PositionChat() end
        G.Refresh()
    end
    Section(c, "Petit chat", 0, 0, 600)
    -- Placer au doigt (petit ou grand chat) : les réglages reviennent après le petit ; après le grand,
    -- on le laisse affiché pour le voir.
    local function PlaceChat(arg)
        local slash = SlashCmdList.STREAMINGTOUCHCHAT
        if not slash then return end
        p:Hide()
        slash(arg)
        local placer = _G.StreamingTouchChatPlacer
        if placer and not placer.chReturn then
            placer.chReturn = true
            placer:HookScript("OnHide", function(self)
                if self.stMode ~= "big" and not InCombatLockdown() then G.Open(5) end
            end)
        end
    end
    local place = Pill(c, 230, 34, "Placer au doigt", function() PlaceChat("") end, "Interface\\Icons\\INV_Letter_15")
    place:SetPoint("TOPLEFT", 0, -24)
    c.place = place
    local home = Pill(c, 230, 34, "Remettre comme avant", function()
        local db = StreamingTouchDB
        db.chatPos, db.chatWidth, db.chatRows = nil, nil, nil
        if addon.SetChatBig then addon.SetChatBig(false) end
        Chat()
    end)
    home:SetPoint("LEFT", place, "RIGHT", 8, 0)
    c.home = home
    -- Bouton + / - à côté du chat (grand chat au milieu de l'écran).
    c.sizeKey = Pill(c, 120, 34, "Bouton + : oui", function()
        local db = StreamingTouchDB
        db.chatSizeOff = not db.chatSizeOff or nil
        Chat()
    end)
    c.sizeKey:SetPoint("LEFT", home, "RIGHT", 8, 0)
    c.help = Font(c, "GameFontDisableSmall", "Coin haut gauche du chat au doigt. Bouton + : grand chat au milieu (aussi quand tu écris).")
    c.help:SetPoint("TOPLEFT", 0, -66)
    Section(c, "Largeur", 0, -92, 290)
    c.width = Stepper(c, 0, -116, function()
        local db = StreamingTouchDB
        db.chatWidth = math.max(.5, (tonumber(db.chatWidth) or 1) - .1)
        Chat()
    end, function()
        local db = StreamingTouchDB
        db.chatWidth = math.min(2.5, (tonumber(db.chatWidth) or 1) + .1)
        Chat()
    end)
    Section(c, "Lignes", 310, -92, 290)
    c.rows = Stepper(c, 310, -116, function()
        local db = StreamingTouchDB
        db.chatRows = math.max(2, (db.chatRows or addon.CHAT_ROWS or 4) - 1)
        Chat()
    end, function()
        local db = StreamingTouchDB
        db.chatRows = math.min(15, (db.chatRows or addon.CHAT_ROWS or 4) + 1)
        Chat()
    end)
    -- Taille du texte et fond : réglages du jeu lui-même, pour toutes les fenêtres de chat.
    local function Frames()
        local list = {}
        for i = 1, NUM_CHAT_WINDOWS or 10 do
            local f = _G["ChatFrame" .. i]
            if f then list[#list + 1] = f end
        end
        return list
    end
    local function TextSize(delta)
        if not ChatFrame1 or not ChatFrame1.GetFont then return end
        local size = math.floor((select(2, ChatFrame1:GetFont()) or 14) + .5) + delta
        size = math.max(8, math.min(24, size))
        for _, f in ipairs(Frames()) do
            if FCF_SetChatWindowFontSize then
                pcall(FCF_SetChatWindowFontSize, nil, f, size)
            else
                local font, _, flags = f:GetFont()
                if font then f:SetFont(font, size, flags) end
            end
        end
        Chat()
    end
    local function Alpha(delta)
        local alpha = GetChatWindowInfo and select(6, GetChatWindowInfo(1)) or .25
        alpha = math.max(0, math.min(1, math.floor(((tonumber(alpha) or .25) + delta) * 10 + .5) / 10))
        for _, f in ipairs(Frames()) do
            if FCF_SetWindowAlpha then pcall(FCF_SetWindowAlpha, f, alpha) end
        end
        G.chatAlpha = alpha
        G.Refresh()
    end
    Section(c, "Taille du texte", 0, -164, 290)
    c.font = Stepper(c, 0, -188, function() TextSize(-1) end, function() TextSize(1) end)
    Section(c, "Fond du chat", 310, -164, 290)
    c.alpha = Stepper(c, 310, -188, function() Alpha(-.1) end, function() Alpha(.1) end)
    -- Grand chat : bouton + à côté du chat, et pendant qu'on écrit.
    Section(c, "Grand chat (bouton + et quand tu écris)", 0, -236, 600)
    local bigPlace = Pill(c, 230, 34, "Placer au doigt", function() PlaceChat("grand") end, "Interface\\Icons\\INV_Letter_15")
    bigPlace:SetPoint("TOPLEFT", 0, -260)
    local middle = Pill(c, 230, 34, "Au milieu", function()
        local db = StreamingTouchDB
        db.bigPos, db.bigWidth, db.bigRows = nil, nil, nil
        Chat()
    end)
    middle:SetPoint("LEFT", bigPlace, "RIGHT", 8, 0)
    Section(c, "Largeur", 0, -306, 290)
    c.bigWidth = Stepper(c, 0, -330, function()
        local db = StreamingTouchDB
        db.bigWidth = math.max(.6, (tonumber(db.bigWidth) or 1) - .1)
        Chat()
    end, function()
        local db = StreamingTouchDB
        db.bigWidth = math.min(1.5, (tonumber(db.bigWidth) or 1) + .1)
        Chat()
    end)
    Section(c, "Lignes", 310, -306, 290)
    c.bigRows = Stepper(c, 310, -330, function()
        local db = StreamingTouchDB
        db.bigRows = math.max(4, (db.bigRows or addon.BIG_ROWS or 14) - 1)
        Chat()
    end, function()
        local db = StreamingTouchDB
        db.bigRows = math.min(24, (db.bigRows or addon.BIG_ROWS or 14) + 1)
        Chat()
    end)
    if addon.barre then addon.barre.BuildSettings(p.pages[6], G) end
    for k, extra in ipairs(addon.extraTabs or {}) do
        local page = p.pages[6 + k]
        page.tabIndex = 6 + k
        pcall(extra.build, page, G)
    end
end

function G.Refresh()
    local commandes = G.panel and G.panel.pages and G.panel.pages[1]
    if commandes and commandes.modele then
        local m = addon.Modele and addon.Modele()
        commandes.modele:SetText(m and ("Modèle : " .. (m.source or "?")) or "Aucun modèle enregistré pour l'instant.")
    end
    local p = G.panel
    if not p or not p:IsShown() then return end
    for i, b in ipairs(p.tabs) do b:Paint(i == G.tab) end
    for i, page in ipairs(p.pages) do
        local editing = G.editors[i] and G.sub[i] == "edit" or false
        page:SetShown(i == G.tab and not editing)
        if p.edits[i] then p.edits[i]:SetShown(i == G.tab and editing) end
        if p.subbars[i] then
            p.subbars[i]:SetShown(i == G.tab)
            p.subbars[i].view:Paint(not editing)
            p.subbars[i].edit:Paint(editing)
        end
    end
    for i, R in pairs(G.editors) do
        if i == G.tab and G.sub[i] == "edit" then
            R.Config()
            R.Dock(p.edits[i])
            R.editor:Show()
            R.RefreshEditor()
        elseif R.editor and R.editor.dock and R.editor:IsShown() then
            R.editor:Hide()
        end
    end
    local db = StreamingTouchDB or {}
    local a = p.pages[1]
    for _, b in ipairs(a.toggles) do
        local on = not db[b.field]
        b.text:SetText(b.label .. (on and " : oui" or " : non"))
        b:Paint(on)
    end

    local s = p.pages[2]
    local group, cfg = S.Current()
    for i, b in ipairs(s.groups) do b:Paint(i == S.group) end
    local list = group.list()
    s.title:SetText(group.name)
    s.count:SetText(#list == 0 and "Pas affichés en ce moment" or (#list .. " boutons"))
    for i, tile in ipairs(s.previews) do
        local b = list[i]
        local icon = b and (b.icon or (b:GetName() and _G[b:GetName() .. "Icon"]))
        local texture = icon and icon:GetTexture() or "Interface\\Icons\\INV_Misc_QuestionMark"
        addon.radial.Paint(tile, 50, texture, cfg.shape == "origine" and "aucun" or cfg.color, cfg.shape == "rond" and "round" or "square", "")
        tile:SetAlpha(cfg.alpha or 1)
    end
    for i, b in ipairs(s.shapes) do b:Paint(S.SHAPES[i][1] == cfg.shape) end
    for _, w in ipairs(s.swatches) do w.sel:SetShown(w.key == cfg.color) end
    s.size:SetText(Percent(cfg.size))
    s.alpha:SetText(Percent(cfg.alpha))
    s.hotkey.text:SetText(cfg.hotkey and "Raccourci : oui" or "Raccourci : non")
    s.name.text:SetText(cfg.name and "Nom macro : oui" or "Nom macro : non")
    s.hotkey:Paint(cfg.hotkey)
    s.name:Paint(cfg.name)

    local m = p.pages[3]
    m.show:Paint(not db.radialOff)
    m.hide:Paint(db.radialOff and true or false)
    m.size:SetText(Percent(addon.radial.Config().scale))
    if m.keySize then
        local rc = addon.radial.Config()
        m.keySize:SetText(Percent(tonumber(rc.keyScale) or rc.scale or 1))
    end

    local z = p.pages[4]
    local spellCfg = addon.spells.Config()
    local off = db.spellRingOff and true or false
    z.free:Paint(not off)
    z.off:Paint(off)
    z.touch:Paint(not off and spellCfg.open ~= "fixed")
    local fixedNow = not off and spellCfg.open == "fixed"
    local layout = spellCfg.layout
    local isMobile = layout == nil or layout == "joystick" or layout == "mobile" or layout == "arc"
    z.mobile:ClearAllPoints()
    z.mobile:SetPoint("TOPLEFT", 314, -62)
    local hug = fixedNow and isMobile
    for _, w in ipairs({z.calib, z.gapLabel, z.gap, z.gap.minus, z.gap.plus, z.fromLabel, z.from, z.from.minus,
        z.from.plus, z.toLabel, z.to, z.to.minus, z.to.plus, z.move}) do w:SetShown(hug) end
    local gap = tonumber(spellCfg.gap) or 0
    z.gap:SetText((gap > 0 and "+" or "") .. gap)
    local sp = addon.spells
    for _, e in ipairs({{z.from, spellCfg.arcFrom, sp.ARC_FROM}, {z.to, spellCfg.arcTo, sp.ARC_TO}}) do
        local v = math.floor(e[3] - (tonumber(e[2]) or e[3]) + .5)
        e[1]:SetText((v > 0 and "+" or "") .. v .. "°")
    end
    for _, b in ipairs({z.mobile, z.fan, z.round}) do b:SetShown(fixedNow) end
    z.mobile:Paint(isMobile)
    z.fan:Paint(layout == "fan")
    z.round:Paint(layout == "round")
    z.fixed:Paint(not off and spellCfg.open == "fixed")
    z.arrows:SetShown(fixedNow)
    z.arrows.text:SetText(spellCfg.arrowsOff and "Flèches de page : non" or "Flèches de page : oui")
    z.arrows:Paint(not spellCfg.arrowsOff)
    z.note:SetText(off and "Le rond de sorts n'est plus à l'écran."
        or hug and "Autour du joystick CAM. Flèches : page précédente / suivante ; glisse une flèche pour la mettre où tu veux. « Caler sur le joystick » : son cercle, puis ton premier et ton dernier sort."
        or spellCfg.open == "fixed" and "Les sorts restent autour du bouton Sorts : touche-le pour passer à la page suivante."
        or "Touche le bouton Sorts pour ouvrir le rond, touche un sort pour le lancer.")
    z.size:SetText(Percent(spellCfg.scale))
    local c = p.pages[5]
    c.width:SetText(Percent(tonumber(db.chatWidth) or 1))
    c.rows:SetText(tostring(db.chatRows or addon.CHAT_ROWS or 4))
    c.sizeKey.text:SetText(db.chatSizeOff and "Bouton + : non" or "Bouton + : oui")
    c.sizeKey:Paint(not db.chatSizeOff)
    c.bigWidth:SetText(Percent(tonumber(db.bigWidth) or 1))
    c.bigRows:SetText(tostring(db.bigRows or addon.BIG_ROWS or 14))
    local size = ChatFrame1 and ChatFrame1.GetFont and select(2, ChatFrame1:GetFont())
    c.font:SetText(size and tostring(math.floor(size + .5)) or "-")
    local alpha = G.chatAlpha or (GetChatWindowInfo and select(6, GetChatWindowInfo(1)))
    c.alpha:SetText(alpha and Percent(alpha) or "-")
    if addon.barre then addon.barre.RefreshSettings(p.pages[6]) end
    for k, extra in ipairs(addon.extraTabs or {}) do pcall(extra.refresh, p.pages[6 + k]) end
end

function G.Open(tab)
    if InCombatLockdown() then addon.Say("réglages hors combat.") return end
    if not G.panel then G.Build() end
    G.tab = tab or G.tab
    local p = G.panel
    p:SetSize(700, 580)
    p:SetScale(math.min(1, UIParent:GetHeight() * .96 / 580, UIParent:GetWidth() * .96 / 700))
    G.chatAlpha = nil
    p:Show()
    G.Refresh()
end

-- Ouvre l'éditeur d'un rond (menu ou sorts) directement dans les réglages.
function G.OpenEdit(R)
    for i, inst in pairs(G.editors) do
        if inst == R then
            G.sub[i] = "edit"
            G.Open(i)
            return G.panel and G.panel:IsShown()
        end
    end
end

function G.Toggle()
    if G.panel and G.panel:IsShown() then G.panel:Hide() else G.Open() end
end

end

-- ==== 3.0.1 : les réglages façon Blizzard =================================================================
-- Même contenu, nouvel habit : la fenêtre des options du jeu (fond sombre et cadre doré), les catégories en
-- liste à gauche (comme les options de Blizzard), les boutons rouges et or du jeu, en plus grand pour le doigt.
do
local G = addon.settings
if G then
    local UP, DOWN, HL = "Interface\\Buttons\\UI-Panel-Button-Up", "Interface\\Buttons\\UI-Panel-Button-Down",
        "Interface\\Buttons\\UI-Panel-Button-Highlight"
    local ROW_HL = "Interface\\QuestFrame\\UI-QuestTitleHighlight"
    local GOLD, WHITE_TXT = {1, .82, 0}, {1, 1, 1}
    local function HideBox(box)
        if type(box) == "table" and box.parts then
            for _, t in ipairs(box.parts) do t:SetAlpha(0) end
        end
    end
    -- Le bouton du jeu en trois morceaux (les bouts gardent leur forme, le milieu s'étire).
    local function Slices(b)
        local h = b:GetHeight()
        local cap = math.max(6, math.floor(h * 12 / 22 + .5))
        local function piece(l, r)
            local t = b:CreateTexture(nil, "BACKGROUND", nil, 3)
            t:SetTexCoord(l, r, 0, .6875)
            return t
        end
        b.bl, b.bm, b.br = piece(0, .09375), piece(.09375, .53125), piece(.53125, .625)
        b.bl:SetPoint("TOPLEFT") b.bl:SetPoint("BOTTOMLEFT") b.bl:SetWidth(cap)
        b.br:SetPoint("TOPRIGHT") b.br:SetPoint("BOTTOMRIGHT") b.br:SetWidth(cap)
        b.bm:SetPoint("TOPLEFT", b.bl, "TOPRIGHT") b.bm:SetPoint("BOTTOMRIGHT", b.br, "BOTTOMLEFT")
        b.bh = b:CreateTexture(nil, "BACKGROUND", nil, 4)
        b.bh:SetTexture(HL)
        b.bh:SetTexCoord(0, .625, 0, .6875)
        b.bh:SetBlendMode("ADD")
        b.bh:SetAllPoints()
    end
    local function SetArt(b, file)
        for _, t in ipairs({b.bl, b.bm, b.br}) do t:SetTexture(file) end
    end
    local function BlizzButton(b)
        HideBox(b.edge) HideBox(b.fill)
        Slices(b)
        -- 3.0.7 : activé = bouton vert avec une coche ; pas activé = le bouton rouge normal.
        b.check = b:CreateTexture(nil, "OVERLAY", nil, 3)
        b.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
        b.check:SetSize(22, 22)
        b.check:SetPoint("LEFT", 8, 0)
        b.check:Hide()
        function b:Look(on, hot, down)
            SetArt(self, down and DOWN or UP)
            self.bh:SetAlpha(hot and .35 or 0)
            if on then for _, t in ipairs({self.bl, self.bm, self.br}) do t:SetVertexColor(.3, 1, .3) end
            else for _, t in ipairs({self.bl, self.bm, self.br}) do t:SetVertexColor(1, 1, 1) end end
            self.check:SetShown(on and true or false)
        end
        hooksecurefunc(b, "Paint", function(self, on)
            local c = on and WHITE_TXT or GOLD
            self.text:SetTextColor(c[1], c[2], c[3])
        end)
        if b.text.SetShadowOffset then b.text:SetShadowOffset(1, -1) end
        b:Paint(b.on)
    end
    -- Une catégorie de la liste de gauche : texte doré, ligne surlignée quand elle est choisie.
    local function BlizzCategory(b)
        HideBox(b.edge) HideBox(b.fill)
        b.row = b:CreateTexture(nil, "BACKGROUND", nil, 3)
        b.row:SetTexture(ROW_HL)
        b.row:SetBlendMode("ADD")
        b.row:SetPoint("TOPLEFT", 0, -2)
        b.row:SetPoint("BOTTOMRIGHT", 0, 2)
        b.mark = b:CreateTexture(nil, "ARTWORK")
        b.mark:SetColorTexture(1, .82, 0, 1)
        b.mark:SetSize(3, b:GetHeight() - 10)
        b.mark:SetPoint("LEFT", 0, 0)
        function b:Look(on, hot)
            self.row:SetAlpha(on and .85 or hot and .35 or 0)
            self.mark:SetShown(on and true or false)
        end
        hooksecurefunc(b, "Paint", function(self, on)
            local c = on and WHITE_TXT or GOLD
            self.text:SetTextColor(c[1], c[2], c[3])
        end)
        if b.icon then b.icon:Show() b.text:ClearAllPoints() b.text:SetPoint("LEFT", b.icon, "RIGHT", 9, 0)
        else b.text:ClearAllPoints() b.text:SetPoint("LEFT", 14, 0) end
        b.text:SetFontObject(GameFontNormal)
        b:Paint(b.on)
    end
    local function Tree(frame, depth, tabs)
        if not frame or depth > 12 then return end
        for _, c in ipairs({frame:GetChildren()}) do
            if c.Look and c.Paint and c.edge and c.fill and c.text and not c.stBlizz2 and not tabs[c] then
                c.stBlizz2 = true
                pcall(BlizzButton, c)
            end
            Tree(c, depth + 1, tabs)
        end
    end
    local function Skin()
        local p = G.panel
        if not p then return end
        local tabs = {}
        for _, b in ipairs(p.tabs or {}) do tabs[b] = true end
        if not p.stBlizz then
            p.stBlizz = true
            HideBox(p.edge) HideBox(p.back)
            if p.SetBackdrop then
                p:SetBackdrop({bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
                    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border", tile = true, tileSize = 32, edgeSize = 32,
                    insets = {left = 11, right = 12, top = 12, bottom = 11}})
                p:SetBackdropColor(0, 0, 0, .92)
            end
            -- Bandeau : le titre posé sur la bannière dorée du jeu.
            for _, r in ipairs({p:GetChildren()}) do
                if r.GetHeight and math.floor(r:GetHeight() + .5) == 56 and r ~= p.close then
                    for _, t in ipairs({r:GetRegions()}) do
                        if t.GetObjectType and t:GetObjectType() == "Texture" and t ~= p.logo then t:SetAlpha(0) end
                    end
                end
            end
            local banner = p:CreateTexture(nil, "ARTWORK")
            banner:SetTexture("Interface\\DialogFrame\\UI-DialogBox-Header")
            banner:SetSize(360, 64)
            banner:SetPoint("TOP", 0, 14)
            p.banner = banner
            if p.title then p.title:SetAlpha(0) end
            local bt = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            bt:SetText("Streaming Touch")
            bt:SetPoint("TOP", banner, "TOP", 0, -14)
            -- Liste des catégories à gauche, dans un cadre en creux.
            local side = CreateFrame("Frame", nil, p, BackdropTemplateMixin and "BackdropTemplate" or nil)
            side:SetPoint("TOPLEFT", 16, -74)
            side:SetSize(188, 506)
            if side.SetBackdrop then
                side:SetBackdrop({bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16,
                    insets = {left = 4, right = 4, top = 4, bottom = 4}})
                side:SetBackdropColor(.06, .05, .03, .75)
                side:SetBackdropBorderColor(.75, .6, .3, .9)
            end
            side:SetFrameLevel(p:GetFrameLevel() + 1)
            p.side = side
            local k = 0
            for i, b in ipairs(p.tabs) do
                if b:IsShown() or i ~= 2 then
                    if i ~= 2 then
                        b:ClearAllPoints()
                        b:SetSize(176, 40)
                        b:SetPoint("TOPLEFT", side, "TOPLEFT", 6, -8 - k * 42)
                        b:SetFrameLevel(side:GetFrameLevel() + 2)
                        k = k + 1
                    end
                end
                pcall(BlizzCategory, b)
            end
            -- Le contenu à droite de la liste.
            local function Move(frame, dy)
                if not frame then return end
                local _, _, _, x, y = frame:GetPoint(1)
                if not y then return end
                frame:ClearAllPoints()
                frame:SetPoint("TOPLEFT", p, "TOPLEFT", 216, y + dy)
            end
            for i = 1, #p.pages do
                Move(p.pages[i], 42)
                if p.subbars[i] then Move(p.subbars[i], 42) end
                if p.edits[i] then Move(p.edits[i], 42) end
            end
        end
        Tree(p, 0, tabs)
        p:SetSize(900, 600)
        p:SetScale(math.min(1, UIParent:GetHeight() * .96 / 600, UIParent:GetWidth() * .96 / 900))
    end
    G.SkinBlizzard = Skin
    -- 4.0.0 : l'habit est remis après chaque Refresh (G.Open en fait un) : plus de seconde définition de G.Open.
    hooksecurefunc(G, "Refresh", function() pcall(Skin) end)
end
end

-- 3.0.2 : le tri des réglages. L'arc est toujours autour du joystick et toujours affiché : ses anciens
-- choix (au toucher, éventail, en rond, début/fin, flèches) et le partage en texte quittent le menu.
do
    local G = addon.settings
    local function Compact(z, rules)
        for _, list in ipairs({{z:GetChildren()}, {z:GetRegions()}}) do
            for _, o in ipairs(list) do
                if o.GetNumPoints and o:GetNumPoints() == 1 then
                    local pt, rel, rp, x, y = o:GetPoint(1)
                    if rel == z and pt == "TOPLEFT" and y then
                        if not o.stY or math.abs(y - (o.stY + (o.stShift or 0))) > .5 then o.stY = y end
                        local shift = 0
                        for _, r in ipairs(rules) do if o.stY <= r[1] then shift = r[2] end end
                        o.stShift = shift
                        o:ClearAllPoints()
                        o:SetPoint(pt, rel, rp, x, o.stY + shift)
                    end
                end
            end
        end
    end
    local function Tri()
        local p = G and G.panel
        if not p or not p.pages then return end
        local z = p.pages[4]
        if z then
            for _, k in ipairs({"touch", "fixed", "mobile", "fan", "round", "note", "fromLabel", "toLabel", "arrows"}) do
                if z[k] then z[k]:Hide() end
            end
            for _, s in ipairs({z.from, z.to}) do
                if s then s:Hide() if s.minus then s.minus:Hide() end if s.plus then s.plus:Hide() end end
            end
            local function At(o, x, y) if o then o:ClearAllPoints() o:SetPoint("TOPLEFT", z, "TOPLEFT", x, y) end end
            local function Named(txt)
                for _, o in ipairs({z:GetChildren()}) do
                    local s = o.text and o.text.GetText and o.text:GetText()
                    if s == txt then return o end
                end
            end
            At(z.free, 0, -30)
            At(Named("Modifier les sorts"), 0, -84)
            if z.size and z.size.minus then At(z.size.minus, 330, -84) end
            At(Named("Remettre à sa place"), 0, -134)
            At(z.calib, 0, -184)
            if z.gapLabel then At(z.gapLabel, 270, -193) end
            if z.gap and z.gap.minus then At(z.gap.minus, 330, -184) end
            At(z.move, 0, -234)
        end
        local a = p.pages[1]
        if a then
            for _, o in ipairs({a:GetChildren()}) do
                local txt = o.text and o.text.GetText and o.text:GetText()
                if txt and (txt:find("^Exporter") or txt:find("^Importer")) then o:Hide() end
            end
        end
    end
    if G and G.Refresh then hooksecurefunc(G, "Refresh", function() pcall(Tri) end) end
end
