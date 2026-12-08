-- ClassTint Art: tint the main action bar art and gryphons (WotLK 3.3.5a).
-- The bar art is mostly gray, so a warm color multiplied over it reads
-- as gold. "Blizzard" puts the original colors back.

local NS = ClassTint

local TINTS = {
    { key = "blizzard", label = "Blizzard", r = 1,    g = 1,    b = 1 },
    { key = "gold",     label = "Gold",     r = 1,    g = 0.80, b = 0.42 },
    { key = "bronze",   label = "Bronze",   r = 0.86, g = 0.60, b = 0.36 },
    { key = "custom",   label = "Custom" },
}

-- Art textures of the main bar and the bars around it. Missing names are
-- skipped, so a renamed or hidden texture can't cause an error.
local ART = {
    "MainMenuBarLeftEndCap", "MainMenuBarRightEndCap",
    "MainMenuBarTexture0", "MainMenuBarTexture1", "MainMenuBarTexture2", "MainMenuBarTexture3",
    "MainMenuXPBarTexture0", "MainMenuXPBarTexture1", "MainMenuXPBarTexture2", "MainMenuXPBarTexture3",
    "MainMenuMaxLevelBar0", "MainMenuMaxLevelBar1", "MainMenuMaxLevelBar2", "MainMenuMaxLevelBar3",
    "ReputationWatchBarTexture0", "ReputationWatchBarTexture1",
    "ReputationWatchBarTexture2", "ReputationWatchBarTexture3",
    "ReputationXPBarTexture0", "ReputationXPBarTexture1",
    "ReputationXPBarTexture2", "ReputationXPBarTexture3",
    "BonusActionBarTexture0", "BonusActionBarTexture1",
    "ShapeshiftBarLeft", "ShapeshiftBarMiddle", "ShapeshiftBarRight",
    "PossessBackground1", "PossessBackground2",
}

local function A()
    local db = ClassTintDB
    if type(db.art) ~= "table" then db.art = {} end
    local a = db.art
    if a.tint == nil then a.tint = "gold" end
    if type(a.custom) ~= "table" then a.custom = { r = 1, g = 0.8, b = 0.42 } end
    return a
end

local function TintColor()
    local a = A()
    if a.tint == "custom" then return a.custom.r, a.custom.g, a.custom.b end
    for _, t in ipairs(TINTS) do
        if t.key == a.tint then return t.r, t.g, t.b end
    end
    return 1, 1, 1
end

local function ApplyArt()
    local r, g, b = TintColor()
    for _, name in ipairs(ART) do
        local tex = _G[name]
        if tex and tex.SetVertexColor then tex:SetVertexColor(r, g, b) end
    end
end
NS.ApplyArt = ApplyArt

local function PickCustomColor(onDone)
    local a = A()
    local old = { r = a.custom.r, g = a.custom.g, b = a.custom.b }
    local function set(r, g, b)
        a.custom.r, a.custom.g, a.custom.b = r, g, b
        a.tint = "custom"
        ApplyArt()
        if onDone then onDone() end
    end
    ColorPickerFrame.hasOpacity = false
    ColorPickerFrame.previousValues = old
    ColorPickerFrame.func = function() set(ColorPickerFrame:GetColorRGB()) end
    ColorPickerFrame.cancelFunc = function(prev)
        prev = prev or old
        set(prev.r, prev.g, prev.b)
    end
    ColorPickerFrame:SetColorRGB(old.r, old.g, old.b)
    ColorPickerFrame:Hide() -- re-show so it picks up the new settings
    ColorPickerFrame:Show()
end

------------------------------------------------------------------------
-- Options sub-panel (Interface > AddOns > ClassTint > Action bars)
------------------------------------------------------------------------

local function CreateArtPanel()
    local panel = CreateFrame("Frame", "ClassTintArtOptions", UIParent)
    panel.name = "Action bars"
    panel.parent = "ClassTint"
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ClassTint - Action bars")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Color for the action bar art, the XP bar border and the gryphons.")

    local radios = {}
    local function refresh()
        local cur = A().tint
        for key, r in pairs(radios) do r:SetChecked(key == cur) end
    end

    local y = -64
    for i, t in ipairs(TINTS) do
        local r = CreateFrame("CheckButton", "ClassTintArtRadio" .. i, panel, "UIRadioButtonTemplate")
        r:SetPoint("TOPLEFT", 20, y)
        _G[r:GetName() .. "Text"]:SetText(t.label)
        local key = t.key
        r:SetScript("OnClick", function()
            if key == "custom" then
                PickCustomColor(refresh)
            else
                A().tint = key
                ApplyArt()
            end
            refresh()
        end)
        radios[key] = r
        y = y - 24
    end

    local swatch = CreateFrame("Button", "ClassTintArtPick", panel, "UIPanelButtonTemplate")
    swatch:SetWidth(110)
    swatch:SetHeight(22)
    swatch:SetPoint("LEFT", radios.custom, "RIGHT", 70, 0)
    swatch:SetText("Pick color")
    swatch:SetScript("OnClick", function() PickCustomColor(refresh) end)

    panel:SetScript("OnShow", refresh)
    InterfaceOptions_AddCategory(panel)
end

------------------------------------------------------------------------
-- Slash command and startup
------------------------------------------------------------------------

NS.slash.bars = function(a)
    for _, t in ipairs(TINTS) do
        if t.key == a and a ~= "custom" then
            A().tint = a
            ApplyArt()
            NS.Print("action bar color: " .. t.label)
            return
        end
    end
    if a == "custom" then
        PickCustomColor()
        return
    end
    NS.Print("usage: /ctint bars gold|bronze|blizzard|custom")
end
NS.helpLines[#NS.helpLines + 1] = "/ctint bars gold|bronze|blizzard|custom"

NS.onLoad[#NS.onLoad + 1] = function()
    A()
    CreateArtPanel()
end
NS.onReset = NS.onReset or {}
NS.onReset[#NS.onReset + 1] = function() ApplyArt() end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("UPDATE_BONUS_ACTIONBAR")
ev:RegisterEvent("UPDATE_SHAPESHIFT_FORMS")
ev:SetScript("OnEvent", function()
    if ClassTintDB then ApplyArt() end
end)
