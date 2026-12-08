-- ClassTint Character panel (WotLK 3.3.5a):
--  * a scrolling stats pane on the right of the character window
--  * the class name in its class color
--  * an optional darker tint on the character window's art

local NS = ClassTint

local function C()
    local db = ClassTintDB
    if type(db.char) ~= "table" then db.char = {} end
    local c = db.char
    if c.pane == nil then c.pane = true end
    if c.dark == nil then c.dark = "dark" end
    if type(c.raise) ~= "number" then c.raise = 60 end
    if c.hideBlizz == nil then c.hideBlizz = true end
    return c
end

local _, PLAYER_CLASS = UnitClass("player")

local function ClassHex()
    local _, class = UnitClass("player")
    local t = (CUSTOM_CLASS_COLORS and CUSTOM_CLASS_COLORS[class]) or RAID_CLASS_COLORS[class]
    if not t then return "ffffffff" end
    return string.format("ff%02x%02x%02x", t.r * 255, t.g * 255, t.b * 255)
end

------------------------------------------------------------------------
-- Stats
------------------------------------------------------------------------

local CR = {
    HIT_MELEE  = CR_HIT_MELEE or 6,
    HIT_RANGED = CR_HIT_RANGED or 7,
    HIT_SPELL  = CR_HIT_SPELL or 8,
    RESIL      = CR_CRIT_TAKEN_MELEE or 15,
    HASTE_MELEE  = CR_HASTE_MELEE or 18,
    HASTE_RANGED = CR_HASTE_RANGED or 19,
    HASTE_SPELL  = CR_HASTE_SPELL or 20,
}

local MELEE_CLASSES  = { WARRIOR = 1, PALADIN = 1, ROGUE = 1, DEATHKNIGHT = 1, SHAMAN = 1, DRUID = 1, HUNTER = 1 }
local RANGED_CLASSES = { HUNTER = 1, WARRIOR = 1, ROGUE = 1 }
local SPELL_CLASSES  = { MAGE = 1, PRIEST = 1, WARLOCK = 1, PALADIN = 1, SHAMAN = 1, DRUID = 1 }

local WHITE = "ffffffff"
local GREEN = "ff20ff20"
local RED   = "ffff2020"

local function Pct(v) return string.format("%.2f%%", v or 0) end

local function Rating(id)
    if GetCombatRatingBonus then return GetCombatRatingBonus(id) or 0 end
    return 0
end

-- Average item level of what you're wearing (shirt and tabard don't
-- count; a two-hander with an empty off hand counts for both hands).
local function ItemLevel()
    local total, count = 0, 0
    for slot = 1, 18 do
        local link = slot ~= 4 and GetInventoryItemLink("player", slot)
        if link then
            local _, _, _, ilvl, _, _, _, _, equipLoc = GetItemInfo(link)
            if ilvl then
                total = total + ilvl
                count = count + 1
                if slot == 16 and equipLoc == "INVTYPE_2HWEAPON"
                    and not GetInventoryItemLink("player", 17) then
                    total = total + ilvl
                    count = count + 1
                end
            end
        end
    end
    if count == 0 then return 0 end
    return total / count
end

-- Color a stat by its buffs: green when raised, red when lowered.
local function BuffColor(pos, neg)
    if neg and neg < 0 then return RED end
    if pos and pos > 0 then return GREEN end
    return WHITE
end

local function BuildStats()
    local list = {}
    local function H(text) list[#list + 1] = { header = text } end
    local function S(label, value, color) list[#list + 1] = { label = label, value = value, color = color or WHITE } end

    local powerType, powerToken = UnitPowerType("player")
    local powerName = (powerToken and _G[powerToken]) or MANA or "Power"

    H("General")
    S(HEALTH or "Health", UnitHealthMax("player"))
    S(powerName, UnitPowerMax("player", powerType))
    S("Item level", string.format("%.1f", ItemLevel()))

    H("Attributes")
    for i = 1, 5 do
        local _, stat, pos, neg = UnitStat("player", i)
        S(_G["SPELL_STAT" .. i .. "_NAME"] or ("Stat " .. i), stat, BuffColor(pos, neg))
    end

    if MELEE_CLASSES[PLAYER_CLASS] then
        H("Melee")
        local minD, maxD, _, _, pos, neg = UnitDamage("player")
        S("Damage", string.format("%d - %d", math.floor(minD or 0), math.ceil(maxD or 0)), BuffColor(pos, neg))
        local mainSpeed, offSpeed = UnitAttackSpeed("player")
        local speed = string.format("%.2f", mainSpeed or 0)
        if offSpeed then speed = speed .. string.format(" / %.2f", offSpeed) end
        S("Speed", speed)
        local base, apPos, apNeg = UnitAttackPower("player")
        S("Attack Power", base + apPos + apNeg, BuffColor(apPos, apNeg))
        S("Hit", Pct(Rating(CR.HIT_MELEE) + (GetHitModifier and GetHitModifier() or 0)))
        S("Crit", Pct(GetCritChance()))
        S("Haste", Pct(Rating(CR.HASTE_MELEE)))
        if GetExpertise then S("Expertise", (GetExpertise())) end
        if GetArmorPenetration then S("Armor Pen.", Pct(GetArmorPenetration())) end
    end

    if RANGED_CLASSES[PLAYER_CLASS] and GetInventoryItemLink("player", 18) then
        H("Ranged")
        local speed, minD, maxD, pos, neg = UnitRangedDamage("player")
        if speed and speed > 0 then
            S("Damage", string.format("%d - %d", math.floor(minD or 0), math.ceil(maxD or 0)), BuffColor(pos, neg))
            S("Speed", string.format("%.2f", speed))
        end
        local base, rPos, rNeg = UnitRangedAttackPower("player")
        S("Attack Power", base + rPos + rNeg, BuffColor(rPos, rNeg))
        S("Hit", Pct(Rating(CR.HIT_RANGED) + (GetHitModifier and GetHitModifier() or 0)))
        S("Crit", Pct(GetRangedCritChance()))
        S("Haste", Pct(Rating(CR.HASTE_RANGED)))
    end

    if SPELL_CLASSES[PLAYER_CLASS] then
        H("Spell")
        local bonus, crit = 0, 0
        for school = 2, 7 do
            bonus = math.max(bonus, GetSpellBonusDamage(school) or 0)
            crit = math.max(crit, GetSpellCritChance(school) or 0)
        end
        S("Spell Power", bonus)
        S("Healing", GetSpellBonusHealing() or 0)
        S("Hit", Pct(Rating(CR.HIT_SPELL) + (GetSpellHitModifier and GetSpellHitModifier() or 0)))
        S("Crit", Pct(crit))
        S("Haste", Pct(Rating(CR.HASTE_SPELL)))
        local baseRegen, castRegen = GetManaRegen()
        S("Mana regen", string.format("%d / %d", (baseRegen or 0) * 5, (castRegen or 0) * 5))
    end

    H("Defense")
    local _, armor, _, armorPos, armorNeg = UnitArmor("player")
    S(ARMOR or "Armor", armor, BuffColor(armorPos, armorNeg))
    local defBase, defMod = UnitDefense("player")
    S("Defense", (defBase or 0) + (defMod or 0))
    S("Dodge", Pct(GetDodgeChance()))
    S("Parry", Pct(GetParryChance()))
    S("Block", Pct(GetBlockChance()))
    S("Resilience", GetCombatRating and GetCombatRating(CR.RESIL) or 0)

    return list
end

------------------------------------------------------------------------
-- Stats pane
------------------------------------------------------------------------

local PANE_WIDTH = 210
local ROW_H, HEADER_H = 16, 22
local BRONZE = { 0.62, 0.46, 0.26 }

local pane, scroll, content
local rows = {}
local dirty = true

local function GetRow(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, content)
    r:SetHeight(ROW_H)

    r.bg = r:CreateTexture(nil, "BACKGROUND")
    r.bg:SetAllPoints()
    r.bg:SetTexture("Interface\\ChatFrame\\ChatFrameBackground")

    r.label = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    r.label:SetPoint("LEFT", 6, 0)
    r.label:SetJustifyH("LEFT")

    r.value = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    r.value:SetPoint("RIGHT", -6, 0)
    r.value:SetJustifyH("RIGHT")

    r.title = r:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    r.title:SetPoint("CENTER")

    rows[i] = r
    return r
end

local function UpdatePane()
    if not pane or not pane:IsVisible() then return end
    dirty = false
    local list = BuildStats()
    local y, alt = 0, false
    local width = content:GetWidth()

    for i, e in ipairs(list) do
        local r = GetRow(i)
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
        r:SetWidth(width)
        if e.header then
            r:SetHeight(HEADER_H)
            r.bg:SetGradientAlpha("VERTICAL", 0.20, 0.14, 0.07, 0.95, 0.38, 0.27, 0.13, 0.95)
            r.title:SetText(e.header)
            r.title:Show()
            r.label:Hide()
            r.value:Hide()
            y = y + HEADER_H + 2
            alt = false
        else
            r:SetHeight(ROW_H)
            if alt then
                r.bg:SetGradientAlpha("VERTICAL", 1, 1, 1, 0.05, 1, 1, 1, 0.05)
            else
                r.bg:SetGradientAlpha("VERTICAL", 0, 0, 0, 0, 0, 0, 0, 0)
            end
            alt = not alt
            r.label:SetText(e.label)
            r.value:SetText("|c" .. e.color .. tostring(e.value) .. "|r")
            r.title:Hide()
            r.label:Show()
            r.value:Show()
            y = y + ROW_H
        end
        r:Show()
    end
    for i = #list + 1, #rows do rows[i]:Hide() end
    content:SetHeight(math.max(y, 1))
end

local function CreatePane()
    pane = CreateFrame("Frame", "ClassTintStatsPane", PaperDollFrame)
    pane:SetWidth(PANE_WIDTH)
    -- CharacterFrame is 384 wide but its art stops ~34 units short of the
    -- right edge, and ~76 short of the bottom.
    pane:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", -36, -14)
    pane:SetPoint("BOTTOMLEFT", CharacterFrame, "BOTTOMRIGHT", -36, 78)
    pane:SetBackdrop({
        bgFile = "Interface\\ChatFrame\\ChatFrameBackground",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    pane:SetBackdropColor(0.06, 0.05, 0.04, 0.94)
    pane:SetBackdropBorderColor(BRONZE[1], BRONZE[2], BRONZE[3], 1)
    pane:EnableMouse(true)

    local title = pane:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOP", 0, -10)
    title:SetText("Character Stats")

    scroll = CreateFrame("ScrollFrame", "ClassTintStatsScroll", pane, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -30)
    scroll:SetPoint("BOTTOMRIGHT", -28, 8)

    content = CreateFrame("Frame", nil, scroll)
    content:SetWidth(PANE_WIDTH - 36)
    content:SetHeight(1)
    scroll:SetScrollChild(content)

    pane:SetScript("OnShow", function() dirty = true end)
    local acc = 0
    pane:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if dirty and acc > 0.1 then
            acc = 0
            UpdatePane()
        end
    end)
    if not C().pane then pane:Hide() end
end

------------------------------------------------------------------------
-- Hide Blizzard's stat boxes under the model (only while our pane is
-- shown, so turning the pane off brings them back) and let the model
-- use the freed space.
------------------------------------------------------------------------

local BLIZZ_STAT_FRAMES = { "CharacterAttributesFrame", "PlayerStatFrameLeftDropDown",
    "PlayerStatFrameRightDropDown" }
local function ApplyHideBlizz()
    local c = C()
    local hide = c.hideBlizz and c.pane
    for _, name in ipairs(BLIZZ_STAT_FRAMES) do
        local f = _G[name]
        if f then
            if hide then f:Hide() else f:Show() end
        end
    end

    -- Same anchors Leatrix Plus uses for its own "hide stats" option, so
    -- the two addons agree: the model reaches down to just above the
    -- weapon slots when the boxes are hidden.
    local model = CharacterModelFrame
    if not model or InCombatLockdown() and model:IsProtected() then return end
    model:ClearAllPoints()
    model:SetPoint("TOPLEFT", PaperDollFrame, "TOPLEFT", 66, -76)
    model:SetPoint("BOTTOMRIGHT", PaperDollFrame, "BOTTOMRIGHT", -86, hide and 134 or 243)
end

local function TogglePane(show)
    local c = C()
    if show == nil then show = not c.pane end
    c.pane = show and true or false
    if pane then
        if c.pane then pane:Show() else pane:Hide() end
    end
    ApplyHideBlizz()
end
NS.ToggleStatsPane = TogglePane

local function CreateToggleButton()
    local b = CreateFrame("Button", "ClassTintStatsToggle", PaperDollFrame, "UIPanelButtonTemplate")
    b:SetWidth(54)
    b:SetHeight(20)
    b:SetPoint("TOPRIGHT", CharacterFrame, "TOPRIGHT", -42, -40)
    b:SetText("Stats")
    b:SetScript("OnClick", function() TogglePane() end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Show or hide the stats pane")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

------------------------------------------------------------------------
-- Class-colored "Level 13 Orc Hunter"
------------------------------------------------------------------------

local coloringLevel = false
local function ColorLevelText()
    local fs = CharacterLevelText
    if not fs or coloringLevel then return end
    local text = fs:GetText()
    local class = UnitClass("player")
    if not text or not class then return end
    local colored = "|c" .. ClassHex() .. class .. "|r"
    if text:find(colored, 1, true) then return end
    -- Drop any color code Blizzard wrapped around the class name, then
    -- wrap it in the class color.
    local s, e = text:find(class, 1, true)
    if not s then return end
    local before, after = text:sub(1, s - 1), text:sub(e + 1)
    before = before:gsub("|c%x%x%x%x%x%x%x%x$", "")
    after = after:gsub("^|r", "")
    coloringLevel = true
    fs:SetText(before .. colored .. after)
    coloringLevel = false
end

local function HookLevelText()
    local fs = CharacterLevelText
    if not fs then return false end
    -- Recolor after every change, however the text gets set.
    hooksecurefunc(fs, "SetText", ColorLevelText)
    hooksecurefunc(fs, "SetFormattedText", ColorLevelText)
    ColorLevelText()
    return true
end

------------------------------------------------------------------------
-- Darker character window
------------------------------------------------------------------------

local DARK = {
    off    = { 1, 1, 1 },
    -- Warm browns: Warmane's window art is already dark gray, so plain
    -- darkening barely shows. Multiplying by brown gives Forever's bronze look.
    dark   = { 0.85, 0.66, 0.46 },
    darker = { 0.62, 0.46, 0.32 },
}

-- Only the window's own art is tinted; icons, fill bars, highlights and
-- portraits are left alone.
local ART_PATHS = { "paperdollinfoframe", "ui%-character", "petpaperdollframe", "tokenframe",
    "ui%-dialogbox", "ui%-panel" }
local SKIP = { "bar", "highlight", "icon", "portrait", "button", "check", "arrow", "glow" }

local function IsWindowArt(path)
    if type(path) ~= "string" then return false end
    path = path:lower()
    for _, s in ipairs(SKIP) do
        if path:find(s) then return false end
    end
    for _, p in ipairs(ART_PATHS) do
        if path:find(p) then return true end
    end
    return false
end

local tintedCount = 0
local seenPaths = {}

-- Tints matching textures on a frame and on its plain child frames
-- (not buttons, models, bars or our own stats pane).
local function TintRegions(frame, r, g, b, anyTexture, depth)
    if not frame then return end
    depth = depth or 0
    for _, region in ipairs({ frame:GetRegions() }) do
        if region:GetObjectType() == "Texture" then
            local path = region:GetTexture()
            local ok = IsWindowArt(path)
            if anyTexture and type(path) == "string" and not path:lower():find("highlight") then ok = true end
            if ok then
                region:SetVertexColor(r, g, b)
                tintedCount = tintedCount + 1
            elseif type(path) == "string" then
                seenPaths[path] = true
            end
        end
    end
    if depth >= 3 then return end
    for _, child in ipairs({ frame:GetChildren() }) do
        if child:GetObjectType() == "Frame" and child ~= pane then
            TintRegions(child, r, g, b, anyTexture, depth + 1)
        end
    end
end

local WINDOW_FRAMES = { "CharacterFrame", "PaperDollFrame", "PetPaperDollFrame",
    "PetPaperDollFrameCompanionFrame", "PetPaperDollFramePetFrame",
    "ReputationFrame", "SkillFrame", "TokenFrame", "PVPFrame" }

local function ApplyDark()
    local t = DARK[C().dark] or DARK.off
    local r, g, b = t[1], t[2], t[3]
    tintedCount = 0
    for _, name in ipairs(WINDOW_FRAMES) do TintRegions(_G[name], r, g, b, false) end
    for i = 1, 5 do TintRegions(_G["CharacterFrameTab" .. i], r, g, b, true) end
    if pane then
        local k = (C().dark == "off") and 1 or 0.85
        pane:SetBackdropBorderColor(BRONZE[1] * k, BRONZE[2] * k, BRONZE[3] * k, 1)
    end
end

------------------------------------------------------------------------
-- Raise the character window
------------------------------------------------------------------------
-- Blizzard places the window each time it (or another side window)
-- opens. Afterwards we shift it up by C().raise units, so it and the
-- stats pane clear the centered player frame.

local blizzY, ourY

local function RaiseCharFrame()
    local f = CharacterFrame
    if not f or not f:IsShown() then return end
    local p, rel, rp, x, y = f:GetPoint(1)
    if not p or not y then return end
    if not (ourY and math.abs(y - ourY) < 0.01) then
        blizzY = y -- Blizzard just placed it
    end
    ourY = blizzY + (C().raise or 0)
    f:SetPoint(p, rel, rp, x, ourY)
end

local function SetRaise(n)
    C().raise = math.max(0, math.min(150, n))
    RaiseCharFrame()
end
------------------------------------------------------------------------

local function CreateCharOptions()
    local panel = CreateFrame("Frame", "ClassTintCharOptions", UIParent)
    panel.name = "Character"
    panel.parent = "ClassTint"
    panel:Hide()

    local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("ClassTint - Character window")

    local cb = CreateFrame("CheckButton", "ClassTintCharPaneCheck", panel, "InterfaceOptionsCheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 16, -50)
    ClassTintCharPaneCheckText:SetText("Show the stats pane beside the character window")
    cb:SetScript("OnClick", function(self) TogglePane(self:GetChecked() and true or false) end)

    local lbl = panel:CreateFontString(nil, "ARTWORK", "GameFontNormal")
    lbl:SetPoint("TOPLEFT", 20, -92)
    lbl:SetText("Window color:")

    local radios = {}
    local opts = { { "off", "Blizzard" }, { "dark", "Dark" }, { "darker", "Darker" } }
    for i, o in ipairs(opts) do
        local r = CreateFrame("CheckButton", "ClassTintCharDark" .. i, panel, "UIRadioButtonTemplate")
        r:SetPoint("TOPLEFT", 120 + (i - 1) * 100, -90)
        _G[r:GetName() .. "Text"]:SetText(o[2])
        r:SetScript("OnClick", function()
            C().dark = o[1]
            ApplyDark()
            for j, rr in ipairs(radios) do rr:SetChecked(opts[j][1] == o[1]) end
        end)
        radios[i] = r
    end

    local sname = "ClassTintCharRaise"
    local slider = CreateFrame("Slider", sname, panel, "OptionsSliderTemplate")
    slider:SetWidth(240)
    slider:SetPoint("TOPLEFT", 24, -150)
    slider:SetMinMaxValues(0, 150)
    slider:SetValueStep(5)
    _G[sname .. "Low"]:SetText("0")
    _G[sname .. "High"]:SetText("150")
    local updating = false
    slider:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / 5 + 0.5) * 5
        _G[sname .. "Text"]:SetText("Move character window up: " .. v)
        if not updating then SetRaise(v) end
    end)

    local hb = CreateFrame("CheckButton", "ClassTintCharHideBlizz", panel, "InterfaceOptionsCheckButtonTemplate")
    hb:SetPoint("TOPLEFT", 16, -190)
    ClassTintCharHideBlizzText:SetText("Hide Blizzard's stat boxes under the character while the stats pane is shown")
    hb:SetScript("OnClick", function(self)
        C().hideBlizz = self:GetChecked() and true or false
        ApplyHideBlizz()
    end)

    panel:SetScript("OnShow", function()
        hb:SetChecked(C().hideBlizz)
        updating = true
        slider:SetValue(C().raise)
        updating = false
        cb:SetChecked(C().pane)
        for j, rr in ipairs(radios) do rr:SetChecked(opts[j][1] == C().dark) end
    end)
    InterfaceOptions_AddCategory(panel)
end

------------------------------------------------------------------------
-- Slash commands, startup, events
------------------------------------------------------------------------

NS.slash.stats = function() TogglePane() end
NS.slash.debug = function()
    ApplyDark()
    NS.Print("character window: tinted " .. tintedCount .. " textures (mode " .. C().dark .. ")")
    local n = 0
    for path in pairs(seenPaths) do
        n = n + 1
        if n <= 12 then NS.Print("  not tinted: " .. path) end
    end
    local raw = tostring(CharacterLevelText and CharacterLevelText:GetText())
    NS.Print("level text (raw): " .. raw:gsub("|", "||"))
    NS.Print("class: " .. tostring(UnitClass("player")) .. ", color " .. ClassHex())
end
NS.slash.charframe = function(a)
    if DARK[a] then
        C().dark = a
        ApplyDark()
        NS.Print("character window: " .. a)
    else
        NS.Print("usage: /ctint charframe off|dark|darker")
    end
end
NS.helpLines[#NS.helpLines + 1] = "/ctint stats  - stats pane on or off"
NS.helpLines[#NS.helpLines + 1] = "/ctint charframe off|dark|darker"
NS.slash.blizzstats = function()
    C().hideBlizz = not C().hideBlizz
    ApplyHideBlizz()
    NS.Print("Blizzard's stat boxes: " .. (C().hideBlizz and "hidden" or "shown"))
end
NS.helpLines[#NS.helpLines + 1] = "/ctint blizzstats  - hide/show Blizzard's stat boxes"
NS.slash.charup = function(a)
    local n = tonumber(a)
    if not n then
        NS.Print("usage: /ctint charup 0-150  (now " .. C().raise .. ")")
        return
    end
    SetRaise(n)
    NS.Print("character window moved up " .. C().raise)
end
NS.helpLines[#NS.helpLines + 1] = "/ctint charup 0-150  - move character window up"

NS.onLoad[#NS.onLoad + 1] = function()
    C()
    CreateCharOptions()
end
NS.onReset = NS.onReset or {}
NS.onReset[#NS.onReset + 1] = function()
    C()
    TogglePane(true)
    ApplyDark()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
for _, e in ipairs({ "UNIT_STATS", "UNIT_AURA", "UNIT_ATTACK_POWER", "UNIT_RANGED_ATTACK_POWER",
    "UNIT_DAMAGE", "UNIT_RANGEDDAMAGE", "UNIT_ATTACK_SPEED", "UNIT_RESISTANCES", "UNIT_MAXHEALTH",
    "UNIT_MAXMANA", "UNIT_MAXRAGE", "UNIT_MAXENERGY", "UNIT_MAXRUNIC_POWER", "UNIT_DISPLAYPOWER",
    "COMBAT_RATING_UPDATE", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_DAMAGE_DONE_MODS",
    "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP", "GET_ITEM_INFO_RECEIVED" }) do
    pcall(ev.RegisterEvent, ev, e) -- skip any event this client doesn't know
end
ev:SetScript("OnEvent", function(_, event, unit)
    if not ClassTintDB then return end
    if event == "PLAYER_LOGIN" then
        _, PLAYER_CLASS = UnitClass("player")
        CreatePane()
        CreateToggleButton()
        HookLevelText()
        CharacterFrame:HookScript("OnShow", function()
            ApplyDark()
            ColorLevelText()
            RaiseCharFrame()
            ApplyHideBlizz()
        end)
        if UpdateUIPanelPositions then hooksecurefunc("UpdateUIPanelPositions", RaiseCharFrame) end
        PaperDollFrame:HookScript("OnShow", ApplyHideBlizz)
        ApplyDark()
        return
    end
    if unit and unit ~= "player" and event:find("^UNIT_") then return end
    if event == "PLAYER_LEVEL_UP" then ColorLevelText() end
    dirty = true
end)
