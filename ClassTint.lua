-- ClassTint by Ghosu: a modern look for the WotLK 3.3.5a default UI.
-- This file: class-colored health bars and names on the unit frames.

local ADDON = "ClassTint"

-- Shared table so other ClassTint files (Layout.lua) can plug in.
ClassTint = ClassTint or {}
local NS = ClassTint
NS.slash = {}       -- extra slash subcommands: NS.slash[cmd] = function(a, b)
NS.helpLines = {}   -- extra help lines
NS.onLoad = {}      -- functions run once settings are loaded

------------------------------------------------------------------------
-- Settings
------------------------------------------------------------------------

-- Frame groups, in the order they appear in the options panel.
local GROUPS = {
    { key = "player",    label = "Player" },
    { key = "pet",       label = "Pet" },
    { key = "target",    label = "Target" },
    { key = "tot",       label = "Target of target" },
    { key = "focus",     label = "Focus" },
    { key = "focustot",  label = "Focus target" },
    { key = "party",     label = "Party" },
    { key = "partypet",  label = "Party pets" },
}

local DEFAULTS = {
    healthMode  = "class",  -- "class" or "health"
    npcReaction = true,     -- color NPC bars by reaction (hostile/neutral/friendly)
    petClass    = false,    -- color your pet with your own class color
    grayTapped  = true,     -- gray out mobs tapped by someone else
    frames = {},
}
for _, g in ipairs(GROUPS) do
    DEFAULTS.frames[g.key] = { bar = true, name = true }
end

local db

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

------------------------------------------------------------------------
-- Colors
------------------------------------------------------------------------

local GRAY = { r = 0.5, g = 0.5, b = 0.5 }
local DEFAULT_BAR = { r = 0, g = 1, b = 0 }

local function ClassColor(class)
    local t = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or RAID_CLASS_COLORS[class]
    return t
end

local function HealthGradient(unit)
    local max = UnitHealthMax(unit)
    local pct = (max and max > 0) and (UnitHealth(unit) / max) or 0
    if pct > 0.5 then
        -- green -> yellow
        return { r = (1 - pct) * 2, g = 1, b = 0 }
    end
    -- yellow -> red
    return { r = 1, g = pct * 2, b = 0 }
end

-- Color for a unit by class (players) or reaction (NPCs). Returns nil to
-- leave Blizzard's color alone.
local function UnitColor(unit, isPet)
    if not unit or not UnitExists(unit) then return nil end

    if not UnitIsConnected(unit) or UnitIsDeadOrGhost(unit) then
        return GRAY
    end

    if isPet and db.petClass then
        local _, class = UnitClass("player")
        return ClassColor(class)
    end

    if UnitIsPlayer(unit) then
        local _, class = UnitClass(unit)
        if class then return ClassColor(class) end
        return nil
    end

    if db.grayTapped and UnitIsTapped(unit) and not UnitIsTappedByPlayer(unit)
        and not UnitIsTappedByAllThreatList(unit) then
        return GRAY
    end

    if db.npcReaction then
        local reaction = UnitReaction(unit, "player")
        if reaction and FACTION_BAR_COLORS[reaction] then
            return FACTION_BAR_COLORS[reaction]
        end
    end
    return nil
end

------------------------------------------------------------------------
-- Frames
------------------------------------------------------------------------

-- managed[i] = { frame = <unit frame>, group = <key>, isPet = bool }
local managed = {}
local byBar = {}   -- healthbar -> entry

local function Manage(frameName, group, isPet)
    local frame = _G[frameName]
    if not frame then return end
    local entry = { frame = frame, group = group, isPet = isPet }
    managed[#managed + 1] = entry
    if frame.healthbar then byBar[frame.healthbar] = entry end
end

local function CollectFrames()
    Manage("PlayerFrame",    "player")
    Manage("PetFrame",       "pet", true)
    Manage("TargetFrame",    "target")
    Manage("TargetFrameToT", "tot")
    Manage("FocusFrame",     "focus")
    Manage("FocusFrameToT",  "focustot")
    for i = 1, MAX_PARTY_MEMBERS or 4 do
        Manage("PartyMemberFrame" .. i, "party")
        Manage("PartyMemberFrame" .. i .. "PetFrame", "partypet", true)
    end
end

local function ColorBar(entry)
    local frame = entry.frame
    local bar = frame.healthbar
    if not bar or not db.frames[entry.group].bar then return end
    local unit = frame.unit

    local c
    if db.healthMode == "health" and unit and UnitExists(unit) then
        if UnitIsDeadOrGhost(unit) or not UnitIsConnected(unit) then
            c = GRAY
        else
            c = HealthGradient(unit)
        end
    else
        c = UnitColor(unit, entry.isPet)
    end
    c = c or DEFAULT_BAR
    bar:SetStatusBarColor(c.r, c.g, c.b)
end

local function ColorName(entry)
    local frame = entry.frame
    local fs = frame.name
    if not fs or not db.frames[entry.group].name then return end
    local c = UnitColor(frame.unit, entry.isPet)
    if c then
        fs:SetTextColor(c.r, c.g, c.b)
    else
        fs:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
    end
end

local function UpdateEntry(entry)
    if not entry.frame:IsShown() then return end
    ColorBar(entry)
    ColorName(entry)
end

local function UpdateAll()
    for i = 1, #managed do UpdateEntry(managed[i]) end
end

-- Put Blizzard's look back on frames whose coloring was just switched off.
local function ResetEntry(entry)
    local f = entry.frame
    local set = db.frames[entry.group]
    if f.healthbar and not set.bar then
        f.healthbar:SetStatusBarColor(DEFAULT_BAR.r, DEFAULT_BAR.g, DEFAULT_BAR.b)
    end
    if f.name and not set.name then
        f.name:SetTextColor(NORMAL_FONT_COLOR.r, NORMAL_FONT_COLOR.g, NORMAL_FONT_COLOR.b)
    end
end

local function Refresh()
    for i = 1, #managed do ResetEntry(managed[i]) end
    UpdateAll()
end
NS.Refresh = Refresh

------------------------------------------------------------------------
-- Hooks and events
------------------------------------------------------------------------

local function InstallHooks()
    -- Blizzard paints health bars green every time their value changes.
    hooksecurefunc("HealthBar_OnValueChanged", function(bar)
        local entry = byBar[bar]
        if entry then ColorBar(entry) end
    end)
    if UnitFrameHealthBar_Update then
        hooksecurefunc("UnitFrameHealthBar_Update", function(bar)
            local entry = byBar[bar]
            if entry then ColorBar(entry) end
        end)
    end
    hooksecurefunc("UnitFrame_Update", function(frame)
        for i = 1, #managed do
            if managed[i].frame == frame then UpdateEntry(managed[i]) return end
        end
    end)
end

local events = CreateFrame("Frame")

-- Target of target / focus target change without a reliable event,
-- so recheck everything a few times a second (cheap: ~14 frames).
local elapsedSince = 0
events:SetScript("OnUpdate", function(_, elapsed)
    elapsedSince = elapsedSince + elapsed
    if elapsedSince >= 0.2 then
        elapsedSince = 0
        UpdateAll()
    end
end)

local CreateOptions -- defined below

events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON then
        ClassTintDB = ClassTintDB or {}
        CopyDefaults(DEFAULTS, ClassTintDB)
        db = ClassTintDB
        CollectFrames()
        InstallHooks()
        CreateOptions()
        NS.panel = ClassTintOptions
        for _, fn in ipairs(NS.onLoad) do fn() end
        self:UnregisterEvent("ADDON_LOADED")
    elseif db then
        UpdateAll()
    end
end)
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_TARGET_CHANGED")
events:RegisterEvent("PLAYER_FOCUS_CHANGED")
events:RegisterEvent("PARTY_MEMBERS_CHANGED")
events:RegisterEvent("UNIT_PET")
events:RegisterEvent("UNIT_FACTION")
events:RegisterEvent("UNIT_ENTERED_VEHICLE")
events:RegisterEvent("UNIT_EXITED_VEHICLE")

------------------------------------------------------------------------
-- Options panel (Interface > AddOns > ClassTint)
------------------------------------------------------------------------

local checkCount = 0
local allChecks = {}

local function NewCheck(parent, label, x, y, get, set)
    checkCount = checkCount + 1
    local cb = CreateFrame("CheckButton", "ClassTintCheck" .. checkCount, parent,
        "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", x, y)
    _G[cb:GetName() .. "Text"]:SetText(label)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        Refresh()
    end)
    cb.refresh = function() cb:SetChecked(get()) end
    allChecks[#allChecks + 1] = cb
    return cb
end

function CreateOptions()
    local panel = CreateFrame("Frame", "ClassTintOptions", UIParent)
    panel.name = ADDON
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ClassTint")

    local sub = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    sub:SetText("Class-colored health bars and names. Type /ctint for commands.")

    local y = -64
    NewCheck(panel, "Color bars by health (green to red) instead of class", 16, y,
        function() return db.healthMode == "health" end,
        function(v) db.healthMode = v and "health" or "class" end)
    y = y - 26
    NewCheck(panel, "Color NPCs by reaction (red / yellow / green)", 16, y,
        function() return db.npcReaction end, function(v) db.npcReaction = v end)
    y = y - 26
    NewCheck(panel, "Gray out mobs tapped by someone else", 16, y,
        function() return db.grayTapped end, function(v) db.grayTapped = v end)
    y = y - 26
    NewCheck(panel, "Color my pet with my class color", 16, y,
        function() return db.petClass end, function(v) db.petClass = v end)

    y = y - 40
    local hdrBar = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    hdrBar:SetPoint("TOPLEFT", 200, y)
    hdrBar:SetText("Health bar")
    local hdrName = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    hdrName:SetPoint("TOPLEFT", 300, y)
    hdrName:SetText("Name")

    for _, g in ipairs(GROUPS) do
        y = y - 26
        local lbl = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        lbl:SetPoint("TOPLEFT", 20, y - 6)
        lbl:SetText(g.label)
        local key = g.key
        NewCheck(panel, "", 210, y,
            function() return db.frames[key].bar end,
            function(v) db.frames[key].bar = v end)
        NewCheck(panel, "", 300, y,
            function() return db.frames[key].name end,
            function(v) db.frames[key].name = v end)
    end

    panel:SetScript("OnShow", function()
        for _, cb in ipairs(allChecks) do cb.refresh() end
    end)

    InterfaceOptions_AddCategory(panel)
end

------------------------------------------------------------------------
-- Slash commands
------------------------------------------------------------------------

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99ClassTint|r: " .. msg)
end
NS.Print = Print

local function GroupByKey(key)
    for _, g in ipairs(GROUPS) do
        if g.key == key then return g end
    end
end

SLASH_CLASSTINT1 = "/ctint"
SLASH_CLASSTINT2 = "/classtint"
SlashCmdList.CLASSTINT = function(msg)
    msg = (msg or ""):lower()
    local cmd, a, b = msg:match("^(%S*)%s*(%S*)%s*(%S*)")

    if cmd == "" or cmd == "options" or cmd == "config" then
        -- Called twice: the first call in 3.3.5 often only opens the AddOns tab.
        InterfaceOptionsFrame_OpenToCategory(ClassTintOptions)
        InterfaceOptionsFrame_OpenToCategory(ClassTintOptions)
    elseif cmd == "mode" and (a == "class" or a == "health") then
        db.healthMode = a
        Refresh()
        Print("bar color mode: " .. a)
    elseif cmd == "toggle" and GroupByKey(a) and (b == "bar" or b == "name") then
        db.frames[a][b] = not db.frames[a][b]
        Refresh()
        Print(GroupByKey(a).label .. " " .. b .. ": " .. (db.frames[a][b] and "on" or "off"))
    elseif NS.slash[cmd] then
        NS.slash[cmd](a, b)
    elseif cmd == "reset" then
        ClassTintDB = {}
        CopyDefaults(DEFAULTS, ClassTintDB)
        db = ClassTintDB
        Refresh()
        for _, fn in ipairs(NS.onReset or {}) do fn() end
        Print("settings reset.")
    else
        local keys = {}
        for _, g in ipairs(GROUPS) do keys[#keys + 1] = g.key end
        Print("commands:")
        Print("  /ctint  - open options")
        Print("  /ctint mode class|health")
        Print("  /ctint toggle <frame> bar|name")
        Print("     frames: " .. table.concat(keys, ", "))
        for _, line in ipairs(NS.helpLines) do Print("  " .. line) end
        Print("  /ctint reset")
    end
end
