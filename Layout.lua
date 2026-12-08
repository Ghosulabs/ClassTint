-- ClassTint Layout: move and resize the default unit frames, show
-- "percent | value" on their bars, and swap the bar texture.
-- WotLK 3.3.5a. Secure frames can only be moved out of combat, so
-- anything asked for during combat is applied when combat ends.

local NS = ClassTint
local Print = function(msg) NS.Print(msg) end

------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------

local MOVABLE = {
    { key = "player", label = "Player", frames = { "PlayerFrame" } },
    { key = "pet",    label = "Pet",    frames = { "PetFrame" } },
    { key = "target", label = "Target", frames = { "TargetFrame" } },
    { key = "focus",  label = "Focus",  frames = { "FocusFrame" } },
    { key = "party",  label = "Party",  frames = { "PartyMemberFrame1", "PartyMemberFrame2",
                                                   "PartyMemberFrame3", "PartyMemberFrame4" } },
}

-- Positions are the frame's center, measured from the bottom middle of
-- the screen, in UI units (at UI scale 1 the screen is 768 units tall).
local FOREVER_POSITIONS = {
    player = { x = -150, y = 230 },
    target = { x =  150, y = 230 },
}

local TEXTURES = {
    { key = "blizzard", label = "Blizzard", path = "Interface\\TargetingFrame\\UI-StatusBar" },
    { key = "smooth",   label = "Smooth",   path = "Interface\\AddOns\\ClassTint\\Media\\Smooth" },
    { key = "flat",     label = "Flat",     path = "Interface\\AddOns\\ClassTint\\Media\\Flat" },
}

local LAYOUT_DEFAULTS = {
    positions = {},
    scale = { player = 1, pet = 1, target = 1, focus = 1, party = 1 },
    barText = true,
    texture = "smooth",
    firstRunDone = false,
}

local function L()
    local db = ClassTintDB
    if type(db.layout) ~= "table" then db.layout = {} end
    local l = db.layout
    for k, v in pairs(LAYOUT_DEFAULTS) do
        if l[k] == nil then
            if type(v) == "table" then
                l[k] = {}
                for k2, v2 in pairs(v) do l[k][k2] = v2 end
            else
                l[k] = v
            end
        end
    end
    for k, v in pairs(LAYOUT_DEFAULTS.scale) do
        if type(l.scale[k]) ~= "number" then l.scale[k] = v end
    end
    return l
end

local function EntryByKey(key)
    for _, e in ipairs(MOVABLE) do
        if e.key == key then return e end
    end
end

------------------------------------------------------------------------
-- Position and scale
------------------------------------------------------------------------

-- Blizzard's own 3.3.5a spots. Hard-coded rather than read at login,
-- because a frame we moved last session comes back already moved.
local BLIZZARD_POINTS = {
    PlayerFrame       = { "TOPLEFT", "UIParent", "TOPLEFT", -19, -4 },
    PetFrame          = { "TOPLEFT", "PlayerFrame", "TOPLEFT", 80, -60 },
    TargetFrame       = { "TOPLEFT", "UIParent", "TOPLEFT", 250, -4 },
    FocusFrame        = { "TOPLEFT", "UIParent", "TOPLEFT", 250, -240 },
    PartyMemberFrame1 = { "TOPLEFT", "UIParent", "TOPLEFT", 10, -160 },
}
local pending = false -- something waits for combat to end

local function RestorePoints(name)
    local f, p = _G[name], BLIZZARD_POINTS[name]
    if not f or not p then return end
    f:ClearAllPoints()
    f:SetPoint(p[1], _G[p[2]], p[3], p[4], p[5])
    if f:IsMovable() then f:SetUserPlaced(false) end
end

local function ApplyEntry(e)
    if InCombatLockdown() then pending = true return end
    local l = L()
    local s = l.scale[e.key] or 1
    -- Leave the scale alone until it's changed, so Blizzard's own
    -- options (like the smaller focus frame) keep working.
    if s ~= 1 or e.scaled then
        e.scaled = true
        for _, name in ipairs(e.frames) do
            local f = _G[name]
            if f then f:SetScale(s) end
        end
    end

    local f = _G[e.frames[1]]
    local pos = l.positions[e.key]
    if f and pos then
        -- Marking the frame as user-placed also stops Blizzard sliding the
        -- player frame back to the corner when you enter a vehicle.
        f:SetMovable(true)
        f:SetUserPlaced(true)
        local k = UIParent:GetEffectiveScale() / f:GetEffectiveScale()
        f:ClearAllPoints()
        f:SetPoint("CENTER", UIParent, "BOTTOM", pos.x * k, pos.y * k)
    end
end

local function ApplyAll()
    if InCombatLockdown() then pending = true return end
    for _, e in ipairs(MOVABLE) do ApplyEntry(e) end
    pending = false
end

-- Put one frame group back where Blizzard had it.
local function ResetEntry(e)
    local l = L()
    l.positions[e.key] = nil
    l.scale[e.key] = 1
    if InCombatLockdown() then pending = true return end
    for _, name in ipairs(e.frames) do
        local f = _G[name]
        if f and e.scaled then f:SetScale(1) end
        if name == e.frames[1] then RestorePoints(name) end
    end
end

local function UseForeverLayout()
    local l = L()
    for _, e in ipairs(MOVABLE) do ResetEntry(e) end
    for key, pos in pairs(FOREVER_POSITIONS) do
        l.positions[key] = { x = pos.x, y = pos.y }
    end
    ApplyAll()
end

local function UseBlizzardLayout()
    for _, e in ipairs(MOVABLE) do ResetEntry(e) end
end

------------------------------------------------------------------------
-- Unlock mode: draggable boxes over each frame
------------------------------------------------------------------------

local movers = {}
local unlocked = false
local lockBar
local SyncMover

local function SavePositionFromMover(e, m)
    local mx, my = m:GetCenter()
    if not mx then return end
    L().positions[e.key] = { x = mx - UIParent:GetWidth() / 2, y = my }
    ApplyEntry(e)
end

local function CreateMover(e)
    local m = CreateFrame("Frame", nil, UIParent)
    m:SetFrameStrata("DIALOG")
    m:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 12,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    m:SetBackdropColor(0.1, 0.5, 1, 0.35)
    m:SetBackdropBorderColor(0.4, 0.8, 1, 1)
    m:EnableMouse(true)
    m:EnableMouseWheel(true)
    m:SetMovable(true)
    m:SetClampedToScreen(true)
    m:RegisterForDrag("LeftButton")

    local text = m:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    text:SetPoint("CENTER")
    m.text = text

    m:SetScript("OnDragStart", function(self) self:StartMoving() end)
    m:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePositionFromMover(e, self)
        SyncMover(e)
    end)
    m:SetScript("OnMouseWheel", function(self, delta)
        local l = L()
        local s = (l.scale[e.key] or 1) + delta * 0.05
        s = math.max(0.5, math.min(2, math.floor(s * 20 + 0.5) / 20))
        -- Keep the frame centered where it is while it grows or shrinks.
        -- (The pet stays attached to the player frame unless dragged.)
        if not l.positions[e.key] and e.key ~= "pet" then SavePositionFromMover(e, self) end
        l.scale[e.key] = s
        ApplyEntry(e)
        SyncMover(e)
        if NS.layoutPanel and NS.layoutPanel:IsShown() then NS.layoutPanel:refresh() end
    end)
    m:SetScript("OnMouseUp", function(self, button)
        if button == "RightButton" then
            ResetEntry(e)
            SyncMover(e)
            Print(e.label .. " frame back to Blizzard's spot.")
        end
    end)
    m:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(e.label)
        GameTooltip:AddLine("Drag to move", 1, 1, 1)
        GameTooltip:AddLine("Mouse wheel to resize", 1, 1, 1)
        GameTooltip:AddLine("Right-click to reset", 1, 1, 1)
        GameTooltip:Show()
    end)
    m:SetScript("OnLeave", function() GameTooltip:Hide() end)

    movers[e.key] = m
    return m
end

function SyncMover(e)
    local m = movers[e.key]
    local f = _G[e.frames[1]]
    if not m or not f then return end
    local rel = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local cx, cy = f:GetCenter()
    m:SetWidth(f:GetWidth() * rel)
    m:SetHeight(f:GetHeight() * rel)
    m:ClearAllPoints()
    if cx then
        m:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx * rel, cy * rel)
    else
        m:SetPoint("CENTER")
    end
    m.text:SetText(string.format("%s  %d%%", e.label, (L().scale[e.key] or 1) * 100 + 0.5))
end

local function CreateLockBar()
    local b = CreateFrame("Frame", nil, UIParent)
    b:SetFrameStrata("DIALOG")
    b:SetWidth(420)
    b:SetHeight(64)
    b:SetPoint("TOP", 0, -120)
    b:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        edgeSize = 24,
        insets = { left = 6, right = 6, top = 6, bottom = 6 },
    })
    local t = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    t:SetPoint("TOP", 0, -14)
    t:SetText("ClassTint: drag frames, mouse wheel to resize, right-click to reset")
    local btn = CreateFrame("Button", "ClassTintLockButton", b, "UIPanelButtonTemplate")
    btn:SetWidth(100)
    btn:SetHeight(22)
    btn:SetPoint("BOTTOM", 0, 10)
    btn:SetText("Lock")
    btn:SetScript("OnClick", function() NS.Lock() end)
    return b
end

function NS.Unlock()
    if InCombatLockdown() then
        Print("can't move frames during combat.")
        return
    end
    unlocked = true
    for _, e in ipairs(MOVABLE) do
        local m = movers[e.key] or CreateMover(e)
        SyncMover(e)
        m:Show()
    end
    lockBar = lockBar or CreateLockBar()
    lockBar:Show()
end

function NS.Lock()
    unlocked = false
    for _, m in pairs(movers) do m:Hide() end
    if lockBar then lockBar:Hide() end
end

local function RefreshMovers()
    if not unlocked then return end
    for _, e in ipairs(MOVABLE) do SyncMover(e) end
end

------------------------------------------------------------------------
-- Bar text: "percent" on the left, "value" on the right
------------------------------------------------------------------------

local TEXT_FRAMES = { "PlayerFrame", "PetFrame", "TargetFrame", "FocusFrame" }
local textBars = {}  -- statusbar -> { frame, kind, left, right }

local function Short(v)
    if v >= 1e6 then return string.format("%.1fm", v / 1e6) end
    if v >= 1e5 then return string.format("%dk", v / 1e3) end
    if v >= 1e4 then return string.format("%.1fk", v / 1e3) end
    return tostring(v)
end

local function MakeText(bar, frame, kind)
    if not bar or textBars[bar] then return end
    local blizz = bar.TextString
    local parent = (blizz and blizz:GetParent()) or bar
    local font, size, flags = "Fonts\\FRIZQT__.TTF", 10, "OUTLINE"
    if blizz then font, size, flags = blizz:GetFont() end

    local left = parent:CreateFontString(nil, "OVERLAY")
    left:SetFont(font, size, flags)
    left:SetPoint("LEFT", bar, "LEFT", 2, 0)
    left:SetJustifyH("LEFT")
    left:SetShadowOffset(1, -1)

    local right = parent:CreateFontString(nil, "OVERLAY")
    right:SetFont(font, size, flags)
    right:SetPoint("RIGHT", bar, "RIGHT", -2, 0)
    right:SetJustifyH("RIGHT")
    right:SetShadowOffset(1, -1)

    textBars[bar] = { frame = frame, kind = kind, left = left, right = right }
end

local function UpdateText(bar)
    local info = textBars[bar]
    if not info then return end
    local blizz = bar.TextString

    if not L().barText then
        info.left:Hide()
        info.right:Hide()
        if blizz then blizz:SetAlpha(1) end
        return
    end
    if blizz then blizz:SetAlpha(0) end

    local unit = info.frame.unit
    local _, max = bar:GetMinMaxValues()
    if not unit or not UnitExists(unit) or not max or max <= 0 then
        info.left:Hide()
        info.right:Hide()
        return
    end
    local value = bar:GetValue() or 0
    local leftText, rightText

    if info.kind == "health" and not UnitIsConnected(unit) then
        leftText, rightText = "Offline", ""
    elseif info.kind == "health" and UnitIsGhost(unit) then
        leftText, rightText = "Ghost", ""
    elseif info.kind == "health" and UnitIsDead(unit) then
        leftText, rightText = "Dead", ""
    else
        leftText = string.format("%d%%", value / max * 100 + 0.5)
        -- 3.3.5a only gives a percentage (max 100) for health of units
        -- outside your group; don't show that as a fake number.
        if info.kind == "health" and (bar.showPercentage or (max == 100 and not (
                UnitIsUnit(unit, "player") or UnitIsUnit(unit, "pet")
                or UnitPlayerOrPetInParty(unit) or UnitPlayerOrPetInRaid(unit)))) then
            rightText = ""
        else
            rightText = Short(math.floor(value + 0.5))
        end
    end

    info.left:SetText(leftText)
    info.right:SetText(rightText)
    info.left:Show()
    info.right:Show()
end

local function UpdateAllText()
    for bar in pairs(textBars) do UpdateText(bar) end
end

local function SetupText()
    for _, name in ipairs(TEXT_FRAMES) do
        local f = _G[name]
        if f then
            MakeText(f.healthbar, f, "health")
            MakeText(f.manabar, f, "power")
        end
    end
    -- Runs after Blizzard updates a bar's own text, on every value change.
    hooksecurefunc("TextStatusBar_UpdateTextString", function(bar)
        if textBars[bar] then UpdateText(bar) end
    end)
end

------------------------------------------------------------------------
-- Bar texture
------------------------------------------------------------------------

local TEXTURE_FRAMES = { "PlayerFrame", "PetFrame", "TargetFrame", "TargetFrameToT",
    "FocusFrame", "FocusFrameToT" }
for i = 1, 4 do
    TEXTURE_FRAMES[#TEXTURE_FRAMES + 1] = "PartyMemberFrame" .. i
    TEXTURE_FRAMES[#TEXTURE_FRAMES + 1] = "PartyMemberFrame" .. i .. "PetFrame"
end

local function TexturePath(key)
    for _, t in ipairs(TEXTURES) do
        if t.key == key then return t.path end
    end
    return TEXTURES[1].path
end

local function SetBarTexture(bar, path)
    if not bar then return end
    local r, g, b = bar:GetStatusBarColor()
    bar:SetStatusBarTexture(path)
    bar:SetStatusBarColor(r, g, b)
end

local function ApplyTexture()
    local path = TexturePath(L().texture)
    for _, name in ipairs(TEXTURE_FRAMES) do
        local f = _G[name]
        if f then
            SetBarTexture(f.healthbar, path)
            SetBarTexture(f.manabar, path)
        end
    end
    if NS.Refresh then NS.Refresh() end
end

------------------------------------------------------------------------
-- Options sub-panel (Interface > AddOns > ClassTint > Layout)
------------------------------------------------------------------------

local widgetCount = 0
local function WidgetName()
    widgetCount = widgetCount + 1
    return "ClassTintLayoutWidget" .. widgetCount
end

local function CreateLayoutPanel()
    local panel = CreateFrame("Frame", "ClassTintLayoutOptions", UIParent)
    panel.name = "Layout"
    panel.parent = "ClassTint"
    panel:Hide()
    local refreshers = {}

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ClassTint - Layout")
    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Move and resize the unit frames. Changes made in combat apply when combat ends.")

    local function Button(label, x, y, width, onClick)
        local b = CreateFrame("Button", WidgetName(), panel, "UIPanelButtonTemplate")
        b:SetWidth(width)
        b:SetHeight(22)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", onClick)
        return b
    end

    local y = -60
    Button("Unlock frames", 16, y, 130, function()
        InterfaceOptionsFrame:Hide()
        NS.Unlock()
    end)
    Button("Forever layout", 156, y, 130, function()
        UseForeverLayout()
        panel:refresh()
        Print("player and target frames moved to the center.")
    end)
    Button("Blizzard layout", 296, y, 130, function()
        UseBlizzardLayout()
        panel:refresh()
        Print("frames back to Blizzard's spots.")
    end)

    y = y - 40
    local cb = CreateFrame("CheckButton", WidgetName(), panel, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, y)
    _G[cb:GetName() .. "Text"]:SetText("Show percent and value on player, pet, target and focus bars")
    cb:SetScript("OnClick", function(self)
        L().barText = self:GetChecked() and true or false
        UpdateAllText()
    end)
    refreshers[#refreshers + 1] = function() cb:SetChecked(L().barText) end

    y = y - 36
    local texLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    texLabel:SetPoint("TOPLEFT", 20, y)
    texLabel:SetText("Bar texture:")
    local x = 110
    for _, t in ipairs(TEXTURES) do
        local r = CreateFrame("CheckButton", WidgetName(), panel, "UIRadioButtonTemplate")
        r:SetPoint("TOPLEFT", x, y + 2)
        _G[r:GetName() .. "Text"]:SetText(t.label)
        local key = t.key
        r:SetScript("OnClick", function()
            L().texture = key
            ApplyTexture()
            panel:refresh()
        end)
        refreshers[#refreshers + 1] = function() r:SetChecked(L().texture == key) end
        x = x + 100
    end

    y = y - 40
    local scaleLabel = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    scaleLabel:SetPoint("TOPLEFT", 20, y)
    scaleLabel:SetText("Frame size")

    local updating = false
    for i, e in ipairs(MOVABLE) do
        local col = (i - 1) % 2
        local row = math.floor((i - 1) / 2)
        local name = WidgetName()
        local s = CreateFrame("Slider", name, panel, "OptionsSliderTemplate")
        s:SetWidth(180)
        s:SetPoint("TOPLEFT", 24 + col * 220, y - 30 - row * 50)
        s:SetMinMaxValues(0.5, 2)
        s:SetValueStep(0.05)
        _G[name .. "Low"]:SetText("50%")
        _G[name .. "High"]:SetText("200%")
        local label = _G[name .. "Text"]
        s:SetScript("OnValueChanged", function(self, value)
            value = math.floor(value * 20 + 0.5) / 20
            label:SetText(string.format("%s: %d%%", e.label, value * 100 + 0.5))
            if updating then return end
            local l = L()
            if l.scale[e.key] == value then return end
            -- Keep the frame's center in place while it changes size.
            local f = _G[e.frames[1]]
            if f and e.key ~= "pet" and not l.positions[e.key] and not InCombatLockdown() then
                local rel = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
                local cx, cy = f:GetCenter()
                if cx then
                    l.positions[e.key] = { x = cx * rel - UIParent:GetWidth() / 2, y = cy * rel }
                end
            end
            l.scale[e.key] = value
            ApplyEntry(e)
            RefreshMovers()
        end)
        refreshers[#refreshers + 1] = function()
            updating = true
            s:SetValue(L().scale[e.key] or 1)
            updating = false
        end
    end

    function panel:refresh()
        for _, fn in ipairs(refreshers) do fn() end
    end
    panel:SetScript("OnShow", function(self) self:refresh() end)

    InterfaceOptions_AddCategory(panel)
    NS.layoutPanel = panel
end

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------

NS.slash.unlock = function() NS.Unlock() end
NS.slash.move = NS.slash.unlock
NS.slash.lock = function() NS.Lock() end
NS.slash.layout = function(a)
    if a == "forever" then
        UseForeverLayout()
        Print("player and target frames moved to the center.")
    elseif a == "blizzard" then
        UseBlizzardLayout()
        Print("frames back to Blizzard's spots.")
    else
        InterfaceOptionsFrame_OpenToCategory(ClassTintLayoutOptions)
        InterfaceOptionsFrame_OpenToCategory(ClassTintLayoutOptions)
    end
end
NS.slash.scale = function(a, b)
    local e, n = EntryByKey(a), tonumber(b)
    if not e or not n then
        Print("usage: /ctint scale player|pet|target|focus|party 0.5-2")
        return
    end
    L().scale[e.key] = math.max(0.5, math.min(2, n))
    ApplyEntry(e)
    Print(e.label .. " size: " .. math.floor(L().scale[e.key] * 100 + 0.5) .. "%")
end
NS.slash.text = function()
    local l = L()
    l.barText = not l.barText
    UpdateAllText()
    Print("bar text: " .. (l.barText and "on" or "off"))
end
NS.slash.texture = function(a)
    for _, t in ipairs(TEXTURES) do
        if t.key == a then
            L().texture = a
            ApplyTexture()
            Print("bar texture: " .. t.label)
            return
        end
    end
    Print("usage: /ctint texture blizzard|smooth|flat")
end

local help = NS.helpLines
help[#help + 1] = "/ctint unlock  - drag frames (wheel = size, right-click = reset)"
help[#help + 1] = "/ctint lock"
help[#help + 1] = "/ctint layout forever|blizzard"
help[#help + 1] = "/ctint scale <player|pet|target|focus|party> <0.5-2>"
help[#help + 1] = "/ctint text  - percent/value text on or off"
help[#help + 1] = "/ctint texture blizzard|smooth|flat"

------------------------------------------------------------------------
-- Startup and events
------------------------------------------------------------------------

NS.onLoad[#NS.onLoad + 1] = function()
    L()
    CreateLayoutPanel()
    SetupText()
end

NS.onReset = NS.onReset or {}
NS.onReset[#NS.onReset + 1] = function()
    UseBlizzardLayout()
    L().firstRunDone = true
    ApplyTexture()
    UpdateAllText()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
ev:RegisterEvent("PLAYER_FOCUS_CHANGED")
ev:RegisterEvent("UNIT_PET")
ev:RegisterEvent("PARTY_MEMBERS_CHANGED")
ev:RegisterEvent("UNIT_EXITED_VEHICLE")
ev:SetScript("OnEvent", function(self, event, unit)
    if not ClassTintDB then return end
    if event == "PLAYER_LOGIN" then
        local l = L()
        if not l.firstRunDone then
            -- First time: start with the Forever-style centered frames.
            l.firstRunDone = true
            for key, pos in pairs(FOREVER_POSITIONS) do
                if not l.positions[key] then l.positions[key] = { x = pos.x, y = pos.y } end
            end
        end
        ApplyAll()
        ApplyTexture()
        UpdateAllText()
    elseif event == "PLAYER_ENTERING_WORLD" then
        ApplyAll()
        UpdateAllText()
    elseif event == "PLAYER_REGEN_DISABLED" then
        if unlocked then
            NS.Lock()
            Print("frames locked for combat.")
        end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then ApplyAll() end
    elseif event == "UNIT_EXITED_VEHICLE" then
        if unit == "player" then ApplyAll() end
    else
        UpdateAllText()
    end
end)
