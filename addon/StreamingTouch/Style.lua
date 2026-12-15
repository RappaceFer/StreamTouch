-- Streaming Touch (licence MIT, voir LICENSE.txt).
-- 4.0.1 : le style WoW, défini une seule fois pour tout l'addon.
-- Boutons : le bouton rouge et or du jeu (en trois morceaux : les bouts gardent leur forme, le milieu
-- s'étire) ; activé = vert avec une coche. Texte doré, blanc quand c'est activé.
-- Avant, les boutons étaient dessinés en bleu nuit puis repeints après coup : ils naissent maintenant
-- directement dans le style du jeu.
local _, addon = ...
if not addon or not addon.enabled then return end

local UI = {}
addon.UI = UI
UI.GOLD, UI.WHITE = {1, .82, 0}, {1, 1, 1}
local UP, DOWN, HL = "Interface\\Buttons\\UI-Panel-Button-Up", "Interface\\Buttons\\UI-Panel-Button-Down",
    "Interface\\Buttons\\UI-Panel-Button-Highlight"
local CHECK = "Interface\\Buttons\\UI-CheckBox-Check"

local function Slices(b, height)
    local cap = math.max(6, math.floor(height * 12 / 22 + .5))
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

-- Le bouton du jeu. Mêmes méthodes qu'avant (Paint, Look) : le reste de l'addon ne change pas.
function UI.Button(parent, width, height, text, onClick, icon)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, height)
    Slices(b, height)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    b.text:SetText(text or "")
    b.text:SetShadowOffset(1, -1)
    b.check = b:CreateTexture(nil, "OVERLAY", nil, 3)
    b.check:SetTexture(CHECK)
    b.check:SetSize(22, 22)
    b.check:SetPoint("LEFT", 6, 0)
    b.check:Hide()
    if icon then
        -- Icône ronde au bout gauche.
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetTexture(icon)
        b.icon:SetTexCoord(.08, .92, .08, .92)
        b.icon:SetSize(height - 10, height - 10)
        b.icon:SetPoint("LEFT", 5, 0)
        if b.CreateMaskTexture and addon.CIRCLE then
            local mask = b:CreateMaskTexture()
            mask:SetTexture(addon.CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            mask:SetAllPoints(b.icon)
            b.icon:AddMaskTexture(mask)
        end
        b.text:SetPoint("LEFT", b.icon, "RIGHT", 7, 0)
    else
        b.text:SetPoint("CENTER")
    end
    function b:Look(on, hot, down)
        local file = down and DOWN or UP
        -- 4.0.2 : activé = le même bouton passé en gris puis teinté vert (avant : rouge assombri, peu lisible).
        for _, t in ipairs({self.bl, self.bm, self.br}) do
            t:SetTexture(file)
            t:SetDesaturated(on and true or false)
            if on then t:SetVertexColor(.45, 1, .4) else t:SetVertexColor(1, 1, 1) end
        end
        self.bh:SetAlpha(hot and .35 or 0)
        -- La coche prend la place de l'icône quand le réglage est activé.
        self.check:SetShown(on and true or false)
        if self.icon then self.icon:SetShown(not on) end
    end
    function b:Paint(on)
        self.on = on
        self:Look(on)
        local c = on and UI.WHITE or UI.GOLD
        self.text:SetTextColor(c[1], c[2], c[3])
    end
    b:SetScript("OnMouseDown", function(self) self:Look(self.on, true, true) end)
    b:SetScript("OnMouseUp", function(self) self:Paint(self.on) end)
    b:SetScript("OnEnter", function(self) self:Look(self.on, true) end)
    b:SetScript("OnLeave", function(self) self:Paint(self.on) end)
    b:SetScript("OnClick", onClick)
    -- 4.1.1 : b:SetText / b:GetText marchent comme sur un bouton du jeu ; grisé quand il est désactivé.
    b:SetFontString(b.text)
    b:SetScript("OnDisable", function(self)
        for _, t in ipairs({self.bl, self.bm, self.br}) do t:SetDesaturated(true) t:SetVertexColor(.6, .6, .6) end
        self.check:Hide()
        self.text:SetTextColor(.5, .5, .5)
    end)
    b:SetScript("OnEnable", function(self) self:Paint(self.on) end)
    b:Paint(false)
    return b
end
