local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = addonTable.Gathering
local Broker = {}
addonTable.Broker = Broker

local function EquipSet(expansion)
    Gathering.Equip(expansion, true)
end

local function IsMode(modeID)
    return Gathering.GetMode() == modeID
end

local function BuildMenu(owner, root)
    root:CreateTitle("Gathering sets")
    local hasSets = false
    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        local option = root:CreateRadio(Gathering.GetSetName(expansion), Gathering.IsWorn, EquipSet, expansion)
        local isSaved = Gathering.IsWorn(expansion) ~= nil
        option:SetEnabled(isSaved)
        hasSets = hasSets or isSaved
    end
    if not hasSets then
        root:CreateTitle("Save them in the profession window")
    end

    root:CreateTitle("Switch gathering sets")
    for _, mode in ipairs(Gathering.MODES) do
        root:CreateRadio(mode.name, IsMode, Gathering.SetMode, mode.id)
    end

    root:CreateTitle("Crafting sets")
    root:CreateTitle("Switch with the expansion of the profession window", HIGHLIGHT_FONT_COLOR)
end

function Broker.OpenMenu(owner)
    -- Wait a frame: a click inside another menu closes every open menu right after its callback.
    C_Timer.After(0, function()
        MenuUtil.CreateContextMenu(owner, BuildMenu)
    end)
end

-- Left-click equips the set of the zone, or opens the menu if there is nothing to switch to.
local function OnClick(owner, button)
    GameTooltip:Hide()
    local expansion = Gathering.GetZoneExpansion()
    if button ~= "RightButton" and expansion and Gathering.IsWorn(expansion) == false then
        EquipSet(expansion)
    else
        Broker.OpenMenu(owner)
    end
end

local function OnTooltipShow(tooltip)
    tooltip:AddLine("Auto Profession Gear")
    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        local isWorn = Gathering.IsWorn(expansion)
        local status = isWorn and "|cFF20FF20Equipped|r" or isWorn == false and "Saved" or "|cFF808080No set|r"
        local isZone = expansion == Gathering.GetZoneExpansion()
        tooltip:AddDoubleLine(expansion.name .. (isZone and " (this zone)" or ""), status, nil, nil, nil, 1, 1, 1)
    end
    tooltip:AddLine("Left-click: equip the gathering set of this zone", 0.5, 0.5, 0.5)
    tooltip:AddLine("Right-click: open the menu", 0.5, 0.5, 0.5)
end

local dataObject

-- Shows the worn set, in red when the zone's own set is saved but not worn.
function Broker.Refresh()
    if not dataObject then return end

    local zoneExpansion = Gathering.GetZoneExpansion()
    local isZoneSetWorn = zoneExpansion and Gathering.IsWorn(zoneExpansion)
    local worn = isZoneSetWorn and zoneExpansion
    for _, expansion in ipairs(Gathering.EXPANSIONS) do
        worn = worn or (Gathering.IsWorn(expansion) and expansion)
    end

    local text = worn and worn.name or "No set"
    dataObject.text = isZoneSetWorn == false and "|cFFFF2020" .. text .. "|r" or text
end

EventUtil.ContinueOnPlayerLogin(function()
    -- Display addons (Titan Panel, ChocolateBar...) include LibDataBroker, the list where they look
    -- for things to show. If none is installed there is no list, and no bar to appear on.
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    if not LDB then return end

    dataObject = LDB:NewDataObject("AutoProfGear", {
        type = "data source",
        label = "Gathering",
        text = "...",
        icon = "Interface\\Icons\\ui_profession_herbalism",
        OnClick = OnClick,
        OnTooltipShow = OnTooltipShow,
    })
end)

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eventFrame:RegisterEvent("PROFESSION_EQUIPMENT_CHANGED")
eventFrame:SetScript("OnEvent", Broker.Refresh)

-- Addon button on the minimap (see the .toc) and slash command, which need no display addon.
function AutoProfGear_OnAddonCompartmentClick(_, button)
    OnClick(UIParent, button)
end

function AutoProfGear_OnAddonCompartmentEnter(_, owner)
    GameTooltip:SetOwner(owner, "ANCHOR_LEFT")
    OnTooltipShow(GameTooltip)
    GameTooltip:Show()
end

SLASH_AUTOPROFGEAR1 = "/apg"
SlashCmdList.AUTOPROFGEAR = function(message)
    if strtrim(message) == "zone" then
        OnClick(UIParent, "LeftButton")
    else
        Broker.OpenMenu(UIParent)
    end
end
