local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = {}
addonTable.Gathering = Gathering

local HERBALISM, MINING = Enum.Profession.Herbalism, Enum.Profession.Mining
local SKINNING, FISHING = Enum.Profession.Skinning, Enum.Profession.Fishing

-- Gathering professions by the skill line GetProfessionInfo returns.
local PROFESSIONS = { [182] = HERBALISM, [186] = MINING, [393] = SKINNING, [356] = FISHING }

-- Expansions with profession equipment, newest first. mapID is the continent that contains all of
-- the expansion's zones; lines are the expansion skill lines, which are also the loadout keys.
Gathering.EXPANSIONS = {
    { name = "Midnight", mapID = 2537, lines = { [HERBALISM] = 2912, [MINING] = 2916, [SKINNING] = 2917, [FISHING] = 2911 } },
    { name = "Khaz Algar", mapID = 2274, lines = { [HERBALISM] = 2877, [MINING] = 2881, [SKINNING] = 2882, [FISHING] = 2876 } },
    { name = "Dragon Isles", mapID = 1978, lines = { [HERBALISM] = 2832, [MINING] = 2833, [SKINNING] = 2834, [FISHING] = 2826 } },
}

Gathering.MODES = {
    { id = "manual", name = "Manual", tooltip = "Sets only change when you choose them." },
    { id = "auto", name = "Automatic by zone", tooltip = "Entering an expansion's zone equips its set, after combat if needed." },
}

-- Returns the player's gathering professions in an expansion, as { [skillLineID] = profession }, and
-- their names, as { [skillLineID] = name }.
local function GetLines(expansion)
    local lines, names = {}, {}
    local prof1, prof2, _, fishing = GetProfessions()
    for _, index in pairs({ prof1 = prof1, prof2 = prof2, fishing = fishing }) do
        local name, _, _, _, _, _, baseLine = GetProfessionInfo(index)
        local profession = PROFESSIONS[baseLine]
        if profession then
            local skillLineID = expansion.lines[profession]
            lines[skillLineID], names[skillLineID] = profession, name
        end
    end
    return lines, names
end

-- Expansion of the zone the player is in, or nil outside of the supported continents.
function Gathering.GetZoneExpansion()
    local mapID = C_Map.GetBestMapForUnit("player")
    while mapID do
        for _, expansion in ipairs(Gathering.EXPANSIONS) do
            if expansion.mapID == mapID then return expansion end
        end
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
    end
end

-- Whether the set of an expansion is worn, or nil if there is no set saved.
function Gathering.IsWorn(expansion)
    local isWorn
    for skillLineID, profession in pairs(GetLines(expansion)) do
        if Core.HasLoadout(skillLineID) then
            isWorn = isWorn ~= false and Core.IsLoadoutWorn(skillLineID, profession)
        end
    end
    return isWorn
end

-- Name of an expansion with the professions that have a set saved, as in "Midnight (Mining)".
function Gathering.GetSetName(expansion)
    local saved = {}
    for skillLineID, name in pairs((select(2, GetLines(expansion)))) do
        if Core.HasLoadout(skillLineID) then table.insert(saved, name) end
    end
    table.sort(saved)
    return expansion.name .. (#saved > 0 and " (" .. table.concat(saved, ", ") .. ")" or "")
end

-- In automatic mode, choosing another set by hand turns off the switching until the player leaves
-- for another expansion.
local overriddenExpansion

function Gathering.Equip(expansion, isManual)
    if isManual then
        local zoneExpansion = Gathering.GetZoneExpansion()
        overriddenExpansion = expansion ~= zoneExpansion and zoneExpansion or nil
        if InCombatLockdown() then
            Core.Print("You are in combat: the set will be equipped when it ends.")
        end
    end

    for skillLineID, profession in pairs(GetLines(expansion)) do
        Core.RequestEquip(skillLineID, profession, isManual)
    end
end

-- Equips the set of the current zone in automatic mode. The profession window has its own
-- selection, so nothing changes while it is open; Core calls this again when it closes.
function Gathering.SyncToZone()
    local expansion = Gathering.GetZoneExpansion()
    if Gathering.GetMode() ~= "auto" or Core.IsWindowOpen() or not expansion then return end
    if expansion == overriddenExpansion then return end

    overriddenExpansion = nil
    if Gathering.IsWorn(expansion) == false then
        Gathering.Equip(expansion, false)
    end
end

function Gathering.GetMode()
    return AutoProfGear_Settings.mode or "manual"
end

function Gathering.SetMode(mode)
    AutoProfGear_Settings.mode = mode
    overriddenExpansion = nil
    Gathering.SyncToZone()
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:SetScript("OnEvent", function()
    -- Map and bag data are not always ready while the event fires.
    C_Timer.After(2, function()
        Gathering.SyncToZone()
        addonTable.Broker.Refresh()
    end)
end)
