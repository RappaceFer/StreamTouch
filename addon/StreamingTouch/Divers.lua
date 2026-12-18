-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- La barre « Divers » (ancienne partie de Radial.lua).
local _, addon = ...
if not addon or not addon.enabled or not addon.U then return end
local U = addon.U
local pcall = addon.pcall or pcall
local I = U.I
local Say = U.Say
local SpellName = U.SpellName
local SpellRange = U.SpellRange
local RoundBox = U.RoundBox
local CursorItems = U.CursorItems
local FlyoutSpells = U.FlyoutSpells

-- ==== Petite barre de sorts (2.6) ====
-- Une barre à part de l'arc, pour les sorts qu'on veut sous la main (aspects, pistage, familier…) :
-- 8 boutons au plus, glissés depuis le grimoire ou un sac. Un groupe du grimoire (Aspects, Pistage…) ou
-- la barre du familier tient dans un seul bouton : on le touche, ses sorts s'ouvrent au-dessus.
-- Sa poignée (le petit rond doré « Barre ») l'ouvre et la ferme d'un appui, même en combat ; Échap la ferme aussi.
-- En ligne, en arc ou en éventail, à la taille voulue.
-- Elle se sert de l'habillage, des recharges et des infobulles
-- de l'arc de sorts (addon.spells).
do
local Q = {MAX = 8, buttons = {}, pops = {}, SIZE = 44, GAP = 6, HANDLE = 30}
addon.barre = Q
Q.SHAPES = {{"suivre", "Suit l'arc"}, {"ligne", "Ligne"}, {"arc", "Arc"}, {"eventail", "Éventail"}}
Q.HANDLE_ICON = "Interface\\Icons\\INV_Misc_Gem_Variety_01"
Q.PET_ICON = "Ability_Hunter_BeastCall"
Q.LIST_ICON = "INV_Misc_Bag_08"
Q.SUBMAX = 12

-- Le sort part à l'appui ou au relâché, comme les barres du jeu (réglage « lancer à l'appui »).
-- Un bouton de groupe ouvre (ou ferme) ses sorts au lieu de lancer quelque chose.
Q.PRE = [=[
    if owner:GetAttribute("tenu") then return false end
    local kd = owner:GetAttribute("keydown")
    if (down and kd) or (not down and not kd) then
        local pop = self:GetAttribute("flyout") and self:GetFrameRef("flypop")
        if pop then
            local open = pop:IsShown()
            for i = 1, owner:GetAttribute("pops") or 0 do
                local other = owner:GetFrameRef("pop" .. i)
                if other then other:Hide() end
            end
            if not open then pop:Show() end
            return false
        end
        return nil, "close"
    end
    return false
]=]
-- Après un sort : les groupes ouverts se referment, et la barre aussi (sauf si on veut qu'elle reste).
Q.POST = [=[
    for i = 1, owner:GetAttribute("pops") or 0 do
        local other = owner:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    if owner:GetAttribute("autoclose") then
        local bar = owner:GetFrameRef("bar")
        if bar then bar:Hide() end
    end
]=]
-- La poignée : ouvre ou ferme la barre, aussi en combat.
local TOGGLE = [=[
    local bar = self:GetFrameRef("bar")
    for i = 1, self:GetAttribute("pops") or 0 do
        local other = self:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    if bar:IsShown() then bar:Hide() else bar:Show() end
]=]
-- Barre ouverte : Échap la ferme (touche Échap de l'appli comprise), même en combat.
local ESC_SHOW = [=[
    self:ClearBindings()
    self:SetBindingClick(true, "ESCAPE", "StreamingTouchBarrePoignee")
]=]
local ESC_HIDE = [=[ self:ClearBindings() ]=]

function Q.Config()
    StreamingTouchDB = StreamingTouchDB or {}
    local c = StreamingTouchDB.barre
    if type(c) ~= "table" then
        c = {open = true, shape = "suivre", dir = -1, scale = 1, items = {}}
        StreamingTouchDB.barre = c
    end
    -- 3.7 : la barre suit l'arc de sorts (une seconde rangée, au-dessus, qui épouse sa courbe).
    if not c.suivreV1 then
        c.suivreV1 = true
        c.shape = "suivre"
    end
    if type(c.items) ~= "table" then c.items = {} end
    return c
end

-- Place de la poignée, en points de l'écran (UIParent). Par défaut : en bas, à gauche du milieu.
function Q.Pos()
    local c = Q.Config()
    if type(c.pos) == "table" and tonumber(c.pos.x) and tonumber(c.pos.y) then return c.pos.x, c.pos.y end
    return UIParent:GetWidth() * .42, UIParent:GetHeight() * .24
end

local function Group(item) return item and (item.a == "FLYOUT" or item.a == "PETBAR" or item.a == "LISTE") end
Q.Group = Group

-- Nom et icône d'un bouton. Une sous-barre à soi (LISTE) : son nom, l'icône de son premier bouton.
function Q.Look(item)
    if item.a == "LISTE" then
        local first = item.items and item.items[1]
        local icon = first and select(2, addon.spells.Resolve(first))
        return item.label or "Sous-barre", icon or Q.LIST_ICON
    end
    local label, icon = addon.spells.Resolve(item)
    if item.a == "PETBAR" then icon = Q.PET_ICON end
    return label, icon
end

function Q.Build()
    if Q.frame then return end
    local P = addon.spells
    local f = CreateFrame("Frame", "StreamingTouchBarre", UIParent, "SecureFrameTemplate")
    f:SetSize(1, 1)
    f:SetFrameStrata("HIGH")
    Q.frame = f
    local bar = CreateFrame("Frame", "StreamingTouchBarreSorts", f, "SecureFrameTemplate")
    bar:SetAllPoints(f)
    Q.bar = bar
    -- Fermée par un sort (code sûr) : la poignée s'éteint quand même.
    bar:HookScript("OnHide", function() if Q.handle then Q.PaintHandle() end end)
    bar:HookScript("OnShow", function() if Q.handle then Q.PaintHandle() end end)
    -- 3.27.1 : enquête « Divers s'ouvre tout seul » : qui était sous le doigt quand la barre s'est ouverte.
    bar:HookScript("OnShow", function()
        pcall(function()
            local db = StreamingTouchDB
            if type(db) ~= "table" then return end
            local focus
            if GetMouseFoci then focus = GetMouseFoci()[1] elseif GetMouseFocus then focus = GetMouseFocus() end
            local name = focus and (focus.GetName and focus:GetName()) or tostring(focus)
            local parent = focus and focus.GetParent and focus:GetParent()
            local pname = parent and parent.GetName and parent:GetName() or "?"
            local info = focus and focus.GetAttribute and (tostring(focus:GetAttribute("type")) .. "|" .. tostring(focus:GetAttribute("macrotext"))) or ""
            db.diversLog = db.diversLog or {}
            table.insert(db.diversLog, date("%H:%M:%S") .. " sous le doigt : " .. tostring(name) .. " (dans " .. tostring(pname) .. ") " .. info
                .. " | " .. (debugstack and debugstack(2, 6, 0) or ""))
            while #db.diversLog > 15 do table.remove(db.diversLog, 1) end
        end)
    end)
    local h = CreateFrame("Button", "StreamingTouchBarrePoignee", f, "SecureHandlerClickTemplate")
    h:RegisterForClicks("AnyUp")
    h:SetFrameRef("bar", bar)
    h:SetAttribute("_onclick", TOGGLE)
    h:SetAttribute("pops", 0)
    h:SetAttribute("keydown", GetCVarBool("ActionButtonUseKeyDown") and true or false)
    P.Visual(h)
    h:SetFrameLevel(f:GetFrameLevel() + 5)
    h:HookScript("OnClick", function()
        if not InCombatLockdown() and CursorItems() then Q.Drop() return end
        Q.Config().open = Q.bar:IsShown()
        Q.PaintHandle()
        if Q.bar:IsShown() then Q.Update() end
    end)
    h:HookScript("OnEnter", function(self)
        local tip = GameTooltip
        if not tip then return end
        if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(tip, self) else tip:SetOwner(self, "ANCHOR_LEFT") end
        tip:SetText(Q.Config().name or "Petite barre de sorts", 1, .82, .32)
        tip:AddLine("Touche : ouvrir / fermer (Échap la ferme aussi).", .9, .9, .9)
        tip:AddLine("Lâche un sort du grimoire ou un objet d'un sac ici : il va au bout de la barre.", .3, .9, .95, true)
        tip:Show()
    end)
    h:HookScript("OnLeave", function(self)
        if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == self then GameTooltip:Hide() end
    end)
    h:SetScript("OnReceiveDrag", function() Q.Drop() end)
    Q.handle = h
    local esc = CreateFrame("Frame", nil, bar, "SecureHandlerShowHideTemplate")
    esc:SetAttribute("_onshow", ESC_SHOW)
    esc:SetAttribute("_onhide", ESC_HIDE)
    Q.esc = esc
end

local function Hooks(b)
    local P = addon.spells
    b:RegisterForClicks("AnyUp", "AnyDown")
    P.Visual(b)
    P.AddCooldown(b)
    SecureHandlerWrapScript(b, "OnClick", Q.handle, Q.PRE, Q.POST)
    b:HookScript("OnEnter", function(self) P.Tooltip(self) end)
    b:HookScript("OnLeave", function(self) P.HideTooltip(self) end)
end

function Q.Button(i)
    local b = Q.buttons[i]
    if b then return b end
    b = CreateFrame("Button", "StreamingTouchBarreSort" .. i, Q.bar, "SecureActionButtonTemplate")
    Hooks(b)
    -- Lâché sur un bouton de la barre : le nouveau prend sa place ; sur une sous-barre à soi : il y entre.
    b:SetScript("OnReceiveDrag", function(self)
        local item = Q.Config().items[self.index]
        if item and item.a == "LISTE" then Q.DropSub(self.index) else Q.Drop(self.index) end
    end)
    b:HookScript("OnMouseUp", function(self)
        if InCombatLockdown() or not (GetCursorInfo and GetCursorInfo()) then return end
        if self.ghost then Q.Drop() return end
        local item = Q.Config().items[self.index]
        if item and item.a == "LISTE" then Q.DropSub(self.index) else Q.Drop(self.index) end
    end)
    -- Maj + glisser : le sort quitte la barre, comme sur les barres du jeu.
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self) Q.PickUp(self.index) end)
    b.index = i
    Q.buttons[i] = b
    return b
end

-- La bulle d'un groupe : ses sorts au-dessus du bouton, sans fond. En ligne (6 par rangée), en arc ou en éventail.
function Q.Pop(k)
    local pop = Q.pops[k]
    if pop then return pop end
    pop = CreateFrame("Frame", "StreamingTouchBarreGroupe" .. k, Q.bar, "SecureFrameTemplate")
    pop:SetClampedToScreen(true)
    pop.buttons = {}
    -- Un groupe ouvert : le reste de la barre s'efface un peu (réglable), même en combat.
    pop:HookScript("OnShow", function() Q.Fade() end)
    pop:HookScript("OnHide", function() Q.Fade() end)
    Q.pops[k] = pop
    return pop
end

-- Fondu derrière un groupe ouvert : la barre et le rond (StreamingTouchDB.fondu, 35 % par défaut).
function addon.Fondu()
    local v = tonumber(StreamingTouchDB and StreamingTouchDB.fondu) or .6
    return math.max(.1, math.min(1, v))
end
function Q.Fade()
    local open
    for _, pop in ipairs(Q.pops) do
        if pop:IsShown() and Q.bar:IsShown() then open = pop end
    end
    local fade = addon.Fondu()
    for _, b in ipairs(Q.buttons) do b:SetAlpha((open and b ~= open.owner) and fade or 1) end
    if Q.handle then Q.handle:SetAlpha(open and fade or 1) end
end

-- Ce que contient un groupe : sorts d'un groupe du grimoire, barre du familier, ou ce qu'on a mis dans sa sous-barre.
function Q.Entries(item)
    local P = addon.spells
    local entries = {}
    if item.a == "PETBAR" then
        local bar = P.PetBar()
        for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
            if bar[slot] then entries[#entries + 1] = {pet = bar[slot], icon = bar[slot].icon} end
        end
    elseif item.a == "FLYOUT" then
        for _, s in ipairs(FlyoutSpells(item.flyout)) do entries[#entries + 1] = {spell = s.spell, label = s.label, icon = s.icon} end
    elseif item.a == "LISTE" then
        for _, sub in ipairs(item.items or {}) do
            local label, icon, text, macro, _, spell = P.Resolve(sub)
            if sub.a == "SPELL" and spell then
                entries[#entries + 1] = {spell = sub.spell, label = spell, icon = icon}
            elseif text or macro then
                entries[#entries + 1] = {text = text, macro = macro, label = label, icon = icon,
                    itemID = sub.a == "ITEM" and sub.item or nil}
            end
        end
    end
    return entries
end

-- Place du j-ième sort (sur n) d'une bulle, par rapport au centre de son bouton.
function Q.PopPlace(shape, j, n, size)
    local pitch = size + 6
    local span = shape == "arc" and math.rad(120) or math.pi
    local r = math.max(size * 1.6, (math.max(1, n) - 1) * pitch / span)
    local a = n > 1 and (math.pi / 2 + span / 2 - (j - 1) * span / (n - 1)) or math.pi / 2
    return math.cos(a) * r, math.sin(a) * r
end

function Q.FillPop(k, b, item, size)
    local P = addon.spells
    local pop = Q.Pop(k)
    local entries = Q.Entries(item)
    local shape = item.shape or "ligne"
    pop.owner = b
    pop:SetFrameLevel(Q.bar:GetFrameLevel() + 20)
    pop:Hide()
    local pitch = size + 6
    local perRow = math.max(1, math.min(6, #entries))
    local rows = math.max(1, math.ceil(#entries / perRow))
    pop:ClearAllPoints()
    -- 3.4 : la bulle d'un groupe a un fond doux et son nom au-dessus : on voit tout de suite ce qui s'est ouvert.
    if not pop.plate then
        local TC = addon.TC
        pop.edge = RoundBox(pop, "BACKGROUND", -6, 14, -6)
        pop.edge:SetColor(TC("panelEdge"))
        pop.plate = RoundBox(pop, "BACKGROUND", -5, 12.5, -4.5)
        pop.plate:SetColor(TC("panel"))
        pop.title = pop:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        pop.title:SetPoint("BOTTOM", pop, "TOP", 0, 6)
        pop.title:SetTextColor(1, .88, .6)
    end
    local follow = b.followAngle ~= nil
    local boxed = shape == "ligne" and not follow
    for _, part in ipairs(pop.edge.parts) do part:SetShown(boxed) end
    for _, part in ipairs(pop.plate.parts) do part:SetShown(boxed) end
    pop.title:SetText(boxed and (item.label or select(1, Q.Look(item)) or "") or "")
    if follow then
        pop:SetSize(1, 1)
        pop:SetPoint("CENTER", b, "CENTER", 0, 0)
    elseif shape == "ligne" then
        pop:SetSize(perRow * pitch + 6, rows * pitch + 6)
        pop:SetPoint("BOTTOM", b, "TOP", 0, 26)
    else
        pop:SetSize(1, 1)
        pop:SetPoint("CENTER", b, "CENTER", 0, 0)
    end
    b.flySpells = item.a ~= "PETBAR" and {} or nil
    b.petGroup = item.a == "PETBAR" or nil
    for j, e in ipairs(entries) do
        local btn = pop.buttons[j]
        if not btn then
            btn = CreateFrame("Button", "StreamingTouchBarreGroupe" .. k .. "Sort" .. j, pop, "SecureActionButtonTemplate")
            Hooks(btn)
            pop.buttons[j] = btn
        end
        local col, row = (j - 1) % perRow, math.floor((j - 1) / perRow)
        btn:SetFrameLevel(pop:GetFrameLevel() + 2)
        btn:ClearAllPoints()
        if follow then
            local r2 = b.followR + size + 14
            local step = math.deg((size + 8) / r2)
            local deg = b.followAngle + (j - (#entries + 1) / 2) * step
            btn:SetPoint("CENTER", addon.spells.main, "CENTER", math.cos(math.rad(deg)) * r2, math.sin(math.rad(deg)) * r2)
        elseif shape == "ligne" then
            btn:SetPoint("CENTER", pop, "BOTTOMLEFT", 3 + (col + .5) * pitch, 3 + (row + .5) * pitch)
        else
            local x, y = Q.PopPlace(shape, j, #entries, size)
            btn:SetPoint("CENTER", pop, "CENTER", x, y)
        end
        local auto
        btn.itemID = nil
        btn:SetAttribute("macrotext", nil)
        btn:SetAttribute("macro", nil)
        if e.pet then
            auto = e.pet.allowed and not e.pet.token and e.pet.name or nil
            btn:SetAttribute("type", "pet")
            btn:SetAttribute("action", e.pet.slot)
            btn:SetAttribute("spell", nil)
            btn.spell, btn.spellID, btn.petSlot = nil, nil, e.pet.slot
            addon.PetAuto(btn, e.pet.slot)
        elseif e.text or e.macro then
            -- Nourriture, potion, macro… : comme sur la barre.
            btn:SetAttribute("type", "macro")
            btn:SetAttribute("action", nil)
            btn:SetAttribute("spell", nil)
            btn:SetAttribute("macrotext", e.text)
            btn:SetAttribute("macro", e.macro)
            btn.spell, btn.spellID, btn.petSlot, btn.itemID = nil, nil, nil, e.itemID
        else
            local name = SpellName(e.spell) or e.label
            btn:SetAttribute("type", "spell")
            btn:SetAttribute("spell", name)
            btn:SetAttribute("action", nil)
            btn.spell, btn.spellID, btn.petSlot = name, e.spell, nil
            b.flySpells[#b.flySpells + 1] = {name = name, icon = e.icon, id = e.spell}
            addon.AutoCast(btn, name, e.spell)
        end
        -- Clic droit (ou maintien) sur un sort du familier : son lancement automatique.
        btn:SetAttribute("type2", auto and "macro" or nil)
        btn:SetAttribute("macrotext2", auto and ("/petautocasttoggle " .. auto) or nil)
        btn.name = btn.spell or (e.pet and e.pet.name) or e.label
        P.Paint(btn, size, e.icon, item.color or "or", "round", "")
        btn:Show()
    end
    for j = #entries + 1, #pop.buttons do
        local btn = pop.buttons[j]
        btn:Hide()
        btn:SetAttribute("type", nil)
        btn:SetAttribute("type2", nil)
        btn.spell, btn.petSlot, btn.itemID = nil, nil, nil
    end
    SecureHandlerSetFrameRef(b, "flypop", pop)
    Q.handle:SetFrameRef("pop" .. k, pop)
    b:SetAttribute("flyout", true)
    -- Petite flèche : ce bouton s'ouvre.
    if not b.flyMark then
        b.flyMark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        if STANDARD_TEXT_FONT then pcall(b.flyMark.SetFont, b.flyMark, STANDARD_TEXT_FONT, 16, "THICKOUTLINE") end
        b.flyMark:SetPoint("CENTER", b, "TOP", 0, -4)
        b.flyMark:SetText("^")
    end
    b.flyMark:Show()
end

-- Place du i-ème bouton (sur n), par rapport à la poignée. Ligne : tout droit ; arc : une courbe qui monte ;
-- éventail : un demi-cercle au-dessus de la poignée. dir = -1 vers la gauche, 1 vers la droite.
function Q.Place(shape, dir, i, n, size, gap)
    local step = size + gap
    if shape == "eventail" then
        local r = math.max(size * 1.5, n * step / math.pi)
        local a = math.rad(180 - (i - .5) * 180 / n)
        return math.cos(a) * r, math.sin(a) * r
    end
    local x = dir * (i * step + (Q.HANDLE / 2 - size / 2))
    if shape == "arc" then
        local depth = math.max(1, n) * step * 3
        return x, (x * x) / depth
    end
    return x, 0
end

-- « Suit l'arc » : possible seulement quand l'arc de sorts est autour du joystick.
function Q.Follows()
    local c = Q.Config()
    local S = addon.spells
    return c.shape == "suivre" and S and S.arcGeom and S.main and S.main:IsShown() and true or false
end
-- Place du i-ème bouton sur l'arc extérieur, en points de la barre (par rapport au centre de l'arc).
function Q.FollowPlace(i, n, size, gap)
    local S = addon.spells
    local g = S.arcGeom
    local ringScale = S.main:GetScale() or 1
    local myScale = Q.frame:GetScale() or 1
    -- Rayon dans les unités de l'arc, puis converti dans les nôtres.
    local rArc = g.r + g.item / 2 + 10 + (g.label or 0) + (g.sat or 0)
    local r = rArc * ringScale / myScale + size / 2 + 4
    -- 4.3.1 : deux rangées si on le choisit (page Barre) : la seconde moitié des boutons, une rangée plus loin.
    if tonumber(Q.Config().rows) == 2 and n > 4 then
        local per = math.ceil(n / 2)
        if i > per then
            i = i - per
            r = r + size + 8 + (Q.Config().labels ~= false and 12 or 0)
        end
        n = per
    end
    local from, to = g.from, g.to
    local span = from - to
    local pitch = math.deg((size + gap + 10) / r) * (span < 0 and -1 or 1)
    -- La première place (tout en haut) reste au rond « Divers » : on commence une place plus loin.
    if n > 0 and math.abs(pitch * n) > math.abs(span) then pitch = span / n end
    local deg = to + i * pitch
    local a = math.rad(deg)
    return math.cos(a) * r, math.sin(a) * r, deg, r
end

function Q.PlacePos()
    local f = Q.frame
    if not f or InCombatLockdown() then return end
    local scale = f:GetScale() or 1
    local x, y = Q.Pos()
    if addon.Aimant then addon.Aimant(f) end
    f:ClearAllPoints()
    f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

function Q.PaintHandle()
    local h = Q.handle
    if not h then return end
    local P = addon.spells
    if InCombatLockdown() then
        pcall(P.Lit, h, Q.bar:IsShown())
        return
    end
    P.Paint(h, Q.HANDLE, Q.HANDLE_ICON, "or", "round", Q.Config().name or "Barre")
    P.Lit(h, Q.bar:IsShown())
end

function Q.Layout()
    if not Q.frame then return end
    if InCombatLockdown() then Q.pending = true return end
    Q.pending = nil
    local P = addon.spells
    local db = StreamingTouchDB or {}
    local c = Q.Config()
    local f, bar, h = Q.frame, Q.bar, Q.handle
    f:SetScale(math.max(.5, math.min(2, tonumber(c.scale) or 1)))
    Q.PlacePos()
    h:ClearAllPoints()
    h:SetPoint("CENTER", f, "CENTER", 0, 0)
    local items, size, gap = c.items, Q.SIZE, Q.GAP
    local n = math.min(#items, Q.MAX)
    if Q.ghosts then n = Q.MAX end
    local dir = (tonumber(c.dir) or -1) > 0 and 1 or -1
    local pops = 0
    for i = 1, n do
        local b = Q.Button(i)
        local item = items[i]
        b.ghost = nil
        if b.ghostGlow then b.ghostGlow:Hide() b.ghostAnim:Stop() end
        if not item then
            b.ghost = true
            b:ClearAllPoints()
            b.followAngle, b.followR = nil, nil
            if Q.Follows() then
                local x, y = Q.FollowPlace(i, n, size, gap)
                b:SetPoint("CENTER", addon.spells.main, "CENTER", x, y)
            else
                local x, y = Q.Place(c.shape == "suivre" and "arc" or c.shape, dir, i, n, size, gap)
                b:SetPoint("CENTER", f, "CENTER", x, y)
            end
            for _, k in ipairs({"type", "action", "spell", "macrotext", "macro", "flyout"}) do b:SetAttribute(k, nil) end
            b.spell, b.petSlot, b.item, b.name, b.run, b.hold, b.spellID, b.itemID = nil, nil, nil, "", nil, nil, nil, nil
            b.flySpells, b.flyIcon, b.petGroup = nil, nil, nil
            if b.flyMark then b.flyMark:Hide() end
            P.Paint(b, size, "Interface\\Buttons\\UI-EmptySlot-Disabled", "or", "round", "")
            if b.icon then b.icon:SetColorTexture(.05, .04, .03, .75) end
            if not b.ghostGlow then
                local g = b:CreateTexture(nil, "OVERLAY")
                g:SetTexture(addon.CIRCLE or "Interface\\CharacterFrame\\TempPortraitAlphaMask")
                g:SetVertexColor(1, .8, .35, .55)
                g:SetBlendMode("ADD")
                g:SetPoint("CENTER")
                local ag = g:CreateAnimationGroup()
                ag:SetLooping("BOUNCE")
                local al = ag:CreateAnimation("Alpha")
                al:SetFromAlpha(.35)
                al:SetToAlpha(1)
                al:SetDuration(.6)
                b.ghostGlow, b.ghostAnim = g, ag
            end
            b.ghostGlow:SetSize(size * 1.12, size * 1.12)
            b.ghostGlow:Show()
            b.ghostAnim:Play()
        else
        local label, icon, text, macro, _, spell, _, petSlot = P.Resolve(item)
        if Group(item) then
            label, icon = Q.Look(item)
            text, macro, spell, petSlot = nil, nil, nil, nil
        end
        b:ClearAllPoints()
        b.followAngle, b.followR = nil, nil
        if Q.Follows() then
            local x, y, deg, rr = Q.FollowPlace(i, n, size, gap)
            b.followAngle, b.followR = deg, rr
            -- Décalage en points de la barre (le bouton a l'échelle de la barre) : x, y tels quels.
            b:SetPoint("CENTER", addon.spells.main, "CENTER", x, y)
        else
            local x, y = Q.Place(c.shape == "suivre" and "arc" or c.shape, dir, i, n, size, gap)
            b:SetPoint("CENTER", f, "CENTER", x, y)
        end
        b:SetAttribute("type", petSlot and "pet" or spell and "spell" or (text or macro) and "macro" or nil)
        b:SetAttribute("action", petSlot)
        b:SetAttribute("spell", (not petSlot) and spell or nil)
        b:SetAttribute("macrotext", text)
        b:SetAttribute("macro", macro)
        if spell and not petSlot then
            addon.AutoCast(b, spell, (item.a == "SPELL" and type(item.spell) == "number") and item.spell or nil)
        end
        if petSlot then addon.PetAuto(b, petSlot) elseif text and not macro then addon.PetText(b, text) end
        b.spell, b.petSlot, b.item, b.name, b.run, b.hold = spell, petSlot, item, label, nil, nil
        b.spellID = (item.a == "SPELL" and type(item.spell) == "number") and item.spell or nil
        b.itemID = item.a == "ITEM" and item.item or nil
        -- 3.4 : un nom court sous chaque bouton (réglage « labels » de la barre, oui par défaut).
        P.Paint(b, size, icon, item.color or "or", "round", c.labels ~= false and label or "")
        b.label:SetWidth(size + gap + 4)
        if Group(item) then
            pops = pops + 1
            Q.FillPop(pops, b, item, size)
            b.flyIcon = I(icon) or icon
        else
            b:SetAttribute("flyout", nil)
            b.flySpells, b.flyIcon, b.petGroup = nil, nil, nil
            if b.flyMark then b.flyMark:Hide() end
        end
        end
        b:Show()
    end
    for i = n + 1, #Q.buttons do Q.buttons[i]:Hide() end
    for k = pops + 1, #Q.pops do Q.pops[k]:Hide() end
    -- 3.4 : barre en ligne : un fond doux arrondi derrière les boutons, comme une vraie barre d'outils.
    if not Q.plate then
        local TC = addon.TC
        local plate = CreateFrame("Frame", nil, bar)
        plate:SetFrameLevel(math.max(0, bar:GetFrameLevel()))
        plate.edge = RoundBox(plate, "BACKGROUND", -6, 16, 0)
        plate.edge:SetColor(TC("panelEdge"))
        plate.fill = RoundBox(plate, "BACKGROUND", -5, 14.5, 1.5)
        plate.fill:SetColor(TC("panel"))
        Q.plate = plate
    end
    -- 4.1.0 : la plaque suit le style des cadres (Doré, Pixel, Transparent).
    do
        local th, TC = addon.Theme(), addon.TC
        Q.plate.edge:SetColor(TC(th.barreEdge and "barreEdge" or "panelEdge"))
        Q.plate.fill:SetColor(TC(th.barre and "barre" or "panel"))
    end
    if c.shape == "ligne" and n > 0 then
        local lo, hi = 0, 0
        for i = 1, n do
            local x = Q.Place(c.shape, dir, i, n, size, gap)
            lo, hi = math.min(lo, x), math.max(hi, x)
        end
        local pad = size / 2 + 8
        local labelRoom = c.labels ~= false and 14 or 0
        -- La poignée reste à part : le fond commence au premier bouton.
        if dir < 0 then hi = Q.Place(c.shape, dir, 1, n, size, gap) else lo = Q.Place(c.shape, dir, 1, n, size, gap) end
        Q.plate:ClearAllPoints()
        Q.plate:SetPoint("TOPLEFT", f, "CENTER", lo - pad, pad)
        Q.plate:SetPoint("BOTTOMRIGHT", f, "CENTER", hi + pad, -pad - labelRoom)
        Q.plate:Show()
    else
        Q.plate:Hide()
    end
    h:SetAttribute("pops", pops)
    h:SetAttribute("autoclose", c.autoclose ~= false)
    bar:SetShown(c.open ~= false or Q.ghosts and true or false)
    f:SetShown(not db.barreOff)
    Q.PaintHandle()
    Q.Fade()
    Q.Update()
end

-- Tous les boutons de sort : ceux de la barre et ceux des groupes.
function Q.All()
    local list = {}
    for _, b in ipairs(Q.buttons) do list[#list + 1] = b end
    for _, pop in ipairs(Q.pops) do
        for _, b in ipairs(pop.buttons) do list[#list + 1] = b end
    end
    return list
end

-- Recharges, sort actif (aspect en cours), utilisable : comme sur l'arc.
function Q.Update()
    local P = addon.spells
    if not Q.frame or not Q.bar:IsShown() then return end
    pcall(function() P.actNames, P.actIds = P.ActiveSet() end)
    pcall(function() P.petTokens, P.petSpells = P.PetState() end)
    for _, b in ipairs(Q.All()) do
        if b:IsShown() then pcall(P.UpdateButton, b) end
    end
end

-- Hors de portée : l'icône passe au rouge (4 fois par seconde, seulement barre ouverte).
function Q.UpdateRange()
    if not Q.frame or not Q.bar:IsVisible() then return end
    local P = addon.spells
    for _, b in ipairs(Q.All()) do
        if b:IsVisible() then
            local out = (b.spell and not b.petSlot) and SpellRange(b.spell) == false or false
            if out ~= (b.outOfRange or false) then
                b.outOfRange = out
                pcall(P.Tint, b)
            end
        end
    end
end

local function Key(x)
    if x.a == "SPELL" then return "S" .. tostring(SpellName(x.spell) or x.label or x.spell) end
    if x.a == "ITEM" then return "I" .. tostring(x.item) end
    if x.a == "MACRO" then return "M" .. tostring(x.macro) end
    if x.a == "FLYOUT" then return "F" .. tostring(x.flyout) end
    if x.a == "PETBAR" then return "B" end
    if x.a == "LISTE" then return "L" .. tostring(x.id) end
    return tostring(x.a)
end

-- Ajoute (ou met à la place at) une liste de boutons ; dit ce qui s'est passé.
function Q.Add(list, at)
    local items = Q.Config().items
    local have = {}
    for _, old in ipairs(items) do have[Key(old)] = true end
    local added, full = {}, false
    for _, item in ipairs(list) do
        local k = Key(item)
        if not have[k] then
            if at and items[at] then
                have[Key(items[at])] = nil
                items[at] = item
                at = nil
            elseif #items >= Q.MAX then
                full = true
                break
            else
                items[#items + 1] = item
            end
            have[k] = true
            added[#added + 1] = item.label or "?"
        end
    end
    if #added > 0 then
        Q.Config().open = true
        Q.Layout()
        Say("petite barre : " .. table.concat(added, ", ") .. ".")
    end
    if full then
        Say("la petite barre est pleine (" .. Q.MAX .. " boutons) : lâche le sort sur un autre pour le remplacer.")
    elseif #added == 0 and #list > 0 then
        Say("déjà dans la petite barre.")
    end
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end

-- Ce que tient le doigt (sort, groupe du grimoire, macro, objet) rejoint la barre. at : lâché sur ce bouton.
-- Un groupe (Aspects, Pistage…) reste un seul bouton qui s'ouvre.
function Q.Drop(at)
    if InCombatLockdown() then addon.CombatHint() return end
    local list = CursorItems()
    if not list then
        if GetCursorInfo and GetCursorInfo() then Say("on ne peut mettre ici que des sorts, des macros et des objets.") end
        return
    end
    if ClearCursor then ClearCursor() end
    local keep = {}
    for _, item in ipairs(list) do
        if item.a == "FLYOUT" or item.a == "SPELL" or item.a == "ITEM" or item.a == "MACRO" then keep[#keep + 1] = item end
    end
    Q.Add(keep, at)
end

-- La barre du familier du jeu en un bouton.
function Q.AddPet()
    if InCombatLockdown() then Say("pas pendant un combat.") return end
    Q.Add({{a = "PETBAR", label = "Familier", icon = Q.PET_ICON}})
end

-- Une sous-barre à soi (nourriture, potions, sorts…) : un bouton de la barre qui s'ouvre.
function Q.AddList()
    if InCombatLockdown() then Say("pas pendant un combat.") return end
    local c = Q.Config()
    c.nextId = (tonumber(c.nextId) or 0) + 1
    local n = 0
    for _, item in ipairs(c.items) do if item.a == "LISTE" then n = n + 1 end end
    local before = #c.items
    Q.Add({{a = "LISTE", id = c.nextId, label = n == 0 and "Sous-barre" or ("Sous-barre " .. (n + 1)), items = {}}})
    if #c.items > before then
        Q.sel = #c.items
        if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
    end
end

-- Ce que tient le doigt entre dans la sous-barre i (à la place j si on l'a lâché sur une case pleine).
function Q.DropSub(i, j)
    if InCombatLockdown() then addon.CombatHint() return end
    local group = Q.Config().items[i]
    if not group or group.a ~= "LISTE" then return end
    local list = CursorItems()
    if not list then
        if GetCursorInfo and GetCursorInfo() then Say("on ne peut mettre ici que des sorts, des macros et des objets.") end
        return
    end
    if ClearCursor then ClearCursor() end
    group.items = group.items or {}
    local subs = group.items
    local have = {}
    for _, old in ipairs(subs) do have[Key(old)] = true end
    local added, full = {}, false
    for _, item in ipairs(list) do
        local flat = item.a == "FLYOUT" and FlyoutSpells(item.flyout) or {item}
        for _, x in ipairs(flat) do
            local k = Key(x)
            if (x.a == "SPELL" or x.a == "ITEM" or x.a == "MACRO") and not have[k] then
                if j and subs[j] then
                    have[Key(subs[j])] = nil
                    subs[j] = x
                    j = nil
                elseif #subs >= Q.SUBMAX then
                    full = true
                else
                    subs[#subs + 1] = x
                end
                if not full then
                    have[k] = true
                    added[#added + 1] = x.label or "?"
                end
            end
        end
    end
    if #added > 0 then
        Q.Layout()
        Say((group.label or "Sous-barre") .. " : " .. table.concat(added, ", ") .. ".")
    end
    if full then Say((group.label or "La sous-barre") .. " est pleine (" .. Q.SUBMAX .. " boutons).") end
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end

-- Réglages d'un groupe choisi dans l'onglet : sa forme, son nom, ce qu'il contient.
function Q.SelGroup()
    local item = Q.sel and Q.Config().items[Q.sel]
    return Group(item) and item or nil
end
function Q.SetSub(field, value)
    local item = Q.SelGroup()
    if not item then return end
    item[field] = value
    Q.Layout()
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end
function Q.RemoveSub()
    local item = Q.SelGroup()
    if not item or item.a ~= "LISTE" or not Q.subSel or not item.items[Q.subSel] then return end
    local gone = table.remove(item.items, Q.subSel)
    Q.subSel = nil
    Say("retiré de " .. (item.label or "la sous-barre") .. " : " .. (gone.label or "?") .. ".")
    Q.Layout()
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end
function Q.Rename(text)
    text = text and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if text == "" then text = nil end
    Q.Config().name = text
    Q.PaintHandle()
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end

-- Maj + glisser : le sort quitte la barre et reste au bout du doigt.
function Q.PickUp(i)
    if InCombatLockdown() or not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    local items = Q.Config().items
    local item = items[i]
    if not item then return end
    table.remove(items, i)
    pcall(function()
        if item.a == "SPELL" then
            local pick = (C_Spell and C_Spell.PickupSpell) or PickupSpell
            if pick then pick(item.spell) end
        elseif item.a == "ITEM" then
            local pick = (C_Item and C_Item.PickupItem) or PickupItem
            if pick then pick(item.item) end
        elseif item.a == "MACRO" and PickupMacro then
            PickupMacro(item.macro)
        end
    end)
    Q.Layout()
    Say("retiré de la petite barre : " .. (item.label or "?") .. ".")
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end

-- Réglages (onglet « Barre » de /stouch).
local function Refresh()
    Q.Layout()
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end
function Q.Set(field, value)
    Q.Config()[field] = value
    Refresh()
end
function Q.SetOff(off)
    StreamingTouchDB.barreOff = off or nil
    Q.Build()
    Refresh()
end
function Q.Step(delta)
    local c = Q.Config()
    c.scale = math.max(.6, math.min(1.8, (tonumber(c.scale) or 1) + delta))
    Refresh()
end
function Q.StepFade(delta)
    StreamingTouchDB = StreamingTouchDB or {}
    StreamingTouchDB.fondu = math.floor(math.max(.1, math.min(1, addon.Fondu() + delta)) * 100 + .5) / 100
    Q.Fade()
    if addon.FadeRings then pcall(addon.FadeRings) end
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end
function Q.MoveSel(step)
    local items, i = Q.Config().items, Q.sel
    if not i or not items[i] or not items[i + step] then return end
    items[i], items[i + step] = items[i + step], items[i]
    Q.sel = i + step
    Refresh()
end
function Q.RemoveSel()
    local items, i = Q.Config().items, Q.sel
    if not i or not items[i] then return end
    local gone = table.remove(items, i)
    Q.sel = #items > 0 and math.min(i, #items) or nil
    Say("retiré de la petite barre : " .. (gone.label or "?") .. ".")
    Refresh()
end

-- Déplacer la barre : on glisse le doigt n'importe où, la poignée suit.
function Q.StartMove(done)
    if InCombatLockdown() then Say("pas pendant un combat.") return end
    Q.Build()
    local m = Q.mover
    if not m then
        m = CreateFrame("Frame", nil, UIParent)
        Q.mover = m
        m:SetAllPoints(UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:EnableMouse(true)
        local shade = m:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        shade:SetColorTexture(.02, .06, .14, .25)
        m.text = m:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        m.text:SetPoint("TOP", 0, -90)
        m.text:SetWidth(math.max(300, UIParent:GetWidth() * .6))
        m.text:SetText("Glisse le doigt n'importe où (hors des joysticks de l'appli) : la petite barre suit. Puis touche « Terminé ».")
        for k, def in ipairs({{"Terminé", true, -76}, {"Annuler", false, 76}}) do
            local b = CreateFrame("Button", nil, m, "UIPanelButtonTemplate")
            b:SetSize(140, 30)
            b:SetText(def[1])
            b:SetPoint("TOP", def[3], -150)
            b:SetScript("OnClick", function() Q.EndMove(def[2]) end)
            m[k] = b
        end
        m:SetScript("OnMouseDown", function(self)
            local s = UIParent:GetEffectiveScale()
            local x, y = GetCursorPosition()
            local px, py = Q.Pos()
            self.grab = {x / s, y / s, px, py}
        end)
        m:SetScript("OnMouseUp", function(self) self.grab = nil end)
        m:SetScript("OnUpdate", function(self)
            local g = self.grab
            if not g or InCombatLockdown() then return end
            local s = UIParent:GetEffectiveScale()
            local x, y = GetCursorPosition()
            local w, h = UIParent:GetWidth(), UIParent:GetHeight()
            local nx, ny = math.max(0, math.min(w, g[3] + x / s - g[1])), math.max(0, math.min(h, g[4] + y / s - g[2]))
            if addon.Coller then nx, ny = addon.Coller(Q.frame, nx, ny) end -- 4.1.0 : grille et aimant
            Q.Config().pos = {x = nx, y = ny}
            Q.PlacePos()
        end)
    end
    local pos = Q.Config().pos
    m.before = type(pos) == "table" and {x = pos.x, y = pos.y} or false
    m.grab, m.done = nil, done
    Q.frame:Show()
    m:Show()
    if addon.Grille then addon.Grille(true) end
end
function Q.EndMove(keep)
    local m = Q.mover
    if not m then return end
    m.grab = nil
    m:Hide()
    if addon.Grille then addon.Grille(false) end
    if not keep then Q.Config().pos = m.before or nil end
    Q.Layout()
    if keep then Say("petite barre déplacée.") end
    if m.done then m.done() end
end

-- L'onglet « Barre » des réglages (construit par G.Build, rafraîchi par G.Refresh).
local function NameBox(parent, width, onDone)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 26)
    box:SetAutoFocus(false)
    box:SetMaxLetters(24)
    box:SetFontObject("GameFontHighlight")
    box:SetScript("OnEnterPressed", function(self) onDone(self:GetText()) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self) onDone(self:GetText()) end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end

local function Tile(parent, size, onDrop, onClick)
    local t = CreateFrame("Button", nil, parent)
    t:SetSize(size, size)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetAllPoints()
    t.sel = t:CreateTexture(nil, "OVERLAY")
    t.sel:SetColorTexture(1, .82, .32, .45)
    t.sel:SetAllPoints()
    t.sel:Hide()
    t:SetScript("OnReceiveDrag", onDrop)
    t:SetScript("OnClick", function()
        if GetCursorInfo and GetCursorInfo() then onDrop() return end
        onClick()
    end)
    return t
end

local function ShowIcon(t, item)
    if item then
        local _, icon = Q.Look(item)
        t.icon:SetTexture(I(icon) or icon)
        t.icon:SetTexCoord(.07, .93, .07, .93)
    else
        t.icon:SetColorTexture(.12, .14, .2, .7)
    end
end

function Q.BuildSettings(s, G)
    local Pill, Font, Section, Stepper = G.Pill, G.Font, G.Section, G.Stepper
    local function Again() if G.Refresh then G.Refresh() end end
    Section(s, "Petite barre de sorts", 0, 0, 290)
    s.show = Pill(s, 140, 30, "Affichée", function() Q.SetOff(false) end, Q.HANDLE_ICON)
    s.show:SetPoint("TOPLEFT", 0, -24)
    s.hide = Pill(s, 120, 30, "Masquée", function() Q.SetOff(true) end)
    s.hide:SetPoint("LEFT", s.show, "RIGHT", 8, 0)
    Section(s, "Nom de la poignée", 310, 0, 290)
    s.name = NameBox(s, 200, Q.Rename)
    s.name:SetPoint("TOPLEFT", 318, -26)
    s.autoclose = Pill(s, 300, 24, "", function() Q.Set("autoclose", Q.Config().autoclose == false) end)
    s.autoclose:SetPoint("TOPLEFT", 0, -58)
    Section(s, "Forme", 0, -84, 290)
    s.shapes = {}
    for i, sh in ipairs(Q.SHAPES) do
        local b = Pill(s, 70, 28, sh[2], function() Q.Set("shape", sh[1]) end)
        b:SetPoint("TOPLEFT", (i - 1) * 74, -106)
        s.shapes[i] = b
    end
    Section(s, "Sens", 310, -84, 290)
    s.left = Pill(s, 140, 28, "Vers la gauche", function() Q.Set("dir", -1) end)
    s.left:SetPoint("TOPLEFT", 310, -106)
    s.right = Pill(s, 140, 28, "Vers la droite", function() Q.Set("dir", 1) end)
    s.right:SetPoint("LEFT", s.left, "RIGHT", 8, 0)
    Section(s, "Taille", 0, -146, 140)
    s.size = Stepper(s, 0, -168, function() Q.Step(-.1) end, function() Q.Step(.1) end)
    -- Fondu : ce qui reste visible derrière un groupe ouvert (barre et ronds).
    Section(s, "Fondu derrière", 152, -146, 140)
    s.fade = Stepper(s, 152, -168, function() Q.StepFade(-.05) end, function() Q.StepFade(.05) end)
    Section(s, "Place", 310, -146, 290)
    s.move = Pill(s, 170, 30, "Déplacer la barre", function()
        if G.panel then G.panel:Hide() end
        Q.StartMove(function() if not InCombatLockdown() then G.Open(6) end end)
    end, "Interface\\Icons\\Ability_Rogue_Sprint")
    s.move:SetPoint("TOPLEFT", 310, -168)
    s.back = Pill(s, 110, 30, "Remettre", function() Q.Set("pos", nil) end)
    s.back:SetPoint("LEFT", s.move, "RIGHT", 8, 0)
    Section(s, "Les boutons de la barre (" .. Q.MAX .. " au plus)", 0, -210, 600)
    -- 3.2 : composer la barre au doigt (Sac.lua), sans glisser depuis le grimoire.
    s.compose = Pill(s, 200, 28, "Composer au doigt", function()
        if G.panel then G.panel:Hide() end
        if addon.composer then addon.composer.Open() end
    end, "Interface\\Icons\\INV_Misc_Gem_Variety_01")
    s.compose:SetPoint("TOPLEFT", 460, -204)
    s.tiles = {}
    for i = 1, Q.MAX do
        local t = Tile(s, 40, function() Q.Drop(i) end, function()
            Q.sel, Q.subSel = i, nil
            Again()
        end)
        t:SetPoint("TOPLEFT", (i - 1) * 46, -232)
        s.tiles[i] = t
    end
    s.before = Pill(s, 40, 30, "<", function() Q.MoveSel(-1) end)
    s.before:SetPoint("TOPLEFT", 380, -237)
    s.after = Pill(s, 40, 30, ">", function() Q.MoveSel(1) end)
    s.after:SetPoint("LEFT", s.before, "RIGHT", 6, 0)
    s.remove = Pill(s, 110, 30, "Retirer", function() Q.RemoveSel() end)
    s.remove:SetPoint("LEFT", s.after, "RIGHT", 6, 0)
    s.list = Pill(s, 190, 30, "+ Sous-barre", function() Q.AddList() end, "Interface\\Icons\\" .. Q.LIST_ICON)
    s.list:SetPoint("TOPLEFT", 0, -280)
    s.pet = Pill(s, 210, 30, "+ Barre du familier", function() Q.AddPet() end, "Interface\\Icons\\" .. Q.PET_ICON)
    s.pet:SetPoint("LEFT", s.list, "RIGHT", 8, 0)
    s.help = Font(s, "GameFontHighlightSmall", "Pour ajouter : ouvre le grimoire (ou un sac) à côté de ce panneau, prends un sort ou un objet avec le doigt et lâche-le sur une case ci-dessus (ou n'importe où ici, ou sur le rond doré). Un groupe entier (Aspects, Pistage…) devient un seul bouton qui s'ouvre. « + Sous-barre » : un bouton à remplir toi-même (nourriture, potions…). Touche une case pour la choisir, puis < > pour la déplacer, ou « Retirer ».")
    s.help:SetPoint("TOPLEFT", 0, -320)
    -- 4.3.1 : quand la barre suit l'arc : une rangée (comme avant) ou deux rangées.
    Section(s, "Rangées (quand la barre suit l'arc)", 0, -430, 600)
    local function Rows(v)
        Q.Config().rows = v
        if not InCombatLockdown() then pcall(Q.Layout) end
        G.Refresh()
    end
    s.rows1 = Pill(s, 130, 36, "1 rangée", function() Rows(nil) end)
    s.rows1:SetPoint("TOPLEFT", 0, -454)
    s.rows2 = Pill(s, 150, 36, "2 rangées", function() Rows(2) end)
    s.rows2:SetPoint("LEFT", s.rows1, "RIGHT", 8, 0)
    s.help:SetWidth(600)
    s.help:SetJustifyH("LEFT")
    -- Le groupe choisi : sa forme ; pour une sous-barre à soi, aussi son nom et ce qu'elle contient.
    local g = CreateFrame("Frame", nil, s)
    g:SetPoint("TOPLEFT", 0, -318)
    g:SetSize(600, 140)
    s.group = g
    g.title = Section(g, "", 0, 0, 600)
    g.shapes = {}
    for i, sh in ipairs(Q.SHAPES) do
        local b = Pill(g, 84, 28, sh[2], function() Q.SetSub("shape", sh[1]) end)
        b:SetPoint("TOPLEFT", (i - 1) * 90, -22)
        g.shapes[i] = b
    end
    g.nameLabel = Font(g, "GameFontNormalSmall", "Nom :")
    g.nameLabel:SetPoint("TOPLEFT", 284, -30)
    g.name = NameBox(g, 200, function(text)
        text = text and text:gsub("^%s+", ""):gsub("%s+$", "") or ""
        local item = Q.SelGroup()
        if item and item.a == "LISTE" and text ~= "" and text ~= item.label then Q.SetSub("label", text) end
    end)
    g.name:SetPoint("TOPLEFT", 330, -24)
    g.tiles = {}
    for j = 1, Q.SUBMAX do
        local t = Tile(g, 30, function() if Q.sel then Q.DropSub(Q.sel, j) end end, function()
            Q.subSel = j
            Again()
        end)
        t:SetPoint("TOPLEFT", (j - 1) * 34, -62)
        g.tiles[j] = t
    end
    g.remove = Pill(g, 84, 30, "Retirer", function() Q.RemoveSub() end)
    g.remove:SetPoint("TOPLEFT", 412, -62)
    -- Enlever tout le groupe de la barre (pour une sous-barre, avec ce qu'elle contient).
    g.delete = Pill(g, 110, 30, "Supprimer", function(self)
        if self.armed then
            self.armed = nil
            Q.RemoveSel()
        else
            self.armed = true
            self.text:SetText("Sûr ?")
            if C_Timer and C_Timer.After then
                C_Timer.After(3, function() self.armed = nil self.text:SetText("Supprimer") end)
            end
        end
    end)
    g.delete:SetPoint("TOPLEFT", 502, -62)
    g.help = Font(g, "GameFontHighlightSmall", "Lâche ici nourriture, potions, sorts ou macros (12 au plus). Touche une case puis « Retirer » pour l'enlever. « Supprimer » (deux appuis) enlève tout ce groupe de la barre.")
    g.help:SetPoint("TOPLEFT", 0, -100)
    g.help:SetWidth(600)
    g.help:SetJustifyH("LEFT")
    g:Hide()
    s:EnableMouse(true)
    s:SetScript("OnReceiveDrag", function() Q.Drop() end)
    s:SetScript("OnMouseUp", function() if GetCursorInfo and GetCursorInfo() then Q.Drop() end end)
end

function Q.RefreshSettings(s)
    if not s or not s.show then return end
    local db = StreamingTouchDB or {}
    local c = Q.Config()
    s.show:Paint(not db.barreOff)
    s.autoclose.text:SetText(c.autoclose == false and "Après un sort : la barre reste ouverte" or "Après un sort : la barre se ferme")
    s.autoclose:Paint(c.autoclose ~= false)
    s.hide:Paint(db.barreOff and true or false)
    if not (s.name.HasFocus and s.name:HasFocus()) then s.name:SetText(c.name or "Barre") end
    for i, b in ipairs(s.shapes) do b:Paint((c.shape or "ligne") == Q.SHAPES[i][1]) end
    local right = (tonumber(c.dir) or -1) > 0
    s.left:Paint(not right)
    s.right:Paint(right)
    s.size:SetText(math.floor((tonumber(c.scale) or 1) * 100 + .5) .. " %")
    s.fade:SetText(math.floor(addon.Fondu() * 100 + .5) .. " %")
    if Q.sel and not c.items[Q.sel] then Q.sel = nil end
    for i, t in ipairs(s.tiles) do
        ShowIcon(t, c.items[i])
        t.sel:SetShown(Q.sel == i)
    end
    local item = Q.SelGroup()
    local g = s.group
    g:SetShown(item ~= nil)
    s.help:SetShown(item == nil)
    if s.rows1 then
        local two = tonumber(Q.Config().rows) == 2
        s.rows1:Paint(not two)
        s.rows2:Paint(two)
    end
    if not item then return end
    local label = Q.Look(item)
    g.title:SetText("Le groupe « " .. tostring(label) .. " » s'ouvre en :")
    for i, b in ipairs(g.shapes) do b:Paint((item.shape or "ligne") == Q.SHAPES[i][1]) end
    local mine = item.a == "LISTE"
    g.nameLabel:SetShown(mine)
    g.name:SetShown(mine)
    g.remove:SetShown(mine)
    g.help:SetShown(mine)
    if mine and not (g.name.HasFocus and g.name:HasFocus()) then g.name:SetText(item.label or "Sous-barre") end
    if Q.subSel and not (mine and item.items[Q.subSel]) then Q.subSel = nil end
    for j, t in ipairs(g.tiles) do
        t:SetShown(mine)
        ShowIcon(t, mine and item.items[j] or nil)
        t.sel:SetShown(Q.subSel == j)
    end
end

local function HasPet()
    for _, item in ipairs(Q.Config().items) do if item.a == "PETBAR" then return true end end
end

Q.events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "CVAR_UPDATE",
    "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_STATE", "UPDATE_SHAPESHIFT_FORM",
    "PLAYER_TARGET_CHANGED", "BAG_UPDATE", "BAG_UPDATE_COOLDOWN", "SPELLS_CHANGED", "PET_BAR_UPDATE", "UNIT_PET",
    "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL"}) do
    pcall(Q.events.RegisterEvent, Q.events, event)
end
if Q.events.RegisterUnitEvent then pcall(Q.events.RegisterUnitEvent, Q.events, "UNIT_AURA", "player") end
Q.events:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_LOGIN" then
        Q.Config()
        if InCombatLockdown() then Q.pending = true return end
        Q.Build()
        Q.Layout()
    elseif event == "PLAYER_REGEN_ENABLED" then
        if not Q.frame then Q.Build() end
        if Q.pending then Q.Layout() end
    elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
        if Q.frame then Q.Layout() end
    elseif event == "CVAR_UPDATE" then
        if Q.handle and not InCombatLockdown() and (name == "ActionButtonUseKeyDown" or name == "ACTION_BUTTON_USE_KEY_DOWN") then
            Q.handle:SetAttribute("keydown", GetCVarBool("ActionButtonUseKeyDown") and true or false)
        end
    elseif event == "SPELLS_CHANGED" and Q.frame and not InCombatLockdown() then
        addon.Later("qlayout", .3, function() if not InCombatLockdown() then Q.Layout() end end)
    elseif (event == "PET_BAR_UPDATE" or event == "UNIT_PET") and Q.frame and HasPet() then
        -- Familier appelé ou renvoyé : sa bulle se refait (après le combat s'il le faut).
        Q.Layout()
    else
        addon.Later("qupdate", .05, Q.Update)
    end
end)
Q.ticker = CreateFrame("Frame")
Q.ticker:SetScript("OnUpdate", function(self, elapsed)
    self.wait = (self.wait or 0) - (elapsed or 0)
    if self.wait > 0 then return end
    self.wait = .25
    local has = UnitExists("target")
    if has or self.had then pcall(Q.UpdateRange) end
    self.had = has
end)

-- /stbarre : ouvre l'onglet « Barre » des réglages.
SLASH_STREAMINGTOUCHBARRE1 = "/stbarre"
SlashCmdList.STREAMINGTOUCHBARRE = function()
    if addon.settings and addon.settings.Open then addon.settings.Open(6) end
end
end
