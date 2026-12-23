local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = addonTable.Gathering
local Broker = {}
addonTable.Broker = Broker

local TITLE = "Auto Profession Gear"

local function Colorize(color, text)
    return "|cFF" .. color .. text .. "|r"
end

--------------------------------------------------------------------------------
-- Menu
--------------------------------------------------------------------------------

local function IsSetWorn(expansion)
    local _, isWorn = Gathering.GetSetState(expansion)
    return isWorn
end

local function EquipSet(expansion)
    Gathering.Equip(expansion, true)
end

local function IsMode(mode)
    return Gathering.GetMode() == mode
end

local function BuildMenu(owner, root)
    root:CreateTitle("Gathering sets")
    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        local option = root:CreateRadio(Gathering.GetName(expansion), IsSetWorn, EquipSet, expansion)
        option:SetEnabled((Gathering.GetSetState(expansion)))
    end

    local save = root:CreateButton("Save worn equipment as")
    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        save:CreateButton(Gathering.GetName(expansion), Gathering.SaveWorn, expansion)
    end

    root:CreateDivider()
    root:CreateTitle("Mode")
    root:CreateRadio("Manual", IsMode, Gathering.SetMode, Gathering.MODE_MANUAL)
    root:CreateRadio("Automatic by zone", IsMode, Gathering.SetMode, Gathering.MODE_AUTO)

    root:CreateDivider()
    root:CreateButton("Settings", function() addonTable.Options.Open() end)
end

function Broker.OpenMenu(owner)
    -- Wait a frame: a click inside another menu closes every open menu right after its callback.
    C_Timer.After(0, function()
        MenuUtil.CreateContextMenu(owner or UIParent, BuildMenu)
    end)
end

--------------------------------------------------------------------------------
-- Clicks and tooltip
--------------------------------------------------------------------------------

-- Equips the set of the current zone. Returns false if there is nothing to switch to.
local function EquipZoneSet()
    local expansion = Gathering.GetZoneExpansion()
    if not expansion then return false end

    local hasSet, isWorn = Gathering.GetSetState(expansion)
    if not hasSet or isWorn then return false end

    EquipSet(expansion)
    return true
end

local function OnClick(owner, button)
    GameTooltip:Hide()
    if button == "RightButton" or not EquipZoneSet() then
        Broker.OpenMenu(owner)
    end
end

local function OnTooltipShow(tooltip)
    local zoneExpansion = Gathering.GetZoneExpansion()

    tooltip:AddLine(TITLE)
    tooltip:AddDoubleLine("Zone", zoneExpansion and Gathering.GetName(zoneExpansion) or "Other", nil, nil, nil, 1, 1, 1)
    tooltip:AddDoubleLine("Mode", IsMode(Gathering.MODE_AUTO) and "Automatic by zone" or "Manual", nil, nil, nil, 1, 1, 1)
    tooltip:AddLine(" ")

    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        local hasSet, isWorn, missingCount = Gathering.GetSetState(expansion)
        local status
        if not hasSet then
            status = Colorize("808080", "No set saved")
        elseif isWorn then
            status = Colorize("20FF20", "Equipped")
        elseif missingCount > 0 then
            status = Colorize("FF2020", missingCount .. " not in your bags")
        else
            status = Colorize("FFFFFF", "Ready")
        end
        tooltip:AddDoubleLine(Gathering.GetName(expansion), status)
    end

    tooltip:AddLine(" ")
    tooltip:AddLine("Left-click: equip the set of this zone", 0.5, 0.5, 0.5)
    tooltip:AddLine("Right-click: choose or save a set", 0.5, 0.5, 0.5)
end

--------------------------------------------------------------------------------
-- Data object
--------------------------------------------------------------------------------

local dataObject = LibStub("LibDataBroker-1.1"):NewDataObject("AutoProfGear", {
    type = "data source",
    label = "Gathering",
    text = "...",
    icon = "Interface\\Icons\\ui_profession_herbalism",
    OnClick = OnClick,
    OnTooltipShow = OnTooltipShow,
})

-- Shows the worn set, in red when the zone's own set is saved but not worn.
local function UpdateText()
    local zoneExpansion = Gathering.GetZoneExpansion()
    local hasAnySet, wornExpansion, isMismatched = false, nil, false

    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        local hasSet, isWorn = Gathering.GetSetState(expansion)
        hasAnySet = hasAnySet or hasSet
        if isWorn and (not wornExpansion or expansion == zoneExpansion) then
            wornExpansion = expansion
        end
        if expansion == zoneExpansion and hasSet and not isWorn then
            isMismatched = true
        end
    end

    local text = "No sets"
    if hasAnySet then
        text = wornExpansion and Gathering.GetName(wornExpansion) or "No full set"
    end
    dataObject.text = isMismatched and Colorize("FF2020", text) or text
end

local isRefreshPending = false

-- Equipment events arrive in bursts, so refreshes are grouped.
function Broker.Refresh()
    if isRefreshPending then return end
    isRefreshPending = true
    C_Timer.After(0.1, function()
        isRefreshPending = false
        UpdateText()
    end)
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("PROFESSION_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("SKILL_LINES_CHANGED")
eventFrame:SetScript("OnEvent", Broker.Refresh)

--------------------------------------------------------------------------------
-- Addon compartment (minimap) and slash command, for players without a broker display
--------------------------------------------------------------------------------

function AutoProfGear_OnAddonCompartmentClick(_, button)
    OnClick(UIParent, button)
end

function AutoProfGear_OnAddonCompartmentEnter(_, owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    OnTooltipShow(GameTooltip)
    GameTooltip:Show()
end

function AutoProfGear_OnAddonCompartmentLeave()
    GameTooltip:Hide()
end

SLASH_AUTOPROFGEAR1 = "/apg"
SlashCmdList.AUTOPROFGEAR = function(message)
    local command = strtrim(message):lower()
    if command == "" then
        Broker.OpenMenu()
    elseif command == "zone" then
        if not EquipZoneSet() then
            Core.Print("There is no set to switch to in this zone.")
        end
    elseif command == Gathering.MODE_AUTO or command == Gathering.MODE_MANUAL then
        Gathering.SetMode(command)
        Core.Print("Mode: " .. command)
    elseif command == "settings" then
        addonTable.Options.Open()
    else
        Core.Print("/apg (menu), /apg zone, /apg auto, /apg manual, /apg settings")
    end
end
