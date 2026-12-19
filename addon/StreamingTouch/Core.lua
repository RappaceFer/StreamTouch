-- Streaming Touch 2 : le cœur de l'addon. Écrit pour Streaming Touch, licence MIT (voir LICENSE.txt).
-- Ici : les réglages enregistrés, le bouton de la mini-carte, /stouch, et trois petits modules qui se coupent
-- chacun dans /stouch, onglet Commandes :
--   • pas de côté : gauche et droite du joystick décalent le personnage au lieu de le faire tourner ;
--   • cadavre : le bouton Target de l'appli, maintenu, vise le cadavre à fouiller devant toi (touche F10) ;
--   • chat : sa place et sa taille, et sa ligne de saisie qui monte au-dessus du clavier du téléphone.
-- Et les barres du jeu, cachées au choix (barres d'action, familier et postures, micro-menu, sacs).
-- L'arc de sorts, le menu rond et la fenêtre de réglages sont dans Radial.lua.
local _, ST = ...

-- 3.26 : textures haute définition (Media\cercle, anneau, plaque, halo) : cercles nets à toute taille.
-- Un fichier ajouté pendant que le jeu tourne n'est vu qu'après avoir relancé le jeu : tant qu'il ne
-- l'est pas, on garde l'ancien cercle du jeu.
ST.MEDIA = "Interface\\AddOns\\StreamingTouch\\Media\\"
do
    local probe = UIParent:CreateTexture()
    local ok, loaded = pcall(probe.SetTexture, probe, ST.MEDIA .. "cercle")
    ST.HD = ok and loaded ~= false and probe:GetTexture() ~= nil
    probe:SetTexture(nil)
    probe:Hide()
end
ST.CIRCLE = ST.HD and (ST.MEDIA .. "cercle") or "Interface\\CharacterFrame\\TempPortraitAlphaMask"
ST.enabled = true
ST.CHAT_ROWS = 4

local function DB()
    StreamingTouchDB = StreamingTouchDB or {}
    return StreamingTouchDB
end
-- 3.21 : les messages de l'addon ne vont plus dans la discussion : seulement dans l'onglet
-- « Journal de combat » (ou nulle part s'il n'existe pas).
function ST.Say(text)
    local f = _G.ChatFrame2
    if f and f.AddMessage then pcall(f.AddMessage, f, "|cffe8c46aStreaming Touch|r : " .. tostring(text)) end
end
local function Note(text) ST.Say(text) end

-- 3.23 : regroupeur. Le jeu envoie parfois des dizaines d'événements d'un coup (recharges, auras, sacs) ;
-- au lieu de tout recalculer à chacun, on note « à refaire » et on le fait une seule fois, un peu après.
do
    local pending, order = {}, {}
    local driver = CreateFrame("Frame")
    driver:Hide()
    driver:SetScript("OnUpdate", function(self)
        local now = GetTime()
        local left = false
        for key, job in pairs(pending) do
            if now >= job.at then
                pending[key] = nil
                pcall(job.fn)
            else
                left = true
            end
        end
        if not left and not next(pending) then self:Hide() end
    end)
    function ST.Later(key, delay, fn)
        if pending[key] then return end
        pending[key] = {at = GetTime() + (delay or 0), fn = fn}
        driver:Show()
    end
end
ST.DB, ST.Note = DB, Note

-- 4.0.0 : les erreurs attrapées (pcall) ne passent plus en silence : chacune est notée une fois (avec son
-- nombre) dans StreamingTouchDB.attrapees, remis à zéro à chaque connexion. /stbugs les montre.
do
    local seen = {}
    local function Keep(msg)
        local db = _G.StreamingTouchDB
        if type(db) ~= "table" then return end
        local text = tostring(msg)
        local key = text:sub(1, 160)
        local e = seen[key]
        if e then e.n = e.n + 1 return end
        db.attrapees = db.attrapees or {}
        if #db.attrapees >= 40 then return end
        e = {quand = date and date("%H:%M:%S") or "", erreur = text:sub(1, 400), n = 1}
        seen[key] = e
        table.insert(db.attrapees, e)
    end
    local function Check(ok, ...)
        if not ok then pcall(Keep, ...) end
        return ok, ...
    end
    function ST.pcall(f, ...) return Check(pcall(f, ...)) end
    function ST.ResetCaught()
        seen = {}
        if type(_G.StreamingTouchDB) == "table" then _G.StreamingTouchDB.attrapees = nil end
    end
    SLASH_STREAMINGTOUCHBUGS1 = "/stbugs"
    SlashCmdList.STREAMINGTOUCHBUGS = function()
        local list = type(_G.StreamingTouchDB) == "table" and _G.StreamingTouchDB.attrapees or {}
        ST.Say(#list .. " erreur(s) attrapée(s) depuis la connexion.")
        for i = math.max(1, #list - 7), #list do
            local e = list[i]
            ST.Say(e.quand .. " (x" .. e.n .. ") " .. e.erreur:sub(1, 200))
        end
    end
end
local pcall = ST.pcall

-- 4.0.0 : une seule file « après le combat » pour tout l'addon. Ce qui ne peut pas se faire en combat
-- attend la fin du combat (une fois par sujet), et un petit message doré le dit en haut de l'écran.
do
    local queue, order, last = {}, {}, 0
    function ST.CombatHint(text)
        local now = GetTime()
        if now - last < 2 then return end
        last = now
        local f = _G.UIErrorsFrame
        if f and f.AddMessage then pcall(f.AddMessage, f, text or "Streaming Touch : hors combat seulement", 1, .82, 0) end
    end
    function ST.AfterCombat(key, fn, text)
        if not InCombatLockdown() then return pcall(fn) end
        if not queue[key] then order[#order + 1] = key end
        queue[key] = fn
        if text then ST.CombatHint(text) end
    end
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function()
        local list = order
        order = {}
        for _, key in ipairs(list) do
            local fn = queue[key]
            queue[key] = nil
            if fn then pcall(fn) end
        end
    end)
end

-- ===== 3.0 : thème de toute l'interface (menus, boutons, réglages) ========================
-- « Velours » (par défaut) : bleu nuit profond, bords champagne fins et doux, lumière discrète.
-- « Classique » : l'or vif et le bleu des versions 2.x. Changer de thème : /stouch, onglet Ambiance.
ST.THEMES = {
    velours = {
        name = "Velours",
        edge = {.93, .80, .55, .55},        -- bord fin des panneaux et des pilules
        edgeHot = {1, .9, .66, .95},        -- bord sous le doigt
        fill = {.075, .08, .125, 1},      -- fond des pilules
        fillDown = {.17, .18, .27, 1},      -- pilule appuyée
        on = {.96, .85, .6, 1},             -- pilule choisie (champagne)
        onEdge = {1, .95, .8, 1},
        onText = {.12, .09, .05},
        text = {.92, .93, .98},
        panelEdge = {.93, .8, .55, .5},
        panel = {.035, .04, .07, 1},
        head = {.1, .11, .18, 1},
        title = {1, .9, .68},
        sub = {.7, .74, .88},
        section = {.95, .84, .6},
        ringEdge = {.93, .8, .55, .55},
        ringPlate = {.03, .035, .06, .9},
        ringEdge2 = {1, .9, .7, .18},
        ringInner = {.07, .075, .12, .94},
        veil = .45,                         -- voile sombre derrière le menu rond
        rimSoft = .55,                      -- part de blanc mêlée à la couleur du bord des boutons
        rimThin = 24,                       -- bord = taille / rimThin
        shadow = .16,                       -- ombre très légère sous les boutons
        gloss = .14,                        -- reflet en haut de l'icône
    },
    classique = {
        name = "Classique",
        edge = {.36, .55, .85, .55}, edgeHot = {1, .86, .45, 1}, fill = {.07, .14, .27, .96}, fillDown = {.16, .33, .58, 1},
        on = {.86, .64, .2, 1}, onEdge = {1, .9, .55, 1}, onText = {.08, .06, .02}, text = {.93, .95, 1},
        panelEdge = {1, .82, .32, .9}, panel = {.025, .045, .085, .97}, head = {.08, .18, .34, .9},
        title = {1, .86, .45}, sub = {.72, .8, .92}, section = {1, .82, .32},
        ringEdge = {1, .82, .32, .95}, ringPlate = {.03, .05, .09, .9}, ringEdge2 = {1, .82, .32, .45}, ringInner = {.06, .09, .15, .95},
        veil = 0, rimSoft = 0, rimThin = 16, shadow = 0, gloss = 0,
    },
}
-- 4.1.0 : thème complet. Le style choisi pour les cadres (Doré, Pixel, Transparent) habille aussi l'arc de
-- sorts, le menu rond, la barre Divers et les sacs. Doré = le thème d'origine ; Pixel = bords noirs fins, sans
-- reflets ; Transparent = fonds légers (selon l'opacité choisie), bords discrets. La fenêtre des réglages garde
-- son fond plein (lisible).
local themeCache = {}
local function Alpha(c, a) return {c[1], c[2], c[3], a} end
function ST.Theme()
    local db = StreamingTouchDB
    local base = ST.THEMES[db and db.theme or "velours"] or ST.THEMES.velours
    local U = ST.unites
    local fond = "dore"
    if U and U.Fond then local ok, v = pcall(U.Fond) if ok and v then fond = v end end
    if fond == "dore" then return base end
    local op = 1
    if fond == "transparent" and U.Config then
        op = math.max(.1, math.min(1, tonumber(U.Config().opacite) or .5))
    end
    local key = (base.name or "?") .. fond .. math.floor(op * 100 + .5)
    if themeCache[key] then return themeCache[key] end
    local t = {}
    for k, v in pairs(base) do t[k] = v end
    if fond == "pixel" then
        t.edge, t.panelEdge, t.ringEdge = {0, 0, 0, .95}, {0, 0, 0, 1}, {0, 0, 0, 1}
        t.ringEdge2 = {0, 0, 0, 0}
        t.rimSoft, t.shadow, t.gloss = 0, 0, 0
        t.barre, t.barreEdge = base.panel, {0, 0, 0, 1}
    else
        t.barre = Alpha(base.panel, math.max(.15, op * .8))
        t.barreEdge = Alpha(base.panelEdge, .3)
        local a = math.max(.2, op)
        t.fill = Alpha(base.fill, base.fill[4] * a)
        t.head = Alpha(base.head, base.head[4] * math.max(.3, op))
        t.ringPlate = Alpha(base.ringPlate, math.max(.15, base.ringPlate[4] * op))
        t.ringInner = Alpha(base.ringInner, math.max(.2, base.ringInner[4] * a))
        t.ringEdge = Alpha(base.ringEdge, .35)
        t.ringEdge2 = Alpha(base.ringEdge2, 0)
        t.edge = Alpha(base.edge, .4)
        t.veil, t.shadow, t.gloss = 0, 0, 0
    end
    t.fond = fond
    themeCache[key] = t
    return t
end
-- Couleur d'un réglage du thème : r, g, b, a.
function ST.TC(key)
    local c = ST.Theme()[key] or {1, 1, 1, 1}
    return c[1], c[2], c[3], c[4] or 1
end

-- ===== Profil du compte : des réglages de base communs à tous tes personnages ==============
-- StreamingTouchAccount (enregistré pour le compte entier) garde un modèle : tous les réglages généraux,
-- plus l'arc de sorts de chaque classe enregistrée. Un nouveau personnage le prend à sa première connexion ;
-- un personnage déjà réglé le prend avec le bouton de /stouch, onglet Commandes.
do
    local function Copie(v)
        if type(v) ~= "table" then return v end
        local t = {}
        for k, x in pairs(v) do t[k] = Copie(x) end
        return t
    end
    local function Classe() return select(2, UnitClass("player")) or "?" end
    function ST.Modele()
        local compte = StreamingTouchAccount
        if type(compte) == "table" and type(compte.general) == "table" then return compte end
        -- Pas de modèle enregistré : les réglages de base livrés avec l'addon (Defaults.lua).
        return type(ST.DEFAUT) == "table" and ST.DEFAUT or nil
    end
    function ST.EnregistrerModele()
        if type(StreamingTouchAccount) ~= "table" then StreamingTouchAccount = {} end
        local compte, db = StreamingTouchAccount, DB()
        compte.general = {}
        for k, v in pairs(db) do if k ~= "spellRing" and k ~= "diag" then compte.general[k] = Copie(v) end end
        compte.classes = compte.classes or {}
        if type(db.spellRing) == "table" then
            compte.classes[Classe()] = Copie(db.spellRing)
            -- La disposition de l'arc seule (taille, place, forme), pour les classes sans modèle de sorts.
            compte.arc = Copie(db.spellRing)
            compte.arc.pages = nil
        end
        compte.source = (UnitName("player") or "?") .. ", " .. date("%d/%m/%Y")
        Note("réglages enregistrés comme modèle pour tes autres personnages.")
    end
    -- Remplace les réglages de ce personnage par le modèle : sorts de sa classe, sinon la disposition de l'arc.
    function ST.PrendreModele()
        local compte = ST.Modele()
        if not compte then return false end
        local db = {}
        for k, v in pairs(compte.general) do db[k] = Copie(v) end
        local sorts = type(compte.classes) == "table" and compte.classes[Classe()]
        if sorts then db.spellRing = Copie(sorts) elseif compte.arc then db.spellRing = Copie(compte.arc) end
        StreamingTouchDB = db
        return true
    end
    -- Partage : tous les réglages de ce personnage en texte (Partage.lua), et l'inverse.
    function ST.Exporter()
        -- Le carnet de bord (diag) reste sur ce PC : il ne part ni dans le texte ni dans le modèle.
        local db = {}
        for k, v in pairs(DB()) do if k ~= "diag" then db[k] = v end end
        return ST.Encoder({v = 1, nom = UnitName("player"), classe = Classe(), db = db})
    end
    -- Remplace les réglages de ce personnage. Texte d'une autre classe : on garde la disposition de l'arc,
    -- ses sorts repartent de ceux conseillés pour la classe (comme le profil du compte).
    function ST.Importer(texte)
        local data, err = ST.Decoder(texte)
        if not data then return false, err end
        if type(data) ~= "table" or type(data.db) ~= "table" then return false, "ce n'est pas un texte de réglages" end
        local db = Copie(data.db)
        if data.classe ~= Classe() and type(db.spellRing) == "table" then db.spellRing.pages = nil end
        StreamingTouchDB = db
        return true, data.nom
    end
    local depart = CreateFrame("Frame")
    depart:RegisterEvent("ADDON_LOADED")
    depart:SetScript("OnEvent", function(self, _, nom)
        if nom ~= "StreamingTouch" then return end
        self:UnregisterEvent("ADDON_LOADED")
        -- Aucun réglage enregistré pour ce personnage : c'est sa première connexion avec l'addon.
        ST.nouveauPerso = (StreamingTouchDB == nil or next(StreamingTouchDB) == nil) and ST.Modele() ~= nil
    end)
end

-- Clés laissées par la version 1 (taille forcée, roue d'actions, ancienne place du chat…) : on fait le ménage une fois.
local OLD_KEYS = {"touchScale", "modeScale", "originalRootScale", "cvars", "chat", "wheelOn", "wheelDX", "wheelDY",
    "wheelScale", "wheelNine", "wheelSpells", "wheelBackup", "wheelRestoreOnce", "petBarHidden", "petBarSeen",
    "spellPlace", "spellPlaceSeen", "spellRingSeen", "actionBars", "petDump", "petClicks", "blocked"}
local function Tidy()
    local db = DB()
    if db.v2 then return end
    for _, key in ipairs(OLD_KEYS) do db[key] = nil end
    db.v2 = true
end

-- ===== Touches : pas de côté et cadavre ===================================================
-- Des raccourcis posés par-dessus ceux du joueur, le temps de la session : ses propres réglages ne bougent pas.
local keys = CreateFrame("Frame", "StreamingTouchKeys")
local corpse = CreateFrame("Button", "StreamingTouchCorpse", UIParent, "SecureActionButtonTemplate")
corpse:SetSize(1, 1)
corpse:SetPoint("BOTTOMLEFT")
corpse:RegisterForClicks("AnyDown", "AnyUp")
for field, value in pairs({type = "macro", macrotext = "/target [@softinteract,dead]"}) do corpse:SetAttribute(field, value) end
corpse:HookScript("PostClick", function(_, _, down)
    if down then return end
    if not (UnitExists("target") and UnitIsDead("target")) then
        Note("pas de cadavre devant toi : approche-toi, tourne-toi vers lui, puis maintiens Target.")
    end
end)
ST.corpse = corpse

function ST.ApplyKeys()
    if InCombatLockdown() then ST.keysPending = true return end
    ST.keysPending = nil
    local db = DB()
    ClearOverrideBindings(keys)
    if not db.strafeOff then
        SetOverrideBinding(keys, false, "A", "STRAFELEFT")
        SetOverrideBinding(keys, false, "D", "STRAFERIGHT")
    end
    if not db.corpseOff then SetOverrideBindingClick(keys, false, "F10", corpse:GetName(), "LeftButton") end
end

-- ===== Barres du jeu : cachées au choix ===================================================
-- Une barre cachée part dans un cadre invisible : le jeu peut la remontrer, elle reste hors de vue.
-- Le micro-menu, lui, devient seulement transparent : le menu rond ouvre les fenêtres par ses boutons.
-- Hors combat seulement (les barres d'action sont protégées) ; en combat, on attend la fin.
local vault = CreateFrame("Frame")
vault:Hide()
local homes = {}
ST.BAR_GROUPS = {
    {field = "barsShown", names = {"MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight",
        "MultiBarRight", "MultiBarLeft", "MultiBar5", "MultiBar6", "MultiBar7"}},
    {field = "petStanceShown", names = {"PetActionBar", "PetActionBarFrame", "StanceBar", "StanceBarFrame"}},
    {field = "microShown", names = {"MicroMenuContainer"}, fade = true},
    {field = "bagsShown", names = {"BagsBar", "MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot",
        "CharacterBag2Slot", "CharacterBag3Slot", "CharacterReagentBag0Slot", "BagBarExpandToggle"}},
}
local function Mouse(frame, on, depth)
    if frame.EnableMouse then pcall(frame.EnableMouse, frame, on) end
    if (depth or 0) < 2 and frame.GetChildren then
        for _, child in ipairs({frame:GetChildren()}) do Mouse(child, on, (depth or 0) + 1) end
    end
end
function ST.ApplyBars()
    if InCombatLockdown() then ST.barsPending = true return end
    ST.barsPending = nil
    local db = DB()
    for _, group in ipairs(ST.BAR_GROUPS) do
        local hide = not db[group.field]
        local frames = {}
        for _, name in ipairs(group.names) do
            local frame = _G[name]
            if type(frame) == "table" and frame.SetParent then frames[#frames + 1] = frame end
        end
        if group.fade and #frames == 0 and type(MICRO_BUTTONS) == "table" then
            for _, name in ipairs(MICRO_BUTTONS) do
                if type(_G[name]) == "table" then frames[#frames + 1] = _G[name] end
            end
        end
        for _, frame in ipairs(frames) do
            if group.fade then
                frame:SetAlpha(hide and 0 or 1)
                Mouse(frame, not hide)
            elseif hide and frame:GetParent() ~= vault then
                homes[frame] = frame:GetParent() or UIParent
                pcall(frame.SetParent, frame, vault)
            elseif not hide and frame:GetParent() == vault then
                pcall(frame.SetParent, frame, homes[frame] or UIParent)
            end
        end
    end
end
ST.barVault = vault

-- ===== Chat : petit, grand, ligne de saisie ===============================================
-- Petit chat : en bas à gauche, ou là où le joueur l'a mis (/stouch, onglet Chat).
-- Grand chat : au milieu de l'écran, avec le bouton + à côté du chat, ou le temps d'écrire
-- (la ligne de saisie monte en haut, le chat grandit juste dessous, au-dessus du clavier du téléphone).
local moving, moved = false, false
local big, typing, sizeKey = false, nil, nil
local raised = {}
local function Settled() local db = DB() return db.chatPos or db.chatWidth or db.chatRows end
local function LineHeight()
    local size = ChatFrame1 and ChatFrame1.GetFont and select(2, ChatFrame1:GetFont())
    return (tonumber(size) or 14) * 1.25
end
local function Rows(n) return LineHeight() * n + 8 end
local function Large() return big or typing ~= nil end
local function Managed() return Settled() or Large() end

-- Grand chat : sa largeur (réglable) et son bord gauche (au milieu, ou là où le joueur l'a mis).
ST.BIG_ROWS = 14
local function BigBox()
    local db = DB()
    local screenW = UIParent:GetWidth()
    local width = math.min(screenW * .9, math.min(620, screenW * .6) * (tonumber(db.bigWidth) or 1))
    local pos = db.bigPos
    if pos and pos.x then return width, math.max(0, math.min(screenW - width, pos.x)), true end
    return width, (screenW - width) / 2, false
end

-- Sa place : point, point d'UIParent, décalages, largeur, hauteur.
local function ChatSpot()
    local db = DB()
    if Large() then
        local screenH = UIParent:GetHeight()
        local width, left = BigBox()
        local top, limit = screenH * .22, screenH - 12
        local pos = db.bigPos
        if pos and pos.y then top = math.max(0, screenH - pos.y) end
        -- En écrivant : juste sous la ligne de saisie montée, au-dessus du clavier du téléphone.
        if typing then top, limit = screenH * .12 + 64, screenH * .46 end
        local height = math.max(Rows(3), math.min(Rows(db.bigRows or ST.BIG_ROWS), limit - top))
        return "TOPLEFT", "TOPLEFT", left, -top, width, height
    end
    local width, height = 430 * (tonumber(db.chatWidth) or 1), Rows(db.chatRows or ST.CHAT_ROWS)
    local pos = db.chatPos
    if pos and pos.x and pos.y then return "TOPLEFT", "BOTTOMLEFT", pos.x, pos.y, width, height end
    return "BOTTOMLEFT", "BOTTOMLEFT", 40, 90, width, height
end

-- Bouton rond + / - à droite des onglets du chat.
local function SizeKey()
    if sizeKey then return sizeKey end
    sizeKey = CreateFrame("Button", "StreamingTouchChatSize", UIParent)
    sizeKey:SetSize(30, 30)
    sizeKey:SetFrameStrata("MEDIUM")
    if sizeKey.SetHitRectInsets then sizeKey:SetHitRectInsets(-9, -9, -9, -9) end
    local rim = sizeKey:CreateTexture(nil, "BACKGROUND")
    rim:SetTexture(ST.CIRCLE)
    rim:SetVertexColor(1, .82, .32, .95)
    rim:SetAllPoints()
    local face = sizeKey:CreateTexture(nil, "BORDER")
    face:SetTexture(ST.CIRCLE)
    face:SetVertexColor(.03, .07, .15, .9)
    face:SetPoint("CENTER")
    face:SetSize(26, 26)
    sizeKey.label = sizeKey:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    sizeKey.label:SetPoint("CENTER", 0, 1)
    sizeKey:SetScript("OnClick", function() ST.SetChatBig(not Large()) end)
    return sizeKey
end
function ST.PlaceSizeKey()
    local chat = ChatFrame1
    if chat == nil then return end
    local key = SizeKey()
    if DB().chatSizeOff then
        key:Hide()
        return
    end
    key:ClearAllPoints()
    key:SetPoint("BOTTOMLEFT", chat, "TOPRIGHT", 8, 2)
    key.label:SetText(Large() and "-" or "+")
    key:Show()
end

function ST.PositionChat()
    local chat = ChatFrame1
    if not chat then return end
    if InCombatLockdown() and chat.IsProtected and chat:IsProtected() then return end
    if not Managed() then
        if moved and FCF_RestorePositionAndDimensions then pcall(FCF_RestorePositionAndDimensions, chat) end
        moved = false
        ST.PlaceSizeKey()
        return
    end
    moving = true
    local point, rel, x, y, width, height = ChatSpot()
    pcall(function()
        -- Le gestionnaire de cadres du jeu ne le replace plus derrière nous (une fois, hors combat).
        if chat.BreakFromFrameManager and not ST.chatFree and not InCombatLockdown() then
            ST.chatFree = true
            chat:BreakFromFrameManager()
        end
        chat:ClearAllPoints()
        chat:SetPoint(point, UIParent, rel, x, y)
        chat:SetSize(width, height)
    end)
    moving, moved = false, true
    ST.PlaceSizeKey()
end

-- Grand ou petit chat (bouton + / -). Petit pendant qu'on écrit : la saisie se ferme.
function ST.SetChatBig(on)
    big = on and true or false
    if not big and typing then
        local box = typing
        if ChatFrameUtil and ChatFrameUtil.DeactivateChat then pcall(ChatFrameUtil.DeactivateChat, box)
        elseif ChatEdit_DeactivateChat then pcall(ChatEdit_DeactivateChat, box) end
    end
    ST.PositionChat()
end

-- Garde : à la connexion (ou par le mode édition), le jeu peut replacer le chat sans passer par SetPoint.
-- 4.0.0 : plus de vérification chaque seconde : après un chargement, un changement d'échelle ou la sortie
-- du mode Édition (1 s puis 5 s après), hors combat : s'il n'est plus à sa place, on le remet.
local function Misplaced()
    local chat = ChatFrame1
    if chat:GetNumPoints() ~= 1 then return true end
    local point, to, rel, x, y = chat:GetPoint(1)
    local wantPoint, wantRel, wantX, wantY = ChatSpot()
    return point ~= wantPoint or to ~= UIParent or rel ~= wantRel
        or math.abs((tonumber(x) or 0) - wantX) > 1 or math.abs((tonumber(y) or 0) - wantY) > 1
end
local guard = CreateFrame("Frame")
ST.chatGuard = guard
local function GuardCheck()
    if moving or not ChatFrame1 or not Managed() then return end
    if InCombatLockdown() then ST.AfterCombat("chat", GuardCheck) return end
    if EditModeManagerFrame and EditModeManagerFrame:IsShown() then return end
    local ok, wrong = pcall(Misplaced)
    if ok and wrong then ST.PositionChat() end
end
ST.ChatCheck = GuardCheck
for _, ev in ipairs({"PLAYER_ENTERING_WORLD", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "EDIT_MODE_LAYOUTS_UPDATED"}) do
    pcall(guard.RegisterEvent, guard, ev)
end
guard:SetScript("OnEvent", function()
    C_Timer.After(1, GuardCheck)
    C_Timer.After(5, GuardCheck)
end)
if EditModeManagerFrame then
    EditModeManagerFrame:HookScript("OnHide", function() C_Timer.After(.5, GuardCheck) end)
end

-- Quand tu écris : la ligne de saisie monte en haut de l'écran, le chat grandit juste dessous.
local function Lift(box)
    if not box or DB().chatRaiseOff then return end
    if not raised[box] then
        local points = {}
        for i = 1, box:GetNumPoints() do points[i] = {box:GetPoint(i)} end
        raised[box] = {points = points, width = box:GetWidth()}
    end
    typing = box
    -- Même largeur et même bord que le grand chat juste dessous.
    local width, left, placed = BigBox()
    box:ClearAllPoints()
    if placed then
        box:SetPoint("TOPLEFT", UIParent, "TOPLEFT", left, -UIParent:GetHeight() * .12)
    else
        box:SetPoint("TOP", UIParent, "TOP", 0, -UIParent:GetHeight() * .12)
    end
    box:SetWidth(width)
    ST.PositionChat()
end
local function Drop(box)
    local was = box and raised[box]
    if not was then return end
    raised[box] = nil
    box:ClearAllPoints()
    for _, point in ipairs(was.points) do box:SetPoint(unpack(point)) end
    if was.width and was.width > 0 then box:SetWidth(was.width) end
    if typing == box then typing = nil end
    ST.PositionChat()
end
ST.LiftChatInput, ST.DropChatInput = Lift, Drop

local hooked = false
local function HookChat()
    if hooked then return end
    hooked = true
    local util = ChatFrameUtil
    if util and util.ActivateChat and util.DeactivateChat then
        hooksecurefunc(util, "ActivateChat", Lift)
        hooksecurefunc(util, "DeactivateChat", Drop)
    elseif type(ChatEdit_ActivateChat) == "function" then
        hooksecurefunc("ChatEdit_ActivateChat", Lift)
        hooksecurefunc("ChatEdit_DeactivateChat", Drop)
    end
    -- Le jeu (ou son mode édition) peut replacer le chat : on remet le nôtre juste après.
    if ChatFrame1 then
        hooksecurefunc(ChatFrame1, "SetPoint", function()
            if not moving and Managed() then C_Timer.After(0, ST.PositionChat) end
        end)
    end
end

-- Placer au doigt : on touche l'écran là où va le coin haut gauche du chat, ou du grand chat (Échap pour annuler).
local placer
local function Placer()
    if placer then return placer end
    placer = CreateFrame("Button", "StreamingTouchChatPlacer", UIParent)
    placer:SetAllPoints(UIParent)
    placer:SetFrameStrata("FULLSCREEN_DIALOG")
    placer:RegisterForClicks("AnyUp")
    local shade = placer:CreateTexture(nil, "BACKGROUND")
    shade:SetAllPoints()
    shade:SetColorTexture(0, 0, 0, .45)
    placer.text = placer:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    placer.text:SetPoint("CENTER")
    placer:SetScript("OnClick", function(self)
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        local spot = {x = x / scale, y = y / scale}
        if ST.CollerPoint then spot.x, spot.y = ST.CollerPoint(spot.x, spot.y) end -- 4.1.0 : grille
        self:Hide()
        if ST.Grille then pcall(ST.Grille, false) end
        if self.stMode == "big" then
            DB().bigPos = spot
            ST.SetChatBig(true)
        else
            DB().chatPos = spot
            ST.PositionChat()
        end
    end)
    tinsert(UISpecialFrames, "StreamingTouchChatPlacer")
    placer:HookScript("OnHide", function() if ST.Grille then pcall(ST.Grille, false) end end)
    placer:Hide()
    return placer
end
SLASH_STREAMINGTOUCHCHAT1 = "/stchat"
-- /stchat : le petit chat ; /stchat grand : le grand chat.
SlashCmdList.STREAMINGTOUCHCHAT = function(arg)
    if InCombatLockdown() then Note("le chat se place hors combat.") return end
    local p = Placer()
    p.stMode = string.find(string.lower(tostring(arg or "")), "grand") and "big" or nil
    p.text:SetText("Touche l'écran là où tu veux le coin haut gauche " .. (p.stMode and "du grand chat" or "du chat")
        .. ".\nÉchap pour annuler.")
    p:Show()
    if ST.unites and ST.unites.ShowGrid then pcall(ST.unites.ShowGrid, true) end
end

-- Après un réglage : le chat reprend sa place.
function ST.Relayout() pcall(ST.PositionChat) end

-- ===== Bouton de la mini-carte ============================================================
local mini = CreateFrame("Button", "StreamingTouchMinimapButton", Minimap)
mini:SetSize(31, 31)
mini:SetFrameStrata("MEDIUM")
mini:SetFrameLevel(8)
mini:RegisterForClicks("AnyUp")
mini:RegisterForDrag("LeftButton")
mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
mini.icon = mini:CreateTexture(nil, "BACKGROUND")
mini.icon:SetTexture("Interface\\AddOns\\StreamingTouch\\Media\\Icon")
mini.icon:SetSize(22, 22)
mini.icon:SetPoint("CENTER", 0, 1)
mini.rim = mini:CreateTexture(nil, "OVERLAY")
mini.rim:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
mini.rim:SetSize(53, 53)
mini.rim:SetPoint("TOPLEFT")
ST.minimapButton = mini

-- 4.2.2 : collé au bord de la carte, quelle que soit sa taille ; sur une carte carrée, sur le bord du carré.
local function PlaceMini()
    local angle = math.rad(tonumber(DB().minimapAngle) or 215)
    local radius = (Minimap:GetWidth() or 140) / 2 + 10
    local x, y = math.cos(angle), math.sin(angle)
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    if shape ~= "ROUND" then
        local m = math.max(math.abs(x), math.abs(y))
        if m > 0 then x, y = x / m, y / m end
    end
    mini:ClearAllPoints()
    mini:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end
ST.PlaceMinimapButton = PlaceMini
Minimap:HookScript("OnSizeChanged", function() pcall(PlaceMini) end)
function ST.ShowMinimapButton()
    PlaceMini()
    mini:SetShown(not DB().minimapOff)
end
mini:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local cx, cy = Minimap:GetCenter()
        local x, y = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        DB().minimapAngle = math.deg(math.atan2(y / scale - cy, x / scale - cx))
        PlaceMini()
    end)
end)
mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
mini:SetScript("OnClick", function() ST.OpenSettings() end)
mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Streaming Touch")
    GameTooltip:AddLine("Réglages tactiles. Glisse pour déplacer ce bouton.", 1, 1, 1)
    GameTooltip:Show()
end)
mini:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- ===== Réglages : /stouch, /reglages ======================================================
function ST.OpenSettings()
    local panel = ST.settings
    if panel and panel.Toggle then panel.Toggle() else Note("réglages indisponibles.") end
end
SLASH_STREAMINGTOUCHOPTIONS1 = "/stouch"
SLASH_STREAMINGTOUCHOPTIONS2 = "/reglages"
SlashCmdList.STREAMINGTOUCHOPTIONS = function() ST.OpenSettings() end

-- ===== Évènements ===========================================================================
local events = CreateFrame("Frame")
ST.events = events
-- Après un chargement d'écran ou le mode Édition : le chat et les barres reprennent leur état.
local function Settle()
    ST.PositionChat()
    ST.ApplyBars()
end
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED", "EDIT_MODE_LAYOUTS_UPDATED"}) do
    pcall(events.RegisterEvent, events, event)
end
events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        ST.ResetCaught()
        if ST.nouveauPerso and ST.PrendreModele() then Note("nouveau personnage : tes réglages de compte sont appliqués.") end
        ST.nouveauPerso = nil
        Tidy()
        ST.ApplyKeys()
        ST.ShowMinimapButton()
        HookChat()
        ST.PositionChat()
        ST.ApplyBars()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ST.keysPending then ST.ApplyKeys() end
        if ST.barsPending then ST.ApplyBars() end
    else
        C_Timer.After(0, Settle)
    end
end)


-- StreamingTouch : carnet d'erreurs. Les erreurs de l'addon sont notées (30 au plus) dans ses réglages
-- sauvegardés, pour pouvoir les lire depuis le PC après un /reload.
pcall(function()
    local prev = geterrorhandler and geterrorhandler()
    if not (prev and seterrorhandler) then return end
    seterrorhandler(function(msg, ...)
        pcall(function()
            local text = tostring(msg)
            -- 3.46 : toutes les erreurs (de n'importe quel addon), pour retrouver un bug qu'on n'a pas lu.
            if true then
                local db = _G.StreamingTouchDB
                if type(db) == "table" then
                    db.errs = db.errs or {}
                    local stack = debugstack and debugstack(3, 6, 0) or ""
                    local line = date("%H:%M:%S") .. " " .. text .. " | " .. stack
                    if db.errs[#db.errs] ~= line then
                        table.insert(db.errs, line)
                        while #db.errs > 30 do table.remove(db.errs, 1) end
                    end
                end
            end
        end)
        return prev(msg, ...)
    end)
end)

-- 3.23 : le carnet d'erreurs repart à zéro une fois (les vieilles erreurs, déjà corrigées, partent).
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        local db = _G.StreamingTouchDB
        if type(db) == "table" and not db.errsV323 then
            db.errsV323 = true
            db.errs = nil
        end
    end)
end

-- 3.25 : séance de contrôle. Le jeu note dans Logs\\taint.log chaque fois qu'un addon gêne son interface ;
-- on l'allume une fois (niveau 1, très léger) pour trouver les vrais conflits. /stdiag off pour l'éteindre.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        local db = _G.StreamingTouchDB
        if type(db) == "table" and not db.taintV325 and SetCVar then
            db.taintV325 = true
            pcall(SetCVar, "taintLog", "1")
        end
    end)
    SLASH_STREAMINGTOUCHDIAG1 = "/stdiag"
    SlashCmdList.STREAMINGTOUCHDIAG = function(arg)
        local off = (arg or ""):lower():find("off")
        if SetCVar then pcall(SetCVar, "taintLog", off and "0" or "1") end
        if type(_G.StreamingTouchDB) == "table" then _G.StreamingTouchDB.taintDiag = not off or nil end
        ST.Say(off and "journal de contrôle éteint." or "journal de contrôle allumé (Logs\\taint.log).")
    end
end

-- 3.46 : les blocages d'action (« un AddOn a tenté d'appeler une fonction protégée ») vont aussi au carnet.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_ACTION_BLOCKED")
    f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    f:RegisterEvent("MACRO_ACTION_BLOCKED")
    f:RegisterEvent("MACRO_ACTION_FORBIDDEN")
    f:SetScript("OnEvent", function(_, event, who, what)
        pcall(function()
            local db = _G.StreamingTouchDB
            if type(db) ~= "table" then return end
            db.errs = db.errs or {}
            -- 4.9.1 : la pile entière (40 lignes) : il faut voir qui a lancé la mise à jour de la carte.
            local stack = debugstack and debugstack(2, 40, 0) or ""
            local line = date("%H:%M:%S") .. " " .. event .. " " .. tostring(who) .. " " .. tostring(what) .. " | " .. stack
            -- Une même rafale (même seconde, même action) n'est notée qu'une fois.
            local key = date("%H:%M:%S") .. tostring(what)
            if db.errsLast == key then return end
            db.errsLast = key
            table.insert(db.errs, line)
            while #db.errs > 30 do table.remove(db.errs, 1) end
        end)
    end)
end

-- 4.0.2 : l'enquête sur l'erreur de la carte est finie (cause : la carte ouverte par notre code, corrigé
-- en 4.10.6). Le journal du jeu (taintLog), allumé pour l'enquête, est éteint.
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
        local get = (C_CVar and C_CVar.GetCVar) or GetCVar
        local set = (C_CVar and C_CVar.SetCVar) or SetCVar
        -- 4.1.2 : sauf si on l'a rallumé avec /stdiag (il reste allumé après /reload, jusqu'à /stdiag off).
        local db = _G.StreamingTouchDB
        if type(db) == "table" and db.taintDiag then return end
        if get and set then
            local ok, v = pcall(get, "taintLog")
            if ok and v and v ~= "0" then pcall(set, "taintLog", "0") end
        end
    end)
end
