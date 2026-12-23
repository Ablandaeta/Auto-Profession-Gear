local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = {}
addonTable.Gathering = Gathering

Gathering.MODE_MANUAL = "manual"
Gathering.MODE_AUTO = "auto"

-- Professions used out in the world, without opening the profession window.
-- baseLine is the skill line GetProfessionInfo returns for the profession.
local PROFESSIONS = {
    { id = Enum.Profession.Herbalism, baseLine = 182 },
    { id = Enum.Profession.Mining, baseLine = 186 },
    { id = Enum.Profession.Skinning, baseLine = 393 },
    { id = Enum.Profession.Fishing, baseLine = 356 },
}

-- Expansions with profession equipment, newest first. mapID is the continent that contains all of
-- the expansion's zones; lines are the expansion skill lines, which are also the loadout keys.
Gathering.EXPANSIONS = {
    {
        name = "Midnight",
        mapID = 2537,
        lines = {
            [Enum.Profession.Herbalism] = 2912,
            [Enum.Profession.Mining] = 2916,
            [Enum.Profession.Skinning] = 2917,
            [Enum.Profession.Fishing] = 2911,
        },
    },
    {
        name = "Khaz Algar",
        mapID = 2274,
        lines = {
            [Enum.Profession.Herbalism] = 2877,
            [Enum.Profession.Mining] = 2881,
            [Enum.Profession.Skinning] = 2882,
            [Enum.Profession.Fishing] = 2876,
        },
    },
    {
        name = "Dragon Isles",
        mapID = 1978,
        lines = {
            [Enum.Profession.Herbalism] = 2832,
            [Enum.Profession.Mining] = 2833,
            [Enum.Profession.Skinning] = 2834,
            [Enum.Profession.Fishing] = 2826,
        },
    },
}

-- Name in the game's language, with the English one as a fallback.
function Gathering.GetName(expansion)
    local info = Core.GetLineInfo(expansion.lines[Enum.Profession.Herbalism])
    local name = info and info.expansionName
    return name and name ~= "" and name or expansion.name
end

function Gathering.GetKnownProfessions()
    local knownLines = {}
    local prof1, prof2, _, fishing = GetProfessions()
    for _, index in pairs({ prof1 or false, prof2 or false, fishing or false }) do
        if index then
            knownLines[(select(7, GetProfessionInfo(index)))] = true
        end
    end

    local known = {}
    for _, profession in ipairs(PROFESSIONS) do
        if knownLines[profession.baseLine] then
            table.insert(known, profession.id)
        end
    end
    return known
end

-- Expansion of the zone the player is in, or nil outside of the supported continents.
function Gathering.GetZoneExpansion()
    local mapID = C_Map.GetBestMapForUnit("player")
    while mapID and mapID > 0 do
        for _, expansion in ipairs(Gathering.EXPANSIONS) do
            if expansion.mapID == mapID then return expansion end
        end
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
    end
end

-- Returns whether the expansion has a saved set for the player's gathering professions, whether that
-- set is fully worn, and how many of its items are neither worn nor in the bags.
function Gathering.GetSetState(expansion)
    local hasSet, isWorn, missingCount = false, true, 0
    for _, profession in ipairs(Gathering.GetKnownProfessions()) do
        local skillLineID = expansion.lines[profession]
        if Core.HasLoadout(skillLineID) then
            hasSet = true
            local moves, missing = Core.PlanLoadout(skillLineID, profession)
            missingCount = missingCount + #missing
            if #moves > 0 or #missing > 0 then isWorn = false end
        end
    end
    return hasSet, hasSet and isWorn, missingCount
end

--------------------------------------------------------------------------------
-- Switching sets
--------------------------------------------------------------------------------

-- In automatic mode, a set chosen by hand is kept until the player enters another expansion.
local lastZoneExpansion
local keepManualChoice = false

function Gathering.Equip(expansion, isManual)
    if isManual then
        lastZoneExpansion = Gathering.GetZoneExpansion()
        keepManualChoice = expansion ~= lastZoneExpansion
        if InCombatLockdown() then
            Core.Print("You are in combat: the set will be equipped when it ends.")
        end
    end

    for _, profession in ipairs(Gathering.GetKnownProfessions()) do
        local skillLineID = expansion.lines[profession]
        if Core.HasLoadout(skillLineID) then
            Core.RequestEquip(skillLineID, profession, isManual)
        end
    end
end

-- Automatic mode: equips the set of the current zone. Does nothing in manual mode.
function Gathering.SyncToZone()
    -- The profession window has its own selection; Core calls this again when it closes.
    if Gathering.GetMode() ~= Gathering.MODE_AUTO or Core.IsWindowOpen() then return end

    local expansion = Gathering.GetZoneExpansion()
    if not expansion then return end

    if expansion ~= lastZoneExpansion then
        lastZoneExpansion = expansion
        keepManualChoice = false
    end
    if keepManualChoice then return end

    local hasSet, isWorn = Gathering.GetSetState(expansion)
    if hasSet and not isWorn then
        Gathering.Equip(expansion, false)
    end
end

function Gathering.GetMode()
    return AutoProfGear_Settings.mode == Gathering.MODE_AUTO and Gathering.MODE_AUTO or Gathering.MODE_MANUAL
end

function Gathering.SetMode(mode)
    AutoProfGear_Settings.mode = mode
    keepManualChoice = false
    Gathering.SyncToZone()
    addonTable.Broker.Refresh()
end

-- Saves the worn equipment of every gathering profession as the set of an expansion.
function Gathering.SaveWorn(expansion)
    local saved = {}
    for _, profession in ipairs(Gathering.GetKnownProfessions()) do
        local skillLineID = expansion.lines[profession]
        if Core.SaveEquipped(skillLineID, profession) then
            table.insert(saved, Core.GetLineInfo(skillLineID).professionName)
        end
    end

    if #saved > 0 then
        Core.Print("Saved worn equipment as: " .. table.concat(saved, ", "))
    else
        Core.Print("You are not wearing any gathering equipment.")
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
eventFrame:SetScript("OnEvent", function(self, event)
    -- Map and bag data are not always ready while the event fires.
    C_Timer.After(event == "PLAYER_ENTERING_WORLD" and 2 or 0.5, function()
        Gathering.SyncToZone()
        addonTable.Broker.Refresh()
    end)
end)
