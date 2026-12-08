-- ClassTint Bags: make Bagnon (2.x for 3.3.5a) look like Forever's
-- "Combined Backpack" and give it a sort button. Does nothing if Bagnon
-- isn't loaded; the sorter (/ctint sort) works either way.

local NS = ClassTint

local function B()
    local db = ClassTintDB
    if type(db.bags) ~= "table" then db.bags = {} end
    local b = db.bags
    if b.skin == nil then b.skin = true end
    return b
end

local BG     = { 0.07, 0.055, 0.04, 0.96 }
local BORDER = { 0.62, 0.46, 0.26, 1 }
local SORT_ICON = "Interface\\Icons\\INV_Misc_Bag_10_Blue"

local Bagnon
local skinned = {} -- frame -> true

------------------------------------------------------------------------
-- Look
------------------------------------------------------------------------

local function TitleFor(frameID, player)
    local me = UnitName("player")
    if player and player ~= me then return nil end -- keep Bagnon's "X's Inventory"
    if frameID == "inventory" then return "Combined Backpack" end
    if frameID == "bank" then return "Bank" end
    return nil
end

local function SkinFrame(f)
    if not B().skin then return end
    if not skinned[f] then
        skinned[f] = true

        -- Title band across the top, like Forever's.
        local band = f:CreateTexture(nil, "BORDER")
        band:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
        band:SetPoint("TOPLEFT", 4, -4)
        band:SetPoint("TOPRIGHT", -4, -4)
        band:SetHeight(28)
        band:SetGradientAlpha("VERTICAL", 0.16, 0.11, 0.06, 0.95, 0.30, 0.21, 0.11, 0.95)
        local line = f:CreateTexture(nil, "BORDER")
        line:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")
        line:SetPoint("TOPLEFT", band, "BOTTOMLEFT", 0, 0)
        line:SetPoint("TOPRIGHT", band, "BOTTOMRIGHT", 0, 0)
        line:SetHeight(1)
        line:SetVertexColor(BORDER[1], BORDER[2], BORDER[3], 0.9)
        f.ctBand, f.ctLine = band, line

    end

    f:SetBackdropColor(BG[1], BG[2], BG[3], BG[4])
    f:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], BORDER[4])
    f.ctBand:Show()
    f.ctLine:Show()
end

local function UnskinFrame(f)
    if not skinned[f] then return end
    f.ctBand:Hide()
    f.ctLine:Hide()
    -- Let Bagnon put its own colors back.
    if f.UpdateBackdrop then f:UpdateBackdrop() end
    if f.UpdateBackdropBorder then f:UpdateBackdropBorder() end
end

------------------------------------------------------------------------
-- Sort button
------------------------------------------------------------------------

local sortButtons = {}

local function UpdateSortButtonState()
    for _, b in pairs(sortButtons) do
        if NS.IsSorting and NS.IsSorting() then
            b.icon:SetVertexColor(0.5, 1, 0.5)
        else
            b.icon:SetVertexColor(1, 1, 1)
        end
    end
end
NS.OnSortFinished = UpdateSortButtonState

local function GetSortButton(f)
    local b = sortButtons[f]
    if b then return b end
    b = CreateFrame("Button", nil, f)
    b:SetWidth(20)
    b:SetHeight(20)
    b:RegisterForClicks("LeftButtonUp")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(SORT_ICON)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function()
        local id = f.frameID
        if f.GetSettings and f:GetSettings().GetPlayerFilter then
            local player = f:GetSettings():GetPlayerFilter()
            if player and player ~= UnitName("player") then
                NS.Print("you can only sort your own bags.")
                return
            end
        end
        NS.SortBags(id == "bank" and "bank" or "bags")
        UpdateSortButtonState()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Clean up bags")
        GameTooltip:AddLine("Stacks and sorts your items. Click again to stop.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    sortButtons[f] = b
    return b
end

local function PlaceSortButton(f)
    local id = f.frameID
    if id ~= "inventory" and id ~= "bank" then return end
    local b = GetSortButton(f)
    local anchor = (f.HasOptionsToggle and f:HasOptionsToggle() and f.GetOptionsToggle and f:GetOptionsToggle())
        or (f.GetCloseButton and f:GetCloseButton())
    b:ClearAllPoints()
    if anchor then
        b:SetPoint("RIGHT", anchor, "LEFT", -4, 0)
    else
        b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -56, -8)
    end
    b:Show()
    -- Keep the title from running under the button.
    local title = f.GetTitleFrame and f:GetTitleFrame()
    if title then title:SetPoint("RIGHT", b, "LEFT", -4, 0) end
end

------------------------------------------------------------------------
-- Hooks into Bagnon
------------------------------------------------------------------------

local function Restyle(f)
    if B().skin then SkinFrame(f) else UnskinFrame(f) end
    PlaceSortButton(f)
end

local function RestyleAll()
    if not Bagnon then return end
    for i = 1, 4 do
        local f = _G["BagnonFrame" .. (i == 1 and "inventory" or i == 2 and "bank" or i == 3 and "keys" or "guildbank")]
        if f then
            Restyle(f)
            local title = f.GetTitleFrame and f:GetTitleFrame()
            if title and title.UpdateText then title:UpdateText() end
        end
    end
end
NS.RestyleBags = RestyleAll

local function HookBagnon()
    local AceAddon = LibStub and LibStub("AceAddon-3.0", true)
    Bagnon = AceAddon and AceAddon:GetAddon("Bagnon", true)
    if not Bagnon or not Bagnon.Frame then return false end

    local Frame = Bagnon.Frame
    hooksecurefunc(Frame, "Layout", function(f) Restyle(f) end)
    if Frame.UpdateBackdrop then
        hooksecurefunc(Frame, "UpdateBackdrop", function(f)
            if B().skin then f:SetBackdropColor(BG[1], BG[2], BG[3], BG[4]) end
        end)
    end
    if Frame.UpdateBackdropBorder then
        hooksecurefunc(Frame, "UpdateBackdropBorder", function(f)
            if B().skin then f:SetBackdropBorderColor(BORDER[1], BORDER[2], BORDER[3], BORDER[4]) end
        end)
    end

    local Title = Bagnon.TitleFrame
    if Title and Title.UpdateText then
        hooksecurefunc(Title, "UpdateText", function(t)
            if not B().skin then
                t:GetFontString():SetJustifyH("LEFT")
                return
            end
            local player = t.GetPlayer and t:GetPlayer()
            local text = TitleFor(t:GetFrameID(), player)
            if text then t:SetText(text) end
            t:GetFontString():SetJustifyH("CENTER")
        end)
    end
    RestyleAll()
    return true
end

------------------------------------------------------------------------
-- Options sub-panel (Interface > AddOns > ClassTint > Bags)
------------------------------------------------------------------------

local function CreateBagOptions()
    local panel = CreateFrame("Frame", "ClassTintBagOptions", UIParent)
    panel.name = "Bags"
    panel.parent = "ClassTint"
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ClassTint - Bags")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Forever-style look for Bagnon, and a clean-up (sort) button.")

    local function Check(name, label, y, get, set)
        local cb = CreateFrame("CheckButton", name, panel, "InterfaceOptionsCheckButtonTemplate")
        cb:SetPoint("TOPLEFT", 16, y)
        _G[name .. "Text"]:SetText(label)
        cb:SetScript("OnClick", function(self)
            set(self:GetChecked() and true or false)
            RestyleAll()
        end)
        cb.refresh = function() cb:SetChecked(get()) end
        return cb
    end
    local c1 = Check("ClassTintBagSkin", "Forever look for Bagnon (dark window, \"Combined Backpack\" title)", -60,
        function() return B().skin end, function(v) B().skin = v end)

    local btn = CreateFrame("Button", "ClassTintBagSortNow", panel, "UIPanelButtonTemplate")
    btn:SetWidth(140)
    btn:SetHeight(22)
    btn:SetPoint("TOPLEFT", 20, -126)
    btn:SetText("Clean up bags now")
    btn:SetScript("OnClick", function() NS.SortBags("bags") end)

    local note = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", 20, -158)
    note:SetWidth(560)
    note:SetJustifyH("LEFT")
    note:SetText("The bag icon at the top of Bagnon's window does the same. At the bank, the bank window's button sorts the bank. Special bags (quivers, soul and herb bags) are left alone.")

    if not Bagnon then
        local warn = panel:CreateFontString(nil, "ARTWORK", "GameFontRedSmall")
        warn:SetPoint("TOPLEFT", 20, -200)
        warn:SetText("Bagnon isn't loaded, so only the sorting works.")
    end

    panel:SetScript("OnShow", function()
        c1.refresh()
    end)
    InterfaceOptions_AddCategory(panel)
end

------------------------------------------------------------------------
-- Startup
------------------------------------------------------------------------

NS.onLoad[#NS.onLoad + 1] = function()
    B()
    HookBagnon()
    CreateBagOptions()
end

NS.slash.bagskin = function()
    B().skin = not B().skin
    RestyleAll()
    NS.Print("Bagnon Forever look: " .. (B().skin and "on" or "off"))
end
NS.helpLines[#NS.helpLines + 1] = "/ctint bagskin  - Forever look for Bagnon on/off"
