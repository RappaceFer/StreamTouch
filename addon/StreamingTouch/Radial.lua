-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- Tout se modifie en jeu : appui long sur Menu, bouton « Modifier » au centre du rond, ou /strond.
-- Les boutons sont sécurisés : cibler, familier, emotes et macros marchent aussi en combat.
local _, addon = ...
if not addon or not addon.enabled then return end

-- Textures : unie (teintée à la demande), masque rond, point d'interrogation.
local WHITE, CIRCLE, QUESTION = "Interface\\Buttons\\WHITE8X8", (addon.CIRCLE or "Interface\\CharacterFrame\\TempPortraitAlphaMask"),
    "Interface\\Icons\\INV_Misc_QuestionMark"
local R = {pool = {}, pages = {}, tabs = {}, MAXPAGES = 8, MAXITEMS = 12}
R.ed = {kind = "page", page = 1, mode = "props", cat = 1, actStart = 0, iconStart = 0}
addon.radial = R

local function I(name)
    if type(name) == "string" and not name:find("\\") then return "Interface\\Icons\\" .. name end
    return name
end
local function Say(text) addon.Say(text) end
local function Try(...)
    local list = {...}
    return function()
        for _, f in ipairs(list) do
            if pcall(f) then return true end
        end
        return false
    end
end
local function Chat(prefix)
    return Try(function() ChatFrame_OpenChat(prefix) end, function() ChatFrameUtil.OpenChat(prefix) end)
end
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

-- Ciblage auto : un sort offensif lancé sans cible ennemie vivante prend d'abord l'ennemi le plus
-- proche devant soi, puis part (comme la macro « /targetenemy » du jeu : un seul appui, permis).
local function Harmful(name, id)
    local ok, res = pcall(function()
        if C_Spell and C_Spell.IsSpellHarmful then return C_Spell.IsSpellHarmful(id or name) end
        if IsHarmfulSpell then return IsHarmfulSpell(name) end
    end)
    return ok and res and true or false
end
addon.Harmful = Harmful
function addon.AutoCast(btn, name, id)
    if type(name) ~= "string" or name == "" then return end
    if (StreamingTouchDB or {}).autoTargetOff or not Harmful(name, id) then return end
    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macro", nil)
    btn:SetAttribute("macrotext", "/targetenemy [noharm][dead]\n/cast " .. name)
end

-- 3.15 : pareil pour le familier. « Attaque » et ses sorts offensifs (Griffe, Morsure, Grondement…) :
-- sans cible ennemie vivante, on prend d'abord l'ennemi le plus proche, puis le familier part.
local PET_HARM = {16827, 17253, 2649, 24423, 24844, 24640, 7371, 26090, 24450, 35387, 24604, 34889, 50256}
local petHarmNames
local function PetHarmful(name)
    if not petHarmNames then
        petHarmNames = {}
        for _, id in ipairs(PET_HARM) do
            local n = SpellName(id)
            if n then petHarmNames[n] = true end
        end
    end
    return petHarmNames[name] or Harmful(name)
end
function addon.PetText(btn, text)
    if (StreamingTouchDB or {}).autoTargetOff or type(text) ~= "string" then return end
    if text:lower():gsub("%s+$", "") ~= "/petattack" then return end
    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macro", nil)
    btn:SetAttribute("macrotext", "/targetenemy [noharm][dead]\n/petattack")
end
function addon.PetAuto(btn, slot)
    if (StreamingTouchDB or {}).autoTargetOff or not slot then return end
    -- 3.44 : R.PetBar n'existe que dans chaque rond (arc, menu), pas dans la table de base.
    local ring = (R.PetBar and R) or addon.spells or addon.radial
    local pe = ring and ring.PetBar and ring.PetBar()[slot]
    if not pe then return end
    local line
    if pe.token == "PET_ACTION_ATTACK" then
        line = "/petattack"
    elseif not pe.token and type(pe.name) == "string" and pe.name ~= "" and PetHarmful(pe.name) then
        line = "/cast " .. pe.name
    end
    if not line then return end
    btn:SetAttribute("type", "macro")
    btn:SetAttribute("macro", nil)
    btn:SetAttribute("macrotext", "/targetenemy [noharm][dead]\n" .. line)
end

R.COLORS = {
    {"or", "Or", 1, .82, .32}, {"bleu", "Bleu", .32, .62, 1}, {"rouge", "Rouge", 1, .32, .32},
    {"vert", "Vert", .38, .9, .45}, {"violet", "Violet", .72, .47, 1}, {"orange", "Orange", 1, .56, .16},
    {"cyan", "Cyan", .3, .9, .95}, {"rose", "Rose", 1, .47, .75}, {"blanc", "Blanc", .95, .95, .95},
    {"noir", "Noir", .12, .12, .14}, {"aucun", "Sans bord"},
}
R.COLOR = {}
for _, c in ipairs(R.COLORS) do R.COLOR[c[1]] = c end

-- Catalogue : k = clé, l = nom, i = icônes proposées, run = fenêtre du jeu, text = macro, spell = sort.
R.CATS = {
    {name = "Fenêtres", icon = "INV_Misc_Book_09", list = {
        {k = "CHAR", l = "Perso", i = {"INV_Shirt_White_01", "INV_Chest_Chain_05", "INV_Helmet_25", "Achievement_Character_Human_Male"},
            click = {"CharacterMicroButton"}, run = Try(function() ToggleCharacter("PaperDollFrame") end)},
        {k = "SPELLS", l = "Sorts", i = {"INV_Misc_Book_09", "INV_Misc_Book_07", "Spell_Holy_MagicalSentry", "INV_Misc_Book_11"},
            click = {"SpellbookMicroButton", "PlayerSpellsMicroButton", "TalentMicroButton"}, run = Try(function() PlayerSpellsUtil.ToggleSpellBookFrame() end, function() ToggleSpellBook(BOOKTYPE_SPELL or "spell") end)},
        {k = "TALENTS", l = "Talents", i = {"Ability_Marksmanship", "Ability_Hunter_SniperShot", "Spell_Holy_SealOfMight", "INV_Misc_Gem_Variety_01"},
            click = {"TalentMicroButton", "PlayerSpellsMicroButton"}, run = Try(function() PlayerSpellsUtil.ToggleClassTalentFrame() end, function() ToggleTalentFrame() end)},
        {k = "QUESTS", l = "Quêtes", i = {"INV_Misc_Note_01", "INV_Misc_Book_08", "INV_Letter_15"},
            click = {"QuestLogMicroButton"}, run = Try(function() ToggleQuestLog() end)},
        {k = "BAGS", l = "Sacs", i = {"INV_Misc_Bag_08", "INV_Misc_Bag_10", "INV_Misc_Bag_07_Black", "INV_Misc_Bag_Felcloth"},
            click = {"MainMenuBarBackpackButton"}, run = Try(function() ToggleAllBags() end)},
        {k = "MAP", l = "Carte", i = {"INV_Misc_Map_01", "INV_Misc_Map02", "INV_Scroll_03"},
            click = {"WorldMapMicroButton"}, run = Try(function() ToggleWorldMap() end)},
        {k = "SOCIAL", l = "Social", i = {"INV_Misc_GroupNeedMore", "INV_Misc_GroupLooking", "Spell_Holy_PrayerOfHealing02"},
            click = {"SocialsMicroButton", "QuickJoinToastButton"}, run = Try(function() ToggleFriendsFrame() end)},
        {k = "GUILD", l = "Guilde", i = {"INV_Shirt_GuildTabard_01", "INV_Misc_TabardSummer01"},
            click = {"GuildMicroButton"}, run = Try(function() ToggleGuildFrame() end, function() GuildMicroButton:Click() end)},
        {k = "LFG", l = "Groupe", i = {"INV_Misc_GroupLooking", "Spell_Holy_PrayerOfFortitude"},
            click = {"LFGMicroButton", "LFDMicroButton"}, run = Try(function() PVEFrame_ToggleFrame() end, function() ToggleLFGParentFrame() end, function() LFDMicroButton:Click() end)},
        {k = "PROF", l = "Métiers", i = {"Trade_BlackSmithing", "Trade_Engineering", "Trade_Alchemy", "Trade_Tailoring"},
            click = {"ProfessionMicroButton"}, run = Try(function() ToggleProfessionsBook() end, function() ProfessionMicroButton:Click() end, function() ToggleSpellBook("professions") end)},
        {k = "REPUT", l = "Réputation", i = {"Achievement_Reputation_01", "INV_Misc_Note_02", "Spell_Holy_SealOfSalvation"},
            run = Try(function() ToggleCharacter("ReputationFrame") end)},
        {k = "MACROS", l = "Macros", i = {"INV_Misc_Note_06", "Trade_Engineering", "INV_Misc_EngGizmos_01"},
            run = Try(function() ShowMacroFrame() end)},
        {k = "ACHIEV", l = "Succès", i = {"Achievement_Quests_Completed_08", "INV_Misc_Trophy_Argent"},
            click = {"AchievementMicroButton"}, run = Try(function() ToggleAchievementFrame() end)},
        {k = "COLLECT", l = "Collection", i = {"INV_Misc_Toy_10", "Ability_Mount_RidingHorse", "INV_Box_PetCarrier_01"},
            click = {"CollectionsMicroButton"}, run = Try(function() ToggleCollectionsJournal() end, function() CollectionsMicroButton:Click() end)},
        {k = "JOURNAL", l = "Donjons", i = {"INV_Misc_Book_11", "INV_Misc_Head_Dragon_01"},
            click = {"EJMicroButton"}, run = Try(function() ToggleEncounterJournal() end, function() EJMicroButton:Click() end)},
        {k = "STORE", l = "Boutique", i = {"INV_Misc_Coin_01", "INV_Misc_Coin_02"},
            click = {"StoreMicroButton"}, run = Try(function() StoreMicroButton:Click() end, function() ToggleStoreUI() end)},
        {k = "CALENDAR", l = "Calendrier", i = {"INV_Misc_Note_04", "Spell_Holy_BorrowedTime"},
            run = Try(function() ToggleCalendar() end)},
    }},
    {name = "Cibler", icon = "Ability_Hunter_SniperShot", list = {
        {k = "T_SELF", l = "Moi", i = {"Spell_Holy_Heal", "Spell_Holy_InnerFire"}, text = "/target player"},
        {k = "T_P1", l = "Groupe 1", i = {"Spell_Holy_PrayerOfHealing02", "INV_Misc_GroupNeedMore"}, text = "/target party1"},
        {k = "T_P2", l = "Groupe 2", i = {"Spell_Holy_PrayerOfHealing02", "INV_Misc_GroupNeedMore"}, text = "/target party2"},
        {k = "T_P3", l = "Groupe 3", i = {"Spell_Holy_PrayerOfHealing02", "INV_Misc_GroupNeedMore"}, text = "/target party3"},
        {k = "T_P4", l = "Groupe 4", i = {"Spell_Holy_PrayerOfHealing02", "INV_Misc_GroupNeedMore"}, text = "/target party4"},
        {k = "T_ENEMY", l = "Ennemi", i = {"Ability_Hunter_SniperShot", "Ability_Hunter_MarkedForDeath"}, text = "/targetenemy"},
        {k = "T_LAST", l = "Précédente", i = {"Ability_Hunter_SniperShot", "Spell_Shadow_Teleport"}, text = "/targetlasttarget"},
        {k = "T_ASSIST", l = "Assister", i = {"Ability_Warrior_Charge", "Ability_Warrior_BattleShout"}, text = "/assist"},
        {k = "T_FOCUS", l = "Focus", i = {"Ability_Hunter_MasterMarksman", "Spell_Holy_MindVision"}, text = "/focus"},
        {k = "T_CLEAR", l = "Effacer", i = {"Spell_Shadow_Teleport", "Spell_Holy_DispelMagic"}, text = "/cleartarget"},
        {k = "T_FOLLOW", l = "Suivre", i = {"Ability_Tracking", "Ability_Rogue_Sprint"}, text = "/follow"},
        {k = "T_SKULL", l = "Crâne", i = {"INV_Misc_Bone_HumanSkull_01", "Ability_Creature_Cursed_02"}, text = "/run SetRaidTarget('target', 8)"},
    }},
    {name = "Familier", icon = "Ability_Hunter_BeastCall", list = {
        {k = "P_ATTACK", l = "Attaque", i = {"Ability_GhoulFrenzy", "Ability_Hunter_Pet_Wolf"}, text = "/petattack"},
        {k = "P_FOLLOW", l = "Au pied", i = {"Ability_Tracking", "Ability_Hunter_Pet_Cat"}, text = "/petfollow"},
        {k = "P_STAY", l = "Reste", i = {"Spell_Nature_TimeStop", "Ability_Hunter_Pet_Bear"}, text = "/petstay"},
        {k = "P_PASSIVE", l = "Passif", i = {"Ability_Seal", "Spell_Nature_Sleep"}, text = "/petpassive"},
        {k = "P_DEF", l = "Défensif", i = {"Ability_Defend", "INV_Shield_05"}, text = "/petdefensive"},
        {k = "P_AGGR", l = "Agressif", i = {"Ability_Racial_BloodRage", "Ability_Druid_Ferociousbite"}, text = "/petaggressive"},
        {k = "P_FEED", l = "Nourrir", i = {"Ability_Hunter_BeastTraining", "INV_Misc_Food_14"}, spell = 6991},
        {k = "P_MEND", l = "Soigner", i = {"Ability_Hunter_MendPet", "Spell_Holy_Heal"}, spell = 136},
        {k = "P_CALL", l = "Appeler", i = {"Ability_Hunter_BeastCall", "Ability_Hunter_Pet_Wolf"}, spell = 883},
        {k = "P_DISMISS", l = "Renvoyer", i = {"Spell_Nature_SpiritWolf", "Ability_Hunter_BeastSoothe"}, spell = 2641},
        {k = "P_REVIVE", l = "Ranimer", i = {"Ability_Hunter_BeastSoothe", "Spell_Holy_Resurrection"}, spell = 982},
    }},
    {name = "Emotes", icon = "Spell_Shadow_Charm", list = {
        {k = "E_WAVE", l = "Salut", i = {"Spell_Holy_PrayerOfHealing", "INV_Misc_Gift_01"}, text = "/wave"},
        {k = "E_DANCE", l = "Danse", i = {"Spell_Nature_Rejuvenation", "INV_Misc_Toy_07"}, text = "/dance"},
        {k = "E_LAUGH", l = "Rire", i = {"Spell_Shadow_Charm", "INV_Misc_Toy_02"}, text = "/laugh"},
        {k = "E_CHEER", l = "Bravo", i = {"Ability_Warrior_BattleShout", "INV_Misc_Trophy_Argent"}, text = "/cheer"},
        {k = "E_THANK", l = "Merci", i = {"INV_Misc_Gift_01", "Spell_Holy_HolyBolt"}, text = "/thank"},
        {k = "E_CRY", l = "Pleurer", i = {"Spell_Shadow_DeathScream", "Spell_Frost_FrostShock"}, text = "/cry"},
        {k = "E_SLEEP", l = "Dormir", i = {"Spell_Nature_Sleep", "INV_Misc_Pillow_01"}, text = "/sleep"},
        {k = "E_BOW", l = "Révérence", i = {"Spell_Holy_SealOfSalvation", "Spell_Holy_Restoration"}, text = "/bow"},
        {k = "E_HUG", l = "Câlin", i = {"INV_ValentinesCard02", "Spell_Holy_Heal"}, text = "/hug"},
        {k = "E_KISS", l = "Bisou", i = {"INV_ValentinesCandy", "INV_ValentinesCard02"}, text = "/kiss"},
        {k = "E_ROAR", l = "Rugir", i = {"Ability_Druid_DemoralizingRoar", "Ability_Hunter_Pet_Cat"}, text = "/roar"},
        {k = "E_FLEX", l = "Muscles", i = {"Ability_Warrior_StrengthOfArms", "Ability_Warrior_BattleShout"}, text = "/flex"},
        {k = "E_SALUTE", l = "Saluer", i = {"Ability_Warrior_RallyingCry", "Ability_Warrior_BattleShout"}, text = "/salute"},
        {k = "E_APPLAUD", l = "Applaudir", i = {"Spell_Holy_Restoration", "INV_Misc_Trophy_Argent"}, text = "/applaud"},
        {k = "E_POINT", l = "Montrer", i = {"Ability_Hunter_SniperShot", "Ability_Marksmanship"}, text = "/point"},
        {k = "E_NO", l = "Non", i = {"Spell_Shadow_SacrificialShield", "Spell_Holy_Silence"}, text = "/no"},
        {k = "E_YES", l = "Oui", i = {"Spell_Holy_Restoration", "Spell_Holy_HolyBolt"}, text = "/yes"},
        {k = "E_SIT", l = "S'asseoir", i = {"Spell_Nature_Tranquility", "Spell_Nature_Sleep"}, text = "/sit"},
        {k = "E_STAND", l = "Se lever", i = {"Ability_Rogue_Sprint", "Ability_Warrior_BattleShout"}, text = "/stand"},
        {k = "E_KNEEL", l = "À genoux", i = {"Spell_Holy_PrayerOfHealing", "Spell_Holy_Restoration"}, text = "/kneel"},
        {k = "E_DEAD", l = "Faire le mort", i = {"Ability_Rogue_FeignDeath", "Spell_Shadow_DeathScream"}, text = "/dead"},
        {k = "E_SHEATH", l = "Arme", i = {"INV_Sword_04", "INV_Sword_27"}, text = "/run ToggleSheath()"},
    }},
    {name = "Chat", icon = "Spell_Holy_Silence", list = {
        {k = "C_SAY", l = "Dire", i = {"Spell_Holy_Silence", "INV_Letter_15"}, run = Chat("/s ")},
        {k = "C_PARTY", l = "Groupe", i = {"INV_Misc_GroupNeedMore", "INV_Letter_15"}, run = Chat("/p ")},
        {k = "C_GUILD", l = "Guilde", i = {"INV_Shirt_GuildTabard_01", "INV_Letter_15"}, run = Chat("/g ")},
        {k = "C_YELL", l = "Crier", i = {"Ability_Warrior_BattleShout", "Spell_Holy_Silence"}, run = Chat("/y ")},
        {k = "C_REPLY", l = "Répondre", i = {"INV_Letter_15", "INV_Letter_02"},
            run = Try(function() ChatFrame_ReplyTell() end, function() ChatFrameUtil.ReplyTell() end)},
        {k = "C_WHISPER", l = "Chuchoter", i = {"INV_Letter_02", "Spell_Holy_Silence"}, run = function()
            local name = UnitName("target")
            if not name then return false end
            return Chat("/w " .. name .. " ")()
        end},
    }},
    {name = "Système", icon = "INV_Misc_Gear_01", list = {
        {k = "S_MOUNT", l = "Monture", i = {"Ability_Mount_RidingHorse", "Ability_Mount_WhiteTiger"}, text = "/run C_MountJournal.SummonByID(0)"},
        {k = "S_HEARTH", l = "Foyer", i = {"INV_Misc_Rune_01", "Spell_Arcane_TeleportStormWind"}, text = "/use item:6948"},
        {k = "S_RELOAD", l = "Recharger", i = {"INV_Misc_PocketWatch_01", "Spell_Nature_TimeStop"}, run = function() ReloadUI() end},
        {k = "S_SHOT", l = "Capture", i = {"INV_Misc_Spyglass_03", "INV_Misc_Spyglass_02"}, run = function() Screenshot() end},
        {k = "S_DICE", l = "Dés", i = {"INV_Misc_Dice_02", "INV_Misc_Dice_01"}, text = "/roll"},
        {k = "S_LOGOUT", l = "Déconnexion", i = {"Spell_Arcane_TeleportStormWind", "Spell_Shadow_Teleport"}, text = "/logout"},
    }},
}
R.ACT = {}
for _, cat in ipairs(R.CATS) do
    for _, def in ipairs(cat.list) do
        def.cat = cat.name
        R.ACT[def.k] = def
    end
end
R.KEYICON = I("INV_Misc_Gear_01")
R.PLUS = I("Spell_ChargePositive")
R.KEYICONS = {"INV_Misc_Gear_01", "INV_Misc_Gear_02", "INV_Misc_Gem_Variety_01", "Ability_Hunter_BeastCall", "INV_Misc_Book_09", "Spell_Holy_MagicalSentry"}
R.GENERIC = {"INV_Misc_Gem_Variety_01", "INV_Misc_Gear_01", "INV_Misc_Rune_01", "Spell_Holy_MagicalSentry", "Ability_Hunter_SniperShot", "Spell_Nature_Rejuvenation"}
R.DEFAULT = {
    {"Fenêtres", "INV_Misc_Book_09", "or", {"CHAR", "SPELLS", "TALENTS", "BAGS", "MAP", "SOCIAL", "PROF", "REPUT", "MACROS", "LFG", "GUILD", "STORE"}},
    {"Cibler", "Ability_Hunter_SniperShot", "rouge", {"T_SELF", "T_P1", "T_P2", "T_P3", "T_P4", "T_ENEMY", "T_LAST", "T_ASSIST", "T_FOCUS", "T_CLEAR", "T_FOLLOW"}},
    {"Familier", "Ability_Hunter_BeastCall", "vert", {"P_ATTACK", "P_FOLLOW", "P_STAY", "P_PASSIVE", "P_DEF", "P_FEED", "P_MEND", "P_CALL", "P_DISMISS", "P_REVIVE"}},
    {"Emotes", "Spell_Shadow_Charm", "violet", {"E_WAVE", "E_DANCE", "E_LAUGH", "E_CHEER", "E_THANK", "E_CRY", "E_SLEEP", "E_BOW", "E_HUG", "E_KISS", "E_ROAR", "E_FLEX"}},
    {"Chat", "Spell_Holy_Silence", "bleu", {"C_SAY", "C_PARTY", "C_GUILD", "C_YELL", "C_REPLY", "C_WHISPER"}},
    {"Système", "INV_Misc_Gear_01", "blanc", {"S_MOUNT", "S_HEARTH", "S_RELOAD", "S_SHOT", "S_DICE", "ACHIEV", "JOURNAL", "COLLECT"}},
}

-- CH : formes arrondies pour les menus. Un rectangle aux coins ronds (une pilule quand le rayon
-- vaut la moitié de la hauteur), fait de bandes et de quarts du disque du portrait du jeu.
local DISC = CIRCLE
local function RoundBox(parent, layer, sub, radius, inset)
    inset = inset or 0
    local box = {parts = {}}
    local function piece(texture)
        local t = parent:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(texture)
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
        local t = piece(DISC)
        t:SetSize(radius, radius)
        t:SetPoint(c[1], c[2] * inset, c[3] * inset)
        t:SetTexCoord(c[4], c[5], c[6], c[7])
    end
    function box:SetColor(r, g, b, a)
        for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, b, a or 1) end
    end
    return box
end
-- Bouton en pilule : un bord fin et un fond, plus clair sous le doigt, or quand il est choisi.
local function Capsule(b, height)
    local radius = math.max(4, math.min(height / 2, 18))
    b.edge = RoundBox(b, "BACKGROUND", 1, radius, 0)
    b.fill = RoundBox(b, "BACKGROUND", 2, math.max(2, radius - 1.5), 1.5)
    -- 3.0 : couleurs du thème (Velours par défaut).
    function b:Look(on, hot, down)
        local TC = addon.TC
        if on then
            self.edge:SetColor(TC("onEdge"))
            self.fill:SetColor(TC("on"))
        else
            if hot then self.edge:SetColor(TC("edgeHot")) else self.edge:SetColor(TC("edge")) end
            if down then self.fill:SetColor(TC("fillDown")) else self.fill:SetColor(TC("fill")) end
        end
    end
    b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
    b:SetScript("OnDisable", function(self) self:SetAlpha(.4) end)
end

-- CH : aides pour les sorts (rond de sorts).
local function SpellIcon(id)
    if not id then return end
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if GetSpellTexture then return GetSpellTexture(id) end
end
local function SpellCooldown(spell)
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(spell)
        if type(info) == "table" then return info.startTime, info.duration end
        return
    end
    if GetSpellCooldown then return GetSpellCooldown(spell) end
end
-- Valeurs « secrètes » du jeu (en combat) : on ne peut ni les comparer ni les tester.
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) or false end
local function SpellActive(spell)
    local current = (C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell
    if current then
        local ok, on = pcall(current, spell)
        if ok and not Secret(on) and on then return true end
    end
    if AuraUtil and AuraUtil.FindAuraByName then
        local ok, aura = pcall(AuraUtil.FindAuraByName, spell, "player")
        if ok and not Secret(aura) and aura then return true end
    end
    return false
end
local function SpellUsable(spell)
    local usable = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
    if not usable then return true end
    local ok, yes = pcall(usable, spell)
    if not ok or Secret(yes) then return true end
    return yes and true or false
end
-- Portée sur la cible : true, false (trop loin) ou nil (pas de cible, sort sans portée, valeur secrète).
local function SpellRange(spell)
    local check = (C_Spell and C_Spell.IsSpellInRange) or IsSpellInRange
    if not check or not (UnitExists and UnitExists("target")) then return nil end
    local ok, inRange = pcall(check, spell, "target")
    if not ok or Secret(inRange) then return nil end
    if inRange == 1 then return true elseif inRange == 0 then return false end
    return inRange
end
-- CH : aides pour les objets des sacs (potions, objets de quête qu'on utilise).
local function ItemName(id)
    if not id then return end
    if C_Item and C_Item.GetItemNameByID then
        local ok, name = pcall(C_Item.GetItemNameByID, id)
        if ok and name then return name end
    end
    if GetItemInfo then return (GetItemInfo(id)) end
end
local function ItemIcon(id)
    if not id then return end
    if C_Item and C_Item.GetItemIconByID then
        local ok, icon = pcall(C_Item.GetItemIconByID, id)
        if ok and icon then return icon end
    end
    if GetItemIcon then return GetItemIcon(id) end
end
-- Objets des sacs qui ont un effet « Utiliser : » (potions, nourriture, objets de quête…), un seul par objet.
local function BagChoices()
    local list, seen = {}, {}
    pcall(function()
        local C = C_Container
        local slots = (C and C.GetContainerNumSlots) or GetContainerNumSlots
        local itemId = (C and C.GetContainerItemID) or GetContainerItemID
        local spellOf = (C_Item and C_Item.GetItemSpell) or GetItemSpell
        if not (slots and itemId and spellOf) then return end
        for bag = 0, NUM_BAG_SLOTS or 4 do
            for slot = 1, slots(bag) or 0 do
                local id = itemId(bag, slot)
                if id and not seen[id] and spellOf(id) then
                    seen[id] = true
                    list[#list + 1] = {a = "ITEM", item = id, label = ItemName(id), icon = ItemIcon(id)}
                end
            end
        end
    end)
    return list
end
local function MacroChoices()
    local list = {}
    local global, char = GetNumMacros()
    local function add(i)
        local name, icon = GetMacroInfo(i)
        if name then list[#list + 1] = {a = "MACRO", macro = name, label = name, icon = icon} end
    end
    for i = 1, global or 0 do add(i) end
    local first = (MAX_ACCOUNT_MACROS or 120) + 1
    for i = first, first + (char or 0) - 1 do add(i) end
    return list
end
-- Un groupe du grimoire (les aspects du chasseur, par exemple) : ses sorts déjà appris.
local function FlyoutSpells(flyout)
    local list = {}
    if not flyout or not GetFlyoutInfo or not GetFlyoutSlotInfo then return list end
    local seen = {}
    pcall(function()
        local _, _, slots = GetFlyoutInfo(flyout)
        for slot = 1, slots or 0 do
            local id, override, known, name = GetFlyoutSlotInfo(flyout, slot)
            if id and known then
                local spell = (override and override ~= 0) and override or id
                local entry = {a = "SPELL", spell = spell, label = SpellName(spell) or name, icon = SpellIcon(spell)}
                local key = entry.label or spell
                if seen[key] then list[seen[key]] = entry else list[#list + 1] = entry seen[key] = #list end
            end
        end
    end)
    return list
end
-- Le groupe lui-même, en un seul bouton : il s'ouvre au toucher et montre ses sorts.
local function FlyoutItem(flyout, name, icon)
    if not name and GetFlyoutInfo then
        local ok, found = pcall(GetFlyoutInfo, flyout)
        if ok then name = found end
    end
    local first = FlyoutSpells(flyout)[1]
    return {a = "FLYOUT", flyout = flyout, label = name or "Groupe", icon = icon or (first and first.icon)}
end
-- Une case de la barre du familier, toujours rendue sous la forme : nom, icône, ordre (true/false), actif,
-- automatique permis, automatique activé, sortID. Forme récente : nom, icône, ordre (true, 1 ou nil),
-- actif… ; ancienne : nom, rang, icône, ordre, actif…
local function PetInfo(slot)
    if not GetPetActionInfo then return end
    local a, b, c, d, e, f, g = GetPetActionInfo(slot)
    if a == nil or Secret(a) or Secret(c) then return end
    if c == nil or c == true or c == false or c == 1 then
        return a, b, c and true or false, d, e, f, g
    end
    return a, c, d and true or false, e, f, g, nil
end
-- Ce que le doigt a pris dans le grimoire, la barre du familier ou les macros (glisser-déposer).
local function CursorItems()
    if not GetCursorInfo then return end
    local kind, a, b, c = GetCursorInfo()
    if kind == "spell" then
        local id = type(c) == "number" and c or nil
        if not id and type(a) == "number" then
            pcall(function()
                if C_SpellBook and C_SpellBook.GetSpellBookItemInfo and Enum and Enum.SpellBookSpellBank then
                    local bank = (b == "pet" or b == Enum.SpellBookSpellBank.Pet) and Enum.SpellBookSpellBank.Pet or Enum.SpellBookSpellBank.Player
                    local info = C_SpellBook.GetSpellBookItemInfo(a, bank)
                    if info then id = info.spellID or info.actionID end
                elseif GetSpellBookItemInfo then
                    local _, found = GetSpellBookItemInfo(a, b)
                    id = found
                end
            end)
        end
        if id then return {{a = "SPELL", spell = id, label = SpellName(id), icon = SpellIcon(id)}} end
    elseif kind == "flyout" and type(a) == "number" then
        return {FlyoutItem(a)}
    elseif kind == "petaction" and GetPetActionInfo and type(a) == "number" then
        local name, icon, token, _, _, _, id = PetInfo(a)
        if name and not token then return {{a = "SPELL", spell = id or name, label = name, icon = icon}} end
    elseif kind == "macro" and GetMacroInfo then
        local name, icon = GetMacroInfo(a)
        if name then return {{a = "MACRO", macro = name, label = name, icon = icon}} end
    elseif kind == "item" and type(a) == "number" then
        return {{a = "ITEM", item = a, label = ItemName(a), icon = ItemIcon(a)}}
    end
end
-- Le grimoire, lu à un seul endroit. pet = true : celui du familier. Pour chaque entrée, visit(e) avec
-- e.kind = "spell", "flyout" (un groupe de sorts) ou "petaction" (un ordre du familier), e.id, e.name, e.icon,
-- e.sub (rang), e.passive, e.offSpec, e.tab (nom de l'onglet), e.hiddenTab, e.offTab, et pour l'API récente
-- e.index et e.bank (pour prendre l'entrée au curseur). L'API récente d'abord, l'ancienne si elle ne donne rien.
local function WalkBook(pet, visit)
    local found = 0
    local api, enum = C_SpellBook, Enum
    if api and api.GetSpellBookItemInfo and enum and enum.SpellBookSpellBank and enum.SpellBookItemType then
        pcall(function()
            local bank = pet and enum.SpellBookSpellBank.Pet or enum.SpellBookSpellBank.Player
            local types = enum.SpellBookItemType
            local function Entry(index, tab)
                local data = api.GetSpellBookItemInfo(index, bank)
                if not data then return end
                local kind = (data.itemType == types.Spell and "spell") or (types.Flyout and data.itemType == types.Flyout and "flyout")
                    or (types.PetAction and data.itemType == types.PetAction and "petaction") or nil
                if not kind then return end
                found = found + 1
                visit({kind = kind, id = kind == "spell" and (data.spellID or data.actionID) or data.actionID, name = data.name,
                    icon = data.iconID, sub = data.subName, passive = data.isPassive, offSpec = data.isOffSpec, modern = true,
                    tab = tab and tab.name, hiddenTab = tab and tab.shouldHide, offTab = tab and tab.offSpecID, index = index, bank = bank})
            end
            if pet then
                for index = 1, (api.HasPetSpells and api.HasPetSpells()) or 0 do Entry(index) end
            else
                for t = 1, api.GetNumSpellBookSkillLines() do
                    local tab = api.GetSpellBookSkillLineInfo(t)
                    if tab then
                        for index = tab.itemIndexOffset + 1, tab.itemIndexOffset + tab.numSpellBookItems do Entry(index, tab) end
                    end
                end
            end
        end)
    end
    if found > 0 then return end
    pcall(function()
        local bookType = pet and (BOOKTYPE_PET or "pet") or (BOOKTYPE_SPELL or "spell")
        local kinds = {SPELL = "spell", FLYOUT = "flyout", PETACTION = "petaction"}
        local function Entry(index, tabName)
            local what, id = GetSpellBookItemInfo(index, bookType)
            local kind = kinds[what or ""]
            if not kind then return end
            local okPassive, passive = pcall(IsPassiveSpell, index, bookType)
            local name, sub = GetSpellBookItemName(index, bookType)
            visit({kind = kind, id = id, name = name, icon = GetSpellBookItemTexture(index, bookType), sub = sub,
                passive = okPassive and passive or false, tab = tabName})
        end
        if pet then
            for index = 1, (HasPetSpells and HasPetSpells()) or 0 do Entry(index) end
        elseif GetNumSpellTabs then
            for t = 1, GetNumSpellTabs() do
                local tabName, _, first, n = GetSpellTabInfo(t)
                for index = first + 1, first + n do Entry(index, tabName) end
            end
        end
    end)
end
-- Les sorts du familier (Grondement, Morsure…), un seul rang par sort. Vide sans familier.
local function PetSpells()
    local list, seen = {}, {}
    local function add(id, name, icon)
        if not id or not name then return end
        if seen[name] then return end
        list[#list + 1] = {a = "SPELL", spell = id, label = name, icon = icon}
        seen[name] = #list
    end
    -- La barre du familier. Ancienne forme : nom, rang, icône, ordre ; nouvelle : nom, icône, ordre, …, sortID.
    if GetPetActionInfo then
        pcall(function()
            for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
                local name, icon, token, _, _, _, id = PetInfo(slot)
                if name and not token then add(id or name, name, icon) end
            end
        end)
    end
    -- Son grimoire.
    WalkBook(true, function(e)
        if e.kind == "spell" and not e.passive then add(e.id, e.name, e.icon) end
    end)
    return list
end
-- Onglet « Mon familier » de l'éditeur : ses sorts, puis ses ordres (macros du jeu).
local function PetTab()
    local list = {{a = "PETBAR", label = "Barre du familier", icon = I("Ability_Hunter_BeastCall")}}
    local P = addon.spells
    local bar = P and P.PetBar and P.PetBar() or {}
    local names, tokens = {}, {}
    for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
        local e = bar[slot]
        if e then
            list[#list + 1] = {a = "PETACTION", slot = slot, label = e.name, icon = e.icon}
            names[e.name or ""] = true
            if e.token then tokens[e.token] = true end
        end
    end
    for _, s in ipairs(PetSpells()) do
        if not names[s.label or ""] then list[#list + 1] = s end
    end
    for _, c in ipairs({
        {"/petattack", "Attaque", "Ability_GhoulFrenzy"}, {"/petfollow", "Suivre", "Ability_Tracking"},
        {"/petstay", "Rester", "Spell_Nature_TimeStop"}, {"/petaggressive", "Agressif", "Ability_Racial_BloodRage"},
        {"/petdefensive", "Défensif", "Ability_Defend"}, {"/petpassive", "Passif", "Ability_Seal"},
        {"/petassist", "Aider", "Ability_Hunter_BeastSoothe"},
    }) do
        local token = P and P.PET_TOKENS and P.PET_TOKENS[c[1]]
        if not (token and (tokens[token] or tokens[token .. "ASSIST"])) and not names[c[2]] then
            list[#list + 1] = {a = "TEXT", text = c[1], label = c[2], icon = I(c[3])}
        end
    end
    return {name = "Mon familier", list = list}
end
-- pet : ajoute l'onglet du familier (rond de sorts).
local function SpellTabs(pet)
    local tabs, byName = {}, {}
    WalkBook(false, function(e)
        if e.hiddenTab then return end
        local key = e.tab or ""
        local tab = byName[key]
        if not tab then
            tab = {name = e.tab, list = {}}
            byName[key] = tab
            tabs[#tabs + 1] = tab
        end
        if e.kind == "spell" and not e.passive then
            tab.list[#tab.list + 1] = {a = "SPELL", spell = e.id, label = e.name, icon = e.icon}
        elseif e.kind == "flyout" and #FlyoutSpells(e.id) > 0 then
            tab.list[#tab.list + 1] = FlyoutItem(e.id, e.name, e.icon)
        end
    end)
    -- L'éditeur a la place pour 6 onglets (+ Mes macros, Macro libre).
    while #tabs > (pet and 5 or 6) do table.remove(tabs) end
    if pet then tabs[#tabs + 1] = PetTab() end
    return tabs
end
-- Rond de sorts par défaut pour un chasseur. V1 : la première version, gardée pour savoir
-- si le joueur l'a modifiée (sinon on passe à la v2, avec la mêlée).
local function SpellPage(name, icon, color, list, extra)
    local items = {}
    for _, e in ipairs(list) do
        items[#items + 1] = {a = "SPELL", spell = e[1], label = e[2], hold = e[3] and {a = "SPELL", spell = e[3]} or nil}
    end
    return {name, icon, color, items, extra}
end
local function SpellDefaultsV1()
    return {
        SpellPage("Aspects", "Spell_Nature_RavenForm", "vert", {{13165, "Faucon"}, {13163, "Singe"}, {5118, "Guépard"},
            {13159, "Meute"}, {13161, "Bête"}, {20043, "Nature"}}),
        SpellPage("Pièges", "Spell_Frost_ChainsOfIce", "cyan", {{1499, "Givrant"}, {13809, "Givre"}, {13795, "Immolation"},
            {13813, "Explosif"}}),
        SpellPage("Tirs", "Ability_Hunter_SniperShot", "rouge", {{1130, "Marque"}, {3044, "Arcanes"}, {1978, "Morsure"},
            {5116, "Choc"}, {2643, "Multiples"}, {3045, "Tir rapide"}}),
        SpellPage("Familier", "Ability_Hunter_BeastCall", "or", {{883, "Appeler"}, {2641, "Renvoyer"}, {136, "Soigner"},
            {6991, "Nourrir"}, {982, "Ranimer"}}),
    }
end
-- V2 : Tirs en premier, la mêlée, puis aspects, pièges, familier. Les sorts pas encore appris
-- restent cachés et apparaissent tout seuls une fois appris.
local function SpellDefaults()
    local _, class = UnitClass("player")
    if class == "HUNTER" then
        return {
            SpellPage("Tirs", "Ability_Hunter_SniperShot", "rouge", {{75, "Tir auto"}, {3044, "Arcanes"}, {1978, "Serpent"},
                {2643, "Multiples"}, {1130, "Marque"}, {5116, "Choc"}, {3045, "Tir rapide"}, {19434, "Visée"},
                {3043, "Scorpide"}, {1510, "Salve"}}),
            SpellPage("Mêlée", "Ability_MeleeDamage", "orange", {{2973, "Raptor"}, {1495, "Mangouste"}, {2974, "Coupure"},
                {6603, "Attaque"}, {781, "Désengager"}, {5384, "Feindre"}, {19306, "Contre"}, {19263, "Dissuasion"},
                {19386, "Wyverne"}}),
            SpellPage("Aspects", "Spell_Nature_RavenForm", "vert", {{13165, "Faucon"}, {13163, "Singe"}, {5118, "Guépard"},
                {13159, "Meute"}, {13161, "Bête"}, {20043, "Nature"}}),
            SpellPage("Pièges", "Spell_Frost_ChainsOfIce", "cyan", {{1499, "Givrant"}, {13809, "Givre"}, {13795, "Immolation"},
                {13813, "Explosif"}}),
            SpellPage("Familier", "Ability_Hunter_BeastCall", "or", {{883, "Appeler"}, {2641, "Renvoyer"}, {136, "Soigner"},
                {6991, "Nourrir"}, {982, "Ranimer"}, {19574, "Courroux"}}),
        }
    end
    -- Les autres classes : sorts conseillés (rang 1 ; l'arc lance toujours le meilleur rang appris et cache
    -- ceux pas encore appris). Page 1 : en combat ; page 2 : couche 2 (maintenir). {sort, nom, sort au maintien}.
    if class == "WARRIOR" then
        return {
            SpellPage("Combat", "Ability_Warrior_OffensiveStance", "rouge", {{100, "Charge", 20252}, {78, "Frappe héroïque"},
                {772, "Pourfendre"}, {7384, "Fulgurance"}, {5308, "Exécution"}, {1715, "Brise-genou"}, {845, "Enchaînement"},
                {6343, "Coup de tonnerre"}, {12294, "Frappe mortelle"}, {23881, "Sanguinaire"}, {1680, "Tourbillon"},
                {6552, "Volée de coups"}}, {forme = {2457, 2458}}),
            SpellPage("Défense", "Ability_Warrior_DefensiveStance", "orange", {{355, "Provocation"}, {7386, "Fracasser"},
                {6572, "Vengeance"}, {2565, "Maîtrise du blocage"}, {72, "Coup de bouclier"}, {23922, "Heurt de bouclier"},
                {871, "Mur protecteur"}, {12975, "Dernier rempart"}, {676, "Désarmement"}, {1161, "Cri de défi"},
                {20230, "Représailles"}}, {forme = {71}}),
            SpellPage("Cris", "Ability_Warrior_BattleShout", "vert", {{6673, "Cri de guerre"}, {1160, "Cri démoralisant"},
                {5246, "Cri d'intimidation"}, {12323, "Hurlement perçant"}, {2687, "Rage sanguinaire"},
                {18499, "Rage de berserker"}, {1719, "Témérité"}, {12328, "Souhait mortel"}, {12292, "Attaques circulaires"}}),
            SpellPage("Postures", "Ability_Warrior_DefensiveStance", "or", {{2457, "Combat"}, {71, "Défensive"},
                {2458, "Berserker"}}),
        }
    elseif class == "PALADIN" then
        return {
            SpellPage("Combat", "Spell_Holy_RighteousFury", "rouge", {{20271, "Jugement"}, {21084, "Piété", 20166},
                {21082, "Croisé", 20165}, {20375, "Autorité"}, {20164, "Justice"}, {853, "Marteau de la justice"},
                {879, "Exorcisme"}, {24275, "Marteau de courroux"}, {26573, "Consécration"}, {2812, "Colère divine"},
                {20473, "Horion sacré"}, {20925, "Bouclier sacré"}}),
            SpellPage("Soins", "Spell_Holy_HolyBolt", "vert", {{635, "Lumière sacrée"}, {19750, "Éclair lumineux"},
                {4987, "Épuration", 1152}, {633, "Imposition des mains"}, {498, "Protection divine"}, {642, "Bouclier divin"},
                {1022, "Bénédiction de protection"}, {1044, "Bénédiction de liberté"}, {7328, "Rédemption"}}),
            SpellPage("Bénédictions", "Spell_Holy_FistOfJustice", "or", {{19740, "Puissance"}, {19742, "Sagesse"},
                {20217, "Rois"}, {1038, "Salut"}, {19977, "Lumière"}, {20911, "Sanctuaire"}, {25780, "Fureur vertueuse"},
                {2878, "Renvoi des morts-vivants"}}),
            SpellPage("Auras", "Spell_Holy_DevotionAura", "cyan", {{465, "Dévotion"}, {7294, "Vindicte"},
                {19746, "Concentration"}, {19876, "Ombre"}, {19888, "Givre"}, {19891, "Feu"}, {20218, "Sanctification"}}),
        }
    elseif class == "ROGUE" then
        return {
            SpellPage("Combat", "Ability_BackStab", "rouge", {{1752, "Attaque pernicieuse"}, {2098, "Éviscération"},
                {53, "Attaque sournoise"}, {5171, "Débiter"}, {1943, "Rupture"}, {408, "Aiguillon perfide"},
                {1766, "Coup de pied"}, {1776, "Suriner"}, {8647, "Exposer l'armure"}, {14251, "Riposte"},
                {16511, "Hémorragie"}, {14278, "Frappe fantomatique"}}),
            SpellPage("Furtivité", "Ability_Stealth", "violet", {{1784, "Camouflage"}, {8676, "Embuscade"}, {703, "Garrot"},
                {1833, "Coup bas"}, {6770, "Assommer"}, {921, "Vol à la tire"}, {1725, "Distraction"}, {1856, "Disparition"},
                {2094, "Cécité"}}, {forme = {1784}}),
            SpellPage("Défense", "Spell_Shadow_ShadowWard", "vert", {{5277, "Évasion"}, {2983, "Sprint"}, {1966, "Feinte"},
                {13750, "Poussée d'adrénaline"}, {13877, "Déluge de lames"}, {14177, "Sang froid"}, {14185, "Préparation"},
                {1804, "Crochetage"}}),
        }
    elseif class == "PRIEST" then
        return {
            SpellPage("Attaque", "Spell_Shadow_ShadowWordPain", "violet", {{585, "Châtiment"}, {589, "Mot de l'ombre : Douleur"},
                {8092, "Attaque mentale"}, {14914, "Flammes sacrées"}, {15407, "Fouet mental"}, {8122, "Cri psychique"},
                {8129, "Brûlure de mana"}, {2944, "Peste dévorante"}, {15473, "Forme d'ombre"}, {15286, "Étreinte vampirique"},
                {586, "Oubli"}}, {forme = {15473}}),
            SpellPage("Soins", "Spell_Holy_FlashHeal", "vert", {{2050, "Soins inférieurs", 2054}, {2061, "Soins rapides"},
                {2060, "Soins supérieurs"}, {139, "Rénovation"}, {17, "Mot de pouvoir : Bouclier"}, {596, "Prière de soins"},
                {527, "Dissipation de la magie"}, {528, "Guérison des maladies", 552}, {10060, "Infusion de puissance"},
                {2006, "Résurrection"}}),
            SpellPage("Soutien", "Spell_Holy_WordFortitude", "or", {{1243, "Robustesse"}, {588, "Feu intérieur"},
                {976, "Protection contre l'ombre"}, {14752, "Esprit divin"}, {6346, "Gardien de peur"}, {605, "Contrôle mental"},
                {9484, "Entraves des morts-vivants"}, {1706, "Lévitation"}, {453, "Apaisement"}}),
        }
    elseif class == "MAGE" then
        return {
            SpellPage("Attaque", "Spell_Fire_FlameBolt", "rouge", {{133, "Boule de feu"}, {116, "Éclair de givre"},
                {5143, "Projectiles des arcanes"}, {2136, "Trait de feu"}, {2948, "Brûlure"}, {11366, "Explosion pyrotechnique"},
                {122, "Nova de givre"}, {120, "Cône de froid"}, {1449, "Explosion des arcanes"}, {2120, "Choc de flammes"},
                {10, "Blizzard"}, {2139, "Contresort"}}),
            SpellPage("Défense", "Spell_Frost_Frost", "cyan", {{1953, "Transfert"}, {118, "Métamorphose"},
                {11958, "Bloc de glace"}, {11426, "Barrière de glace"}, {1463, "Bouclier de mana"}, {543, "Gardien de feu"},
                {6143, "Gardien de givre"}, {12051, "Évocation"}, {12043, "Présence spirituelle"}, {12042, "Pouvoir des arcanes"},
                {11129, "Combustion"}, {12472, "Morsure du froid"}}),
            SpellPage("Utilitaire", "Spell_Holy_MagicalSentry", "bleu", {{1459, "Intelligence des arcanes"},
                {168, "Armure de givre", 7302}, {6117, "Armure du mage"}, {604, "Atténuation de la magie"},
                {1008, "Amplification de la magie"}, {475, "Délivrance de la malédiction"}, {130, "Chute lente"},
                {5504, "Invocation d'eau"}, {587, "Invocation de nourriture"}, {759, "Invocation d'une agate de mana"}}),
        }
    elseif class == "WARLOCK" then
        return {
            SpellPage("Attaque", "Spell_Shadow_ShadowBolt", "violet", {{686, "Trait de l'ombre"}, {348, "Immolation"},
                {172, "Corruption"}, {980, "Malédiction d'agonie"}, {18265, "Siphon de vie"}, {689, "Drain de vie"},
                {1120, "Drain d'âme"}, {5676, "Douleur brûlante"}, {17877, "Brûlure de l'ombre"}, {17962, "Conflagration"},
                {6353, "Feu de l'âme"}, {1454, "Connexion"}}),
            SpellPage("Contrôle", "Spell_Shadow_Possession", "rouge", {{5782, "Peur"}, {5484, "Hurlement de terreur"},
                {6789, "Voile mortel"}, {710, "Bannir"}, {702, "Faiblesse"}, {1714, "Langage"}, {704, "Témérité"},
                {1490, "Éléments"}, {17862, "Ombre"}, {603, "Funeste"}, {5740, "Pluie de feu"}, {1949, "Flammes infernales"}}),
            SpellPage("Démons", "Spell_Shadow_SummonImp", "vert", {{688, "Diablotin"}, {697, "Marcheur du Vide"},
                {712, "Succube"}, {691, "Chasseur corrompu"}, {755, "Captation de vie"}, {1098, "Asservir démon"},
                {18708, "Domination corrompue"}, {18788, "Sacrifice démoniaque"}, {698, "Rituel d'invocation"},
                {126, "Œil de Kilrogg"}}),
            SpellPage("Utilitaire", "Spell_Shadow_RagingScream", "or", {{687, "Peau de démon", 706}, {6201, "Pierre de soins"},
                {693, "Pierre d'âme"}, {5697, "Respiration interminable"}, {5138, "Drain de mana"}, {18288, "Malédiction amplifiée"}}),
        }
    elseif class == "SHAMAN" then
        return {
            SpellPage("Attaque", "Spell_Nature_Lightning", "bleu", {{403, "Éclair"}, {421, "Chaîne d'éclairs"},
                {8042, "Horion de terre"}, {8050, "Horion de flammes"}, {8056, "Horion de givre"}, {17364, "Frappe-tempête"},
                {370, "Purge"}, {324, "Bouclier de foudre"}, {16166, "Maîtrise élémentaire"}}),
            SpellPage("Soins", "Spell_Nature_MagicImmunity", "vert", {{331, "Vague de soins"}, {8004, "Vague de soins inférieurs"},
                {1064, "Salve de guérison"}, {16188, "Rapidité de la nature"}, {526, "Guérison du poison"},
                {2870, "Guérison des maladies"}, {2008, "Esprit ancestral"}, {2645, "Loup fantôme"}}),
            SpellPage("Totems", "Spell_Nature_StoneSkinTotem", "or", {{8071, "Peau de pierre"}, {2484, "Lien terrestre"},
                {8075, "Force de la terre"}, {8143, "Séisme"}, {3599, "Incendiaire"}, {1535, "Nova de feu"}, {8190, "Magma"},
                {5394, "Guérison"}, {5675, "Fontaine de mana"}, {8166, "Purification du poison"}, {8512, "Furie-des-vents"},
                {8177, "Glèbe"}}),
            SpellPage("Armes", "Spell_Nature_RockBiter", "orange", {{8017, "Croque-roc"}, {8024, "Langue de feu"},
                {8033, "Arme de givre"}, {8232, "Arme Furie-des-vents"}, {8835, "Grâce aérienne"}, {16190, "Vague de mana"},
                {556, "Rappel astral"}, {546, "Marche sur l'eau"}}),
        }
    elseif class == "DRUID" then
        return {
            SpellPage("Attaque", "Spell_Nature_StarFall", "violet", {{5176, "Colère"}, {8921, "Éclat lunaire"},
                {2912, "Feu stellaire"}, {5570, "Essaim d'insectes"}, {339, "Sarments"}, {770, "Lucioles"}, {16914, "Ouragan"},
                {2637, "Hibernation"}, {16689, "Emprise de la nature"}, {22812, "Écorce"}, {24858, "Forme de sélénien"}}, {forme = {24858}}),
            SpellPage("Soins", "Spell_Nature_HealingTouch", "vert", {{5185, "Toucher guérisseur"}, {774, "Récupération"},
                {8936, "Rétablissement"}, {18562, "Prompte guérison"}, {740, "Tranquillité"}, {2782, "Délivrance de la malédiction"},
                {8946, "Guérison du poison", 2893}, {20484, "Renaissance"}, {29166, "Innervation"}, {1126, "Marque du fauve"},
                {467, "Épines"}}),
            SpellPage("Ours", "Ability_Racial_BearForm", "orange", {{5487, "Forme d'ours", 9634}, {6807, "Mutilation"},
                {779, "Balayage"}, {6795, "Grondement"}, {99, "Rugissement démoralisant"}, {5211, "Sonner"}, {5229, "Enrager"},
                {16979, "Charge farouche"}, {22842, "Régénération frénétique"}, {16857, "Lucioles (farouche)"}}, {forme = {5487, 9634}}),
            SpellPage("Félin", "Ability_Druid_CatForm", "rouge", {{768, "Forme de félin"}, {1082, "Griffe"}, {1822, "Griffure"},
                {5221, "Lambeau"}, {1079, "Déchirure"}, {22568, "Morsure féroce"}, {5215, "Rôder"}, {6785, "Ravage"},
                {9005, "Traquenard"}, {5217, "Fureur du tigre"}, {1850, "Célérité"}, {783, "Forme de voyage"}}, {forme = {768}}),
        }
    end
    return {{"Sorts", "INV_Misc_Book_09", "bleu", {}}}
end
local function SpellSignature(pages)
    local parts = {}
    for _, p in ipairs(pages) do
        parts[#parts + 1] = tostring(p.name or p[1]) .. "|" .. tostring(p.color or p[3])
        for _, it in ipairs(p.items or p[4] or {}) do
            parts[#parts + 1] = tostring(it.a) .. ":" .. tostring(it.spell) .. ":" .. tostring(it.label) .. ":"
                .. tostring(it.color) .. ":" .. tostring(it.shape) .. ":" .. tostring(it.icon)
        end
    end
    return table.concat(parts, ";")
end
-- Rond de sorts v1 -> v2 : pas modifié = nouvelles pages ; modifié = on ajoute juste la page Mêlée.
local function SpellUpgrade(cfg, fresh)
    local _, class = UnitClass("player")
    if class ~= "HUNTER" then return end
    if SpellSignature(cfg.pages) == SpellSignature(SpellDefaultsV1()) then
        cfg.pages = fresh().pages
        return
    end
    for _, p in ipairs(cfg.pages) do if p.name == "Mêlée" then return end end
    if #cfg.pages < 8 then table.insert(cfg.pages, math.min(2, #cfg.pages + 1), fresh().pages[2]) end
end

-- CH : fabrique de ronds. Chaque rond (menu, sorts) a ses réglages, ses boutons et son éditeur.
local function NewRing(opts)
local R = setmetatable({pool = {}, pages = {}, tabs = {}, MAXPAGES = 8, MAXITEMS = opts.fixed and 8 or 12, opts = opts}, {__index = R})
R.ed = {kind = "page", page = 1, mode = "props", cat = 1, actStart = 0, iconStart = 0}
-- Réglages enregistrés par personnage dans StreamingTouchDB[R.opts.db].
function R.Fresh()
    local cfg = {v = R.opts.version or 1, scale = 1, shape = "round", labels = true, open = "key", pages = {},
        setupV3 = R.opts.fixed or nil}
    for _, p in ipairs(R.opts.defaults()) do
        local page = {name = p[1], icon = I(p[2]), color = p[3], items = {}}
        for k, v in pairs(p[5] or {}) do page[k] = v end
        for _, k in ipairs(p[4]) do page.items[#page.items + 1] = type(k) == "table" and k or {a = k} end
        cfg.pages[#cfg.pages + 1] = page
    end
    return cfg
end

function R.Config()
    StreamingTouchDB = StreamingTouchDB or {}
    local db = StreamingTouchDB
    if type(db[R.opts.db]) ~= "table" or type(db[R.opts.db].pages) ~= "table" or #db[R.opts.db].pages == 0 then
        local garde = type(db[R.opts.db]) == "table" and db[R.opts.db] or nil
        db[R.opts.db] = R.Fresh()
        -- Profil du compte : la disposition (taille, place, forme) est gardée, les sorts repartent de ceux de la classe.
        if garde then
            for k, v in pairs(garde) do
                if k ~= "pages" and k ~= "v" and not tostring(k):match("V%d+$") then db[R.opts.db][k] = v end
            end
        end
        if R.opts.migrate and type(db.radialPos) == "table" and db.radialPos.x then db[R.opts.db].pos = {x = db.radialPos.x, y = db.radialPos.y} end
    end
    R.cfg = db[R.opts.db]
    -- 2.3 : les pages par défaut d'avant (Ours, Félin, Furtivité…) apprennent leur forme, une seule fois.
    if R.opts.fixed and not R.cfg.formesV1 then
        R.cfg.formesV1 = true
        for _, np in ipairs(R.Fresh().pages) do
            for _, pg in ipairs(R.cfg.pages) do
                if np.forme and pg.forme == nil and pg.name == np.name then pg.forme = np.forme end
            end
        end
    end
    -- Arc de sorts resté vide (classe sans sorts par défaut avant la 2.2) : on y met les sorts conseillés de la classe.
    local p1 = R.cfg.pages[1]
    if R.opts.fixed and #R.cfg.pages == 1 and p1.name == "Sorts" and #(p1.items or {}) == 0 then
        local neuf = R.Fresh()
        if #neuf.pages > 1 or #neuf.pages[1].items > 0 then
            R.cfg.pages = neuf.pages
            R.cfg.rolesV1, R.cfg.setupV2 = nil, nil
        end
    end
    if R.opts.upgrade and (R.cfg.v or 1) < (R.opts.version or 1) then
        R.opts.upgrade(R.cfg, R.Fresh)
        R.cfg.v = R.opts.version
    end
    return R.cfg
end

-- Nom, icône et commande d'un bouton.
-- Le premier bouton du micro-menu qui existe dans ce jeu (Classic ou moderne).
function R.ClickTarget(names)
    for _, name in ipairs(names or {}) do
        local f = _G and _G[name]
        if type(f) == "table" and f.Click and not (f.IsForbidden and f:IsForbidden()) then return f end
    end
end
function R.Resolve(item)
    local def = R.ACT[item.a]
    local label, icon, text, macro, run, spell, click = "?", nil, nil, nil, nil, nil, nil
    if item.a == "GHOST" then
        return "", "Interface\\Buttons\\UI-EmptySlot-Disabled"
    elseif item.a == "MACRO" then
        macro = item.macro
        label = item.macro or "Macro"
        local _, macroIcon = GetMacroInfo(item.macro or "")
        icon = macroIcon
    elseif item.a == "TEXT" then
        text = item.text
        label = "Macro"
    elseif item.a == "ITEM" then
        text = item.item and ("/use item:" .. item.item) or nil
        label = ItemName(item.item) or item.label or "Objet"
        icon = ItemIcon(item.item)
    elseif item.a == "SPELL" then
        spell = SpellName(item.spell) or item.name
        label = spell or "?"
        icon = SpellIcon(item.spell)
    elseif item.a == "FLYOUT" then
        label = item.label or "Groupe"
        local first = FlyoutSpells(item.flyout)[1]
        icon = first and first.icon
    elseif item.a == "PETBAR" then
        label, icon = "Familier", "Ability_Hunter_BeastCall"
    elseif item.a == "GROUP" then
        local page = R.GroupPage(item)
        label, icon = page and page.name or "Sous-menu", page and I(page.icon)
    elseif item.a == "PETACTION" then
        label, icon = "Familier " .. tostring(item.slot or "?"), "Ability_Hunter_BeastCall"
    elseif def then
        label, icon, run, text = def.l, I(def.i[1]), def.run, def.text
        click = R.ClickTarget(def.click)
        if def.spell then
            local name = SpellName(def.spell)
            text = name and ("/cast " .. name) or nil
        end
    end
    -- Familier : la case de sa barre du jeu (même action, même icône), quand il est là.
    if item.a == "TEXT" or item.a == "SPELL" or item.a == "PETACTION" then
        local pet = R.PetSlotFor and R.PetSlotFor(item)
        if pet then
            return item.label or pet.name or label, I(pet.icon) or I(item.icon or icon) or QUESTION, nil, nil, nil, spell, nil, pet.slot
        end
    end
    return item.label or label, I(item.icon or icon) or QUESTION, text, macro, run, spell, click
end

function R.Describe(item)
    local def = R.ACT[item.a]
    if item.a == "MACRO" then return "Ta macro : " .. (item.macro or "?") end
    if item.a == "TEXT" then return ((item.text or ""):gsub("\n", "  ")) end
    if item.a == "ITEM" then return "Objet du sac : " .. (ItemName(item.item) or item.label or "?") end
    if item.a == "SPELL" then return "Sort : " .. (SpellName(item.spell) or item.name or "?") end
    if item.a == "FLYOUT" then return "Groupe du grimoire : " .. (item.label or "?") .. " (s'ouvre quand on le touche)" end
    if item.a == "PETBAR" then return "La barre du familier du jeu en un bouton (s'ouvre quand on le touche)" end
    if item.a == "GROUP" then
        local page = R.GroupPage(item)
        return "Sous-menu : les boutons de la page « " .. (page and page.name or "?") .. " » (s'ouvre quand on le touche)"
    end
    if item.a == "PETACTION" then return "Case " .. tostring(item.slot or "?") .. " de la barre du familier du jeu" end
    if not def then return "" end
    if def.spell then return "/cast " .. (SpellName(def.spell) or "?") end
    return def.text or ("Fenêtre du jeu (" .. def.cat .. ")")
end

-- Au maintien (l'appli envoie un clic droit après un appui long) : un second sort ou une macro.
function R.HoldName(hold)
    if hold.a == "SPELL" then return SpellName(hold.spell) or hold.name or "Sort" end
    if hold.a == "MACRO" then return hold.macro or "Macro" end
    if hold.a == "ITEM" then return ItemName(hold.item) or hold.label or "Objet" end
    return hold.label or "Macro"
end
function R.HoldIcon(hold)
    if hold.a == "SPELL" then return SpellIcon(hold.spell) or QUESTION end
    if hold.a == "ITEM" then return ItemIcon(hold.item) or QUESTION end
    if hold.a == "MACRO" then
        local _, icon = GetMacroInfo(hold.macro or "")
        if icon then return icon end
    end
    return I(hold.icon) or I("INV_Misc_Note_01")
end
-- 3.12 : boutons ovales (un poil plus étroits). Quand il y a un second sort, un trait doré oblique coupe
-- le haut de l'ovale : en dessous le sort principal (65 %), au-dessus le second sort qui remplit toute sa part
-- (35 %). Chaque partie montre ses propres secondes de recharge, au milieu de sa part.
local OVAL_W = .74
local function MainCountdown(b, x, y)
    local cd = b.cooldown
    local ok, fs = pcall(function() return cd.GetCountdownFontString and cd:GetCountdownFontString() end)
    if ok and fs then
        fs:ClearAllPoints()
        fs:SetPoint("CENTER", b, "CENTER", x, y)
    end
end
function R.Split(b, hold, size, holdSpell)
    local th = addon.Theme()
    local edge = b.rim:IsShown() and math.max(2, math.floor(size / (th.rimThin or 16))) or 0
    local W, H = math.floor(size * OVAL_W + .5), size
    local iw, ih = W - 2 * edge, H - 2 * edge
    b.rim:SetSize(W, H)
    b.glow:SetSize(W + 12, H + 12)
    if b.shadow then b.shadow:SetSize(W + 4, H + 4) end
    b.icon:ClearAllPoints()
    b.icon:SetPoint("CENTER")
    b.icon:SetSize(iw, ih)
    local fx = .43 * iw / ih
    b.icon:SetTexCoord(.5 - fx, .5 + fx, .07, .93)
    for _, tex in ipairs({b.lit, b.shine, b.gloss}) do if tex then tex:SetSize(iw, ih) end end
    b.cooldown:ClearAllPoints()
    b.cooldown:SetAllPoints(b.icon)
    if b.rangeRing and b.rangeRing:IsShown() then b.rangeRing:SetSize(W + 7, H + 7) end
    b.ovalW, b.ovalH = W, H
    if not hold then
        if b.capPlate then
            b.capPlate:Hide()
            b.capLine:Hide()
            b.capIcon:Hide()
            b.splitCD:Hide()
        end
        MainCountdown(b, 0, 0)
        b.splitOn, b.splitSpell, b.splitItem = nil, nil, nil
        return
    end
    if not b.capPlate then
        b.ovalMask = b:CreateMaskTexture()
        b.ovalMask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        b.halfMask = b:CreateMaskTexture()
        b.halfMask:SetTexture(WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        b.capPlate = b:CreateTexture(nil, "ARTWORK", nil, 2)
        b.capPlate:SetTexture(WHITE)
        b.capPlate:SetVertexColor(.05, .055, .09, 1)
        b.capPlate:AddMaskTexture(b.ovalMask)
        b.capIcon = b:CreateTexture(nil, "ARTWORK", nil, 3)
        b.capIcon:AddMaskTexture(b.ovalMask)
        b.capLine = b:CreateTexture(nil, "ARTWORK", nil, 5)
        b.capLine:SetTexture(WHITE)
        b.capLine:SetVertexColor(1, .86, .5, 1)
        b.capLine:AddMaskTexture(b.ovalMask)
        -- Le second sort ne déborde pas sous le trait : un masque tourné (sinon, l'icône elle-même tourne).
        b.halfOK = b.halfMask.SetRotation and pcall(b.halfMask.SetRotation, b.halfMask, 0)
        if b.halfOK then b.capIcon:AddMaskTexture(b.halfMask) end
        b.splitCD = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
        if b.splitCD.SetDrawSwipe then b.splitCD:SetDrawSwipe(false) end
        if b.splitCD.SetDrawEdge then b.splitCD:SetDrawEdge(false) end
        if b.splitCD.SetDrawBling then b.splitCD:SetDrawBling(false) end
        if b.splitCD.SetHideCountdownNumbers then b.splitCD:SetHideCountdownNumbers(false) end
        if not R.holdFont and CreateFont then
            R.holdFont = CreateFont("StreamingTouchHoldFont")
            R.holdFont:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "THICKOUTLINE")
            R.holdFont:SetTextColor(1, .95, .8)
        end
        if R.holdFont and b.splitCD.SetCountdownFont then pcall(b.splitCD.SetCountdownFont, b.splitCD, "StreamingTouchHoldFont") end
        b.splitAnchor = CreateFrame("Frame", nil, b)
    end
    if b.capRim then b.capRim:Hide() end
    b.ovalMask:ClearAllPoints()
    b.ovalMask:SetAllPoints(b.icon)
    -- Le trait : oblique (35°), il monte vers la droite ; la part du haut fait environ 35 %.
    local theta = math.rad(35)
    local nx, ny = -math.sin(theta), math.cos(theta)
    local tx, ty = math.cos(theta), math.sin(theta)
    local ra, rb = iw / 2, ih / 2
    local reach = math.sqrt((ra * nx) ^ 2 + (rb * ny) ^ 2)
    local d = .24 * reach
    local qx, qy = nx * d, ny * d
    local big = size * 2
    b.capPlate:ClearAllPoints()
    b.capPlate:SetPoint("CENTER", b, "CENTER", qx + nx * big / 2, qy + ny * big / 2)
    b.capPlate:SetSize(big, big)
    if b.capPlate.SetRotation then b.capPlate:SetRotation(theta) end
    b.capPlate:Show()
    b.capLine:ClearAllPoints()
    b.capLine:SetPoint("CENTER", b, "CENTER", qx, qy)
    b.capLine:SetSize(big, math.max(1.5, size / 26))
    if b.capLine.SetRotation then b.capLine:SetRotation(theta) end
    b.capLine:Show()
    -- Longueur du trait dans l'ovale (pour bien remplir la part du haut).
    local A = (tx / ra) ^ 2 + (ty / rb) ^ 2
    local B = 2 * (qx * tx / ra ^ 2 + qy * ty / rb ^ 2)
    local C = (qx / ra) ^ 2 + (qy / rb) ^ 2 - 1
    local disc = math.max(0, B * B - 4 * A * C)
    local chord = math.sqrt(disc) / A
    local depth = reach - d
    local cx, cy = qx + nx * depth * .45, qy + ny * depth * .45
    b.capIcon:ClearAllPoints()
    b.capIcon:SetTexture(R.HoldIcon(hold))
    if b.halfOK then
        -- L'icône du second sort, droite, remplit toute la part du haut ; le masque tourné la coupe au trait.
        b.halfMask:ClearAllPoints()
        b.halfMask:SetPoint("CENTER", b, "CENTER", qx + nx * big / 2, qy + ny * big / 2)
        b.halfMask:SetSize(big, big)
        b.halfMask:SetRotation(theta)
        local side = math.min(ih, math.max(depth * 1.6, chord * .85))
        b.capIcon:SetPoint("CENTER", b, "CENTER", cx, cy)
        b.capIcon:SetSize(side, side)
        b.capIcon:SetTexCoord(.08, .92, .08, .92)
        b.capIcon:SetRotation(0)
    else
        -- Sans masque tournant : un bandeau tourné posé sur le trait.
        b.capIcon:SetPoint("CENTER", b, "CENTER", qx + nx * depth / 2, qy + ny * depth / 2)
        b.capIcon:SetSize(chord, depth)
        local r = depth / chord * .42
        b.capIcon:SetTexCoord(.08, .92, .5 - r, .5 + r)
        if b.capIcon.SetRotation then b.capIcon:SetRotation(theta) end
    end
    b.capIcon:Show()
    -- Les secondes : celles du second sort au milieu de sa part, celles du principal au milieu de la sienne.
    local hs = math.max(16, depth * .9)
    b.splitAnchor:ClearAllPoints()
    b.splitAnchor:SetPoint("CENTER", b, "CENTER", cx, cy)
    b.splitAnchor:SetSize(hs, hs)
    b.splitCD:ClearAllPoints()
    b.splitCD:SetAllPoints(b.splitAnchor)
    b.splitCD:SetFrameLevel(b.cooldown:GetFrameLevel() + 2)
    b.splitCD:Show()
    local m = (d - reach) / 2
    MainCountdown(b, nx * m, ny * m)
    b.splitOn = true
    b.splitSpell = holdSpell
    b.splitItem = hold.a == "ITEM" and hold.item or nil
end
function R.SplitCooldown(b)
    if not b.splitOn then return end
    if b.splitSpell then
        R.ShowCooldown(b.splitCD, b.splitSpell)
    elseif b.splitItem then
        local cooldown = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        local ok, s, d = false, nil, nil
        if cooldown then ok, s, d = pcall(cooldown, b.splitItem) end
        if ok and Secret(s) then pcall(b.splitCD.SetCooldown, b.splitCD, s, d)
        elseif ok and s and d and d > 1.5 then b.splitCD:SetCooldown(s, d)
        else b.splitCD:SetCooldown(0, 0) end
    end
end

-- 3.9 : satellites, les seconds sorts en petits boutons à part, posés à l'extérieur de leur bouton.
function R.NewSat()
    R.sats = R.sats or {}
    local n = #R.sats + 1
    local s = CreateFrame("Button", "StreamingTouchRingSat" .. R.opts.suffix .. n, R.ring, "SecureActionButtonTemplate")
    s:RegisterForClicks("AnyUp", "AnyDown")
    R.Visual(s)
    R.AddCooldown(s)
    SecureHandlerWrapScript(s, "OnClick", R.main, R.PRE, R.POST)
    s:HookScript("OnEnter", function(self) R.Tooltip(self) end)
    s:HookScript("OnLeave", function(self) R.HideTooltip(self) end)
    -- 3.0.1 : un sort lâché sur la médaille devient le second sort de son bouton.
    s:SetScript("OnReceiveDrag", function(self) R.DropHold(self.owner) end)
    s:HookScript("OnMouseUp", function(self) if GetCursorInfo and GetCursorInfo() then R.DropHold(self.owner) end end)
    R.sats[n] = s
    return s
end
function R.Satellite(b, hold, size, x, y, frame, color, shape, holdSpell, holdMacro, holdText)
    b.sat = nil
    if not hold or not (holdSpell or holdMacro or holdText) then return end
    R.satUsed = (R.satUsed or 0) + 1
    local s = (R.sats and R.sats[R.satUsed]) or R.NewSat()
    local d = math.max(1, math.sqrt(x * x + y * y))
    local ss = math.floor(size * .56 + .5)
    local k = (d + size / 2 + ss / 2 + 3) / d
    s:SetParent(frame)
    s:SetFrameLevel(frame:GetFrameLevel() + 2)
    s:ClearAllPoints()
    s:SetPoint("CENTER", R.ring, "CENTER", x * k, y * k)
    s:SetAttribute("type", holdSpell and "spell" or "macro")
    s:SetAttribute("spell", holdSpell)
    s:SetAttribute("macro", holdMacro)
    s:SetAttribute("macrotext", holdText)
    s:SetAttribute("type2", nil)
    if holdSpell then addon.AutoCast(s, holdSpell, (hold.a == "SPELL" and type(hold.spell) == "number") and hold.spell or nil) end
    s.item, s.hold = hold, nil
    s.spell = holdSpell
    s.spellID = (hold.a == "SPELL" and type(hold.spell) == "number") and hold.spell or nil
    s.itemID = hold.a == "ITEM" and hold.item or nil
    s.petSlot, s.run = nil, nil
    s.name = holdSpell or hold.label or hold.macro
    s.owner = b
    R.Paint(s, ss, R.HoldIcon(hold), color, shape, "")
    s:Show()
    b.sat = s
end

-- 3.5 : la médaille du second sort (ce que lance le maintien), en haut à droite du bouton.
-- Assez grande pour se lire, sur son propre calque (au-dessus de la recharge du sort principal),
-- avec sa recharge à elle : voile qui tourne et secondes au milieu.
function R.HoldBadge(b, hold, size)
    if not hold then
        if b.holdFrame then b.holdFrame:Hide() end
        b.holdSpell, b.holdItem = nil, nil
        return
    end
    if not b.holdFrame then
        local f = CreateFrame("Frame", nil, b)
        f:SetFrameLevel(b:GetFrameLevel() + 6)
        f:EnableMouse(false)
        local function disc(layer, sub)
            local t = f:CreateTexture(nil, layer, nil, sub)
            t:SetTexture(WHITE)
            local m = f:CreateMaskTexture()
            m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(t)
            t:AddMaskTexture(m)
            t:SetPoint("CENTER")
            return t
        end
        f.out = disc("BACKGROUND", 0)
        f.out:SetVertexColor(0, 0, 0, .85)
        f.rim = disc("BORDER", 0)
        f.rim:SetVertexColor(1, .86, .5, 1)
        f.icon = disc("ARTWORK", 0)
        f.icon:SetTexCoord(.1, .9, .1, .9)
        f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
        f.cd:SetAllPoints(f.icon)
        R.WatchCD(f.cd, f.icon, nil)
        if f.cd.SetUseCircularEdge then f.cd:SetUseCircularEdge(true) end
        if f.cd.SetSwipeTexture then f.cd:SetSwipeTexture(CIRCLE) end
        if f.cd.SetDrawEdge then f.cd:SetDrawEdge(false) end
        if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(false) end
        if not R.holdFont and CreateFont then
            R.holdFont = CreateFont("StreamingTouchHoldFont")
            R.holdFont:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 14, "THICKOUTLINE")
            R.holdFont:SetTextColor(1, .95, .8)
        end
        if R.holdFont and f.cd.SetCountdownFont then pcall(f.cd.SetCountdownFont, f.cd, "StreamingTouchHoldFont") end
        b.holdFrame = f
        -- Anciennes textures (2.x) : rangées pour de bon.
        if b.holdBadge then b.holdBadge:Hide() b.holdRim:Hide() end
        if b.holdOut then b.holdOut:Hide() end
    end
    local f = b.holdFrame
    local side = math.max(24, (size or 50) * .6)
    f:SetSize(side + 7, side + 7)
    f:ClearAllPoints()
    f:SetPoint("CENTER", b, "TOPRIGHT", -side * .1, -side * .1)
    f.out:SetSize(side + 7, side + 7)
    f.rim:SetSize(side + 3, side + 3)
    f.icon:SetSize(side, side)
    f.icon:SetTexture(R.HoldIcon(hold))
    f:Show()
    -- Pour sa recharge : le nom du sort ou l'objet.
    b.holdSpell = hold.a == "SPELL" and (SpellName(hold.spell) or hold.name) or nil
    b.holdItem = hold.a == "ITEM" and hold.item or nil
    -- L'infobulle du maintien se cale sur la médaille.
    b.holdBadge = f.icon
end
-- La médaille de chaque bouton : on essaie plusieurs places sur le bord (en haut à droite d'abord) et on
-- garde celle qui permet la plus grande médaille sans toucher aucun autre bouton.
local FIT_ANGLES = {45, 90, 135, 0, 180, -45, -135, -90}
function R.FitBadges()
    if not R.pool then return end
    local list = {}
    for i = 1, R.used or 0 do
        local o = R.pool[i]
        if o and o:IsShown() then
            local x, y = o:GetCenter()
            if x then list[#list + 1] = {b = o, x = x, y = y, r = (o:GetWidth() or 40) / 2} end
        end
    end
    for _, e in ipairs(list) do
        local f = e.b.holdFrame
        if f and f:IsShown() and (e.b.hold or e.b.ghostMedal) then
            local size = e.r * 2
            local want = size * .68
            -- 3.14 : tout en haut du bouton, collée au bord (elle dépasse un peu au-dessus).
            local room = want
            local cx, cy = e.x, e.y + e.r * .8
            for _, o in ipairs(list) do
                if o ~= e then
                    local dist = math.sqrt((cx - o.x) ^ 2 + (cy - o.y) ^ 2)
                    room = math.min(room, 2 * (dist - o.r - 3) - 7)
                end
            end
            local side = math.max(22, math.min(want, room))
            local bestX, bestY = 0, e.r - side * .22
            f:SetSize(side + 7, side + 7)
            f.out:SetSize(side + 7, side + 7)
            f.rim:SetSize(side + 3, side + 3)
            f.icon:SetSize(side, side)
            f:ClearAllPoints()
            f:SetPoint("CENTER", e.b, "CENTER", bestX, bestY)
        end
    end
end
function R.HoldCooldown(b)
    local f = b.holdFrame
    if not f or not f:IsShown() then return end
    if b.holdSpell then
        R.ShowCooldown(f.cd, b.holdSpell)
    elseif b.holdItem then
        local cooldown = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        local ok, s, d = false, nil, nil
        if cooldown then ok, s, d = pcall(cooldown, b.holdItem) end
        if ok and Secret(s) then pcall(f.cd.SetCooldown, f.cd, s, d)
        elseif ok and s and d and d > 1.5 then f.cd:SetCooldown(s, d)
        else f.cd:SetCooldown(0, 0) end
    else
        f.cd:SetCooldown(0, 0)
    end
end

-- Habillage commun : halo, bord coloré, icône pleine, nom dessous. Rond ou carré.
function R.Visual(b)
    b.glow = b:CreateTexture(nil, "BACKGROUND", nil, -1)
    b.glow:SetTexture(WHITE)
    b.glow:SetPoint("CENTER")
    b.glow:Hide()
    b.rim = b:CreateTexture(nil, "BACKGROUND", nil, 1)
    b.rim:SetTexture(WHITE)
    b.rim:SetPoint("CENTER")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetPoint("CENTER")
    b.icon:SetTexCoord(.07, .93, .07, .93)
    -- Allumé (aspect en cours, ordre du familier, sort automatique, tir automatique) : la surbrillance
    -- des boutons « cochés » des barres du jeu, posée sur l'icône (plus d'anneau jaune autour).
    b.lit = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.lit:SetTexture("Interface\\Buttons\\CheckButtonHilight")
    if b.lit.SetBlendMode then b.lit:SetBlendMode("ADD") end
    b.lit:SetVertexColor(1, 1, 1, 1)
    b.lit:SetPoint("CENTER")
    b.lit:Hide()
    b.shine = b:CreateTexture(nil, "OVERLAY", nil, 1)
    b.shine:SetTexture(WHITE)
    if b.shine.SetBlendMode then b.shine:SetBlendMode("ADD") end
    b.shine:SetVertexColor(1, .9, .5, .25)
    b.shine:SetPoint("CENTER")
    b.shine:Hide()
    -- 3.0 : ombre douce sous le bouton et reflet de verre en haut de l'icône (thème Velours).
    b.shadow = b:CreateTexture(nil, "BACKGROUND", nil, -2)
    b.shadow:SetTexture(WHITE)
    b.shadow:SetVertexColor(0, 0, 0, 0)
    b.shadow:SetPoint("CENTER", 0, -2)
    b.gloss = b:CreateTexture(nil, "OVERLAY", nil, 0)
    b.gloss:SetTexture(WHITE)
    b.gloss:SetPoint("CENTER")
    b.gloss:SetAlpha(0)
    b.masks = {}
    for i, tex in ipairs({b.glow, b.rim, b.icon, b.lit, b.shine, b.shadow, b.gloss}) do
        local mask = b:CreateMaskTexture()
        mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(tex)
        b.masks[i] = mask
    end
    b.label = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.label:SetPoint("TOP", b, "BOTTOM", 0, -1)
    b.label:SetShadowOffset(1, -1)
    b.label:SetWordWrap(false)
    b.round = false
    b:HookScript("OnMouseDown", function(self) self.icon:SetVertexColor(.55, .55, .55) end)
    b:HookScript("OnMouseUp", function(self) R.Tint(self) end)
end

function R.Paint(b, size, icon, color, shape, label)
    local c = R.COLOR[color or ""] or R.COLOR["or"]
    local th = addon.Theme()
    local edge = c[3] and math.max(2, math.floor(size / (th.rimThin or 16))) or 0
    b:SetSize(size, size)
    if b.shadow then
        b.shadow:SetSize(size + 4, size + 4)
        b.shadow:SetVertexColor(0, 0, 0, th.shadow or 0)
        local a = th.gloss or 0
        b.gloss:SetSize(size - edge * 2, size - edge * 2)
        if a > 0 then
            b.gloss:SetAlpha(1)
            if b.gloss.SetGradient and CreateColor then
                pcall(b.gloss.SetGradient, b.gloss, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, a))
            elseif b.gloss.SetGradientAlpha then
                pcall(b.gloss.SetGradientAlpha, b.gloss, "VERTICAL", 1, 1, 1, 0, 1, 1, 1, a)
            else
                b.gloss:SetVertexColor(1, 1, 1, a * .4)
            end
        else
            b.gloss:SetAlpha(0)
        end
    end
    b.icon:SetTexture(I(icon) or QUESTION)
    b.rim:SetSize(size, size)
    b.icon:SetSize(size - edge * 2, size - edge * 2)
    b.glow:SetSize(size + 12, size + 12)
    if b.lit then
        b.lit:SetSize(size - edge * 2, size - edge * 2)
        b.shine:SetSize(size - edge * 2, size - edge * 2)
    end
    if c[3] then
        -- Velours : couleur du bord adoucie (mêlée de blanc), plus élégante qu'une couleur pure.
        local s = th.rimSoft or 0
        b.rim:SetVertexColor(c[3] + (1 - c[3]) * s * .45, c[4] + (1 - c[4]) * s * .45, c[5] + (1 - c[5]) * s * .45, 1)
        b.rim:Show()
    else
        b.rim:Hide()
    end
    b.glow:SetVertexColor(c[3] or 1, c[4] or .85, c[5] or .4, .5)
    local round = shape ~= "square"
    if round ~= b.round then
        for i, tex in ipairs({b.glow, b.rim, b.icon, b.lit or false, b.shine or false, b.shadow or false, b.gloss or false}) do
            if tex and round then tex:AddMaskTexture(b.masks[i]) elseif tex then tex:RemoveMaskTexture(b.masks[i]) end
        end
        b.round = round
    end
    if b.cooldown and b.cooldown.SetSwipeTexture then b.cooldown:SetSwipeTexture(round and CIRCLE or WHITE) end
    b.label:SetWidth(size + 28)
    b.label:SetText(label or "")
end

-- Code sécurisé : la touche Menu ouvre et ferme le rond, les onglets changent de page,
-- un bouton ferme le rond après son action (sur l'appui ou le relâchement, comme les barres du jeu).
R.KEY = [=[
    if self:GetAttribute("swallow") then self:SetAttribute("swallow", nil) return end
    local ring = self:GetFrameRef("ring")
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    if self:GetAttribute("fixed") then
        local count = ring:GetAttribute("pages") or 1
        -- Page suivante, en sautant les pages sans sort appris.
        local current = ring:GetAttribute("current") or 1
        for _ = 1, count do
            current = current % count + 1
            if (ring:GetAttribute("count" .. current) or 1) > 0 then break end
        end
        for i = 1, count do
            local page = ring:GetFrameRef("page" .. i)
            if page then
                if i == current then page:Show() else page:Hide() end
            end
        end
        ring:SetAttribute("current", current)
        ring:Show()
        return
    end
    if ring:IsShown() then ring:Hide() else ring:Show() end
]=]
R.TAB = [=[
    local ring = self:GetFrameRef("ring")
    local mine = self:GetAttribute("index")
    for i = 1, ring:GetAttribute("pages") or 0 do
        local page = ring:GetFrameRef("page" .. i)
        if page then
            if i == mine then page:Show() else page:Hide() end
        end
    end
    ring:SetAttribute("current", mine)
]=]
R.PRE = [=[
    if owner:GetAttribute("tenu") then return false end
    local keydown = owner:GetAttribute("keydown")
    if (down and keydown) or (not down and not keydown) then
        local pop = self:GetAttribute("flyout") and self:GetFrameRef("flypop")
        if pop then
            local open = pop:IsShown()
            local ring = owner:GetFrameRef("ring")
            for i = 1, ring:GetAttribute("pops") or 0 do
                local other = ring:GetFrameRef("pop" .. i)
                if other then other:Hide() end
            end
            if not open then pop:Show() end
            return false
        end
        return nil, "close"
    end
    return false
]=]
R.POST = [=[
    local ring = owner:GetFrameRef("ring")
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    if not owner:GetAttribute("fixed") then ring:Hide() end
]=]
-- Flèches à gauche et à droite du bouton de page (rond toujours affiché) : page précédente / suivante.
R.STEP = [=[
    if self:GetAttribute("swallow") then self:SetAttribute("swallow", nil) return end
    local ring = self:GetFrameRef("ring")
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    local count = ring:GetAttribute("pages") or 1
    local step = self:GetAttribute("step") or 1
    local current = ring:GetAttribute("current") or 1
    for _ = 1, count do
        current = (current - 1 + step) % count + 1
        if (ring:GetAttribute("count" .. current) or 1) > 0 then break end
    end
    for i = 1, count do
        local page = ring:GetFrameRef("page" .. i)
        if page then
            if i == current then page:Show() else page:Hide() end
        end
    end
    ring:SetAttribute("current", current)
    ring:Show()
]=]
-- CH : couche 2. Le bouton « 2 » de l'appli envoie F12 tant qu'il est maintenu : la page « Couche 2 »
-- s'affiche, et l'arc revient à sa page au lâcher. Code sécurisé : marche aussi en combat.
R.LAYER = [=[
    local ring = self:GetFrameRef("ring")
    local target
    if down then
        if self:GetAttribute("held") then return end
        local layer = ring:GetAttribute("layerpage")
        if not layer or (ring:GetAttribute("count" .. layer) or 0) == 0 then return end
        self:SetAttribute("held", true)
        self:SetAttribute("back", ring:GetAttribute("current") or 1)
        target = layer
    else
        if not self:GetAttribute("held") then return end
        self:SetAttribute("held", nil)
        target = self:GetAttribute("back") or 1
    end
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    for i = 1, ring:GetAttribute("pages") or 0 do
        local page = ring:GetFrameRef("page" .. i)
        if page then
            if i == target then page:Show() else page:Hide() end
        end
    end
    ring:SetAttribute("current", target)
]=]
-- CH : page automatique. Le combat commence : page « En combat » ; il finit : page « Hors combat ».
-- Pendant la couche 2, on change seulement la page où l'arc reviendra au lâcher.
R.COMBAT = [=[
    local ring = self:GetFrameRef("ring")
    local form = ring:GetAttribute("formpage") or 0
    if form > 0 and (ring:GetAttribute("count" .. form) or 0) > 0 then return end
    local fight = newstate == "1" or newstate == 1
    local target = ring:GetAttribute(fight and "combatpage" or "peacepage")
    if not target or (ring:GetAttribute("count" .. target) or 0) == 0 then return end
    local layer = self:GetFrameRef("layer")
    if layer and layer:GetAttribute("held") then
        layer:SetAttribute("back", target)
        return
    end
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    for i = 1, ring:GetAttribute("pages") or 0 do
        local page = ring:GetFrameRef("page" .. i)
        if page then
            if i == target then page:Show() else page:Hide() end
        end
    end
    ring:SetAttribute("current", target)
]=]

-- CH : page de la posture / forme. On prend une forme qui a sa page : elle s'affiche ; on la quitte :
-- page « En combat » (ou « Hors combat »). Code sécurisé : marche aussi en combat.
R.FORME = [=[
    local ring = self:GetFrameRef("ring")
    local n = tonumber(newstate) or 0
    if n > 0 and (ring:GetAttribute("count" .. n) or 0) == 0 then n = 0 end
    local was = ring:GetAttribute("formpage") or 0
    ring:SetAttribute("formpage", n)
    local target = n
    if n == 0 then
        if was == 0 then return end
        local fight = self:GetAttribute("state-combat")
        fight = fight == "1" or fight == 1
        target = (fight and ring:GetAttribute("combatpage")) or ring:GetAttribute("peacepage") or ring:GetAttribute("combatpage") or 1
        if (ring:GetAttribute("count" .. target) or 0) == 0 then return end
    end
    local layer = self:GetFrameRef("layer")
    if layer and layer:GetAttribute("held") then
        layer:SetAttribute("back", target)
        return
    end
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    for i = 1, ring:GetAttribute("pages") or 0 do
        local page = ring:GetFrameRef("page" .. i)
        if page then
            if i == target then page:Show() else page:Hide() end
        end
    end
    ring:SetAttribute("current", target)
]=]

local function Disc(parent, layer, r, g, b, a)
    local tex = parent:CreateTexture(nil, "BACKGROUND", nil, layer)
    tex:SetTexture(WHITE)
    tex:SetVertexColor(r, g, b, a)
    tex:SetPoint("CENTER")
    local mask = parent:CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
    return tex
end

function R.Build()
    if R.main or InCombatLockdown() then return end
    local main = CreateFrame("Button", "StreamingTouchRingKey" .. R.opts.suffix, UIParent, "SecureHandlerClickTemplate")
    main:SetFrameStrata("HIGH")
    main:SetMovable(true)
    main:SetClampedToScreen(true)
    main:RegisterForClicks("AnyUp")
    main:RegisterForDrag("LeftButton")
    R.Visual(main)
    R.main = main

    local ring = CreateFrame("Frame", "StreamingTouchRing" .. R.opts.suffix, main, "SecureHandlerBaseTemplate")
    ring:SetFrameStrata("DIALOG")
    ring:Hide()
    R.ring = ring
    main:SetFrameRef("ring", ring)
    main:SetAttribute("_onclick", R.KEY)
    -- Rond de sorts : une flèche de chaque côté du bouton de page.
    if R.opts.fixed then
        R.arrows = {}
        for i, step in ipairs({-1, 1}) do
            local b = CreateFrame("Button", "StreamingTouchRingArrow" .. R.opts.suffix .. i, main, "SecureHandlerClickTemplate")
            b:RegisterForClicks("AnyUp")
            b:SetFrameRef("ring", ring)
            b:SetAttribute("step", step)
            b:SetAttribute("_onclick", R.STEP)
            R.Visual(b)
            b.arrow = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
            b.arrow:SetPoint("CENTER", step * 12, 0)
            b.arrow:SetText(step < 0 and "<" or ">")
            if STANDARD_TEXT_FONT then pcall(b.arrow.SetFont, b.arrow, STANDARD_TEXT_FONT, 28, "THICKOUTLINE") end
            b:HookScript("OnClick", function() R.Mark(R.ring:GetAttribute("current")) end)
            b:SetScript("OnReceiveDrag", function() R.Drop(R.ring:GetAttribute("current") or 1) end)
            b:RegisterForDrag("LeftButton")
            b:SetMovable(true)
            b:SetClampedToScreen(true)
            b:SetScript("OnDragStart", function(self)
                if InCombatLockdown() then return end
                self:SetAttribute("swallow", true)
                -- Autour du joystick : seules les flèches bougent, l'arc reste calé sur le joystick.
                if R.layoutKind == "joystick" then
                    R.moving = true
                    for _, a in ipairs(R.arrows) do a:SetAttribute("swallow", true) end
                    R.arrows[1]:StartMoving()
                    return
                end
                local start = main:GetScript("OnDragStart")
                if start then start(main) end
            end)
            b:SetScript("OnDragStop", function(self)
                if R.layoutKind == "joystick" then
                    local first = R.arrows[1]
                    first:StopMovingOrSizing()
                    first:SetUserPlaced(false)
                    R.moving = nil
                    if not InCombatLockdown() then
                        local scale = main:GetEffectiveScale() / UIParent:GetEffectiveScale()
                        local ax, ay = first:GetCenter()
                        local mx, my = main:GetCenter()
                        if ax and mx then R.cfg.arrowPos = {x = (ax - mx) * scale, y = (ay - my) * scale} end
                        R.Layout()
                    end
                else
                    local stop = main:GetScript("OnDragStop")
                    if stop then stop(main) end
                end
                C_Timer.After(.2, function()
                    if InCombatLockdown() then return end
                    for _, a in ipairs(R.arrows) do a:SetAttribute("swallow", nil) end
                end)
            end)
            b:HookScript("OnMouseUp", function(self)
                R.hold = nil
                C_Timer.After(.2, function()
                    if not InCombatLockdown() and not R.moving then self:SetAttribute("swallow", nil) end
                end)
            end)
            b:Hide()
            R.arrows[i] = b
        end
        -- 3.31 : glisser sur l'arc dans l'appli = F9 (page précédente) ou F11 (page suivante).
        R.pageKeys = {}
        for i, info in ipairs({{-1, "F9"}, {1, "F11"}}) do
            local k = CreateFrame("Button", "StreamingTouchPage" .. R.opts.suffix .. i, UIParent, "SecureHandlerClickTemplate")
            k:RegisterForClicks("AnyDown")
            k:SetSize(1, 1)
            k:SetPoint("TOPLEFT")
            k:SetFrameRef("ring", ring)
            k:SetAttribute("step", info[1])
            k:SetAttribute("_onclick", R.STEP)
            k:HookScript("OnClick", function()
                C_Timer.After(0, function() if R.ring then pcall(R.Mark, R.ring:GetAttribute("current")) end end)
            end)
            if SetOverrideBindingClick then SetOverrideBindingClick(k, true, info[2], k:GetName(), "LeftButton") end
            R.pageKeys[i] = k
        end
        -- CH : couche 2 (bouton « 2 » de l'appli = F12 maintenue) et page automatique en combat.
        local layer = CreateFrame("Button", "StreamingTouchLayer" .. R.opts.suffix, UIParent, "SecureHandlerClickTemplate")
        layer:RegisterForClicks("AnyDown", "AnyUp")
        layer:SetSize(1, 1)
        layer:SetPoint("TOPLEFT")
        layer:SetFrameRef("ring", ring)
        layer:SetAttribute("_onclick", R.LAYER)
        layer:HookScript("OnClick", function() pcall(R.Mark, R.ring:GetAttribute("current")) end)
        layer:Show()
        R.layer = layer
        if SetOverrideBindingClick then SetOverrideBindingClick(layer, true, "F12", layer:GetName(), "LeftButton") end
        local auto = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
        auto:SetFrameRef("ring", ring)
        auto:SetFrameRef("layer", layer)
        auto:SetAttribute("_onstate-combat", R.COMBAT)
        auto:SetAttribute("_onstate-forme", R.FORME)
        auto:HookScript("OnAttributeChanged", function(_, name)
            if (name == "state-combat" or name == "state-forme") and R.ring then pcall(R.Mark, R.ring:GetAttribute("current")) end
        end)
        R.auto = auto
        if RegisterStateDriver then RegisterStateDriver(auto, "combat", "[combat] 1; 0") end
        -- Formes apprises ou changées : on refait la liste « posture -> page » (hors combat).
        local formes = CreateFrame("Frame")
        for _, ev in ipairs({"UPDATE_SHAPESHIFT_FORMS", "SPELLS_CHANGED", "PLAYER_REGEN_ENABLED"}) do
            pcall(formes.RegisterEvent, formes, ev)
        end
        formes:SetScript("OnEvent", function() pcall(R.UpdateForms) end)
    end
    -- 3.0 : disques aux couleurs du thème, et (menu rond) un voile sombre sur tout l'écran derrière lui.
    local TC = addon.TC
    if not R.opts.fixed then
        ring.veil = ring:CreateTexture(nil, "BACKGROUND", nil, -8)
        ring.veil:SetTexture(WHITE)
        ring.veil:SetVertexColor(0, 0, 0, addon.Theme().veil or 0)
        ring.veil:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50, 50)
        ring.veil:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", 50, -50)
        -- Ombre douce sous le rond.
        ring.shadow = Disc(ring, -7, 0, 0, 0, .35)
    end
    ring.edge = Disc(ring, -6, TC("ringEdge"))
    ring.plate = Disc(ring, -5, TC("ringPlate"))
    ring.edge2 = Disc(ring, -4, TC("ringEdge2"))
    ring.inner = Disc(ring, -3, TC("ringInner"))
    -- 3.29 : menu rond « astrolabe ». Un cadran de luxe : anneau de métal, plateau de verre profond,
    -- graduations gravées qui tournent lentement, un éclat de lumière qui fait le tour de l'anneau,
    -- un moyeu gravé qui tourne en sens inverse, un halo doré ; il s'ouvre en se dépliant.
    if not R.opts.fixed and addon.HD then
        local M = addon.MEDIA
        local er, eg, eb = TC("ringEdge")
        local pr, pg, pb = TC("ringPlate")
        local ir, ig, ib = TC("ringInner")
        for _, disc in ipairs({ring.edge, ring.plate, ring.edge2, ring.inner}) do disc:SetAlpha(0) end
        local deco = CreateFrame("Frame", nil, ring)
        deco:SetAllPoints(ring)
        deco:SetFrameLevel(ring:GetFrameLevel())
        deco:EnableMouse(false)
        local function Layer(file, sub, r, g, b, a, add)
            local tex = deco:CreateTexture(nil, "BACKGROUND", nil, sub)
            tex:SetTexture(M .. file)
            tex:SetPoint("CENTER")
            tex:SetVertexColor(r, g, b, a)
            if add then tex:SetBlendMode("ADD") end
            if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid, tex, false) end
            if tex.SetTexelSnappingBias then pcall(tex.SetTexelSnappingBias, tex, 0) end
            return tex
        end
        local function Spin(tex, seconds)
            local group = tex:CreateAnimationGroup()
            local rot = group:CreateAnimation("Rotation")
            rot:SetDegrees(seconds > 0 and -360 or 360)
            rot:SetDuration(math.abs(seconds))
            group:SetLooping("REPEAT")
            return group
        end
        deco.glow = Layer("halo", -8, er, eg, eb, .26, true)
        deco.rim = Layer("anneau", -7, er, eg, eb, 1)
        deco.plate = Layer("verre", -6, pr, pg, pb, .96)
        deco.astro = Layer("astrolabe", -5, er, eg, eb, .55)
        deco.shine = Layer("eclat", -4, 1, .95, .8, .85, true)
        deco.hubRim = Layer("anneau", -3, er, eg, eb, .9)
        deco.hub = Layer("verre", -2, ir, ig, ib, .97)
        deco.hubTicks = Layer("moyeu", -1, er, eg, eb, .45)
        -- 3.32 : un tour toutes les N secondes, calculé à partir de l'heure (vitesse constante).
        deco.turns = {{deco.astro, 2400}, {deco.shine, 75}, {deco.hubTicks, -2000}}
        local wait = 0
        deco:SetScript("OnUpdate", function(_, e)
            wait = wait + e
            if wait < .05 then return end
            wait = 0
            local now = GetTime()
            for _, turn in ipairs(deco.turns) do
                local tex, period = turn[1], turn[2]
                if tex.SetRotation then tex:SetRotation(-(now % math.abs(period)) / period * 2 * math.pi) end
            end
        end)
        -- Ouverture : le cadran se déplie (léger zoom) et apparaît en fondu.
        local intro = deco:CreateAnimationGroup()
        local grow = intro:CreateAnimation("Scale")
        if grow.SetScaleFrom then grow:SetScaleFrom(.86, .86) grow:SetScaleTo(1, 1)
        elseif grow.SetFromScale then grow:SetFromScale(.86, .86) grow:SetToScale(1, 1) end
        grow:SetDuration(.22)
        if grow.SetSmoothing then grow:SetSmoothing("OUT") end
        local fade = intro:CreateAnimation("Alpha")
        if fade.SetFromAlpha then fade:SetFromAlpha(0) fade:SetToAlpha(1) end
        fade:SetDuration(.18)
        deco.intro = intro
        ring.deco = deco
        ring:HookScript("OnShow", function()
            deco.intro:Stop()
            deco.intro:Play()
        end)

    end
    ring.title = ring:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ring.title:SetPoint("CENTER", 0, 18)
    ring.title:SetWidth(90)
    ring.title:SetWordWrap(false)

    local close = CreateFrame("Button", "StreamingTouchRingClose" .. R.opts.suffix, ring, "SecureHandlerClickTemplate")
    close:SetSize(30, 30)
    close:SetPoint("CENTER", 0, -4)
    close:RegisterForClicks("AnyUp")
    close:SetFrameRef("ring", ring)
    close:SetAttribute("_onclick", [=[ self:GetFrameRef("ring"):Hide() ]=])
    if R.opts.noClose then
        -- Menu rond : pas de croix dessinée, mais tout le milieu ferme le rond d'un appui.
        close:SetSize(76, 76)
    else
        close:SetNormalTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Up")
        close:SetPushedTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Down")
        close:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
    end

    local edit = CreateFrame("Button", nil, ring)
    edit:SetSize(76, 20)
    edit:SetPoint("CENTER", 0, -30)
    edit.text = edit:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    edit.text:SetAllPoints()
    edit.text:SetText("Modifier")
    edit:SetScript("OnClick", function() R.OpenEditor() end)
    ring.close, ring.edit = close, edit
    -- Rond ouvert : Échap (touche Échap de l'appli comprise) le ferme, même en combat.
    local esc = CreateFrame("Frame", nil, ring, "SecureHandlerShowHideTemplate")
    esc:SetFrameRef("main", main)
    esc:SetAttribute("closer", "StreamingTouchRingClose" .. R.opts.suffix)
    esc:SetAttribute("_onshow", [=[
        self:ClearBindings()
        local main = self:GetFrameRef("main")
        if main and main:GetAttribute("fixed") then return end
        self:SetBindingClick(true, "ESCAPE", self:GetAttribute("closer"))
    ]=])
    esc:SetAttribute("_onhide", [=[ self:ClearBindings() ]=])
    ring.esc = esc
    -- Toujours affiché : la touche change de page, on remet les onglets à jour.
    main:HookScript("OnClick", function()
        if R.cfg and R.cfg.open == "fixed" then R.Mark(R.ring:GetAttribute("current")) end
    end)

    main:SetScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        R.moving = true
        self:SetAttribute("swallow", true)
        ring:Hide()
        self:StartMoving()
    end)
    main:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        R.moving = nil
        if InCombatLockdown() then return end
        self:SetUserPlaced(false)
        local scale = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local x, y = self:GetCenter()
        if x then R.cfg.pos = {x = x * scale, y = y * scale} end
        R.PlaceKey()
        R.PlaceRing()
        if R.cfg.open == "fixed" then ring:Show() end
        C_Timer.After(.2, function()
            if not InCombatLockdown() then self:SetAttribute("swallow", nil) end
        end)
    end)
    -- Plus d'appui long : tout se modifie dans les réglages (bouton de la mini-carte).
    main:HookScript("OnMouseUp", function(self)
        R.hold = nil
        C_Timer.After(.2, function()
            if not InCombatLockdown() and not R.moving then self:SetAttribute("swallow", nil) end
        end)
    end)
end

-- Recharge des sorts, ronde comme le bouton, avec les secondes qui restent (lisibles sur un téléphone).
-- CH : l'infobulle du jeu sur un bouton : sort (nom, rang, description), objet, familier, ou son nom.
-- Le doigt sur le petit rond doré du maintien : l'infobulle du second sort (ou objet).
local function OverBadge(b)
    local t = b.holdBadge
    if not (b.hold and t and t:IsShown() and GetCursorPosition and t.GetRect) then return false end
    local l, bottom, w, h = t:GetRect()
    if not l then return false end
    local x, y = GetCursorPosition()
    local s = (t.GetEffectiveScale and t:GetEffectiveScale()) or b:GetEffectiveScale()
    x, y = x / s, y / s
    local m = 4
    return x >= l - m and x <= l + w + m and y >= bottom - m and y <= bottom + h + m
end
local function ShowSpell(tip, spell)
    local W = addon.book
    local id = (W and W.Best and W.Best(spell)) or (type(spell) == "number" and spell) or nil
    if not (id and tip.SetSpellByID) or not pcall(tip.SetSpellByID, tip, id) then return false end
    -- Le rang (« Rang 3 ») en haut à droite, comme dans le grimoire.
    local rank = W and W.Subtext and W.Subtext(id)
    if rank and rank ~= "" then
        local right = _G and _G[(tip.GetName and tip:GetName() or "GameTooltip") .. "TextRight1"]
        if right then
            right:SetText(rank)
            right:SetTextColor(.6, .6, .6)
            right:Show()
        else
            tip:AddLine(rank, .6, .6, .6)
        end
    end
    return true
end
function R.Tooltip(b)
    local tip = GameTooltip
    if not tip or not b or not b:IsVisible() then return end
    R.tipOwner = b
    local onBadge = OverBadge(b)
    R.tipOnBadge = onBadge
    if GameTooltip_SetDefaultAnchor then GameTooltip_SetDefaultAnchor(tip, b) else tip:SetOwner(b, "ANCHOR_LEFT") end
    local done = false
    if onBadge then
        local hold = b.hold
        if hold.a == "SPELL" then
            done = ShowSpell(tip, hold.spell)
        elseif hold.a == "ITEM" and tip.SetItemByID then
            done = pcall(tip.SetItemByID, tip, hold.item)
        end
        if not done then tip:SetText(R.HoldName(hold), 1, .82, .32) end
        tip:AddLine("Au maintien (appui long)", .3, .9, .95)
        tip:Show()
        return
    end
    local item = b.item
    local spell = (item and item.a == "SPELL" and item.spell) or b.spell
    if b.petSlot and tip.SetPetAction then
        done = pcall(tip.SetPetAction, tip, b.petSlot)
    elseif b.itemID and tip.SetItemByID then
        done = pcall(tip.SetItemByID, tip, b.itemID)
    elseif spell then
        done = ShowSpell(tip, spell)
    end
    if not done then tip:SetText(b.name or "?", 1, .82, .32) end
    if b.hold then tip:AddLine("Maintien : " .. R.HoldName(b.hold), .3, .9, .95) end
    tip:Show()
end
function R.HideTooltip(b)
    if R.tipOwner == b then R.tipOwner = nil end
    if GameTooltip and GameTooltip.GetOwner and GameTooltip:GetOwner() == b then GameTooltip:Hide() end
end
-- Le doigt glisse du bouton au petit rond (ou l'inverse) : l'infobulle change.
function R.WatchTooltip()
    local b = R.tipOwner
    if not b then return end
    if not b:IsVisible() then R.tipOwner = nil return end
    if OverBadge(b) ~= (R.tipOnBadge or false) then R.Tooltip(b) end
end
function R.AddCooldown(b)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints(b.icon)
    if b.cooldown.SetUseCircularEdge then b.cooldown:SetUseCircularEdge(true) end
    if b.cooldown.SetHideCountdownNumbers then b.cooldown:SetHideCountdownNumbers(false) end
    -- 3.3 : gros chiffres de recharge, lisibles sur un téléphone.
    if not R.cdFont and CreateFont then
        R.cdFont = CreateFont("StreamingTouchCooldownFont")
        R.cdFont:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 21, "THICKOUTLINE")
        R.cdFont:SetTextColor(1, .95, .8)
    end
    if R.cdFont and b.cooldown.SetCountdownFont then pcall(b.cooldown.SetCountdownFont, b.cooldown, "StreamingTouchCooldownFont") end
    -- Un éclat doré quand une longue recharge se termine : le sort est prêt.
    b.cooldown:HookScript("OnCooldownDone", function(cd)
        if cd.stLong then
            cd.stLong = nil
            pcall(R.Ready, b)
        end
    end)
end
function R.Ready(b)
    if not b:IsVisible() then return end
    if not b.bling then
        local t = b:CreateTexture(nil, "OVERLAY", nil, 7)
        t:SetTexture("Interface\\Cooldown\\star4")
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:SetVertexColor(1, .9, .6)
        t:SetPoint("CENTER")
        t:SetAlpha(0)
        local g = t:CreateAnimationGroup()
        local s = g:CreateAnimation("Scale")
        if s.SetScaleFrom then s:SetScaleFrom(.4, .4) s:SetScaleTo(1.4, 1.4) elseif s.SetScale then s:SetScale(2.5, 2.5) end
        s:SetDuration(.45)
        local a = g:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(1) a:SetToAlpha(0) elseif a.SetChange then a:SetChange(-1) end
        a:SetDuration(.45)
        g:SetScript("OnFinished", function() t:SetAlpha(0) end)
        t.anim = g
        b.bling = t
    end
    local w = (b:GetWidth() or 50) * 1.6
    b.bling:SetSize(w, w)
    b.bling:SetAlpha(1)
    b.bling.anim:Stop()
    b.bling.anim:Play()
end
local HOLDABLE = {SPELL = true, MACRO = true, TEXT = true, ITEM = true}
function R.Squeeze(cfg)
    local spill = {}
    local list = cfg.pages
    for _, page in ipairs(list) do
        local items = page.items or {}
        if #items > R.MAXITEMS then
            local keep, over = {}, {}
            for i, it in ipairs(items) do if i <= R.MAXITEMS then keep[#keep + 1] = it else over[#over + 1] = it end end
            -- Un groupe (pièges, pistage…) ne peut pas être un second sort : il prend la place d'un sort simple.
            for oi, o in ipairs(over) do
                if not HOLDABLE[o.a] then
                    for j = #keep, 1, -1 do
                        if HOLDABLE[keep[j].a] and not keep[j].hold then
                            keep[j], over[oi] = o, keep[j]
                            break
                        end
                    end
                end
            end
            for _, o in ipairs(over) do
                local placed = false
                if HOLDABLE[o.a] and not o.hold then
                    for _, k in ipairs(keep) do
                        if HOLDABLE[k.a] and not k.hold then
                            k.hold = {a = o.a, spell = o.spell, name = o.name, label = o.label, text = o.text,
                                macro = o.macro, item = o.item, icon = o.icon}
                            placed = true
                            break
                        end
                    end
                end
                if not placed then spill[#spill + 1] = o end
            end
            page.items = keep
        end
    end
    if #spill == 0 then return end
    local Q = addon.barre
    local qitems = Q and Q.Config and Q.Config().items
    local rest = {}
    for _, o in ipairs(spill) do
        if qitems and Q.MAX and #qitems < Q.MAX then qitems[#qitems + 1] = o else rest[#rest + 1] = o end
    end
    while #rest > 0 and #list < R.MAXPAGES do
        local page = {name = "Suite", icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01", color = "aucun", items = {}}
        while #rest > 0 and #page.items < R.MAXITEMS do page.items[#page.items + 1] = table.remove(rest, 1) end
        list[#list + 1] = page
    end
    if Q and Q.Layout and not InCombatLockdown() then C_Timer.After(0, function() pcall(Q.Layout) end) end
    Say("arc rangé : 8 boutons par page au plus, le reste en seconds sorts" .. (qitems and " ou dans Divers." or "."))
end

-- ---- 4. Toucher : le bouton répond (petit rebond de l'icône et éclair doré) ----
function R.Press(b)
    if not b.pressFx then
        local t = b:CreateTexture(nil, "OVERLAY", nil, 6)
        t:SetTexture(CIRCLE)
        t:SetBlendMode("ADD")
        t:SetVertexColor(1, .85, .45)
        t:SetPoint("CENTER")
        t:SetAlpha(0)
        local g = t:CreateAnimationGroup()
        local s = g:CreateAnimation("Scale")
        if s.SetScaleFrom then s:SetScaleFrom(.7, .7) s:SetScaleTo(1.35, 1.35) elseif s.SetScale then s:SetScale(1.9, 1.9) end
        s:SetDuration(.28)
        if s.SetSmoothing then s:SetSmoothing("OUT") end
        local a = g:CreateAnimation("Alpha")
        if a.SetFromAlpha then a:SetFromAlpha(.75) a:SetToAlpha(0) end
        a:SetDuration(.28)
        g:SetScript("OnFinished", function() t:SetAlpha(0) end)
        t.anim = g
        local ig = b.icon:CreateAnimationGroup()
        local is = ig:CreateAnimation("Scale")
        if is.SetScaleFrom then is:SetScaleFrom(.86, .86) is:SetScaleTo(1, 1) elseif is.SetScale then is:SetScale(1, 1) end
        is:SetDuration(.18)
        if is.SetSmoothing then is:SetSmoothing("OUT") end
        b.pressIcon = ig
        b.pressFx = t
    end
    local w = (b:GetWidth() or 50)
    b.pressFx:SetSize(w, w)
    b.pressFx:SetAlpha(.75)
    b.pressFx.anim:Stop()
    b.pressFx.anim:Play()
    b.pressIcon:Stop()
    b.pressIcon:Play()
end

-- ---- 5. Recharges lisibles : en recharge (plus longue que le temps global), l'icône passe en gris et
-- s'efface à moitié ; prête, elle reprend ses couleurs avec un éclat. Pareil pour les petits ronds du
-- second sort. Rien n'est lu dans les valeurs du jeu (marche aussi en combat) : on suit la recharge affichée.
function R.WatchCD(cd, icon, owner)
    cd:HookScript("OnShow", function(self)
        self.stToken = (self.stToken or 0) + 1
        local token = self.stToken
        C_Timer.After(1.7, function()
            if self.stToken ~= token or not self:IsShown() then return end
            self.stGrey = true
            if icon.SetDesaturated then icon:SetDesaturated(true) end
            icon:SetAlpha(.5)
        end)
    end)
    local function Back(self)
        self.stToken = (self.stToken or 0) + 1
        if self.stGrey then
            self.stGrey = nil
            if icon.SetDesaturated then icon:SetDesaturated(false) end
            icon:SetAlpha(1)
            if owner and owner:IsVisible() then pcall(R.Ready, owner) end
        end
    end
    cd:HookScript("OnHide", Back)
    cd:HookScript("OnCooldownDone", Back)
end

-- ---- 3. Glisser le doigt sur un sort de l'arc : page suivante (code sûr, marche en combat) ----
R.SWIPE = [=[
    local ring = owner:GetFrameRef("ring")
    if not ring or not owner:GetAttribute("fixed") then return end
    for i = 1, ring:GetAttribute("pops") or 0 do
        local other = ring:GetFrameRef("pop" .. i)
        if other then other:Hide() end
    end
    local count = ring:GetAttribute("pages") or 1
    if count < 2 then return end
    local current = ring:GetAttribute("current") or 1
    for _ = 1, count do
        current = current % count + 1
        if (ring:GetAttribute("count" .. current) or 1) > 0 then break end
    end
    for i = 1, count do
        local page = ring:GetFrameRef("page" .. i)
        if page then
            if i == current then page:Show() else page:Hide() end
        end
    end
    ring:SetAttribute("current", current)
]=]

function R.NewItem()
    local n = #R.pool + 1
    local b = CreateFrame("Button", "StreamingTouchRingItem" .. R.opts.suffix .. n, R.ring, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")
    R.Visual(b)
    R.AddCooldown(b)
    b:SetScript("PostClick", function(self, button, down)
        if (down and true or false) ~= (GetCVarBool("ActionButtonUseKeyDown") and true or false) then return end
        if R.opts.fixed then pcall(R.Press, self) end
        if self.run and not self.run() then Say((self.name or "?") .. " n'est pas disponible ici.") end
    end)
    SecureHandlerWrapScript(b, "OnClick", R.main, R.PRE, R.POST)
    if R.opts.fixed then
        R.WatchCD(b.cooldown, b.icon, b)
    end
    b:HookScript("OnEnter", function(self) R.Tooltip(self) end)
    b:HookScript("OnLeave", function(self) R.HideTooltip(self) end)
    -- Un sort lâché sur l'arc depuis le grimoire : il se met à cette place.
    b:SetScript("OnReceiveDrag", function(self) R.DropOn(self) end)
    -- 3.0.1 : au toucher, le doigt « lâche » par un relâchement de clic : on dépose aussi là.
    b:HookScript("OnMouseUp", function(self) if GetCursorInfo and GetCursorInfo() then R.DropOn(self) end end)
    R.pool[n] = b
    return b
end

function R.NewTab()
    local n = #R.tabs + 1
    local b = CreateFrame("Button", "StreamingTouchRingTab" .. R.opts.suffix .. n, R.ring, "SecureHandlerClickTemplate")
    b:RegisterForClicks("AnyUp")
    b:SetFrameRef("ring", R.ring)
    b:SetAttribute("_onclick", R.TAB)
    R.Visual(b)
    b:HookScript("OnClick", function(self) R.Mark(self:GetAttribute("index")) end)
    R.tabs[n] = b
    return b
end

function R.NewFlyButton(pop)
    R.flyCount = (R.flyCount or 0) + 1
    local btn = CreateFrame("Button", "StreamingTouchFly" .. R.opts.suffix .. R.flyCount, pop, "SecureActionButtonTemplate")
    btn:RegisterForClicks("AnyUp", "AnyDown")
    R.Visual(btn)
    R.AddCooldown(btn)
    SecureHandlerWrapScript(btn, "OnClick", R.main, R.PRE, R.POST)
    return btn
end
function R.FlyPop(k)
    R.flyPool = R.flyPool or {}
    local pop = R.flyPool[k]
    if not pop then
        pop = CreateFrame("Frame", nil, R.ring, "SecureFrameTemplate")
        pop.back = RoundBox(pop, "BACKGROUND", 0, 14, 0)
        pop.back:SetColor(0, 0, 0, 0)
        pop.buttons = {}
        pop:HookScript("OnShow", function() R.FadePops() end)
        pop:HookScript("OnHide", function() R.FadePops() end)
        R.flyPool[k] = pop
    end
    return pop
end
-- Une bulle ouverte : les autres boutons du rond s'effacent (réglage « Fondu derrière » de l'onglet Barre).
function R.FadePops()
    local open
    for _, pop in ipairs(R.flyPool or {}) do
        if pop:IsShown() and R.ring and R.ring:IsShown() then open = pop end
    end
    local fade = addon.Fondu and addon.Fondu() or .35
    for _, b in ipairs(R.pool or {}) do b:SetAlpha((open and b ~= open.owner) and fade or 1) end
end
-- Remplit la bulle du groupe (hors combat) : ses sorts appris, le plus proche du bouton en premier.
function R.FillPop(k, b, item, parent, size, x, color, shape, y)
    local pop = R.FlyPop(k)
    pop.owner = b
    b.trapIcon = nil
    local entries = {}
    if item.a == "PETBAR" then
        local bar = R.PetBar()
        for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
            if bar[slot] then entries[#entries + 1] = {pet = bar[slot], icon = bar[slot].icon} end
        end
    else
        for _, s in ipairs(FlyoutSpells(item.flyout)) do entries[#entries + 1] = {spell = s.spell, label = s.label, icon = s.icon} end
    end
    if item.a == "GROUP" then
        entries = {}
        for _, sub in ipairs(R.GroupEntries(item)) do
            local label, icon, text, macro, _, spell, _, petSlot = R.Resolve(sub)
            local pe = petSlot and R.PetBar()[petSlot]
            if pe then
                entries[#entries + 1] = {pet = pe, icon = icon, hold = sub.hold}
            elseif spell then
                entries[#entries + 1] = {spell = sub.spell, label = spell, icon = icon, hold = sub.hold}
            elseif text or macro then
                entries[#entries + 1] = {text = text, macro = macro, label = label, icon = icon, hold = sub.hold}
            end
        end
    end
    pop:SetParent(parent)
    pop:SetFrameLevel(parent:GetFrameLevel() + 20)
    pop:Hide()
    local scale = R.main:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local mx = R.main:GetCenter()
    local left = mx ~= nil and (mx + x) * scale > UIParent:GetWidth() / 2
    local dir = left and -1 or 1
    local pitch, rowH = size + 6, size + 10
    local perRow = #entries <= 6 and math.max(1, #entries) or 5
    local rows = math.max(1, math.ceil(#entries / perRow))
    pop:SetSize(math.min(math.max(1, #entries), perRow) * pitch + 6, rows * rowH)
    pop:ClearAllPoints()
    local corner = left and "BOTTOMRIGHT" or "BOTTOMLEFT"
    pop:SetPoint(corner, b, left and "LEFT" or "RIGHT", dir * 4, -rowH / 2)
    b.flySpells = item.a ~= "PETBAR" and {} or nil
    b.petGroup = item.a == "PETBAR" or nil
    for j, e in ipairs(entries) do
        local btn = pop.buttons[j] or R.NewFlyButton(pop)
        pop.buttons[j] = btn
        local col, row = (j - 1) % perRow, math.floor((j - 1) / perRow)
        btn:SetFrameLevel(pop:GetFrameLevel() + 2)
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", pop, corner, dir * (3 + (col + .5) * pitch), rowH / 2 + row * rowH)
        local auto
        if e.pet then
            auto = e.pet.allowed and not e.pet.token and e.pet.name or nil
            btn:SetAttribute("type", "pet")
            btn:SetAttribute("action", e.pet.slot)
            btn:SetAttribute("spell", nil)
            btn.spell, btn.spellID, btn.petSlot = nil, nil, e.pet.slot
            R.Paint(btn, size, e.icon or QUESTION, color, shape, "")
        elseif e.text or e.macro then
            btn:SetAttribute("type", "macro")
            btn:SetAttribute("action", nil)
            btn:SetAttribute("spell", nil)
            btn.spell, btn.spellID, btn.petSlot = nil, nil, nil
            R.Paint(btn, size, e.icon or QUESTION, color, shape, "")
        else
            local name = SpellName(e.spell) or e.label
            btn:SetAttribute("type", "spell")
            btn:SetAttribute("spell", name)
            btn:SetAttribute("action", nil)
            btn.spell, btn.spellID, btn.petSlot = name, e.spell, nil
            R.Paint(btn, size, e.icon, color, shape, "")
            b.flySpells[#b.flySpells + 1] = {name = name, icon = e.icon, id = e.spell}
        end
        btn:SetAttribute("macrotext", e.text)
        btn:SetAttribute("macro", e.macro)
        if btn.spell then addon.AutoCast(btn, btn.spell, btn.spellID) end
        if e.pet then addon.PetAuto(btn, e.pet.slot) end
        -- Au maintien : le lancement automatique du familier, sinon le second sort de la case (sous-menu).
        local hold = not auto and e.hold and R.Known(e.hold) and e.hold or nil
        local holdSpell = hold and hold.a == "SPELL" and (SpellName(hold.spell) or hold.name) or nil
        local holdMacro = hold and hold.a == "MACRO" and hold.macro or nil
        local holdText = hold and hold.a == "TEXT" and hold.text or nil
        if not (holdSpell or holdMacro or holdText) then hold = nil end
        btn:SetAttribute("type2", auto and "macro" or holdSpell and "spell" or (holdMacro or holdText) and "macro" or nil)
        btn:SetAttribute("spell2", holdSpell)
        btn:SetAttribute("macro2", holdMacro)
        btn:SetAttribute("macrotext2", auto and ("/petautocasttoggle " .. auto) or holdText)
        R.HoldBadge(btn, hold, size)
        btn:Show()
    end
    for j = #entries + 1, #pop.buttons do
        local btn = pop.buttons[j]
        btn:Hide()
        btn:SetAttribute("type", nil)
        btn:SetAttribute("type2", nil)
        R.HoldBadge(btn, nil)
        btn.spell, btn.petSlot = nil, nil
    end
    SecureHandlerSetFrameRef(b, "flypop", pop)
    R.ring:SetFrameRef("pop" .. k, pop)
    b:SetAttribute("flyout", true)
    -- Petite flèche sur le bouton : le côté où la bulle s'ouvre.
    if not b.flyMark then
        b.flyMark = b:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
        if STANDARD_TEXT_FONT then pcall(b.flyMark.SetFont, b.flyMark, STANDARD_TEXT_FONT, 18, "THICKOUTLINE") end
    end
    b.flyMark:ClearAllPoints()
    b.flyMark:SetPoint("CENTER", b, left and "LEFT" or "RIGHT", -dir * 6, 0)
    b.flyMark:SetText(left and "<" or ">")
    b.flyMark:Show()
    -- 3.41 : bouton Piège malin. Tap = pose le dernier piège choisi ; appui long = les pièges en éventail
    -- autour du bouton (vers l'extérieur de l'arc) ; le piège touché est posé et devient celui du bouton.
    local trap = item.a ~= "PETBAR" and R.IsTrapSet(entries)
    b:SetAttribute("trapsmart", trap or nil)
    if trap then
        local n = #entries
        local r = math.max(size * 1.6, (size + 6) / (2 * math.sin(math.rad(17))))
        local a0 = math.deg(math.atan2(y or 1, x or 0))
        pop:ClearAllPoints()
        pop:SetPoint("CENTER", b, "CENTER")
        pop:SetSize(r * 2 + size, r * 2 + size)
        local pick = 1
        for j, e in ipairs(entries) do
            if R.cfg and e.spell == R.cfg.lastTrap then pick = j end
        end
        for j = 1, n do
            local btn = pop.buttons[j]
            local a = math.rad(a0 + ((n + 1) / 2 - j) * 34)
            btn:ClearAllPoints()
            btn:SetPoint("CENTER", b, "CENTER", math.cos(a) * r, math.sin(a) * r)
        end
        local e = entries[pick]
        local name = SpellName(e.spell) or e.label
        b:SetAttribute("type", nil)
        b:SetAttribute("spell", nil)
        b:SetAttribute("type2", nil)
        b:SetAttribute("spell2", nil)
        b.spell, b.spellID = nil, nil
        b.flyMark:SetText("")
        b.trapIcon = e.icon
        b.flyMark:Hide()
    end
    for j = 1, #pop.buttons do
        local btn = pop.buttons[j]
        btn:SetAttribute("trappick", (trap and j <= #entries) or nil)
        if trap then SecureHandlerSetFrameRef(btn, "trapowner", b) end
        btn.trapOwner = trap and b or nil
        if not btn.trapHook then
            btn.trapHook = true
            btn:HookScript("PostClick", function(self, button, down) pcall(R.TrapPicked, self, down) end)
        end
    end
    return pop
end
-- Une bulle de pièges : que des sorts, tous des pièges.
function R.IsTrapSet(entries)
    if #entries < 2 then return false end
    for _, e in ipairs(entries) do
        if not e.spell then return false end
        local n = string.lower(SpellName(e.spell) or e.label or "")
        if not (n:find("pi\195\168ge", 1, true) or n:find("piege", 1, true) or n:find("trap", 1, true)) then return false end
    end
    return true
end
function R.TrapPicked(btn, down)
    if (down and true or false) ~= (GetCVarBool("ActionButtonUseKeyDown") and true or false) then return end
    local o = btn.trapOwner
    if not o or not btn.spellID then return end
    if R.cfg then R.cfg.lastTrap = btn.spellID end
    o.trapIcon = btn.icon:GetTexture()
    o.icon:SetTexture(o.trapIcon)
end

function R.PageFrame(i)
    local frame = R.pages[i]
    if not frame then
        frame = CreateFrame("Frame", nil, R.ring, "SecureFrameTemplate")
        frame:SetAllPoints(R.ring)
        R.pages[i] = frame
    end
    return frame
end

function R.PlaceKey()
    local main, cfg = R.main, R.cfg
    local scale = main:GetEffectiveScale() / UIParent:GetEffectiveScale()
    if R.layoutKind == "joystick" and cfg.open == "fixed" then
        local gx, gy = R.StickGuess()
        main:ClearAllPoints()
        main:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (cfg.pos and cfg.pos.x or gx) / scale, (cfg.pos and cfg.pos.y or gy) / scale)
        return
    end
    local x, y, anchored
    if cfg.pos then
        x, y = cfg.pos.x, cfg.pos.y
    elseif R.opts.anchor then
        x, y = R.opts.anchor(R.layoutKind)
        anchored = x ~= nil
    end
    x = x or UIParent:GetWidth() * R.opts.defaultPos[1]
    y = y or UIParent:GetHeight() * R.opts.defaultPos[2]
    -- Toujours affiché : l'ancre donne le centre visuel ; la touche est en bas, et le tout reste dans l'écran.
    if cfg.open == "fixed" and R.extent then
        local e = R.extent
        if anchored then y = y - e.lift * scale end
        local width, height = UIParent:GetWidth(), UIParent:GetHeight()
        local left, right = (e.left or e.side) * scale, (e.right or e.side) * scale
        local top, bottom = e.top * scale, e.bottom * scale
        if left + right < width then x = math.max(left, math.min(width - right, x)) end
        if top + bottom < height then y = math.max(bottom, math.min(height - top, y)) end
    end
    main:ClearAllPoints()
    main:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / scale, y / scale)
end

-- Le rond s'ouvre autour du bouton Menu (ou au centre de l'écran) sans jamais sortir de l'écran.
function R.PlaceRing()
    local main, ring, cfg = R.main, R.ring, R.cfg
    -- 3.27 : le rond peut avoir sa propre taille : tout se compte dans SON échelle.
    local scale = ring:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local width, height = UIParent:GetWidth() / scale, UIParent:GetHeight() / scale
    local half = ring:GetWidth() / 2
    local x, y
    -- 3.0 : le menu rond s'ouvre au milieu de l'écran (réglage « Menu rond au centre », onglet Ambiance).
    local centered = cfg.open == "center" or (not R.opts.fixed and not (StreamingTouchDB or {}).ringAtKey)
    if not centered then
        local mx, my = main:GetCenter()
        if mx then
            local k = main:GetEffectiveScale() / ring:GetEffectiveScale()
            x, y = mx * k, my * k
        end
    end
    x, y = x or width / 2, y or height / 2
    if cfg.open == "fixed" then
        -- Toujours affiché : collé à la touche (déjà gardée dans l'écran).
        ring:ClearAllPoints()
        ring:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y + (R.keyOffset or 0))
        return
    end
    x = half * 2 >= width and width / 2 or math.max(half, math.min(width - half, x))
    y = half * 2 >= height and height / 2 or math.max(half, math.min(height - half, y))
    ring:ClearAllPoints()
    ring:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
end

function R.Mark(index)
    local cfg = R.cfg
    if not cfg or not R.ring or not index then return end
    for p, tab in ipairs(R.tabs) do
        local on = p == index
        tab.glow:SetShown(on)
        tab.dim = on and 1 or .55
        tab.icon:SetVertexColor(tab.dim, tab.dim, tab.dim)
    end
    local page = cfg.pages[index]
    if page then
        R.ring.title:SetText(page.name or "")
        local c = R.COLOR[page.color or ""]
        local er, eg, eb, ea = addon.TC("ringEdge")
        if c and c[3] then
            -- Velours : la couleur de la page, adoucie (mêlée de blanc) et à demi transparente.
            local soft = addon.Theme().rimSoft or 0
            R.ring.edge:SetVertexColor(c[3] + (1 - c[3]) * soft * .5, c[4] + (1 - c[4]) * soft * .5, c[5] + (1 - c[5]) * soft * .5, ea)
        else
            R.ring.edge:SetVertexColor(er, eg, eb, ea)
        end
        if R.ring.deco then R.ring.edge:Hide() end
        -- Toujours affiché avec plusieurs pages : la touche montre la page en cours.
        if cfg.open == "fixed" and #cfg.pages > 1 and R.main then
            R.main.icon:SetTexture(I(page.icon) or QUESTION)
            local count = math.min(#cfg.pages, R.MAXPAGES)
            R.main.label:SetText(cfg.labels and ((page.name or "") .. " " .. index .. "/" .. count) or "")
            for i, b in ipairs(R.arrows or {}) do
                -- 3.3 : de vrais boutons de page (fond sombre, chevron doré) au lieu de l'icône
                -- de la page voisine, qu'on prenait pour un sort.
                b.icon:SetTexture(WHITE)
                b.dim = .1
                b.icon:SetVertexColor(.1, .1, .1)
                if b.arrow then b.arrow:SetTextColor(1, .86, .55) end
            end
            pcall(R.Dots, index, count)
        end
    end
end

-- 3.3 : points de page (● ○ ○) sous les flèches : on voit d'un coup d'œil sur quelle page on est.
function R.Dots(index, count)
    local a1, a2 = R.arrows and R.arrows[1], R.arrows and R.arrows[2]
    if not (a1 and a2 and a1:IsShown()) then
        for _, d in ipairs(R.dots or {}) do d:Hide() end
        return
    end
    R.dots = R.dots or {}
    local gap = 13
    for i = 1, math.max(count, #R.dots) do
        local d = R.dots[i]
        if not d and i <= count then
            d = R.main:CreateTexture(nil, "OVERLAY", nil, 7)
            d:SetTexture(WHITE)
            local m = R.main:CreateMaskTexture()
            m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(d)
            d:AddMaskTexture(m)
            R.dots[i] = d
        end
        if d then
            if i <= count then
                local on = i == index
                local empty = R.counts and (R.counts[i] or 0) == 0
                local size = on and 9 or 6
                d:SetSize(size, size)
                if on then d:SetVertexColor(1, .86, .55, 1) else d:SetVertexColor(.85, .85, .9, empty and .2 or .55) end
                d:ClearAllPoints()
                d:SetPoint("CENTER", a1, "CENTER", 23 + (i - (count + 1) / 2) * gap, -46)
                d:Show()
            else
                d:Hide()
            end
        end
    end
end

-- Sorts pas encore appris : cachés ; ils apparaissent tout seuls une fois appris chez le maître.
-- Un sort se lance par son nom : le jeu prend toujours le plus haut rang appris.
-- CH : postures / formes. Les formes de la barre de postures du jeu, dans l'ordre (stance:1, stance:2…).
function R.FormChoices()
    local list = {}
    if not (GetNumShapeshiftForms and GetShapeshiftFormInfo) then return list end
    for i = 1, GetNumShapeshiftForms() or 0 do
        local _, _, _, id = GetShapeshiftFormInfo(i)
        list[i] = id or false
    end
    return list
end
local function FormIndex(forme, list)
    if type(forme) ~= "table" then return end
    local want = {}
    for _, id in ipairs(forme) do
        local name = SpellName(id)
        if name then want[name] = true end
    end
    for i, id in ipairs(list) do
        if id and want[SpellName(id) or ""] then return i end
    end
end
function R.FormName(forme)
    if type(forme) ~= "table" then return "aucune" end
    local list = R.FormChoices()
    local i = FormIndex(forme, list)
    return SpellName(i and list[i] or forme[1]) or "?"
end
-- Pilote sécurisé « forme » : [stance:N] page ; 0 sans forme. Hors combat seulement.
function R.UpdateForms()
    if not (R.auto and R.cfg and RegisterStateDriver) or InCombatLockdown() then return end
    local list, parts, taken = R.FormChoices(), {}, {}
    for p, pg in ipairs(R.cfg.pages) do
        if type(pg.forme) == "table" then
            local want = {}
            for _, id in ipairs(pg.forme) do
                local name = SpellName(id)
                if name then want[name] = true end
            end
            for i, id in ipairs(list) do
                if id and not taken[i] and want[SpellName(id) or ""] then
                    taken[i] = true
                    parts[#parts + 1] = "[stance:" .. i .. "] " .. p
                end
            end
        end
    end
    parts[#parts + 1] = "0"
    local driver = table.concat(parts, "; ")
    if driver ~= R.formDriver then
        R.formDriver = driver
        RegisterStateDriver(R.auto, "forme", driver)
    end
end
-- Éditeur : la page passe à la forme suivante de la barre de postures, puis « aucune ».
function R.CycleForm()
    local kind, t = R.Target()
    if kind ~= "page" or not t then return end
    local list = R.FormChoices()
    if #list == 0 then
        t.forme = nil
        Say("ce personnage n'a encore aucune posture ni forme.")
        R.Apply()
        return
    end
    local cur = FormIndex(t.forme, list) or 0
    local nextId
    for i = cur + 1, #list do
        if list[i] then nextId = list[i] break end
    end
    t.forme = nextId and {nextId} or nil
    R.Apply()
end

function R.ScanKnown()
    local W = addon.book
    if W and W.Scan then pcall(W.Scan) end
end
function R.Known(item)
    if item.a == "PETBAR" then return next(R.PetBar()) ~= nil end
    if item.a == "GROUP" then return #R.GroupEntries(item) > 0 end
    if item.a == "PETACTION" then return R.PetBar()[item.slot or 0] ~= nil end
    if item.a ~= "SPELL" then return true end
    -- Une posture ou un ordre du familier glissé de son grimoire : connu s'il est sur sa barre.
    if R.PetSlotFor(item) then return true end
    local W = addon.book
    if not W or not W.book or (W.bookCount or 0) == 0 then return true end
    return W.Best(item.spell) ~= nil
end
function R.KnownSig()
    local parts = {}
    for _, page in ipairs(R.cfg and R.cfg.pages or {}) do
        for _, item in ipairs(page.items) do
            if item.a == "FLYOUT" then
                parts[#parts + 1] = "f" .. #FlyoutSpells(item.flyout)
            elseif item.a == "GROUP" then
                parts[#parts + 1] = "g" .. #R.GroupEntries(item)
            else
                parts[#parts + 1] = R.Known(item) and "1" or "0"
            end
            if item.hold then parts[#parts + 1] = R.Known(item.hold) and "h" or "-" end
        end
    end
    local bar, names = R.PetBar and R.PetBar() or {}, {}
    for slot = 1, NUM_PET_ACTION_SLOTS or 10 do names[slot] = bar[slot] and bar[slot].name or "-" end
    parts[#parts + 1] = "P" .. table.concat(names, ",")
    return table.concat(parts)
end

-- Page suivante (step 1) ou précédente (-1), en sautant les pages vides.
function R.StepPage(index, step)
    local counts = R.counts or {}
    local count = #counts
    if count == 0 then return index end
    local current = index or 1
    for _ = 1, count do
        current = (current - 1 + step) % count + 1
        if (counts[current] or 1) > 0 then break end
    end
    return current
end

-- Le joystick CAM de l'app : sa place se règle dans l'app, l'addon ne la voit pas. Par défaut,
-- en bas à droite comme sur l'écran d'un téléphone ; « Caler sur le joystick » la rend exacte.
function R.StickGuess()
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    return w * .905, h * .195, h * .19
end
function R.StickRadius()
    if R.cfg and tonumber(R.cfg.stickR) then return R.cfg.stickR end
    local _, _, r = R.StickGuess()
    return r
end
-- Début et fin de l'arc (degrés autour du joystick ; 215° = en bas à gauche, 80° = en haut),
-- réglables par le calage ou dans les réglages ; ramenés dans l'écran si un bout en sort.
R.ARC_FROM, R.ARC_TO = 215, 80
function R.ArcEnds(radius, half)
    local cfg = R.cfg
    local from = tonumber(cfg.arcFrom) or R.ARC_FROM
    local to = tonumber(cfg.arcTo) or R.ARC_TO
    if math.abs(to - from) < 20 then to = from + (to < from and -20 or 20) end
    local gx, gy = R.StickGuess()
    local cx, cy = cfg.pos and cfg.pos.x or gx, cfg.pos and cfg.pos.y or gy
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local function inside(a)
        local x, y = cx + math.cos(math.rad(a)) * radius, cy + math.sin(math.rad(a)) * radius
        return x >= half and x <= w - half and y >= half and y <= h - half
    end
    local dir = to < from and -1 or 1
    for _ = 1, 180 do
        if inside(from) or math.abs(to - from) <= 20 then break end
        from = from + dir
    end
    for _ = 1, 180 do
        if inside(to) or math.abs(to - from) <= 20 then break end
        to = to - dir
    end
    return from, to
end
-- Une page : ses sorts côte à côte, du début à la fin de l'arc (pas plus écartés qu'un peu).
-- Trop serrés : un peu plus petits (70 % au moins) ; sinon plusieurs rangées en taille normale.
function R.ArcRows(n, r, from, to, itemSize, labelRoom)
    local rows = {}
    if n < 1 then return rows end
    local span = to - from
    local len = math.abs(math.rad(span))
    local small = itemSize * .7
    local function Row(radius, count)
        local step = count > 1 and span / (count - 1) or 0
        local widest = math.deg((itemSize + 30) / radius)
        if math.abs(step) > widest then step = step < 0 and -widest or widest end
        local size = count > 1 and math.abs(math.rad(step)) * radius - 4 or itemSize
        return {r = radius, n = count, step = step, size = math.max(small, math.min(itemSize, size))}
    end
    if n <= math.floor(len * r / (small + 2)) + 1 then
        rows[1] = Row(r, n)
        return rows
    end
    local left, radius = n, r
    while left > 0 do
        local fit = math.max(1, math.floor(len * radius / (itemSize + 4)) + 1)
        local count = #rows == 3 and left or math.min(left, fit)
        rows[#rows + 1] = Row(radius, count)
        left = left - count
        radius = radius + itemSize + 8 + labelRoom
    end
    return rows
end
-- Flèches de page : à gauche du premier sort, à sa hauteur ; ou là où on les a glissées.
function R.ArrowSpot(rings, i)
    local cfg, main = R.cfg, R.main
    local pos = cfg.arrowPos
    if pos and tonumber(pos.x) and tonumber(pos.y) then
        local scale = main:GetEffectiveScale() / UIParent:GetEffectiveScale()
        local x, y = pos.x / scale, pos.y / scale
        local mx, my = main:GetCenter()
        if mx then
            x = math.max(22 - mx, math.min(UIParent:GetWidth() / scale - 68 - mx, x))
            y = math.max(22 - my, math.min(UIParent:GetHeight() / scale - 22 - my, y))
        end
        return i == 1 and x or x + 46, y
    end
    if not rings.r then return (i == 1 and -26 or 26), -22 end
    local a = math.rad(rings.from)
    local right = math.cos(a) * rings.r - 53
    local y = math.sin(a) * rings.r
    local _, cy = main:GetCenter()
    if cy then y = math.max(y, 24 - cy) end
    return i == 1 and right - 46 or right, y
end

-- Reconstruit le rond à partir des réglages. Hors combat seulement (cadres sécurisés).
function R.Layout()
    if not R.main then return end
    if InCombatLockdown() then R.pending = true return end
    R.pending = nil
    local cfg = R.Config()
    local main, ring = R.main, R.ring
    if StreamingTouchDB[R.opts.off] then
        ring:Hide()
        main:Hide()
        return
    end
    main:Show()
    local scale = math.max(.5, math.min(2, cfg.scale or 1))
    if R.opts.fixed then
        main:SetScale(scale)
    else
        -- 3.27 : le bouton « Menu » a sa propre taille (au départ, la même qu'avant) ; le rond ouvert garde la sienne.
        if cfg.keyScale == nil then cfg.keyScale = scale end
        local key = math.max(.4, math.min(2, tonumber(cfg.keyScale) or 1))
        main:SetScale(key)
        ring:SetScale(scale / key)
    end
    main:SetAttribute("keydown", GetCVarBool("ActionButtonUseKeyDown") and true or false)
    local fixed = cfg.open == "fixed"
    main:SetAttribute("fixed", fixed)
    for _, t in ipairs({ring.edge, ring.plate, ring.edge2, ring.inner, ring.title, ring.close}) do
        t:SetShown(not fixed)
    end
    if ring.deco then
        for _, t in ipairs({ring.edge, ring.plate, ring.edge2, ring.inner}) do t:Hide() end
    end
    ring.edit:Hide()
    local keyless = fixed and R.arrows ~= nil
    local layout = cfg.layout
    local mobile = fixed and (layout == nil or layout == "joystick" or layout == "mobile" or layout == "arc")
    R.layoutKind = fixed and (mobile and "joystick" or layout) or nil
    -- Première fois autour du joystick : l'ancienne place ne vaut plus.
    if mobile and not cfg.joy then
        cfg.joy = 1
        cfg.pos = nil
    end
    R.Paint(main, keyless and 44 or 54, cfg.keyIcon or R.opts.keyIcon or R.KEYICON, cfg.keyColor or "or", cfg.keyShape or cfg.shape, cfg.labels and R.opts.label or "")
    main.rim:SetAlpha(keyless and 0 or 1)
    main.icon:SetAlpha(keyless and 0 or 1)
    if keyless then
        main.shadow:SetVertexColor(0, 0, 0, 0)
        main.gloss:SetAlpha(0)
    end
    main:EnableMouse(not keyless)
    main.label:ClearAllPoints()
    if mobile and keyless then
        main.label:SetPoint("TOP", main, "CENTER", -95, -84)
        R.labelOnArrows = true
    elseif keyless then
        main.label:SetPoint("TOP", main, "CENTER", 0, -46)
    else
        main.label:SetPoint("TOP", main, "BOTTOM", 0, -1)
    end
    R.PlaceKey()

    local pages = cfg.pages
    if R.opts.fixed and not cfg.max8V1 then
        cfg.max8V1 = true
        pcall(R.Squeeze, cfg)
        pages = cfg.pages
    end
    if R.opts.fixed and not cfg.holdsV345 then
        cfg.holdsV345 = true
        pcall(R.FillHolds, cfg)
    end
    local count = math.min(#pages, R.MAXPAGES)
    if R.opts.hideUnknown then R.ScanKnown() end
    local visible = {}
    local shownPage = R.ring and R.ring:GetAttribute("current") or 1
    for p = 1, count do
        local list = {}
        for _, item in ipairs(pages[p].items) do
            if #list < R.MAXITEMS and (not R.opts.hideUnknown or R.Known(item)) then list[#list + 1] = item end
        end
        -- 3.0.2 : un sort tenu au doigt : les places libres de la page affichée apparaissent (ronds vides).
        if R.ghosts and R.opts.fixed and p == shownPage then
            while #list < R.MAXITEMS do list[#list + 1] = {a = "GHOST"} end
        end
        visible[p] = list
    end
    local itemSize, tabSize = 50, 38
    local labelRoom = cfg.labels and 14 or 0
    local rTab = count > 6 and 80 or 72
    local rItem = rTab + tabSize / 2 + itemSize / 2 + 12 + labelRoom
    local outer = rItem + itemSize / 2 + 8 + labelRoom
    -- Toujours affiché : pas de disque. En arc (par défaut) : éventail au-dessus de la touche,
    -- rangée du bas d'abord (la plus proche du pouce). En rond : cercle avec la touche en bas.
    local arc = fixed and layout == "fan"
    local SPAN = 140
    -- Autour du joystick : les sorts côte à côte sur un arc qui suit le cercle du joystick CAM de
    -- l'app, du premier sort (en bas à gauche) au dernier ; début et fin se règlent.
    local rings = {}
    local innerCap, rInner, rOuter
    if mobile then
        local ringScale = math.max(.5, math.min(2, cfg.scale or 1))
        local r = R.StickRadius() / ringScale + itemSize / 2 + 10 + (tonumber(cfg.gap) or 0) / ringScale
        rings.r = r
        rings.from, rings.to = R.ArcEnds(r * ringScale, (itemSize / 2 + 3) * ringScale)
        rItem = r
        for p = 1, count do
            rings[p] = R.ArcRows(R.opts.fixed and math.max(#visible[p], R.MAXITEMS) or #visible[p], r, rings.from,
                rings.to, itemSize, labelRoom)
            local last = rings[p][#rings[p]]
            if last then rItem = math.max(rItem, last.r) end
        end
        outer = rItem + itemSize / 2 + 8 + labelRoom
        -- 3.7 : la forme de l'arc, pour la barre Divers « Suit l'arc ».
        R.arcGeom = {r = rItem, from = rings.from, to = rings.to, item = itemSize, label = labelRoom}
    elseif fixed then
        local most = 1
        for p = 1, count do most = math.max(most, #visible[p]) end
        local pitch = itemSize + 12
        if arc then
            innerCap = most > 5 and math.floor(most * .4 + .5) or most
            rInner = math.max(19 + itemSize / 2 + 26, innerCap * pitch / math.rad(SPAN),
                (itemSize / 2 + labelRoom + 6) / math.sin(math.rad(90 - SPAN / 2 + SPAN / (2 * innerCap))))
            rOuter = math.max(rInner + itemSize + labelRoom + 10, (most - innerCap) * pitch / math.rad(SPAN))
            rItem = most > innerCap and rOuter or rInner
        else
            rItem = math.max(itemSize / 2 + 30 + labelRoom, (most + 1) * pitch / (2 * math.pi))
        end
        outer = rItem + itemSize / 2 + 8 + labelRoom
    end
    local mid = rTab + tabSize / 2 + 8
    ring:SetSize(outer * 2, outer * 2)
    ring.edge:SetSize(outer * 2, outer * 2)
    ring.edge2:SetSize(mid * 2, mid * 2)
    ring.plate:SetSize(outer * 2 - 5, outer * 2 - 5)
    ring.inner:SetSize(mid * 2 - 3, mid * 2 - 3)
    local deco = ring.deco
    if deco then
        local rim = math.max(5, outer * .062)
        deco.glow:SetSize(outer * 2.6, outer * 2.6)
        deco.rim:SetSize(outer * 2, outer * 2)
        deco.plate:SetSize((outer - rim) * 2, (outer - rim) * 2)
        deco.astro:SetSize(outer * 2 * .93, outer * 2 * .93)
        deco.shine:SetSize(outer * 2, outer * 2)
        local rim2 = math.max(4, mid * .085)
        deco.hubRim:SetSize(mid * 2, mid * 2)
        deco.hub:SetSize((mid - rim2) * 2, (mid - rim2) * 2)
        deco.hubTicks:SetSize((mid - rim2) * 2 * .96, (mid - rim2) * 2 * .96)
    end
    if ring.shadow then
        ring.shadow:SetSize(outer * 2 + 18, outer * 2 + 18)
        ring.shadow:SetShown(not fixed)
    end
    if ring.veil then ring.veil:SetVertexColor(0, 0, 0, (not fixed and addon.Theme().veil) or 0) end
    ring:SetAttribute("pages", count)
    -- CH : rôles des pages. Premier essai : Mêlée (page 2) en couche 2, Tirs (page 1) en combat.
    if R.opts.fixed and not cfg.rolesV1 then
        cfg.rolesV1 = true
        if pages[2] then pages[2].layer = true end
        if pages[1] then pages[1].combat = true end
    end
    if R.opts.fixed and not cfg.setupV2 then
        cfg.setupV2 = true
        R.SuggestSetup(cfg)
    end
    if R.opts.fixed and not cfg.setupV3 then
        cfg.setupV3 = true
        R.SuggestGroups(cfg)
    end
    if not R.opts.fixed and not cfg.postureV2 then
        cfg.postureV2 = true
        R.FillPostures(cfg)
    end
    local roles = {}
    for p = 1, count do
        for _, k in ipairs({"layer", "combat", "peace"}) do
            if pages[p][k] and not roles[k] then roles[k] = p end
        end
    end
    ring:SetAttribute("layerpage", roles.layer)
    ring:SetAttribute("combatpage", roles.combat)
    ring:SetAttribute("peacepage", roles.peace)
    if R.opts.fixed then pcall(R.UpdateForms) end
    -- Toujours affiché en rond : la touche est en bas du cercle, le rond au-dessus d'elle.
    R.keyOffset = (fixed and not arc and not mobile) and rItem or 0
    -- Ce qui dépasse autour de la touche (unités du rond), pour tout garder dans l'écran ;
    -- lift : de combien l'ancre (centre visuel) est au-dessus de la touche.
    local below = keyless and (46 + labelRoom + 6) or (19 + labelRoom + 6)
    if mobile then
        -- L'ancre est la place du gros bouton ; à droite, rien au-delà de 70°.
        R.extent = nil
    elseif arc then
        R.arcGeom = nil
        R.extent = {top = outer, bottom = below, side = outer, lift = outer / 2}
    elseif fixed then
        R.extent = {top = rItem + outer, bottom = math.max(below, outer - rItem), side = outer, lift = rItem}
    else
        R.extent = nil
    end
    -- Flèches : en bas, côte à côte, à la place du bouton de page.
    R.counts = {}
    for p = 1, count do R.counts[p] = #visible[p] end
    for i, b in ipairs(R.arrows or {}) do
        b:ClearAllPoints()
        if mobile then
            -- Petites flèches au bout de l'arc, en bas à gauche, à la hauteur du premier sort.
            local x, y = R.ArrowSpot(rings, i)
            b:SetPoint("CENTER", main, "CENTER", x, y)
        else
            b:SetPoint("CENTER", main, "CENTER", (i == 1 and -26 or 26), -22)
        end
        R.Paint(b, mobile and 40 or 44, QUESTION, cfg.keyColor or "or", cfg.keyShape or cfg.shape, "")
        b:SetShown(fixed and not cfg.arrowsOff)
    end
    R.PlaceKey()
    -- Autour du joystick : flèches (la droite suit la gauche) et nom de la page gardés dans l'écran.
    if mobile and R.arrows then
        for i, b in ipairs(R.arrows) do
            b:ClearAllPoints()
            if i == 1 then
                local x, y = R.ArrowSpot(rings, 1)
                b:SetPoint("CENTER", main, "CENTER", x, y)
            else
                b:SetPoint("CENTER", R.arrows[1], "CENTER", 46, 0)
            end
        end
        local x, y = R.ArrowSpot(rings, 1)
        main.label:ClearAllPoints()
        main.label:SetPoint("TOP", main, "CENTER", x + 23, y - 24)
    end

    -- Ordres du familier qui ne sont pas sur sa barre du jeu : posés dans une case vide (hors combat).
    if next(R.PetBar()) then
        for p = 1, count do
            for _, item in ipairs(pages[p].items) do
                local token = item.a == "TEXT" and R.PET_TOKENS[string.lower(item.text or "")]
                if token and not R.PetSlotFor(item) then pcall(R.PlacePetCommand, token, item.label) end
            end
        end
    end
    local used, pops = 0, 0
    R.satUsed = 0
    for p = 1, count do
        local page = pages[p]
        local frame = R.PageFrame(p)
        ring:SetFrameRef("page" .. p, frame)
        ring:SetAttribute("count" .. p, #visible[p])
        local tab = R.tabs[p] or R.NewTab()
        local a = math.rad(90 - (p - 1) * 360 / count)
        tab:SetAttribute("index", p)
        tab:ClearAllPoints()
        tab:SetPoint("CENTER", ring, "CENTER", math.cos(a) * rTab, math.sin(a) * rTab)
        R.Paint(tab, tabSize, page.icon, page.color, cfg.shape, "")
        tab:SetShown(not fixed)
        local items = #visible[p]
        for i = 1, items do
            used = used + 1
            local b = R.pool[used] or R.NewItem()
            local item = visible[p][i]
            local label, icon, text, macro, run, spell, click, petSlot = R.Resolve(item)
            local x, y, size = nil, nil, itemSize
            if mobile then
                do
                    local rows, k, n = rings[p], 1, i
                    while rows[k + 1] and n > rows[k].n do n, k = n - rows[k].n, k + 1 end
                    local row = rows[k]
                    local a = math.rad(rings.from + (n - 1) * row.step)
                    x, y = math.cos(a) * row.r, math.sin(a) * row.r
                    size = math.floor(row.size + .5)
                end
            elseif arc then
                -- Éventail : de gauche à droite, rangée du bas puis rangée du haut.
                local inner = math.min(items, innerCap)
                local radius, k, m = rInner, i, inner
                if i > inner then radius, k, m = rOuter, i - inner, items - inner end
                local a = math.rad(90 + SPAN / 2 - (k - .5) * SPAN / m)
                x, y = math.cos(a) * radius, math.sin(a) * radius
            else
                -- Rond fixe : de la gauche vers la droite par le haut, la place du bas pour la touche.
                local ia = fixed and math.rad(270 - i * 360 / (items + 1)) or math.rad(90 - (i - 1) * 360 / items)
                x, y = math.cos(ia) * rItem, math.sin(ia) * rItem
            end
            -- 3.3 : le sort principal (Tir automatique, ou un bouton marqué « gros ») un peu plus grand.
            if R.opts.fixed and cfg.bigMain ~= false and (item.big or (item.a == "SPELL" and spell ~= nil
                and (item.spell == 75 or spell == SpellName(75)))) then
                size = math.floor(size * 1.2 + .5)
            end
            b:SetParent(frame)
            b:SetFrameLevel(frame:GetFrameLevel() + (item.big and 3 or 2))
            b:ClearAllPoints()
            b:SetPoint("CENTER", ring, "CENTER", x, y)
            local secureClick = (not spell and not text and not macro) and click or nil
            b:SetAttribute("type", petSlot and "pet" or spell and "spell" or (text or macro) and "macro" or secureClick and "click" or nil)
            b:SetAttribute("action", petSlot)
            b:SetAttribute("spell", (not petSlot) and spell or nil)
            -- Comme sur la barre du jeu : appui long / clic droit = lancement automatique oui / non.
            local pe = petSlot and R.PetBar()[petSlot]
            local autoName = pe and pe.allowed and not pe.token and pe.name or nil
            -- Au maintien : un second sort ou une macro, si la case en a un (sort, macro ou macro libre).
            local hold = (not autoName and (item.a == "SPELL" or item.a == "MACRO" or item.a == "TEXT" or item.a == "ITEM"))
                and item.hold or nil
            if hold and not R.Known(hold) then hold = nil end
            local holdSpell = hold and hold.a == "SPELL" and (SpellName(hold.spell) or hold.name) or nil
            local holdMacro = hold and hold.a == "MACRO" and hold.macro or nil
            local holdText = hold and ((hold.a == "TEXT" and hold.text) or (hold.a == "ITEM" and hold.item
                and ("/use item:" .. hold.item))) or nil
            if not (holdSpell or holdMacro or holdText) then hold = nil end
            b:SetAttribute("type2", autoName and "macro" or holdSpell and "spell" or (holdMacro or holdText) and "macro" or nil)
            b:SetAttribute("spell2", holdSpell)
            b:SetAttribute("macro2", holdMacro)
            b:SetAttribute("macrotext2", autoName and ("/petautocasttoggle " .. autoName) or holdText)
            -- 3.9 : le second sort n'est plus une médaille sur le bouton, mais un petit bouton à part,
            -- juste à l'extérieur de l'arc : on le touche directement (le maintien marche toujours).
            R.HoldBadge(b, hold, size)
            b.ghostMedal = nil
            local simpleItem = item.a == "SPELL" or item.a == "MACRO" or item.a == "TEXT" or item.a == "ITEM"
                or item.a == "GHOST"
            if not hold and R.ghosts and p == shownPage and simpleItem then
                pcall(R.HoldBadge, b, {a = "SPELL", spell = 0, label = ""}, size)
                local f = b.holdFrame
                if f then
                    f:Show()
                    f.icon:SetColorTexture(.05, .04, .03, .8)
                    f.icon:SetTexCoord(.15, .85, .15, .85)
                    b.holdSpell, b.holdItem = nil, nil
                    b.ghostMedal = true
                    if not f.ghostAnim then
                        local ag = f:CreateAnimationGroup()
                        ag:SetLooping("BOUNCE")
                        local al = ag:CreateAnimation("Alpha")
                        al:SetFromAlpha(.45)
                        al:SetToAlpha(1)
                        al:SetDuration(.6)
                        f.ghostAnim = ag
                    end
                    f.ghostAnim:Play()
                end
            elseif b.holdFrame and b.holdFrame.ghostAnim then
                b.holdFrame.ghostAnim:Stop()
                b.holdFrame:SetAlpha(1)
                b.holdFrame.icon:SetTexCoord(.1, .9, .1, .9)
            end
            b.hold = hold
            b.petSlot = petSlot
            b:SetAttribute("macrotext", text)
            b:SetAttribute("macro", macro)
            if petSlot then addon.PetAuto(b, petSlot) elseif text and not macro then addon.PetText(b, text) end
            if spell and not petSlot then
                addon.AutoCast(b, spell, (item.a == "SPELL" and type(item.spell) == "number") and item.spell or nil)
            end
            b:SetAttribute("clickbutton", secureClick)
            b.run = (not text and not macro and not spell and not secureClick) and run or nil
            b.spell = spell
            b.page, b.item = p, item
            b.spellID = (item.a == "SPELL" and type(item.spell) == "number") and item.spell or nil
            b.itemID = item.a == "ITEM" and item.item or nil
            b.name = label
            R.Paint(b, size, icon, item.color or page.color, item.shape or cfg.shape, cfg.labels and label or "")
            -- 3.10 : le second sort partage le bouton (65 % / 35 %).
            -- 3.13 : boutons ronds ; le second sort est une médaille ronde posée sur le bord, la plus grande
            -- possible sans toucher les boutons voisins (calculé une fois tout l'arc posé).
            if R.opts.fixed and (hold or b.ghostMedal) and not R.fitPending then
                R.fitPending = true
                C_Timer.After(0, function() R.fitPending = nil pcall(R.FitBadges) end)
            end
            if item.a == "FLYOUT" or item.a == "PETBAR" or item.a == "GROUP" then
                pops = pops + 1
                R.FillPop(pops, b, item, frame, size, x, item.color or page.color, item.shape or cfg.shape, y)
                b.flyIcon = icon
                if b.trapIcon then b.icon:SetTexture(b.trapIcon) end
            else
                b:SetAttribute("flyout", nil)
                b:SetAttribute("trapsmart", nil)
                b.trapIcon = nil
                b.flySpells, b.flyIcon, b.petGroup = nil, nil, nil
                if b.flyMark then b.flyMark:Hide() end
            end
            if item.a == "GHOST" then
                if not b.ghostGlow then
                    local g = b:CreateTexture(nil, "OVERLAY")
                    g:SetTexture(CIRCLE)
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
                if b.icon then b.icon:SetColorTexture(.05, .04, .03, .75) end
            elseif b.ghostGlow then
                b.ghostGlow:Hide()
                b.ghostAnim:Stop()
                if b.icon then b.icon:SetVertexColor(1, 1, 1) b.icon:SetAlpha(1) end
            end
            b:Show()
        end
    end
    for i = used + 1, #R.pool do R.pool[i]:Hide() end
    for i = (R.satUsed or 0) + 1, #(R.sats or {}) do R.sats[i]:Hide() end
    if R.arcGeom then R.arcGeom.sat = (R.satUsed or 0) > 0 and (itemSize * .56 + 6) or 0 end
    ring:SetAttribute("pops", pops)
    for k = pops + 1, #(R.flyPool or {}) do R.flyPool[k]:Hide() end
    for i = count + 1, #R.tabs do R.tabs[i]:Hide() end
    for i = count + 1, #R.pages do R.pages[i]:Hide() end
    local current = ring:GetAttribute("current") or 1
    if current > count then current = 1 end
    -- Toujours affiché : jamais sur une page vide s'il y en a une avec des sorts.
    if fixed and #visible[current] == 0 then
        for p = 1, count do
            if #visible[p] > 0 then current = p break end
        end
    end
    ring:SetAttribute("current", current)
    for p = 1, count do R.pages[p]:SetShown(p == current) end
    R.Mark(current)
    R.PlaceRing()
    R.used = used
    if fixed then ring:Show() elseif R.wasFixed then ring:Hide() end
    R.wasFixed = fixed
    if R.opts.hideUnknown then R.knownSig = R.KnownSig() end
    pcall(R.UpdateSpells)
end

-- Recharge, sort actif (aspect en cours), sort utilisable et portée, sur chaque bouton de sort.
-- En combat, le jeu donne des valeurs « secrètes » : la recharge passe par ses objets « durée ».
function R.ClearCooldown(cd)
    if C_Spell and C_Spell.GetSpellCooldownDuration and cd.Clear then cd:Clear() else cd:SetCooldown(0, 0) end
end
function R.ShowCooldown(cd, spell)
    if C_Spell and C_Spell.GetSpellCooldownDuration and cd.SetCooldownFromDurationObject then
        local okInfo, info = pcall(C_Spell.GetSpellCooldown, spell)
        local active = okInfo and type(info) == "table" and info.isActive
        if Secret(active) then active = nil end
        if active == false then R.ClearCooldown(cd) return end
        -- Durée lisible (hors combat, ou valeur non secrète) : une longue recharge mérite l'éclat « prêt ».
        if okInfo and type(info) == "table" and not Secret(info.duration) and type(info.duration) == "number" then
            cd.stLong = info.duration > 3 or nil
        end
        local ok, duration = pcall(C_Spell.GetSpellCooldownDuration, spell)
        if ok and duration then cd:SetCooldownFromDurationObject(duration) else R.ClearCooldown(cd) end
        return
    end
    local start, duration = SpellCooldown(spell)
    if Secret(start) or Secret(duration) then
        pcall(cd.SetCooldown, cd, start, duration)
    elseif start and duration and duration > 1.5 then
        cd.stLong = duration > 3 or nil
        cd:SetCooldown(start, duration)
    else
        cd:SetCooldown(0, 0)
    end
end
R.PET_TOKENS = {["/petattack"] = "PET_ACTION_ATTACK", ["/petfollow"] = "PET_ACTION_FOLLOW",
    ["/petstay"] = "PET_ACTION_WAIT", ["/petaggressive"] = "PET_MODE_AGGRESSIVE", ["/petdefensive"] = "PET_MODE_DEFENSIVE",
    ["/petpassive"] = "PET_MODE_PASSIVE", ["/petassist"] = "PET_MODE_ASSIST"}
function R.ActiveSet()
    local names, ids = {}, {}
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        pcall(function()
            for i = 1, 60 do
                local data = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
                if not data then break end
                local name, id = data.name, data.spellId
                if not Secret(name) and name then names[name] = true end
                if not Secret(id) and id then ids[id] = true end
            end
        end)
    elseif UnitBuff then
        pcall(function()
            for i = 1, 40 do
                local name, _, _, _, _, _, _, _, _, id = UnitBuff("player", i)
                if not name then break end
                names[name] = true
                if id then ids[id] = true end
            end
        end)
    end
    if GetNumShapeshiftForms and GetShapeshiftFormInfo then
        pcall(function()
            for i = 1, GetNumShapeshiftForms() or 0 do
                local _, active, _, id = GetShapeshiftFormInfo(i)
                if not Secret(active) and active and id and not Secret(id) then
                    ids[id] = true
                    local name = SpellName(id)
                    if name then names[name] = true end
                end
            end
        end)
    end
    return names, ids
end
-- La barre du familier du jeu, case par case : nom (dans la langue du jeu), icône, jeton d'ordre,
-- en cours, automatique, sort.
R.PET_ICONS = {PET_ACTION_ATTACK = "Ability_GhoulFrenzy", PET_ACTION_FOLLOW = "Ability_Tracking",
    PET_ACTION_WAIT = "Spell_Nature_TimeStop", PET_ACTION_MOVE_TO = "Ability_Hunter_BeastCall",
    PET_MODE_ASSIST = "Ability_Hunter_BeastSoothe", PET_MODE_DEFENSIVE = "Ability_Defend",
    PET_MODE_DEFENSIVEASSIST = "Ability_Defend", PET_MODE_PASSIVE = "Ability_Seal", PET_MODE_AGGRESSIVE = "Ability_Racial_BloodRage"}
function R.PetBookIcons()
    local map = {}
    WalkBook(true, function(e)
        if e.name and e.icon and not Secret(e.name) then map[e.name] = e.icon end
    end)
    return map
end
function R.TokenIcon(token, texture, name, book)
    if name and book and book[name] then return book[name] end
    if type(texture) == "number" then return texture end
    if type(texture) == "string" and not Secret(texture) then
        local g = _G and _G[texture]
        if type(g) == "number" or (type(g) == "string" and g:find("[\\/]")) then return g end
        if texture:find("[\\/]") then return texture end
    end
    local fallback = R.PET_ICONS[token] or (tostring(token):find("ASSIST") and "Ability_Hunter_BeastSoothe")
    return fallback and I(fallback) or nil
end
function R.PetBar()
    local list, book = {}, nil
    if not GetPetActionInfo then return list end
    pcall(function()
        for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
            local name, icon, token, active, allowed, auto, id = PetInfo(slot)
            if name and not Secret(name) then
                local entry = {slot = slot, icon = icon, id = (not Secret(id)) and id or nil,
                    active = (not Secret(active) and active) and true or false,
                    allowed = (not Secret(allowed) and allowed) and true or false,
                    auto = (not Secret(auto) and auto) and true or false}
                if token then
                    entry.token = name
                    entry.name = (_G and _G[name]) or name
                    book = book or R.PetBookIcons()
                    entry.icon = R.TokenIcon(name, icon, entry.name, book)
                else
                    entry.name = name
                end
                list[slot] = entry
            end
        end
    end)
    return list
end
-- Un ordre (/petattack…), un sort ou une case du familier : sa case sur la barre du jeu, s'il y est.
function R.PetSlotFor(item, bar)
    bar = bar or R.PetBar()
    if item.a == "PETACTION" then return bar[item.slot or 0] end
    local token = item.a == "TEXT" and R.PET_TOKENS[string.lower(item.text or "")]
    local name = (item.a == "SPELL" and (SpellName(item.spell) or item.label)) or (token and item.label)
    if not token and not name then return end
    if token then
        for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
            local e = bar[slot]
            if e and e.token and (e.token == token or e.token == token .. "ASSIST") then return e end
        end
    end
    local W = addon.book
    local mine = item.a == "SPELL" and W and W.book and W.book[name] and not (W.petNames and W.petNames[name])
    for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
        local e = bar[slot]
        if e and name and e.name == name and (not e.token or not mine) then return e end
    end
end
function R.PetState()
    local bar = R.PetBar()
    R.petBar = bar
    local tokens, spells = {}, {}
    for slot = 1, NUM_PET_ACTION_SLOTS or 10 do
        local e = bar[slot]
        if e then
            if e.token then tokens[e.token] = e.active else spells[e.name] = {active = e.active, auto = e.auto} end
        end
    end
    return tokens, spells
end
function R.IsActive(name, id)
    if (name and R.actNames and R.actNames[name]) or (id and R.actIds and R.actIds[id]) then return true end
    local W = addon.book
    local best = W and W.Best and name and W.Best(name)
    local keys = {}
    if name then keys[#keys + 1] = name end
    if id then keys[#keys + 1] = id end
    if best and best ~= id then keys[#keys + 1] = best end
    local checks = {(C_Spell and C_Spell.IsCurrentSpell) or IsCurrentSpell or false,
        (C_Spell and C_Spell.IsAutoRepeatSpell) or IsAutoRepeatSpell or false}
    for _, f in ipairs(checks) do
        if f then
            for _, k in ipairs(keys) do
                local ok, on = pcall(f, k)
                if ok and not Secret(on) and on then return true end
            end
        end
    end
    return name ~= nil and SpellActive(name)
end
function R.Lit(b, on)
    on = on and true or false
    -- Le halo jaune autour n'est plus montré : seulement la surbrillance sur l'icône.
    if b.lit then b.glow:SetAlpha(0) end
    b.glow:SetShown(on)
    if b.lit then
        b.lit:SetShown(on)
        b.shine:SetShown(on)
    end
end
-- 3.3 : hors de portée, un anneau rouge autour du bouton ; l'icône reste lisible (juste rosée).
function R.RangeRing(b, on)
    if not on then
        if b.rangeRing then b.rangeRing:Hide() end
        return
    end
    if not b.rangeRing then
        local t = b:CreateTexture(nil, "BACKGROUND", nil, 0)
        t:SetTexture(WHITE)
        t:SetVertexColor(1, .18, .14, .95)
        t:SetPoint("CENTER")
        local m = b:CreateMaskTexture()
        m:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(t)
        t:AddMaskTexture(m)
        b.rangeRing = t
    end
    local w = (b:GetWidth() or 50) + 7
    if b.ovalW then b.rangeRing:SetSize(b.ovalW + 7, b.ovalH + 7) else b.rangeRing:SetSize(w, w) end
    b.rangeRing:Show()
end
-- 3.3 : tir automatique (ou tout sort qui se répète) : un halo doré tourne lentement derrière le bouton.
function R.AutoHalo(b, on)
    if not on then
        if b.autoHalo then
            b.autoHalo.anim:Stop()
            b.autoHalo:Hide()
        end
        return
    end
    if not b.autoHalo then
        local t = b:CreateTexture(nil, "BACKGROUND", nil, -3)
        t:SetTexture("Interface\\Cooldown\\star4")
        if t.SetBlendMode then t:SetBlendMode("ADD") end
        t:SetVertexColor(1, .82, .45, .85)
        t:SetPoint("CENTER")
        local g = t:CreateAnimationGroup()
        g:SetLooping("REPEAT")
        local r = g:CreateAnimation("Rotation")
        if r.SetDegrees then r:SetDegrees(-360) end
        r:SetDuration(3)
        t.anim = g
        b.autoHalo = t
    end
    local w = (b:GetWidth() or 50) * 1.55
    b.autoHalo:SetSize(w, w)
    b.autoHalo:Show()
    if not b.autoHalo.anim:IsPlaying() then b.autoHalo.anim:Play() end
end
function R.Tint(b)
    R.RangeRing(b, b.outOfRange)
    if b.outOfRange then
        local d = b.dim or 1
        b.icon:SetVertexColor(d, d * .72, d * .72)
    else
        local d = b.dim or 1
        b.icon:SetVertexColor(d, d, d)
    end
end
function R.UpdateButton(b)
    -- La barre du familier en un bouton : le portrait du familier.
    if b.petGroup then
        R.Lit(b, false)
        if SetPortraitTexture and UnitExists and UnitExists("pet") then pcall(SetPortraitTexture, b.icon, "pet") end
        return
    end
    if b.petSlot then
        local e = R.petBar and R.petBar[b.petSlot]
        R.Lit(b, e and (e.active or e.auto))
        if e and e.id then R.ShowCooldown(b.cooldown, e.id) else R.ClearCooldown(b.cooldown) end
        local usable = true
        if GetPetActionSlotUsable then
            local ok, yes = pcall(GetPetActionSlotUsable, b.petSlot)
            if ok and not Secret(yes) then usable = yes and true or false end
        end
        b.dim = usable and 1 or .4
        R.Tint(b)
        b.hadSpell = true
        return
    end
    if b.flySpells then
        local active
        for _, s in ipairs(b.flySpells) do
            if s.name and R.IsActive(s.name, s.id) then active = s break end
        end
        R.Lit(b, active ~= nil)
        local icon = active and active.icon or b.flyIcon
        if icon then b.icon:SetTexture(icon) end
        b.hadSpell = true
        return
    end
    if b.itemID then
        local count = 0
        local counter = (C_Item and C_Item.GetItemCount) or GetItemCount
        if counter then
            local ok, n = pcall(counter, b.itemID)
            if ok and type(n) == "number" and not Secret(n) then count = n end
        end
        if not b.countText then
            b.countText = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
            b.countText:SetPoint("BOTTOMRIGHT", b.icon, "BOTTOMRIGHT", -3, 3)
        end
        b.countText:SetText(count > 1 and tostring(count) or "")
        b.countText:Show()
        local cooldown = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        local start, duration
        if cooldown then
            local ok, s, d = pcall(cooldown, b.itemID)
            if ok then start, duration = s, d end
        end
        if Secret(start) or Secret(duration) then
            pcall(b.cooldown.SetCooldown, b.cooldown, start, duration)
        elseif start and duration and duration > 1.5 then
            b.cooldown:SetCooldown(start, duration)
        else
            b.cooldown:SetCooldown(0, 0)
        end
        local usable = true
        local check = (C_Item and C_Item.IsUsableItem) or IsUsableItem
        if check then
            local ok, yes = pcall(check, b.itemID)
            if ok and not Secret(yes) then usable = yes and true or false end
        end
        b.dim = (count > 0 and usable) and 1 or .4
        R.Tint(b)
        R.Lit(b, false)
        b.hadSpell = true
        return
    end
    if b.countText then b.countText:Hide() end
    if b.spell then
        R.ShowCooldown(b.cooldown, b.spell)
        local pet = R.petSpells and R.petSpells[b.spell]
        R.Lit(b, R.IsActive(b.spell, b.spellID) or (pet and (pet.active or pet.auto)))
        local W = addon.book
        b.dim = ((W and W.petNames and W.petNames[b.spell]) or SpellUsable(b.spell)) and 1 or .4
        R.Tint(b)
        -- Tir automatique en cours : le halo tourne.
        local repeating = false
        local check = (C_Spell and C_Spell.IsAutoRepeatSpell) or IsAutoRepeatSpell
        if check then
            local ok, on = pcall(check, b.spell)
            repeating = ok and not Secret(on) and on and true or false
        end
        R.AutoHalo(b, repeating)
        b.hadSpell = true
        return
    end
    if b.autoHalo then R.AutoHalo(b, false) end
    -- Ordres du familier (attaque, suivre, rester, agressif / défensif / passif) : allumés comme sur sa barre.
    local token = b.item and b.item.a == "TEXT" and R.PET_TOKENS[string.lower(b.item.text or "")]
    if token then
        R.Lit(b, R.petTokens and (R.petTokens[token] or R.petTokens[token .. "ASSIST"]))
        return
    end
    if b.hadSpell then
        b.hadSpell = nil
        R.ClearCooldown(b.cooldown)
        b.dim, b.outOfRange = 1, nil
        R.RangeRing(b, false)
        b.icon:SetVertexColor(1, 1, 1)
    end
    R.Lit(b, false)
end
function R.UpdateSpells()
    if not R.ring then return end
    R.actNames, R.actIds = R.ActiveSet()
    R.petTokens, R.petSpells = R.PetState()
    for i = 1, R.used or 0 do
        local b = R.pool[i]
        if b then
            pcall(R.UpdateButton, b)
            if b.holdFrame then pcall(R.HoldCooldown, b) end
            if b.splitOn then pcall(R.SplitCooldown, b) end
        end
    end
    for i = 1, R.satUsed or 0 do
        local s = R.sats and R.sats[i]
        if s then pcall(R.UpdateButton, s) end
    end
    for _, pop in ipairs(R.flyPool or {}) do
        for _, btn in ipairs(pop.buttons) do
            if btn.spell or btn.petSlot or btn.hadSpell then pcall(R.UpdateButton, btn) end
        end
    end
end
-- Hors de portée : l'icône passe au rouge (vérifié 5 fois par seconde, seulement quand l'arc est là).
function R.UpdateRange()
    if not R.ring or not R.ring:IsShown() then return end
    local function check(b)
        local out = false
        if b.spell and not b.petSlot and b:IsShown() then out = SpellRange(b.spell) == false end
        if out ~= (b.outOfRange or false) then
            b.outOfRange = out
            R.Tint(b)
        end
    end
    for i = 1, R.used or 0 do
        local b = R.pool[i]
        if b then pcall(check, b) end
    end
    for i = 1, R.satUsed or 0 do
        local s = R.sats and R.sats[i]
        if s then pcall(check, s) end
    end
    for _, pop in ipairs(R.flyPool or {}) do
        if pop:IsShown() then
            for _, btn in ipairs(pop.buttons) do pcall(check, btn) end
        end
    end
end

function R.Apply()
    if InCombatLockdown() then R.pending = true else R.Layout() end
    if R.opts.fixed and addon.barre and addon.barre.Follows and addon.barre.Follows() then pcall(addon.barre.Layout) end
    R.RefreshEditor()
end

if R.opts.fixed then
    R.ranger = CreateFrame("Frame")
    R.ranger:SetScript("OnUpdate", function(self, elapsed)
        self.tipWait = (self.tipWait or 0) - (elapsed or 0)
        if self.tipWait <= 0 then
            self.tipWait = .1
            pcall(R.WatchTooltip)
        end
        self.wait = (self.wait or 0) - (elapsed or 0)
        if self.wait > 0 then return end
        self.wait = .2
        pcall(R.UpdateRange)
    end)
end
R.events = CreateFrame("Frame")
for _, event in ipairs({"PLAYER_LOGIN", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "UI_SCALE_CHANGED", "DISPLAY_SIZE_CHANGED", "CVAR_UPDATE"}) do
    R.events:RegisterEvent(event)
end
-- Seul le rond de sorts suit les recharges et les auras (du joueur seulement).
if R.opts.fixed then
    for _, event in ipairs({"SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "ACTIONBAR_UPDATE_STATE",
        "PLAYER_ENTERING_WORLD", "LEARNED_SPELL_IN_TAB", "LEARNED_SPELL_IN_SKILL_LINE", "SPELLS_CHANGED",
        "UNIT_PET", "PET_BAR_UPDATE", "PET_UI_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "START_AUTOREPEAT_SPELL",
        "STOP_AUTOREPEAT_SPELL", "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED", "BAG_UPDATE", "BAG_UPDATE_COOLDOWN"}) do
        pcall(R.events.RegisterEvent, R.events, event)
    end
    if R.events.RegisterUnitEvent then R.events:RegisterUnitEvent("UNIT_AURA", "player") else R.events:RegisterEvent("UNIT_AURA") end
end
R.SPELL_EVENTS = {SPELL_UPDATE_COOLDOWN = true, SPELL_UPDATE_USABLE = true, UNIT_AURA = true,
    ACTIONBAR_UPDATE_STATE = true, PLAYER_ENTERING_WORLD = true, LEARNED_SPELL_IN_TAB = true,
    LEARNED_SPELL_IN_SKILL_LINE = true, SPELLS_CHANGED = true}
R.LEARN_EVENTS = {PLAYER_ENTERING_WORLD = true, LEARNED_SPELL_IN_TAB = true, LEARNED_SPELL_IN_SKILL_LINE = true,
    SPELLS_CHANGED = true, UNIT_PET = true, PET_BAR_UPDATE = true}
R.SPELL_EVENTS.UNIT_PET, R.SPELL_EVENTS.PET_BAR_UPDATE = true, true
for _, event in ipairs({"PET_UI_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "START_AUTOREPEAT_SPELL", "STOP_AUTOREPEAT_SPELL",
    "UPDATE_SHAPESHIFT_FORM", "PLAYER_TARGET_CHANGED", "BAG_UPDATE", "BAG_UPDATE_COOLDOWN"}) do R.SPELL_EVENTS[event] = true end
R.events:SetScript("OnEvent", function(_, event, name)
    if R.SPELL_EVENTS[event] then
        local suffix = R.opts.suffix or ""
        if R.LEARN_EVENTS[event] and R.opts.hideUnknown and R.main and R.cfg and (event ~= "UNIT_PET" or name == "player") then
            addon.Later("learn" .. suffix, .3, function()
                R.ScanKnown()
                local sig = R.KnownSig()
                if sig ~= R.knownSig then
                    R.knownSig = sig
                    R.Apply()
                end
            end)
        end
        if event ~= "UNIT_AURA" or name == "player" then addon.Later("spells" .. suffix, .05, R.UpdateSpells) end
        return
    end
    if event == "PLAYER_LOGIN" then
        if StreamingTouchDB then StreamingTouchDB.petDump, StreamingTouchDB.petClicks, StreamingTouchDB.blocked = nil, nil, nil end
        R.Config()
        if InCombatLockdown() then R.pending = true return end
        R.Build()
        R.Layout()
    elseif event == "PLAYER_REGEN_DISABLED" then
        if R.editor and R.editor:IsShown() then
            if R.editor.dock and addon.settings and addon.settings.panel then addon.settings.panel:Hide() end
            R.editor:Hide()
            Say("éditeur fermé : combat.")
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if R.pending then
            R.Build()
            R.Layout()
        end
    elseif event == "CVAR_UPDATE" then
        if R.main and not InCombatLockdown() and (name == "ActionButtonUseKeyDown" or name == "ACTION_BUTTON_USE_KEY_DOWN") then
            R.main:SetAttribute("keydown", GetCVarBool("ActionButtonUseKeyDown") and true or false)
        end
    elseif R.main and not InCombatLockdown() then
        R.Layout()
    end
end)

_G["SLASH_" .. R.opts.slash .. "1"] = R.opts.command
SlashCmdList[R.opts.slash] = function(arg)
    arg = (arg or ""):lower()
    if InCombatLockdown() then Say("pas pendant un combat.") return end
    local db = StreamingTouchDB
    if not db then return end
    if arg:find("reset") then
        db[R.opts.db] = nil
        R.Config()
        R.ed = {kind = "page", page = 1, mode = "props", cat = 1, actStart = 0, iconStart = 0}
        R.Apply()
        Say(R.opts.what .. " remis à zéro.")
    elseif arg:find("off") then
        db[R.opts.off] = true
        R.Layout()
        Say(R.opts.what .. " masqué. " .. R.opts.command .. " on pour le remettre.")
    elseif arg:find("on") then
        db[R.opts.off] = nil
        R.Build()
        R.Layout()
        Say(R.opts.what .. " affiché.")
    else
        R.OpenEditor()
    end
end

-- ===================================================================================
-- Éditeur : pages, boutons, action, icône, couleur, forme, nom, taille. Hors combat.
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
local function Tile(parent, size, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(size, size)
    R.Visual(b)
    b:SetScript("OnClick", onClick)
    return b
end
local function Input(parent, width, onEnter)
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetSize(width, 22)
    box:SetAutoFocus(false)
    box:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        onEnter(self:GetText())
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return box
end
local function Arm(button, label, action)
    if button.armed then
        button.armed = nil
        button:SetText(label)
        action()
        return
    end
    button.armed = true
    button:SetText("Confirmer ?")
    C_Timer.After(3, function()
        button.armed = nil
        button:SetText(label)
    end)
end

-- Calage sur le joystick CAM de l'app : deux touchers sur son cercle (bord gauche, bord du haut),
-- puis l'arc : où va le premier sort, où va le dernier (ou « Garder mon arc »).
function R.Calibrate(done)
    if InCombatLockdown() then Say("pas pendant un combat.") return end
    local f = R.calib
    if not f then
        f = CreateFrame("Button", nil, UIParent)
        R.calib = f
        f:SetAllPoints(UIParent)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:RegisterForClicks("LeftButtonUp")
        local shade = f:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        shade:SetColorTexture(.02, .06, .14, .45)
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        f.text:SetPoint("TOP", 0, -90)
        f.text:SetWidth(math.max(300, UIParent:GetWidth() * .6))
        f.dot = f:CreateTexture(nil, "OVERLAY")
        f.dot:SetTexture(CIRCLE)
        f.dot:SetVertexColor(1, .82, .32, 1)
        f.dot:SetSize(18, 18)
        f.dot:Hide()
        f.cancel = Push(f, 140, 30, "Annuler", function() f.taps = {} f:Hide() if f.done then f.done() end end)
        f.cancel:SetPoint("TOP", 0, -150)
        f.keep = Push(f, 180, 30, "Garder mon arc", function() R.CalibrateEnd(f) end)
        f.keep:SetPoint("TOP", 0, -188)
        f:SetScript("OnClick", function(self)
            local s = UIParent:GetEffectiveScale()
            local x, y = GetCursorPosition()
            x, y = x / s, y / s
            self.dot:ClearAllPoints()
            self.dot:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
            self.dot:Show()
            self.taps[#self.taps + 1] = {x, y}
            local n = #self.taps
            if n == 1 then
                self.text:SetText("Bien. Maintenant, touche le bord du HAUT du joystick CAM (sur son cercle).")
            elseif n == 2 then
                self.text:SetText("Parfait. Touche où tu veux le PREMIER sort de l'arc (en général en bas, à gauche du joystick).")
                self.keep:Show()
            elseif n == 3 then
                self.text:SetText("Et maintenant, touche où tu veux le DERNIER sort (le bout de l'arc).")
            else
                R.CalibrateEnd(self)
            end
        end)
    end
    f.taps = {}
    f.done = done
    f.dot:Hide()
    f.keep:Hide()
    f.text:SetText("Calage sur le joystick CAM : touche le bord GAUCHE du joystick (sur son cercle).")
    f:Show()
end

function R.CalibrateEnd(f)
    local taps = f.taps or {}
    f.taps = {}
    f:Hide()
    if InCombatLockdown() or #taps < 2 then
        if f.done then f.done() end
        return
    end
    local cfg = R.Config()
    local lx, ly, cx, cy = taps[1][1], taps[1][2], taps[2][1], taps[2][2]
    cfg.pos = {x = cx, y = ly}
    cfg.stickR = math.max(20, ((cx - lx) + (cy - ly)) / 2)
    cfg.layout, cfg.open = nil, "fixed"
    if taps[4] then
        local function polar(t)
            local dx, dy = t[1] - cx, t[2] - ly
            return math.deg(math.atan2(dy, dx)) % 360, math.sqrt(dx * dx + dy * dy)
        end
        local a1, d1 = polar(taps[3])
        local a2, d2 = polar(taps[4])
        a1 = math.floor(a1 + .5)
        local turn = math.floor((a2 - a1 + 180) % 360 - 180 + .5)
        if math.abs(turn) < 20 then turn = R.ARC_TO - R.ARC_FROM end
        cfg.arcFrom, cfg.arcTo = a1, a1 + turn
        local ringScale = math.max(.5, math.min(2, cfg.scale or 1))
        cfg.gap = math.max(-40, math.min(160, math.floor((d1 + d2) / 2 - cfg.stickR - 35 * ringScale + .5)))
    end
    R.Apply()
    Say(taps[4] and "arc calé sur le joystick, du premier au dernier sort." or "arc calé sur le joystick.")
    if f.done then f.done() end
end

-- Déplacer tout l'arc (sorts et flèches) : on glisse le doigt n'importe où, l'arc suit.
function R.StartMove(done)
    if InCombatLockdown() then Say("pas pendant un combat.") return end
    local f = R.mover
    if not f then
        f = CreateFrame("Frame", nil, UIParent)
        R.mover = f
        f:SetAllPoints(UIParent)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:EnableMouse(true)
        local shade = f:CreateTexture(nil, "BACKGROUND")
        shade:SetAllPoints()
        shade:SetColorTexture(.02, .06, .14, .25)
        f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
        f.text:SetPoint("TOP", 0, -90)
        f.text:SetWidth(math.max(300, UIParent:GetWidth() * .6))
        f.text:SetText("Glisse le doigt n'importe où (hors des joysticks de l'appli) : tout l'arc de sorts suit, flèches comprises. Puis touche « Terminé ».")
        f.ok = Push(f, 140, 30, "Terminé", function() R.EndMove(true) end)
        f.ok:SetPoint("TOP", -76, -150)
        f.cancel = Push(f, 140, 30, "Annuler", function() R.EndMove(false) end)
        f.cancel:SetPoint("TOP", 76, -150)
        f:SetScript("OnMouseDown", function(self)
            local s = UIParent:GetEffectiveScale()
            local x, y = GetCursorPosition()
            local pos = R.cfg.pos
            local gx, gy = R.StickGuess()
            self.grab = {x / s, y / s, pos and pos.x or gx, pos and pos.y or gy}
        end)
        f:SetScript("OnMouseUp", function(self)
            self.grab = nil
            if not InCombatLockdown() then R.Layout() end
        end)
        f:SetScript("OnUpdate", function(self)
            local g = self.grab
            if not g or InCombatLockdown() then return end
            local s = UIParent:GetEffectiveScale()
            local x, y = GetCursorPosition()
            local w, h = UIParent:GetWidth(), UIParent:GetHeight()
            R.cfg.pos = {x = math.max(0, math.min(w, g[3] + x / s - g[1])), y = math.max(0, math.min(h, g[4] + y / s - g[2]))}
            R.PlaceKey()
            R.PlaceRing()
        end)
    end
    local pos = R.Config().pos
    f.before = pos and {x = pos.x, y = pos.y} or false
    f.grab = nil
    f.done = done
    f:Show()
end

function R.EndMove(keep)
    local f = R.mover
    if not f then return end
    f.grab = nil
    f:Hide()
    if not keep then R.cfg.pos = f.before or nil end
    if not InCombatLockdown() then R.Layout() end
    if keep then Say("arc de sorts déplacé.") end
    if f.done then f.done() end
end

-- Ce qu'on modifie : le bouton Menu, une page ou un bouton de page.
function R.Target()
    local cfg, ed = R.cfg, R.ed
    if ed.kind == "key" then return "key", cfg end
    local page = cfg.pages[ed.page]
    if ed.kind == "item" and ed.item and page.items[ed.item] then return "item", page.items[ed.item], page end
    return "page", page
end

function R.Get(field)
    local kind, t = R.Target()
    if kind == "key" then
        if field == "icon" then return t.keyIcon or R.opts.keyIcon or R.KEYICON end
        if field == "color" then return t.keyColor or "or" end
        if field == "shape" then return t.keyShape end
    elseif kind == "page" then
        if field == "icon" then return t.icon end
        if field == "color" then return t.color end
        if field == "label" then return t.name end
    else
        local label, icon = R.Resolve(t)
        if field == "icon" then return icon end
        if field == "color" then return t.color end
        if field == "shape" then return t.shape end
        if field == "label" then return label end
    end
end

function R.Set(field, value)
    local kind, t = R.Target()
    if kind == "key" then
        if field == "icon" then t.keyIcon = value elseif field == "color" then t.keyColor = value elseif field == "shape" then t.keyShape = value end
    elseif kind == "page" then
        if field == "icon" then t.icon = value elseif field == "color" then t.color = value elseif field == "label" and value then t.name = value end
    else
        t[field] = value
    end
    R.Apply()
end

function R.Suggestions(kind, t)
    local list, seen = {}, {}
    local function add(v)
        v = I(v)
        if v and not seen[v] and #list < 6 then
            seen[v] = true
            list[#list + 1] = v
        end
    end
    if kind == "item" then
        add(t.icon)
        if t.a == "MACRO" then add(select(2, GetMacroInfo(t.macro or ""))) end
        if t.a == "SPELL" then add(SpellIcon(t.spell)) end
        local def = R.ACT[t.a]
        if def then for _, n in ipairs(def.i) do add(n) end end
    elseif kind == "page" then
        add(t.icon)
        for _, cat in ipairs(R.CATS) do add(cat.icon) end
    else
        add(t.keyIcon)
        for _, n in ipairs(R.KEYICONS) do add(n) end
    end
    for _, n in ipairs(R.GENERIC) do add(n) end
    return list
end

function R.AllIcons()
    if R.icons then return R.icons end
    local list = {}
    pcall(GetMacroIcons, list)
    pcall(GetMacroItemIcons, list)
    if #list == 0 then
        for _, cat in ipairs(R.CATS) do
            for _, def in ipairs(cat.list) do
                for _, n in ipairs(def.i) do list[#list + 1] = I(n) end
            end
        end
    end
    R.icons = list
    return list
end

function R.ActionChoices(cat)
    if R.opts.choices then return R.opts.choices(cat) or {} end
    local list = {}
    if R.CATS[cat] then
        for _, def in ipairs(R.CATS[cat].list) do list[#list + 1] = {a = def.k, label = def.l, icon = I(def.i[1])} end
    elseif cat == #R.CATS + 1 then
        local global, char = GetNumMacros()
        local function add(i)
            local name, icon = GetMacroInfo(i)
            if name then list[#list + 1] = {a = "MACRO", macro = name, label = name, icon = icon} end
        end
        for i = 1, global or 0 do add(i) end
        local first = (MAX_ACCOUNT_MACROS or 120) + 1
        for i = first, first + (char or 0) - 1 do add(i) end
    end
    return list
end

-- Ajoute ou remplace le bouton choisi ; garde sa couleur et sa forme quand on change l'action.
function R.Commit(item)
    local ed = R.ed
    local page = R.cfg.pages[ed.page]
    -- Choix de l'action du maintien pour le bouton en cours.
    if ed.holdPick then
        ed.holdPick, ed.mode = nil, "props"
        local target = page.items[ed.item or 0]
        if target and (item.a == "SPELL" or item.a == "MACRO" or item.a == "TEXT" or item.a == "ITEM") then
            target.hold = {a = item.a, spell = item.spell, macro = item.macro, text = item.text, name = item.name,
                label = item.label, icon = item.icon, item = item.item}
        elseif target then
            Say("au maintien, on peut mettre un sort, une macro ou un objet.")
        end
        R.Apply()
        return
    end
    if ed.adding then
        if #page.items >= R.MAXITEMS then return end
        page.items[#page.items + 1] = item
        ed.item = #page.items
    else
        local old = page.items[ed.item or 0]
        if old then item.color, item.shape = old.color, old.shape end
        page.items[ed.item or (#page.items + 1)] = item
        ed.item = ed.item or #page.items
    end
    ed.adding = nil
    ed.kind = "item"
    ed.mode = "props"
    R.Apply()
end

-- Un sort glissé depuis le grimoire (ou la barre du familier, ou une macro) rejoint la page, là où
-- on l'a lâché (sinon au bout). Un groupe du grimoire (les aspects…) donne tous ses sorts appris.
function R.Drop(index, at)
    if InCombatLockdown() or not R.cfg then return end
    local list = CursorItems()
    if not list then
        if GetCursorInfo and GetCursorInfo() then Say("on ne peut mettre ici que des sorts, des macros et des objets.") end
        return
    end
    if ClearCursor then ClearCursor() end
    local page = R.cfg.pages[index or 1]
    if not page then return end
    local function Key(item)
        if item.a == "SPELL" then return "S" .. tostring(SpellName(item.spell) or item.label or item.spell) end
        if item.a == "MACRO" then return "M" .. tostring(item.macro) end
        if item.a == "ITEM" then return "I" .. tostring(item.item) end
        if item.a == "TEXT" then return "T" .. tostring(item.text) end
        if item.a == "FLYOUT" then return "F" .. tostring(item.flyout) end
        if item.a == "PETBAR" then return "B" end
        if item.a == "GROUP" then return "G" .. tostring(item.uid) end
        if item.a == "PETACTION" then return "A" .. tostring(item.slot) end
        return tostring(item.a)
    end
    local have = {}
    for _, old in ipairs(page.items) do have[Key(old)] = true end
    local added, full = {}, false
    for _, item in ipairs(list) do
        if not have[Key(item)] then
            if #page.items >= R.MAXITEMS then full = true break end
            local pos = at and math.max(1, math.min(at, #page.items + 1)) or (#page.items + 1)
            table.insert(page.items, pos, item)
            if at then at = pos + 1 end
            have[Key(item)] = true
            added[#added + 1] = item.label or "?"
        end
    end
    if #added > 0 then
        R.Apply()
        if R.editor and R.editor:IsShown() then R.RefreshEditor() end
        Say("ajouté à « " .. (page.name or "?") .. " » : " .. table.concat(added, ", ") .. ".")
    end
    if full then
        Say("la page « " .. (page.name or "?") .. " » est pleine (" .. R.MAXITEMS .. " boutons) : enlève un sort ou ajoute une page.")
    elseif #added == 0 then
        Say("déjà dans « " .. (page.name or "?") .. " ».")
    end
end
-- 3.22 : un sort appris (nouveau piège, nouveau sort de classe) se pose tout seul sur l'arc : sur la
-- première page qui a de la place, sinon dans la barre Divers. Pas les passifs, pas l'onglet Général
-- (métiers, raciaux), pas un nouveau rang d'un sort déjà là (le meilleur rang est toujours lancé).
function R.AutoLearn(id, tab)
    do return end -- 3.0.8 : coupé (le sort se glisse du grimoire sur l'arc).
    if not R.opts.fixed or not R.cfg or type(id) ~= "number" then return end
    if (StreamingTouchDB or {}).autoLearnOff or tab == 1 then return end
    if IsPassiveSpell then
        local ok, passive = pcall(IsPassiveSpell, id)
        if ok and passive then return end
    end
    local name = SpellName(id)
    if not name or name == "" then return end
    if InCombatLockdown() then
        R.learnQueue = R.learnQueue or {}
        R.learnQueue[#R.learnQueue + 1] = {id, tab}
        return
    end
    local function same(it)
        if type(it) ~= "table" then return false end
        if it.a == "SPELL" and (it.spell == id or it.name == name or (it.spell and SpellName(it.spell) == name)) then return true end
        return same(it.hold)
    end
    for _, page in ipairs(R.cfg.pages or {}) do
        for _, it in ipairs(page.items or {}) do if same(it) then return end end
    end
    local Q = addon.barre
    local qitems = Q and Q.Config and Q.Config().items
    for _, it in ipairs(qitems or {}) do if same(it) then return end end
    for _, page in ipairs(R.cfg.pages or {}) do
        for _, it in ipairs(page.items or {}) do
            local pair = not it.hold and R.PairFor(it)
            if pair and pair.a == "SPELL" and SpellName(pair.spell) == name then
                it.hold = {a = "SPELL", spell = id}
                R.Apply()
                Say("nouveau sort posé en second sort de « " .. (it.label or SpellName(it.spell) or "?") .. " » : " .. name .. ".")
                return
            end
        end
    end
    local item = {a = "SPELL", spell = id, label = name}
    local pair = R.PairFor(item)
    local pname = pair and pair.a == "SPELL" and SpellName(pair.spell)
    if pair and pname and not R.UsedNames(R.cfg)[pname] and R.Known(pair) then item.hold = {a = "SPELL", spell = pair.spell} end
    for _, page in ipairs(R.cfg.pages or {}) do
        if #page.items < R.MAXITEMS then
            page.items[#page.items + 1] = item
            R.Apply()
            Say("nouveau sort posé sur l'arc (page « " .. (page.name or "?") .. " ») : " .. name .. ".")
            return
        end
    end
    if qitems and Q.MAX and #qitems < Q.MAX then
        qitems[#qitems + 1] = item
        pcall(Q.Layout)
        Say("nouveau sort posé dans Divers : " .. name .. ".")
    end
end
function R.FlushLearn()
    local list = R.learnQueue
    R.learnQueue = nil
    for _, e in ipairs(list or {}) do pcall(R.AutoLearn, e[1], e[2]) end
end
-- Lâché sur un sort de l'arc : le nouveau prend sa place (l'ancien se pousse).
-- 3.0.1 : un sort lâché sur une médaille : second sort du bouton de cette médaille.
function R.DropHold(b)
    if not b or InCombatLockdown() or not R.opts.fixed then return end
    local page = b.page and R.cfg and R.cfg.pages[b.page]
    if not page then return end
    local at
    for i, item in ipairs(page.items) do if item == b.item then at = i break end end
    local list = CursorItems()
    local new = list and #list == 1 and list[1]
    if not at or not new or new.a == "FLYOUT" then return end
    if ClearCursor then ClearCursor() end
    local old = page.items[at]
    old.hold = new
    R.Apply()
    Say("second sort de « " .. (old.label or (old.a == "SPELL" and SpellName(old.spell)) or "?") .. " » : " .. (new.label or "?") .. ".")
end
function R.DropOn(b)
    if b.item and b.item.a == "GHOST" and R.cfg and not InCombatLockdown() then
        local pages = R.cfg.pages
        local index = b.page
        -- Page pleine de sorts pas encore appris (cachés) : le premier laisse sa place et part dans Divers
        -- (ou sur une page qui a de la place) ; il n'est jamais perdu.
        local page = pages[index]
        if page and #page.items >= R.MAXITEMS and R.opts.hideUnknown then
            for i, it in ipairs(page.items) do
                if not R.Known(it) then
                    local Q = addon.barre
                    local q = Q and Q.Config and Q.Config().items
                    local home
                    if q and Q.MAX and #q < Q.MAX then home = q
                    else
                        for k = 1, math.min(#pages, R.MAXPAGES) do
                            if k ~= index and #pages[k].items < R.MAXITEMS then home = pages[k].items break end
                        end
                    end
                    if home then
                        table.remove(page.items, i)
                        home[#home + 1] = it
                        if home == q then pcall(Q.Layout) end
                    end
                    break
                end
            end
        end
        if not pages[index] or #pages[index].items >= R.MAXITEMS then
            index = nil
            for i = 1, math.min(#pages, R.MAXPAGES) do
                if #pages[i].items < R.MAXITEMS then index = i break end
            end
            if not index and #pages < R.MAXPAGES then
                pages[#pages + 1] = {name = "Suite", icon = "Interface\\Icons\\INV_Misc_Gem_Variety_01", color = "aucun", items = {}}
                index = #pages
            end
        end
        if not index then Say("toutes les pages de l'arc sont pleines.") return end
        R.Drop(index)
        if index ~= b.page and R.ring then
            R.ring:SetAttribute("current", index)
            R.Apply()
            Say("page pleine : rangé page " .. index .. ".")
        end
        return
    end
    local page = b.page and R.cfg and R.cfg.pages[b.page]
    if not page then return R.Drop(R.ring and R.ring:GetAttribute("current") or 1) end
    local at
    for i, item in ipairs(page.items) do if item == b.item then at = i break end end
    if at and not InCombatLockdown() and R.opts.fixed then
        local list = CursorItems()
        local new = list and #list == 1 and list[1]
        local old = page.items[at]
        local simple = {SPELL = true, MACRO = true, TEXT = true, ITEM = true}
        if new and new.a ~= "FLYOUT" and simple[old.a] then
            local oldName = old.label or (old.a == "SPELL" and SpellName(old.spell)) or old.macro or "?"
            -- Lâché sur la médaille (le rond du haut) : devient le second sort du bouton.
            local medal = b.holdFrame and b.holdFrame:IsShown() and b.holdFrame:IsMouseOver()
            if not medal and GetCursorPosition then
                local _, cy = GetCursorPosition()
                local scale = b:GetEffectiveScale()
                local top, bottom = b:GetTop(), b:GetBottom()
                if cy and top and bottom and scale and scale > 0 then
                    medal = (cy / scale) > (top - (top - bottom) * .3)
                end
            end
            if medal or (not old.hold and #page.items >= R.MAXITEMS and IsShiftKeyDown and IsShiftKeyDown()) then
                if ClearCursor then ClearCursor() end
                old.hold = new
                R.Apply()
                Say("second sort de « " .. oldName .. " » : " .. (new.label or "?") .. ".")
                return
            end
            if #page.items >= R.MAXITEMS then
                if ClearCursor then ClearCursor() end
                page.items[at] = new
                local Q = addon.barre
                local q = Q and Q.Config and Q.Config().items
                local moved = false
                if q and Q.MAX and #q < Q.MAX then
                    q[#q + 1] = old
                    moved = true
                    pcall(Q.Layout)
                end
                R.Apply()
                Say((new.label or "?") .. " remplace " .. oldName .. (moved and " (rangé dans Divers)." or "."))
                return
            end
        end
    end
    R.Drop(b.page, at)
end

function R.MoveItem(step)
    local ed = R.ed
    local items = R.cfg.pages[ed.page].items
    local i = ed.kind == "item" and ed.item
    local j = i and i + step
    if not i or j < 1 or j > #items then return end
    items[i], items[j] = items[j], items[i]
    ed.item = j
    R.Apply()
end

function R.DeleteItem()
    local ed = R.ed
    local items = R.cfg.pages[ed.page].items
    if ed.kind ~= "item" or not ed.item then return end
    table.remove(items, ed.item)
    if #items == 0 then
        ed.item = nil
        ed.kind = "page"
    else
        ed.item = math.min(ed.item, #items)
    end
    ed.mode = "props"
    R.Apply()
end

function R.AddPage()
    local pages = R.cfg.pages
    if #pages >= R.MAXPAGES then return end
    pages[#pages + 1] = {name = "Page " .. (#pages + 1), icon = I("INV_Misc_Gem_Variety_01"), color = "bleu", items = {}}
    R.ed.page, R.ed.kind, R.ed.item, R.ed.mode = #pages, "page", nil, "props"
    R.Apply()
end

function R.MovePage(step)
    local pages, ed = R.cfg.pages, R.ed
    local i, j = ed.page, ed.page + step
    if j < 1 or j > #pages then return end
    pages[i], pages[j] = pages[j], pages[i]
    ed.page = j
    if R.ring and not InCombatLockdown() then R.ring:SetAttribute("current", j) end
    R.Apply()
end

function R.DeletePage()
    local pages, ed = R.cfg.pages, R.ed
    if #pages <= 1 then Say("il faut garder au moins une page.") return end
    table.remove(pages, ed.page)
    ed.page = math.max(1, ed.page - 1)
    ed.kind, ed.item, ed.mode = "page", nil, "props"
    R.Apply()
end

function R.BuildEditor()
    local e = CreateFrame("Frame", "StreamingTouchRingEditor" .. R.opts.suffix, UIParent, "BackdropTemplate")
    R.editor = e
    e:SetSize(660, 440)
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
    tinsert(UISpecialFrames, "StreamingTouchRingEditor" .. R.opts.suffix)
    e:SetScript("OnHide", function() if R.cfg and R.cfg.open == "fixed" and not InCombatLockdown() then R.Layout() end end)
    local title = Text(e, "GameFontNormalLarge", R.opts.title)
    title:SetPoint("TOPLEFT", 14, -12)
    local closeButton = CreateFrame("Button", nil, e, "UIPanelCloseButton")
    closeButton:SetPoint("TOPRIGHT", -2, -2)
    e.titleText, e.closeButton = title, closeButton
    -- CH : apparence et taille des boutons du jeu (Boutons.lua).
    local skin = Push(e, 140, 22, "Boutons du jeu >", function()
        if addon.skin then
            e:Hide()
            addon.skin.Open()
        end
    end)
    skin:SetPoint("TOPRIGHT", -34, -10)
    e.skinButton = skin

    -- Ligne des pages : le bouton Menu, puis une icône par page, puis +.
    e.keyTab = Tile(e, 34, function()
        R.ed.kind, R.ed.mode = "key", "props"
        R.RefreshEditor()
    end)
    e.keyTab:SetPoint("TOPLEFT", 16, -42)
    local sep = e:CreateTexture(nil, "ARTWORK")
    sep:SetColorTexture(1, .82, .32, .5)
    sep:SetSize(2, 30)
    sep:SetPoint("LEFT", e.keyTab, "RIGHT", 8, 0)
    e.tabs = {}
    for i = 1, R.MAXPAGES do
        local t = Tile(e, 34, function()
            R.ed.page, R.ed.kind, R.ed.item, R.ed.mode = i, "page", nil, "props"
            R.RefreshEditor()
        end)
        t:SetPoint("TOPLEFT", 74 + (i - 1) * 42, -42)
        e.tabs[i] = t
    end
    e.addPage = Push(e, 90, 26, "+ Page", R.AddPage)

    e.gridTitle = Text(e, "GameFontNormal", "")
    e.gridTitle:SetPoint("TOPLEFT", 16, -88)
    e.gridTitle:SetWidth(236)
    e.gridTitle:SetJustifyH("LEFT")
    e.slots = {}
    for i = 1, R.MAXITEMS do
        local t = Tile(e, 44, function()
            if GetCursorInfo and GetCursorInfo() then R.Drop(R.ed.page, i) return end
            local page = R.cfg.pages[R.ed.page]
            if i <= #page.items then
                R.ed.kind, R.ed.item, R.ed.mode, R.ed.adding = "item", i, "props", nil
            else
                R.ed.adding, R.ed.holdPick, R.ed.mode, R.ed.actStart = true, nil, "action", 0
            end
            R.RefreshEditor()
        end)
        t:SetPoint("TOPLEFT", 22 + ((i - 1) % 4) * 58, -108 - math.floor((i - 1) / 4) * 62)
        -- Glisser un sort du grimoire sur une case : il se met là ; sur « Ajouter » : au bout.
        t:SetScript("OnReceiveDrag", function() R.Drop(R.ed.page, i) end)
        e.slots[i] = t
    end
    e:SetScript("OnReceiveDrag", function() R.Drop(R.ed.page) end)
    e.left = Push(e, 34, 24, "<", function() R.MoveItem(-1) end)
    e.left:SetPoint("TOPLEFT", 16, -306)
    e.right = Push(e, 34, 24, ">", function() R.MoveItem(1) end)
    e.right:SetPoint("LEFT", e.left, "RIGHT", 4, 0)
    e.delete = Push(e, 100, 24, "Supprimer", function(self) Arm(self, "Supprimer", R.DeleteItem) end)
    e.delete:SetPoint("LEFT", e.right, "RIGHT", 8, 0)
    local divider = e:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, .82, .32, .35)
    divider:SetSize(1, 250)
    divider:SetPoint("TOPLEFT", 262, -86)

    e.panel = CreateFrame("Frame", nil, e)
    e.panel:SetPoint("TOPLEFT", 274, -86)
    e.panel:SetSize(372, 250)
    e.modes = {}

    -- Propriétés du bouton, de la page ou du bouton Menu.
    local p = CreateFrame("Frame", nil, e.panel)
    p:SetAllPoints()
    e.modes.props = p
    p.preview = Tile(p, 48)
    p.preview:SetPoint("TOPLEFT", 0, 0)
    p.preview:EnableMouse(false)
    p.title = Text(p, "GameFontNormalLarge")
    p.title:SetPoint("TOPLEFT", 58, -2)
    p.title:SetWidth(170)
    p.title:SetJustifyH("LEFT")
    p.title:SetWordWrap(false)
    p.sub = Text(p, "GameFontDisableSmall")
    p.sub:SetPoint("TOPLEFT", 58, -24)
    p.sub:SetWidth(310)
    p.sub:SetJustifyH("LEFT")
    p.sub:SetWordWrap(false)
    p.change = Push(p, 134, 24, "Changer l'action", function()
        R.ed.adding, R.ed.holdPick, R.ed.mode, R.ed.actStart = nil, nil, "action", 0
        R.RefreshEditor()
    end)
    p.change:SetPoint("TOPRIGHT", 0, 0)
    local function Row(text, y)
        local label = Text(p, "GameFontNormalSmall", text)
        label:SetPoint("TOPLEFT", 0, y)
        return label
    end
    p.iconLabel = Row("Icône", -70)
    p.sugg = {}
    for i = 1, 6 do
        local t = Tile(p, 34, function(self) R.Set("icon", self.value) end)
        t:SetPoint("TOPLEFT", 52 + (i - 1) * 40, -58)
        p.sugg[i] = t
    end
    p.more = Push(p, 74, 24, "Toutes…", function()
        R.ed.mode, R.ed.iconStart = "icon", 0
        R.RefreshEditor()
    end)
    p.more:SetPoint("TOPLEFT", 296, -63)
    p.colorLabel = Row("Couleur", -112)
    p.swatches = {}
    for i, c in ipairs(R.COLORS) do
        local s = CreateFrame("Button", nil, p)
        s:SetSize(22, 22)
        s:SetPoint("TOPLEFT", 52 + (i - 1) * 28, -106)
        s.sel = s:CreateTexture(nil, "BACKGROUND")
        s.sel:SetColorTexture(1, 1, 1, 1)
        s.sel:SetPoint("TOPLEFT", -3, 3)
        s.sel:SetPoint("BOTTOMRIGHT", 3, -3)
        s.tex = s:CreateTexture(nil, "ARTWORK")
        s.tex:SetAllPoints()
        if c[3] then s.tex:SetColorTexture(c[3], c[4], c[5], 1) else s.tex:SetTexture("Interface\\Buttons\\UI-GroupLoot-Pass-Up") end
        s.key = c[1]
        s:SetScript("OnClick", function() R.Set("color", c[1]) end)
        p.swatches[i] = s
    end
    p.shapeLabel = Row("Forme", -148)
    p.round = Push(p, 80, 24, "Rond", function() R.Set("shape", "round") end)
    p.round:SetPoint("TOPLEFT", 52, -142)
    p.square = Push(p, 80, 24, "Carré", function() R.Set("shape", "square") end)
    p.square:SetPoint("LEFT", p.round, "RIGHT", 6, 0)
    p.auto = Push(p, 120, 24, "Comme le menu", function() R.Set("shape", nil) end)
    p.auto:SetPoint("LEFT", p.square, "RIGHT", 6, 0)
    -- CH : rôle de la page (rond de sorts) : couche 2, page en combat, page hors combat.
    p.roles = {}
    local prev
    for i, d in ipairs({{"layer", "Couche 2", 116}, {"combat", "En combat", 110}, {"peace", "Hors combat", 134}}) do
        local key = d[1]
        local b = Push(p, d[3], 24, d[2], function() R.TogglePageRole(key) end)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", 0, -142) end
        b.key, b.text0 = key, d[2]
        p.roles[i] = b
        prev = b
    end
    p.forme = Push(p, 372, 24, "Posture / forme : aucune", function() R.CycleForm() end)
    p.forme:SetPoint("TOPLEFT", 0, -252)
    p.nameLabel = Row("Nom", -186)
    p.name = Input(p, 160, function(text) R.Set("label", text ~= "" and text or nil) end)
    p.name:SetPoint("TOPLEFT", 58, -180)
    p.nameOk = Push(p, 44, 24, "OK", function()
        p.name:ClearFocus()
        local text = p.name:GetText()
        R.Set("label", text ~= "" and text or nil)
    end)
    p.nameOk:SetPoint("LEFT", p.name, "RIGHT", 6, 0)
    p.nameReset = Push(p, 96, 24, "Par défaut", function()
        p.name:ClearFocus()
        R.Set("label", nil)
    end)
    p.nameReset:SetPoint("LEFT", p.nameOk, "RIGHT", 6, 0)
    p.pageRow = CreateFrame("Frame", nil, p)
    p.pageRow:SetPoint("TOPLEFT", 0, -218)
    p.pageRow:SetSize(372, 26)
    local before = Push(p.pageRow, 110, 24, "< Avancer", function() R.MovePage(-1) end)
    before:SetPoint("LEFT", 0, 0)
    local after = Push(p.pageRow, 110, 24, "Reculer >", function() R.MovePage(1) end)
    after:SetPoint("LEFT", before, "RIGHT", 6, 0)
    local drop = Push(p.pageRow, 140, 24, "Supprimer la page", function(self) Arm(self, "Supprimer la page", R.DeletePage) end)
    drop:SetPoint("LEFT", after, "RIGHT", 6, 0)
    -- Au maintien : un second sort ou une macro sur le même bouton (appui long dans l'appli).
    p.holdRow = CreateFrame("Frame", nil, p)
    p.holdRow:SetPoint("TOPLEFT", 0, -218)
    p.holdRow:SetSize(372, 26)
    p.holdLabel = Text(p.holdRow, "GameFontNormalSmall", "Maintien")
    p.holdLabel:SetPoint("LEFT", 0, 0)
    p.holdPick = Push(p.holdRow, 200, 24, "Choisir…", function()
        R.ed.holdPick, R.ed.adding, R.ed.mode, R.ed.actStart = true, nil, "action", 0
        R.RefreshEditor()
    end)
    p.holdPick:SetPoint("LEFT", 58, 0)
    p.holdClear = Push(p.holdRow, 90, 24, "Aucun", function()
        local kind, t = R.Target()
        if kind == "item" then
            t.hold = nil
            R.Apply()
        end
    end)
    p.holdClear:SetPoint("LEFT", p.holdPick, "RIGHT", 6, 0)
    -- Aide sous la fiche : qui a quel rôle (page), ou ce que fait le maintien (sort).
    p.hint = Text(p, "GameFontHighlightSmall")
    p.hint:SetPoint("TOPLEFT", 0, -252)
    p.hint:SetWidth(372)
    p.hint:SetJustifyH("LEFT")

    -- Choix de l'action : catégories du jeu, tes macros, ou une macro écrite à la main.
    e.catBar = CreateFrame("Frame", nil, e.panel)
    e.catBar:SetPoint("TOPLEFT")
    e.catBar:SetSize(372, 44)
    e.cats = {}
    local catNames = R.opts.categoryNames and R.opts.categoryNames()
    if not catNames then
        catNames = {}
        for _, cat in ipairs(R.CATS) do catNames[#catNames + 1] = cat.name end
        catNames[#catNames + 1] = "Mes macros"
    end
    catNames[#catNames + 1] = "Macro libre"
    for i, name in ipairs(catNames) do
        local b = Push(e.catBar, 90, 20, name, function()
            R.ed.cat, R.ed.actStart = i, 0
            R.ed.mode = i == #catNames and "text" or "action"
            R.RefreshEditor()
        end)
        b:SetPoint("TOPLEFT", ((i - 1) % 4) * 93, -math.floor((i - 1) / 4) * 22)
        e.cats[i] = b
    end
    local a = CreateFrame("Frame", nil, e.panel)
    a:SetAllPoints()
    e.modes.action = a
    a.tiles = {}
    for i = 1, 18 do
        local t = Tile(a, 36, function(self) local c = self.choice
            local text = c.a == "TEXT"
            local group = c.a == "FLYOUT" or c.a == "PETBAR" or c.a == "ITEM"
            R.Commit({a = c.a, macro = c.macro, spell = c.spell, name = c.label, text = c.text, flyout = c.flyout, slot = c.slot,
                uid = c.uid, item = c.item, label = (text or group) and c.label or nil,
                icon = (text or c.a == "FLYOUT" or c.a == "ITEM") and c.icon or nil}) end)
        t:SetPoint("TOPLEFT", 14 + ((i - 1) % 6) * 62, -54 - math.floor((i - 1) / 6) * 56)
        a.tiles[i] = t
    end
    a.prev = Push(a, 30, 22, "<", function()
        R.ed.actStart = math.max(0, R.ed.actStart - 18)
        R.RefreshEditor()
    end)
    a.prev:SetPoint("TOPLEFT", 0, -224)
    a.info = Text(a, "GameFontHighlightSmall")
    a.info:SetPoint("LEFT", a.prev, "RIGHT", 8, 0)
    a.next = Push(a, 30, 22, ">", function()
        R.ed.actStart = R.ed.actStart + 18
        R.RefreshEditor()
    end)
    a.next:SetPoint("LEFT", a.prev, "RIGHT", 70, 0)
    local function Cancel(parent)
        local b = Push(parent, 90, 22, "Annuler", function()
            R.ed.adding, R.ed.holdPick, R.ed.mode = nil, nil, "props"
            R.RefreshEditor()
        end)
        b:SetPoint("TOPRIGHT", 0, -224)
        return b
    end
    Cancel(a)

    local x = CreateFrame("Frame", nil, e.panel)
    x:SetAllPoints()
    e.modes.text = x
    x.help = Text(x, "GameFontHighlightSmall", "Une commande par ligne, par exemple : /cast Tir des arcanes")
    x.help:SetPoint("TOPLEFT", 0, -50)
    x.box = CreateFrame("EditBox", nil, x, "BackdropTemplate")
    x.box:SetMultiLine(true)
    x.box:SetAutoFocus(false)
    x.box:SetFontObject(ChatFontNormal)
    x.box:SetMaxLetters(255)
    x.box:SetSize(372, 96)
    x.box:SetPoint("TOPLEFT", 0, -68)
    x.box:SetTextInsets(6, 6, 6, 6)
    x.box:SetBackdrop({bgFile = WHITE, edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 10,
        insets = {left = 2, right = 2, top = 2, bottom = 2}})
    x.box:SetBackdropColor(0, 0, 0, .6)
    x.box:SetBackdropBorderColor(1, .82, .32, .6)
    x.box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    x.nameLabel = Text(x, "GameFontNormalSmall", "Nom")
    x.nameLabel:SetPoint("TOPLEFT", 0, -180)
    x.name = Input(x, 150, function() end)
    x.name:SetPoint("TOPLEFT", 40, -174)
    x.ok = Push(x, 90, 24, "Valider", function()
        local text = x.box:GetText() or ""
        if text:gsub("%s", "") == "" then Say("écris d'abord ta macro.") return end
        local name = x.name:GetText() or ""
        x.box:ClearFocus()
        x.name:ClearFocus()
        R.Commit({a = "TEXT", text = text, label = name ~= "" and name or nil})
    end)
    x.ok:SetPoint("TOPRIGHT", 0, -174)
    Cancel(x)

    -- Toutes les icônes du jeu, par pages.
    local g = CreateFrame("Frame", nil, e.panel)
    g:SetAllPoints()
    e.modes.icon = g
    g.tiles = {}
    for i = 1, 45 do
        local t = Tile(g, 34, function(self)
            R.ed.mode = "props"
            R.Set("icon", self.value)
        end)
        t:SetPoint("TOPLEFT", ((i - 1) % 9) * 41, -math.floor((i - 1) / 9) * 42)
        g.tiles[i] = t
    end
    local function Jump(step)
        return function()
            R.ed.iconStart = math.max(0, (R.ed.iconStart or 0) + step)
            R.RefreshEditor()
        end
    end
    g.first = Push(g, 34, 22, "<<", Jump(-450))
    g.first:SetPoint("TOPLEFT", 0, -224)
    g.prev = Push(g, 30, 22, "<", Jump(-45))
    g.prev:SetPoint("LEFT", g.first, "RIGHT", 4, 0)
    g.info = Text(g, "GameFontHighlightSmall")
    g.info:SetPoint("LEFT", g.prev, "RIGHT", 6, 0)
    g.next = Push(g, 30, 22, ">", Jump(45))
    g.next:SetPoint("LEFT", g.prev, "RIGHT", 76, 0)
    g.last = Push(g, 34, 22, ">>", Jump(450))
    g.last:SetPoint("LEFT", g.next, "RIGHT", 4, 0)
    Cancel(g)

    -- Réglages généraux, en bas.
    local sizeLabel = Text(e, "GameFontNormalSmall", "Taille")
    sizeLabel:SetPoint("BOTTOMLEFT", 16, 22)
    e.minus = Push(e, 26, 22, "-", function()
        R.cfg.scale = math.max(.5, (R.cfg.scale or 1) - .1)
        R.Apply()
    end)
    e.minus:SetPoint("LEFT", sizeLabel, "RIGHT", 6, 0)
    e.size = Text(e, "GameFontHighlightSmall", "100%")
    e.size:SetWidth(40)
    e.size:SetPoint("LEFT", e.minus, "RIGHT", 2, 0)
    e.plus = Push(e, 26, 22, "+", function()
        R.cfg.scale = math.min(2, (R.cfg.scale or 1) + .1)
        R.Apply()
    end)
    e.plus:SetPoint("LEFT", e.size, "RIGHT", 2, 0)
    e.shape = Push(e, 116, 22, "", function()
        R.cfg.shape = R.cfg.shape == "square" and "round" or "square"
        R.Apply()
    end)
    e.shape:SetPoint("LEFT", e.plus, "RIGHT", 12, 0)
    e.labels = Push(e, 96, 22, "", function()
        R.cfg.labels = not R.cfg.labels
        R.Apply()
    end)
    e.labels:SetPoint("LEFT", e.shape, "RIGHT", 6, 0)
    e.open = Push(e, 140, 22, "", function()
        local order = R.opts.fixed and {"key", "center", "fixed"} or {"key", "center"}
        local nextMode = order[1]
        for i, mode in ipairs(order) do
            if mode == R.cfg.open then nextMode = order[i % #order + 1] end
        end
        R.cfg.open = nextMode
        R.Apply()
    end)
    e.open:SetPoint("LEFT", e.labels, "RIGHT", 6, 0)
    e.reset = Push(e, 104, 22, "Tout remettre", function(self)
        Arm(self, "Tout remettre", function()
            StreamingTouchDB[R.opts.db] = nil
            R.Config()
            R.ed = {kind = "page", page = 1, mode = "props", cat = 1, actStart = 0, iconStart = 0}
            R.Apply()
        end)
    end)
    e.reset:SetPoint("LEFT", e.open, "RIGHT", 6, 0)
end

function R.RefreshProps()
    local p = R.editor.modes.props
    local cfg, ed = R.cfg, R.ed
    local kind, t, page = R.Target()
    local icon, color, shape = R.Get("icon"), R.Get("color"), R.Get("shape")
    local shown = color or (page and page.color) or "or"
    if kind == "key" then
        p.title:SetText("Bouton " .. R.opts.label)
        p.sub:SetText("Appui long : cet éditeur. Glisse-le pour le déplacer.")
    elseif kind == "page" then
        p.title:SetText(t.name or "Page")
        p.sub:SetText("Page " .. ed.page .. " sur " .. #cfg.pages .. ". Touche un bouton à gauche pour le modifier.")
    else
        p.title:SetText((R.Resolve(t)))
        p.sub:SetText(R.Describe(t) .. (t.hold and ("  ·  maintien : " .. R.HoldName(t.hold)) or ""))
    end
    R.Paint(p.preview, 48, icon, shown, kind == "page" and cfg.shape or shape or cfg.shape, "")
    p.change:SetShown(kind == "item")
    local list = R.Suggestions(kind, t)
    for i, s in ipairs(p.sugg) do
        local v = list[i]
        if v then
            s.value = v
            R.Paint(s, 34, v, "aucun", "square", "")
            s.glow:SetShown(v == icon)
            s:Show()
        else
            s:Hide()
        end
    end
    for _, s in ipairs(p.swatches) do s.sel:SetShown(s.key == shown) end
    local hasShape = kind ~= "page"
    for _, w in ipairs({p.shapeLabel, p.round, p.square, p.auto}) do w:SetShown(hasShape) end
    p.round:SetEnabled(shape ~= "round")
    p.square:SetEnabled(shape ~= "square")
    p.auto:SetEnabled(shape ~= nil)
    local hasName = kind ~= "key"
    for _, w in ipairs({p.nameLabel, p.name, p.nameOk}) do w:SetShown(hasName) end
    p.nameReset:SetShown(kind == "item")
    if hasName and not p.name:HasFocus() then p.name:SetText(R.Get("label") or "") end
    p.pageRow:SetShown(kind == "page")
    local petEntry = kind == "item" and R.PetSlotFor and R.PetSlotFor(t)
    local holdable = kind == "item" and (t.a == "SPELL" or t.a == "MACRO" or t.a == "TEXT" or t.a == "ITEM")
        and not (petEntry and petEntry.allowed and not petEntry.token) and true or false
    p.holdRow:SetShown(holdable)
    if holdable then
        p.holdPick:SetText(t.hold and R.HoldName(t.hold) or "Choisir…")
        p.holdClear:SetEnabled(t.hold ~= nil)
    end
    p.hint:SetText(R.PropsHint(kind, t, holdable))
    local roles = kind == "page" and R.opts.fixed and true or false
    for _, b in ipairs(p.roles or {}) do
        b:SetShown(roles)
        if roles then b:SetText(b.text0 .. (t[b.key] and " : oui" or " : non")) end
    end
    if p.forme then
        p.forme:SetShown(roles)
        if roles then p.forme:SetText("Posture / forme : " .. R.FormName(t.forme)) end
        p.hint:ClearAllPoints()
        p.hint:SetPoint("TOPLEFT", 0, roles and -284 or -252)
    end
end

-- CH : une page prend (ou perd) un rôle ; une seule page par rôle.
-- Réglages conseillés, appliqués une seule fois : la couche 2 jamais sur la page du combat
-- (sinon « Mêlée »), et un second sort au maintien pour les sorts qui vont par deux.
local FOLLOW = {a = "TEXT", text = "/petfollow", label = "Suivre", icon = "Interface\\Icons\\Ability_Tracking"}
R.HOLD_PAIRS = {
    [3044] = {a = "SPELL", spell = 19434},   -- Tir des Arcanes : Visée
    [1978] = {a = "SPELL", spell = 3043},    -- Morsure de serpent : Piqûre de scorpide
    [2643] = {a = "SPELL", spell = 1510},    -- Flèches multiples : Salve
    [5116] = {a = "SPELL", spell = 5384},    -- Trait de choc : Feindre la mort
    [2973] = {a = "SPELL", spell = 1495},    -- Attaque du raptor : Morsure de la mangouste
    [2974] = {a = "SPELL", spell = 781},     -- Coupure d'ailes : Désengagement
    [19306] = {a = "SPELL", spell = 19263},  -- Contre-attaque : Dissuasion
    [136] = {a = "SPELL", spell = 6991},     -- Guérison du familier : Nourrir le familier
    [3111] = {a = "SPELL", spell = 6991},
    [883] = {a = "SPELL", spell = 2641},     -- Appel du familier : Renvoyer le familier
    [982] = {a = "SPELL", spell = 136},      -- Ressusciter le familier : Guérison du familier
    [1499] = {a = "SPELL", spell = 13809},   -- Piège givrant : Piège de givre
    [13795] = {a = "SPELL", spell = 13813},  -- Piège d'immolation : Piège explosif
    -- 3.45 : les autres classes.
    [78] = {a = "SPELL", spell = 845},       -- Guerrier : Frappe héroïque : Enchaînement
    [772] = {a = "SPELL", spell = 1715},     -- Pourfendre : Brise-genou
    [100] = {a = "SPELL", spell = 20252},    -- Charge : Interception
    [6343] = {a = "SPELL", spell = 1160},    -- Coup de tonnerre : Cri démoralisant
    [6673] = {a = "SPELL", spell = 2687},    -- Cri de guerre : Rage sanguinaire
    [7384] = {a = "SPELL", spell = 5308},    -- Fulgurance : Exécution
    [2565] = {a = "SPELL", spell = 72},      -- Maîtrise du blocage : Coup de bouclier
    [7386] = {a = "SPELL", spell = 355},     -- Fracasser armure : Provocation
    [23881] = {a = "SPELL", spell = 1680},   -- Sanguinaire : Tourbillon
    [116] = {a = "SPELL", spell = 122},      -- Mage : Éclair de givre : Nova de givre
    [133] = {a = "SPELL", spell = 2136},     -- Boule de feu : Trait de feu
    [5143] = {a = "SPELL", spell = 1449},    -- Projectiles des arcanes : Explosion des arcanes
    [118] = {a = "SPELL", spell = 2139},     -- Métamorphose : Contresort
    [168] = {a = "SPELL", spell = 1459},     -- Armure de givre : Intelligence des arcanes
    [120] = {a = "SPELL", spell = 10},       -- Cône de froid : Blizzard
    [5504] = {a = "SPELL", spell = 587},     -- Invocation d'eau : Invocation de nourriture
    [585] = {a = "SPELL", spell = 14914},    -- Prêtre : Châtiment : Flammes sacrées
    [2050] = {a = "SPELL", spell = 2054},    -- Soins inférieurs : Soins
    [2061] = {a = "SPELL", spell = 139},     -- Soins rapides : Rénovation
    [17] = {a = "SPELL", spell = 1243},      -- Mot de pouvoir : Bouclier : Robustesse
    [589] = {a = "SPELL", spell = 8092},     -- Mot de l'ombre : Douleur : Attaque mentale
    [8122] = {a = "SPELL", spell = 586},     -- Cri psychique : Oubli
    [588] = {a = "SPELL", spell = 527},      -- Feu intérieur : Dissipation de la magie
    [1752] = {a = "SPELL", spell = 2098},    -- Voleur : Attaque pernicieuse : Éviscération
    [53] = {a = "SPELL", spell = 8676},      -- Attaque sournoise : Embuscade
    [1776] = {a = "SPELL", spell = 1766},    -- Suriner : Coup de pied
    [6770] = {a = "SPELL", spell = 1833},    -- Assommer : Coup bas
    [408] = {a = "SPELL", spell = 5171},     -- Aiguillon perfide : Débiter
    [2983] = {a = "SPELL", spell = 5277},    -- Sprint : Évasion
    [1784] = {a = "SPELL", spell = 1856},    -- Camouflage : Disparition
    [703] = {a = "SPELL", spell = 1943},     -- Garrot : Rupture
    [5176] = {a = "SPELL", spell = 8921},    -- Druide : Colère : Éclat lunaire
    [5185] = {a = "SPELL", spell = 774},     -- Toucher guérisseur : Récupération
    [339] = {a = "SPELL", spell = 2637},     -- Sarments : Hibernation
    [1126] = {a = "SPELL", spell = 467},     -- Marque du fauve : Épines
    [6807] = {a = "SPELL", spell = 779},     -- Mutiler : Balayage
    [1082] = {a = "SPELL", spell = 1079},    -- Griffe : Déchirure
    [1822] = {a = "SPELL", spell = 22568},   -- Griffure : Morsure féroce
    [5487] = {a = "SPELL", spell = 768},     -- Forme d'ours : Forme de félin
    [21084] = {a = "SPELL", spell = 20271},  -- Paladin : Sceau de piété : Jugement
    [635] = {a = "SPELL", spell = 19750},    -- Lumière sacrée : Éclair lumineux
    [19740] = {a = "SPELL", spell = 19742},  -- Bénédiction de puissance : Bénédiction de sagesse
    [498] = {a = "SPELL", spell = 633},      -- Protection divine : Imposition des mains
    [465] = {a = "SPELL", spell = 7294},     -- Aura de dévotion : Aura de vindicte
    [403] = {a = "SPELL", spell = 421},      -- Chaman : Éclair : Chaîne d'éclairs
    [8042] = {a = "SPELL", spell = 8056},    -- Horion de terre : Horion de givre
    [8050] = {a = "SPELL", spell = 370},     -- Horion de flammes : Purge
    [331] = {a = "SPELL", spell = 8004},     -- Vague de soins : Vague de soins inférieurs
    [8017] = {a = "SPELL", spell = 8232},    -- Arme Croque-roc : Arme Furie-des-vents
    [324] = {a = "SPELL", spell = 2645},     -- Bouclier de foudre : Loup fantôme
    [3599] = {a = "SPELL", spell = 1535},    -- Totem incendiaire : Totem Nova de feu
    [5394] = {a = "SPELL", spell = 5675},    -- Totem guérisseur : Totem Fontaine de mana
    [686] = {a = "SPELL", spell = 348},      -- Démoniste : Trait de l'ombre : Immolation
    [172] = {a = "SPELL", spell = 980},      -- Corruption : Malédiction d'agonie
    [5782] = {a = "SPELL", spell = 5484},    -- Peur : Hurlement de terreur
    [689] = {a = "SPELL", spell = 1120},     -- Drain de vie : Siphon d'âme
    [687] = {a = "SPELL", spell = 755},      -- Peau de démon : Captation de vie
    [702] = {a = "SPELL", spell = 704},      -- Malédiction de faiblesse : Malédiction de témérité
    [6201] = {a = "SPELL", spell = 693},     -- Pierre de soins : Pierre d'âme
    ["/petattack"] = FOLLOW,                 -- Familier : attaque / revient
    ["/petstay"] = FOLLOW,
    ["/petdefensive"] = {a = "TEXT", text = "/petpassive", label = "Passif", icon = "Interface\\Icons\\Ability_Seal"},
}
-- 3.45 : les paires par nom du sort (n'importe quel rang), et leur pose (une fois, puis à chaque sort appris).
function R.PairFor(item)
    if type(item) ~= "table" then return end
    if item.a == "TEXT" then return R.HOLD_PAIRS[string.lower(item.text or "")] end
    if item.a ~= "SPELL" then return end
    if R.HOLD_PAIRS[item.spell] then return R.HOLD_PAIRS[item.spell] end
    if not R.pairNames then
        R.pairNames = {}
        for k, v in pairs(R.HOLD_PAIRS) do
            if type(k) == "number" then
                local n = SpellName(k)
                if n then R.pairNames[n] = v end
            end
        end
    end
    local n = SpellName(item.spell) or item.label
    return n and R.pairNames[n]
end
function R.UsedNames(cfg)
    local used = {}
    local function add(it)
        if type(it) ~= "table" then return end
        if it.a == "SPELL" then
            local n = SpellName(it.spell) or it.label
            if n then used[n] = true end
        end
        add(it.hold)
    end
    for _, pg in ipairs(cfg.pages or {}) do
        for _, it in ipairs(pg.items or {}) do add(it) end
    end
    local Q = addon.barre
    for _, it in ipairs((Q and Q.Config and Q.Config().items) or {}) do add(it) end
    return used
end
function R.FillHolds(cfg)
    local used = R.UsedNames(cfg)
    local n = 0
    for _, pg in ipairs(cfg.pages or {}) do
        for _, item in ipairs(pg.items or {}) do
            local pair = not item.hold and R.PairFor(item)
            local pname = pair and pair.a == "SPELL" and SpellName(pair.spell)
            if pair and (pair.a ~= "SPELL" or (pname and not used[pname])) then
                item.hold = {}
                for k, v in pairs(pair) do item.hold[k] = v end
                if pname then used[pname] = true end
                n = n + 1
            end
        end
    end
    return n
end
function R.SuggestSetup(cfg)
    local pages = cfg.pages
    local layer, combat
    for p, pg in ipairs(pages) do
        if pg.layer and not layer then layer = p end
        if pg.combat and not combat then combat = p end
    end
    if not layer or layer == combat then
        local pick
        for p, pg in ipairs(pages) do
            if p ~= combat and #pg.items > 0 then
                if pg.name == "Mêlée" then
                    pick = p
                    break
                end
                pick = pick or p
            end
        end
        for _, pg in ipairs(pages) do pg.layer = nil end
        if pick then pages[pick].layer = true end
    end
    for _, pg in ipairs(pages) do
        for _, item in ipairs(pg.items) do
            local key = (item.a == "SPELL" and item.spell) or (item.a == "TEXT" and string.lower(item.text or ""))
            local pair = key and not item.hold and R.HOLD_PAIRS[key]
            if pair then
                item.hold = {}
                for k, v in pairs(pair) do item.hold[k] = v end
            end
        end
    end
end

-- Menu rond : une page vide « Page N » (créée avec « + Page ») reçoit les postures, une seule fois.
R.POSTURES = {"E_SIT", "E_STAND", "E_KNEEL", "E_SLEEP", "E_DEAD", "E_SHEATH", "S_MOUNT"}
function R.FillPostures(cfg)
    for _, page in ipairs(cfg.pages) do
        if page.name == "Postures" then return end
    end
    for p = #cfg.pages, 1, -1 do
        local page = cfg.pages[p]
        if #page.items == 0 and string.match(page.name or "", "^Page %d+$") then
            page.name = "Postures"
            if page.icon == I("INV_Misc_Gem_Variety_01") then page.icon = I("Spell_Nature_Tranquility") end
            for _, k in ipairs(R.POSTURES) do page.items[#page.items + 1] = {a = k} end
            return
        end
    end
end

-- Sous-menu : un bouton qui ouvre une bulle avec les boutons d'une autre page (comme les aspects).
-- La page garde un numéro à elle : on peut la renommer ou la déplacer, le sous-menu la suit.
function R.PageUid(page, cfg)
    cfg = cfg or R.cfg
    if not page.uid then
        local top = cfg.uidNext or 0
        for _, pg in ipairs(cfg.pages) do top = math.max(top, pg.uid or 0) end
        cfg.uidNext = top + 1
        page.uid = cfg.uidNext
    end
    return page.uid
end
function R.GroupPage(item)
    if not item.uid or not R.cfg then return end
    for p, pg in ipairs(R.cfg.pages) do
        if pg.uid == item.uid then return pg, p end
    end
end
-- Ce que montre la bulle : sorts appris, macros, ordres et cases du familier (pas de groupe dans un groupe).
function R.GroupEntries(item)
    local list = {}
    local page = R.GroupPage(item)
    if not page then return list end
    for _, sub in ipairs(page.items) do
        local kind = sub.a
        if (kind == "SPELL" or kind == "TEXT" or kind == "MACRO" or kind == "PETACTION") and R.Known(sub) then
            list[#list + 1] = sub
        end
    end
    return list
end
-- Éditeur, catégorie « Sous-menus » : les autres pages.
function R.PageChoices()
    local list = {}
    for p, pg in ipairs(R.cfg.pages) do
        if p ~= R.ed.page and #pg.items > 0 then
            list[#list + 1] = {a = "GROUP", uid = R.PageUid(pg), label = pg.name or ("Page " .. p), icon = I(pg.icon)}
        end
    end
    return list
end
-- Réglage conseillé (une fois) : « Familier » et « Pièges » en sous-menus sur la page du combat.
-- Page pleine : on retire d'abord les sorts déjà au maintien d'un autre bouton (pas encore appris d'abord).
function R.SuggestGroups(cfg)
    local pages = cfg.pages
    local home
    for _, pg in ipairs(pages) do
        if pg.combat then
            home = pg
            break
        end
    end
    home = home or pages[1]
    if not home then return end
    local add = {}
    for _, name in ipairs({"Familier", "Pièges"}) do
        for _, pg in ipairs(pages) do
            if pg.name == name and pg ~= home and #pg.items > 0 then
                local uid, have = R.PageUid(pg, cfg), false
                for _, it in ipairs(home.items) do
                    if it.a == "GROUP" and it.uid == uid then have = true end
                end
                if not have then add[#add + 1] = {a = "GROUP", uid = uid} end
                break
            end
        end
    end
    if #add == 0 then return end
    local held = {}
    for _, it in ipairs(home.items) do
        if it.hold and it.hold.a == "SPELL" then held[it.hold.spell] = true end
    end
    for pass = 1, 2 do
        for i = #home.items, 1, -1 do
            if #home.items + #add <= R.MAXITEMS then break end
            local it = home.items[i]
            if it.a == "SPELL" and held[it.spell] and not it.hold and (pass == 2 or not R.Known(it)) then
                table.remove(home.items, i)
            end
        end
    end
    local at = #home.items + 1
    for i, it in ipairs(home.items) do
        if it.a == "FLYOUT" then at = i + 1 end
    end
    for _, g in ipairs(add) do
        if #home.items >= R.MAXITEMS then break end
        table.insert(home.items, at, g)
        at = at + 1
    end
end

-- Rôle de chaque page : la première qui l'a.
function R.PageRoles()
    local roles = {}
    for p, pg in ipairs(R.cfg.pages) do
        for _, k in ipairs({"layer", "combat", "peace"}) do
            if pg[k] and not roles[k] then roles[k] = p end
        end
    end
    return roles
end

function R.PropsHint(kind, t, holdable)
    local pages = R.cfg.pages
    if kind == "page" and not R.opts.fixed then return "" end
    if kind == "page" then
        local roles = R.PageRoles()
        local function Name(k)
            local p = roles[k]
            return p and (pages[p].name or ("Page " .. p)) or "aucune"
        end
        local text = "|cffffd25aCouche 2 : " .. Name("layer") .. "   ·   En combat : " .. Name("combat")
            .. "   ·   Hors combat : " .. Name("peace") .. "|r\n"
        if roles.layer and roles.layer == roles.combat then
            return text .. "|cffff6060Couche 2 et En combat sont la même page : en combat, maintenir Couche 2 ne change rien."
                .. " Touche une autre page en haut, puis « Couche 2 ».|r"
        end
        return text .. "|cffb0b0b0Ces pages viennent toutes seules (Couche 2 maintenue, combat, forme prise).|r"
    end
    if kind == "item" and t.a == "GROUP" then
        local page = R.GroupPage(t)
        return "|cffb0b0b0Sous-menu : les boutons de la page « " .. (page and page.name or "?")
            .. " ». Pour les changer, touche cette page en haut.|r"
    end
    if holdable then
        return "|cffb0b0b0Appui : " .. (R.Resolve(t)) .. ".   Maintien (garde le doigt ½ seconde) : "
            .. (t.hold and (R.HoldName(t.hold) .. (R.Known(t.hold) and "" or " (pas encore appris)"))
                or "rien pour l'instant, touche « Choisir »") .. ".|r"
    end
    return ""
end

function R.TogglePageRole(key)
    local page = R.cfg and R.cfg.pages[R.ed.page]
    if not page then return end
    local on = not page[key]
    if on and ((key == "layer" and page.combat) or (key == "combat" and page.layer)) then
        Say(key == "layer" and "cette page est déjà « En combat » : mets la Couche 2 sur une autre page."
            or "cette page est déjà la « Couche 2 » : mets En combat sur une autre page.")
        return
    end
    for _, pg in ipairs(R.cfg.pages) do pg[key] = nil end
    page[key] = on or nil
    R.Apply()
end

function R.RefreshActions()
    local a, ed = R.editor.modes.action, R.ed
    local list = R.ActionChoices(ed.cat)
    if ed.actStart >= #list then ed.actStart = 0 end
    for i, t in ipairs(a.tiles) do
        local c = list[ed.actStart + i]
        if c then
            t.choice = c
            R.Paint(t, 36, c.icon, "aucun", "round", c.label)
            t:Show()
        else
            t:Hide()
        end
    end
    if #list == 0 then
        a.info:SetText(R.opts.choices and "Rien ici" or "Aucune macro")
    else
        a.info:SetText((math.floor(ed.actStart / 18) + 1) .. " / " .. math.ceil(#list / 18))
    end
    a.prev:SetEnabled(ed.actStart > 0)
    a.next:SetEnabled(ed.actStart + 18 < #list)
end

function R.RefreshText()
    local x = R.editor.modes.text
    local kind, t = R.Target()
    if x.box:HasFocus() or x.name:HasFocus() then return end
    if not R.ed.adding and kind == "item" and t.a == "TEXT" then
        x.box:SetText(t.text or "")
        x.name:SetText(t.label or "")
    else
        x.box:SetText("")
        x.name:SetText("")
    end
end

function R.RefreshIcons()
    local g, ed = R.editor.modes.icon, R.ed
    local kind, t = R.Target()
    local first = R.Suggestions(kind, t)
    local all = R.AllIcons()
    local total = #first + #all
    local current = R.Get("icon")
    ed.iconStart = math.max(0, math.min(ed.iconStart or 0, math.floor((total - 1) / 45) * 45))
    for i, tile in ipairs(g.tiles) do
        local n = ed.iconStart + i
        local v = n <= #first and first[n] or all[n - #first]
        if v then
            tile.value = I(v)
            R.Paint(tile, 34, v, "aucun", "square", "")
            tile.glow:SetShown(I(v) == current)
            tile:Show()
        else
            tile:Hide()
        end
    end
    g.info:SetText((math.floor(ed.iconStart / 45) + 1) .. " / " .. math.max(1, math.ceil(total / 45)))
    g.prev:SetEnabled(ed.iconStart > 0)
    g.first:SetEnabled(ed.iconStart > 0)
    g.next:SetEnabled(ed.iconStart + 45 < total)
    g.last:SetEnabled(ed.iconStart + 45 < total)
end

function R.RefreshEditor()
    local e, cfg, ed = R.editor, R.cfg, R.ed
    if not e or not e:IsShown() or not cfg then return end
    if ed.mode ~= "action" and ed.mode ~= "text" then ed.holdPick = nil end
    local pages = cfg.pages
    ed.page = math.max(1, math.min(ed.page or 1, #pages))
    local page = pages[ed.page]
    if ed.item and ed.item > #page.items then ed.item = #page.items > 0 and #page.items or nil end
    if ed.kind == "item" and not ed.item then ed.kind = "page" end

    R.Paint(e.keyTab, 34, cfg.keyIcon or R.opts.keyIcon or R.KEYICON, cfg.keyColor or "or", cfg.keyShape or cfg.shape, "")
    e.keyTab.glow:SetShown(ed.kind == "key")
    for i, t in ipairs(e.tabs) do
        local pg = pages[i]
        if pg then
            R.Paint(t, 34, pg.icon, pg.color, cfg.shape, "")
            t.glow:SetShown(i == ed.page and ed.kind ~= "key")
            t:Show()
        else
            t:Hide()
        end
    end
    e.addPage:ClearAllPoints()
    e.addPage:SetPoint("LEFT", e.tabs[math.max(1, #pages)], "RIGHT", 10, 0)
    e.addPage:SetShown(#pages < R.MAXPAGES)

    e.gridTitle:SetText((page.name or "Page") .. " : " .. #page.items .. " / " .. R.MAXITEMS .. " boutons")
    for i, t in ipairs(e.slots) do
        local item = page.items[i]
        if item then
            local label, icon = R.Resolve(item)
            R.Paint(t, 44, icon, item.color or page.color, item.shape or cfg.shape, label)
            t.glow:SetShown(ed.kind == "item" and ed.item == i)
            t:Show()
        elseif i == #page.items + 1 then
            R.Paint(t, 44, R.PLUS, "aucun", "square", "Ajouter")
            t.glow:SetShown(ed.adding and true or false)
            t:Show()
        else
            t:Hide()
        end
    end
    local onItem = ed.kind == "item" and ed.item ~= nil
    e.left:SetEnabled(onItem and ed.item > 1)
    e.right:SetEnabled(onItem and ed.item < #page.items)
    e.delete:SetEnabled(onItem)

    e.size:SetText(math.floor((cfg.scale or 1) * 100 + .5) .. " %")
    e.shape:SetText(cfg.shape == "square" and "Forme : carrée" or "Forme : ronde")
    e.labels:SetText(cfg.labels and "Noms : oui" or "Noms : non")
    e.open:SetText(cfg.open == "fixed" and "Toujours affiché" or cfg.open == "center" and "Ouvrir : au centre"
        or ("Ouvrir : sur " .. R.opts.label))

    for name, frame in pairs(e.modes) do frame:SetShown(name == ed.mode) end
    e.catBar:SetShown(ed.mode == "action" or ed.mode == "text")
    for i, b in ipairs(e.cats) do b:SetEnabled(i ~= ed.cat or ed.mode ~= (i == #e.cats and "text" or "action")) end
    if ed.mode == "props" then
        R.RefreshProps()
    elseif ed.mode == "action" then
        R.RefreshActions()
    elseif ed.mode == "text" then
        R.RefreshText()
    elseif ed.mode == "icon" then
        R.RefreshIcons()
    end
end

-- L'éditeur logé dans les réglages (/stouch) : sans cadre, sans titre ni croix, sans Échap à lui.
function R.Dock(container)
    if not R.editor then R.BuildEditor() end
    local e = R.editor
    if e.dock == container then return e end
    e.dock = container
    e:SetParent(container)
    e:SetFrameLevel(container:GetFrameLevel() + 1)
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", container, "TOPLEFT", -14, 38)
    e:SetScale(1)
    e:SetBackdropColor(0, 0, 0, 0)
    e:SetBackdropBorderColor(0, 0, 0, 0)
    e:EnableMouse(false)
    e:SetMovable(false)
    for _, w in ipairs({e.titleText, e.closeButton, e.skinButton}) do w:Hide() end
    local name = "StreamingTouchRingEditor" .. R.opts.suffix
    for i, special in ipairs(UISpecialFrames) do
        if special == name then
            table.remove(UISpecialFrames, i)
            break
        end
    end
    return e
end

function R.OpenEditor()
    if InCombatLockdown() then Say("l'éditeur s'ouvre hors combat.") return end
    R.Config()
    -- Tout se modifie dans les réglages (/stouch), sans fenêtre à part.
    if addon.settings and addon.settings.OpenEdit and addon.settings.OpenEdit(R) then return end
    if not R.editor then R.BuildEditor() end
    if R.ring then R.ring:Hide() end
    local e = R.editor
    e:SetScale(math.min(1, UIParent:GetHeight() * .96 / 440, UIParent:GetWidth() * .96 / 660))
    e:Show()
    R.RefreshEditor()
end

return R
end

-- Le menu rond (fenêtres, cibles, emotes…).
addon.radial = NewRing({db = "ring", off = "radialOff", suffix = "", label = "Menu", what = "menu rond",
    title = "Menu rond — tout se modifie", slash = "STREAMINGTOUCHRING", command = "/strond",
    defaultPos = {.2, .52}, migrate = true, noClose = true, defaults = function() return R.DEFAULT end})

-- Le rond de sorts (aspects, pièges…) : s'ouvre au toucher ou reste toujours affiché.
addon.spells = NewRing({db = "spellRing", off = "spellRingOff", suffix = "Spells", label = "Sorts", what = "rond de sorts",
    title = "Rond de sorts — tout se modifie", slash = "STREAMINGTOUCHSPELLS", command = "/stsorts",
    defaultPos = {.32, .52}, fixed = true, keyIcon = I("Spell_Nature_RavenForm"), defaults = SpellDefaults,
    version = 2, upgrade = SpellUpgrade, hideUnknown = true,
    categoryNames = function()
        local names = {}
        local tabs = SpellTabs(true)
        for _, tab in ipairs(tabs) do names[#names + 1] = tab.name end
        names[#names + 1] = "Macros, sacs"
        -- Sous-menus : une autre page dans une bulle (si la barre a la place : 8 au plus avec « Macro libre »).
        if #tabs + 3 <= 8 then names[#names + 1] = "Sous-menus" end
        return names
    end,
    choices = function(cat)
        local tabs = SpellTabs(true)
        if tabs[cat] then return tabs[cat].list end
        local P = addon.spells
        if cat == #tabs + 1 then
            local list = MacroChoices()
            for _, c in ipairs(BagChoices()) do list[#list + 1] = c end
            if #tabs + 3 > 8 then
                for _, c in ipairs(P.PageChoices()) do list[#list + 1] = c end
            end
            return list
        end
        if cat == #tabs + 2 then return P.PageChoices() end
        return {}
    end})

-- 4.0.0 : les outils partagés avec Divers, Boutons, Reglages et Grimoire (fichiers à part).
addon.U = {WHITE = WHITE, CIRCLE = CIRCLE, DISC = DISC, I = I, Say = Say, Chat = Chat, SpellName = SpellName,
    SpellRange = SpellRange, RoundBox = RoundBox, Capsule = Capsule, CursorItems = CursorItems,
    FlyoutSpells = FlyoutSpells, PetSpells = PetSpells, WalkBook = WalkBook}
