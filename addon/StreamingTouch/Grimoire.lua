-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- Le grimoire (meilleur rang de chaque sort) et le sort tenu au doigt.
local _, addon = ...
if not addon or not addon.enabled or not addon.U then return end
local U = addon.U
local pcall = addon.pcall or pcall
local SpellName = U.SpellName
local WalkBook = U.WalkBook
local FlyoutSpells = U.FlyoutSpells
local PetSpells = U.PetSpells

-- ==== Grimoire : pour chaque nom de sort, le plus haut rang appris ====
-- L'arc s'en sert pour cacher les sorts pas encore appris et lancer toujours le meilleur rang.
do
local B = {}
addon.book = B
local function Rank(text) return tonumber(tostring(text or ""):match("(%d+)")) or 0 end
function B.Subtext(id)
    local read = (C_Spell and C_Spell.GetSpellSubtext) or GetSpellSubtext
    if not read or not id then return end
    local ok, text = pcall(read, id)
    if ok then return text end
end
function B.Scan()
    local book, count = {}, 0
    local function Keep(name, id, rank)
        if not name or not id then return end
        count = count + 1
        local best = book[name]
        if not best or rank >= best.rank then book[name] = {id = id, rank = rank} end
    end
    WalkBook(false, function(e)
        if e.hiddenTab or e.offTab then return end
        if e.kind == "spell" and not (e.modern and (e.passive or e.offSpec)) then
            local sub = e.sub
            if not sub or sub == "" then sub = B.Subtext(e.id) end
            Keep(e.name, e.id, Rank(sub))
        elseif e.kind == "flyout" then
            for _, s in ipairs(FlyoutSpells(e.id)) do Keep(s.label, s.spell, Rank(B.Subtext(s.spell))) end
        end
    end)
    B.petNames = {}
    for _, pet in ipairs(PetSpells()) do
        Keep(pet.label, pet.spell, Rank(type(pet.spell) == "number" and B.Subtext(pet.spell) or nil))
        B.petNames[pet.label] = true
    end
    B.book, B.bookCount = book, count
end
function B.Best(spell)
    local name = type(spell) == "string" and spell or SpellName(spell)
    local entry = name and B.book and B.book[name]
    return entry and entry.id
end
end

-- 3.0.1 : un sort, une macro ou un objet tenu au doigt : les boutons de l'arc et du menu ne lancent rien
-- au relâchement (on dépose). Hors combat seulement (en combat, on ne change pas l'arc).
do
    local f = CreateFrame("Frame")
    for _, e in ipairs({"CURSOR_CHANGED", "CURSOR_UPDATE", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED"}) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function(_, event)
        if InCombatLockdown() then return end
        -- Le combat commence avec un sort au doigt : on le lâche, sinon l'arc reste bloqué en « je dépose un sort ».
        if event == "PLAYER_REGEN_DISABLED" and ClearCursor and GetCursorInfo and GetCursorInfo() then ClearCursor() end
        local held = GetCursorInfo and GetCursorInfo() and true or nil
        for _, R in ipairs({addon.spells, addon.radial}) do
            if R and R.main then pcall(R.main.SetAttribute, R.main, "tenu", held) end
        end
        local B = addon.barre
        if B and B.handle then
            pcall(B.handle.SetAttribute, B.handle, "tenu", held)
            if (B.ghosts or nil) ~= held then
                B.ghosts = held
                if B.Layout then pcall(B.Layout) end
            end
        end
        -- Les places libres de l'arc apparaissent tant qu'un sort est tenu.
        local S = addon.spells
        if S and S.opts and S.opts.fixed and (S.ghosts or nil) ~= held then
            S.ghosts = held
            if S.Apply then pcall(S.Apply) end
        end
    end)
end
