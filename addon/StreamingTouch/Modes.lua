-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- 4.2.0 : un profil de disposition par appareil (Smartphone, Tablette, TV + manette).
-- Le mode se reconnaît tout seul à la forme de l'écran du jeu (chaque appareil a sa définition de streaming) :
--   plus large que 1,95 (20:9 du Poco) = Smartphone ; moins de 1,68 (3:2 de la Pad) = Tablette ; sinon TV.
-- Au changement de mode, la disposition en cours (places et tailles de l'arc, du menu rond, de la barre Divers,
-- de la mini-carte, des sacs et du chat) est rangée dans le profil de l'ancien mode, et celle du nouveau mode
-- revient. Un mode jamais vu part de la disposition actuelle. Les sorts, eux, restent les mêmes partout.
local _, addon = ...
if not addon or not addon.enabled then return end
local pcall = addon.pcall or pcall

local M = {}
addon.modes = M
M.LIST = {{"smartphone", "Smartphone"}, {"tablette", "Tablette"}, {"tv", "TV + manette"}}
M.NAMES = {smartphone = "Smartphone", tablette = "Tablette", tv = "TV + manette"}

-- Ce qui change d'un appareil à l'autre : {table de StreamingTouchDB (nil = elle-même), champ}.
M.KEYS = {
    {"ring", "pos"}, {"ring", "scale"}, {"ring", "keyScale"},
    {"spellRing", "pos"}, {"spellRing", "scale"}, {"spellRing", "stickR"}, {"spellRing", "gap"},
    {"spellRing", "arrowPos"}, {"spellRing", "arcFrom"}, {"spellRing", "arcTo"}, {"spellRing", "rows"}, {"spellRing", "arcRot"}, {"barre", "rows"},
    {"barre", "pos"}, {"barre", "scale"}, {"barre", "shape"}, {"barre", "dir"},
    {"carte", "pos"}, {"carte", "size"}, {"unites", "units"}, {"unites", "xp"},
    {nil, "sacPos"}, {nil, "banquePos"}, {nil, "sacBanquePos"}, {nil, "sacTaille"},
    {nil, "chatPos"}, {nil, "chatWidth"}, {nil, "chatRows"}, {nil, "bigPos"}, {nil, "bigWidth"}, {nil, "bigRows"},
}
local NONE = "-"

local function Copy(v)
    if type(v) ~= "table" then return v end
    local t = {}
    for k, x in pairs(v) do t[k] = Copy(x) end
    return t
end
local function Holder(db, part, create)
    if not part then return db end
    if type(db[part]) ~= "table" then
        if not create then return nil end
        db[part] = {}
    end
    return db[part]
end

function M.Detect()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    if not w or not h or h <= 0 then return "tablette" end
    local r = w / h
    if r >= 1.95 then return "smartphone" end
    if r <= 1.68 then return "tablette" end
    return "tv"
end
function M.Mode()
    local db = StreamingTouchDB or {}
    return db.modeForce or M.Detect()
end

function M.Snapshot()
    local db, snap = StreamingTouchDB, {}
    for _, k in ipairs(M.KEYS) do
        local h = Holder(db, k[1])
        local v = h and h[k[2]]
        snap[(k[1] or "") .. "." .. k[2]] = v == nil and NONE or Copy(v)
    end
    return snap
end
function M.Restore(snap)
    local db = StreamingTouchDB
    for _, k in ipairs(M.KEYS) do
        local v = snap[(k[1] or "") .. "." .. k[2]]
        if v ~= nil then
            local h = Holder(db, k[1], true)
            if v == NONE then h[k[2]] = nil else h[k[2]] = Copy(v) end
        end
    end
end

-- 4.2.2 : les places ({x, y} depuis le coin bas gauche) passent d'un écran à l'autre en proportion.
-- La mini-carte garde sa propre mise à l'échelle (elle note la taille de l'écran avec sa place).
function M.Scale(oldW, oldH, W, H)
    if not (oldW and oldH and oldW > 0 and oldH > 0) then return end
    local db = StreamingTouchDB
    for _, k in ipairs(M.KEYS) do
        local h = Holder(db, k[1])
        local v = h and h[k[2]]
        if type(v) == "table" and tonumber(v.x) and tonumber(v.y) and not v.w then
            v.x, v.y = v.x * W / oldW, v.y * H / oldH
        end
    end
    -- 4.10.5 : les places des cadres (une par cadre) et de la barre d'XP suivent aussi.
    local un = Holder(db, "unites")
    local list = {}
    if un and type(un.units) == "table" then
        for _, cfg in pairs(un.units) do if type(cfg) == "table" then list[#list + 1] = cfg.pos end end
    end
    if un and type(un.xp) == "table" then list[#list + 1] = un.xp.pos end
    for _, p in ipairs(list) do
        if type(p) == "table" and tonumber(p.x) and tonumber(p.y) then
            p.x, p.y = p.x * W / oldW, p.y * H / oldH
        end
    end
end

-- Tout se replace selon les valeurs du profil (hors combat : les boutons sécurisés ne bougent pas en combat).
function M.Reapply()
    if InCombatLockdown() then addon.AfterCombat("modes", M.Reapply) return end
    for _, R in ipairs({addon.spells, addon.radial}) do
        if R and R.Apply then pcall(R.Apply) end
    end
    if addon.barre and addon.barre.Layout then pcall(addon.barre.Layout) end
    if addon.carte and addon.carte.active and addon.carte.Place then pcall(addon.carte.Place) end
    if addon.PositionChat then pcall(addon.PositionChat) end
    -- 4.10.5 : les cadres et la barre d'XP se replacent aussi (ils restaient à la place de l'autre écran).
    local U = addon.unites
    if U then
        if U.On and U.On() and U.ApplyAll then pcall(U.ApplyAll) end
        if U.XPStyle then pcall(U.XPStyle) end
    end
    local K = addon.sac
    if K and K.bags and K.bags.frame and K.bags.frame:IsShown() then pcall(K.bags.Layout, K.bags) end
    if addon.settings and addon.settings.panel and addon.settings.panel:IsShown() then
        pcall(addon.settings.Fit)
        pcall(addon.settings.Refresh)
    end
end

-- La taille notée (e) est-elle différente de W x H ?
function M.Autre(e, W, H)
    return (tonumber(e.w) or 0) > 0 and (tonumber(e.h) or 0) > 0 and W > 0 and H > 0
        and (math.abs(e.w - W) > 2 or math.abs(e.h - H) > 2)
end

-- Le mode a-t-il changé depuis la dernière fois ? Alors on range l'ancienne disposition et on sort la nouvelle.
function M.Check()
    local db = StreamingTouchDB
    if type(db) ~= "table" then return end
    if InCombatLockdown() then addon.AfterCombat("modes", M.Check) return end
    db.profils = type(db.profils) == "table" and db.profils or {}
    -- Première disposition d'origine inconnue (installée sur un appareil, rangée sur un autre).
    if not db.modesV2 then
        db.modesV2 = true
        if not next(db.profils) then db.modeNeuf = true end
    end
    local mode, old = M.Mode(), db.modeActuel
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    local before = type(db.modeEcran) == "table" and db.modeEcran or nil
    db.modeEcran = {w = W, h = H}
    if mode == old then
        -- Même appareil, mais l'interface n'a plus la même taille (définition ou échelle changée) : les places suivent.
        if before and M.Autre(before, W, H) then
            M.Scale(before.w, before.h, W, H)
            M.Reapply()
        end
        return
    end
    if old then
        db.profils[old] = M.Snapshot()
        db.profils[old].ecran = before and Copy(before) or nil
    end
    if db.profils[mode] then
        M.Restore(db.profils[mode])
        -- Profil rangé avec une autre taille d'interface : remis à l'échelle de maintenant.
        local e = db.profils[mode].ecran
        if type(e) == "table" and M.Autre(e, W, H) then M.Scale(e.w, e.h, W, H) end
    elseif old and before and not db.modeNeuf then
        -- Jamais vu : la disposition de l'ancien appareil, mise à l'échelle de ce nouvel écran.
        M.Scale(before.w, before.h, W, H)
    end
    db.modeActuel = mode
    if old then db.modeNeuf = nil end
    if old then
        addon.Say("mode " .. (M.NAMES[mode] or mode) .. " : sa disposition revient (celle de " .. (M.NAMES[old] or old) .. " est gardée).")
        M.Reapply()
    end
end

-- Choisir le mode à la main (nil = automatique).
function M.Force(mode)
    local db = StreamingTouchDB
    if type(db) ~= "table" then return end
    db.modeForce = mode
    M.Check()
    if addon.settings and addon.settings.Refresh then pcall(addon.settings.Refresh) end
end

local f = CreateFrame("Frame")
for _, ev in ipairs({"PLAYER_ENTERING_WORLD", "DISPLAY_SIZE_CHANGED", "UI_SCALE_CHANGED"}) do
    pcall(f.RegisterEvent, f, ev)
end
f:SetScript("OnEvent", function()
    -- Un peu après : les autres modules ont fini de se placer avec leurs valeurs.
    C_Timer.After(1.5, function() pcall(M.Check) end)
end)

-- /stmode : affiche le mode ; /stmode smartphone | tablette | tv | auto pour le choisir.
SLASH_STREAMINGTOUCHMODE1 = "/stmode"
SlashCmdList.STREAMINGTOUCHMODE = function(arg)
    arg = (arg or ""):lower():gsub("%s", "")
    if arg == "auto" then M.Force(nil)
    elseif M.NAMES[arg] then M.Force(arg) end
    local db = StreamingTouchDB or {}
    addon.Say("mode : " .. (M.NAMES[M.Mode()] or "?") .. (db.modeForce and " (choisi)" or " (automatique)")
        .. string.format(" · écran %.2f", UIParent:GetWidth() / UIParent:GetHeight()))
end
