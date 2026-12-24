-- Gathering.lua: the equipment to wear out in the world. Uses Core.lua.
--
-- Crafting equipment only matters in the profession window, but gathering is done without opening
-- it. So the loadouts of all the player's gathering professions in an expansion make a "set", which
-- is switched from the menu or, in automatic mode, by entering a zone of that expansion.

local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = {}
addonTable.Gathering = Gathering

-- Gathering professions, by the ID that GetProfessionInfo returns.
local PROFESSIONS = { [182] = "Herbalism", [186] = "Mining", [393] = "Skinning", [356] = "Fishing" }

Gathering.MODES = {
    { id = "manual", name = "Manual", tooltip = "Sets only change when you choose them." },
    { id = "auto", name = "Automatic by zone", tooltip = "Entering an expansion's zone equips its set, after combat if needed." },
}

--------------------------------------------------------------------------------
-- Sets
--------------------------------------------------------------------------------

-- Returns the lines (see Core.lua) of the player's gathering professions in an expansion.
local function GetLines(expansion)
    local lines = {}
    local prof1, prof2, _, fishing = GetProfessions()
    for _, index in pairs({ prof1, prof2, fishing }) do
        local name, _, _, _, _, _, professionID = GetProfessionInfo(index)
        local key = PROFESSIONS[professionID]
        if key then
            table.insert(lines, { id = expansion.gathering[key], profession = Enum.Profession[key], professionName = name })
        end
    end
    return lines
end

function Gathering.HasSet(expansion)
    for _, line in ipairs(GetLines(expansion)) do
        if Core.HasLoadout(line) then return true end
    end
    return false
end

function Gathering.IsSetWorn(expansion)
    for _, line in ipairs(GetLines(expansion)) do
        if not Core.IsLoadoutWorn(line) then return false end
    end
    return Gathering.HasSet(expansion)
end

-- Whether an expansion has a set that is not worn. Accepts nil, for zones without expansion.
function Gathering.CanSwitchTo(expansion)
    return expansion ~= nil and Gathering.HasSet(expansion) and not Gathering.IsSetWorn(expansion)
end

-- Returns the name of a set with the professions saved in it, like "Midnight (Herbalism, Mining)".
function Gathering.GetSetName(expansion)
    local names = {}
    for _, line in ipairs(GetLines(expansion)) do
        if Core.HasLoadout(line) then table.insert(names, line.professionName) end
    end
    table.sort(names)
    return expansion.name .. (#names > 0 and " (" .. table.concat(names, ", ") .. ")" or "")
end

local function EquipSet(expansion, isManual)
    for _, line in ipairs(GetLines(expansion)) do
        Core.RequestEquip(line, isManual)
    end
end

--------------------------------------------------------------------------------
-- Switching by zone
--------------------------------------------------------------------------------

-- Expansion where the player chose another set by hand. Automatic mode respects that choice until
-- the player goes to a different expansion.
local overriddenExpansion

-- Returns the expansion of the zone the player is in, or nil.
function Gathering.GetZoneExpansion()
    local mapID = C_Map.GetBestMapForUnit("player")
    while mapID do
        for _, expansion in ipairs(Core.EXPANSIONS) do
            if expansion.mapID == mapID then return expansion end
        end
        local info = C_Map.GetMapInfo(mapID)
        mapID = info and info.parentMapID
    end
end

-- Equips the set of the zone, in automatic mode. While the profession window is open, the expansion
-- chosen there decides.
local function SyncToZone()
    local expansion = Gathering.GetZoneExpansion()
    local isWindowOpen = ProfessionsFrame and ProfessionsFrame:IsShown()
    if Gathering.GetMode() ~= "auto" or isWindowOpen or not expansion then return end
    if expansion == overriddenExpansion then return end

    overriddenExpansion = nil
    if Gathering.CanSwitchTo(expansion) then EquipSet(expansion, false) end
end

-- Equips the set the player chose.
function Gathering.ChooseSet(expansion)
    local zoneExpansion = Gathering.GetZoneExpansion()
    overriddenExpansion = expansion ~= zoneExpansion and zoneExpansion or nil
    if InCombatLockdown() then
        Core.Print("You are in combat: the set will be equipped when it ends.")
    end
    EquipSet(expansion, true)
end

function Gathering.GetMode()
    return AutoProfGear_Settings.mode or "manual"
end

function Gathering.SetMode(mode)
    AutoProfGear_Settings.mode = mode
    overriddenExpansion = nil
    SyncToZone()
end

-- The map is not always ready when a zone event fires, and changing profession closes the window
-- for an instant: wait a little before looking.
local DELAYS = { PLAYER_ENTERING_WORLD = 2, ZONE_CHANGED_NEW_AREA = 2, TRADE_SKILL_CLOSE = 0.5 }

local eventFrame = CreateFrame("Frame")
for event in pairs(DELAYS) do eventFrame:RegisterEvent(event) end
eventFrame:SetScript("OnEvent", function(self, event)
    C_Timer.After(DELAYS[event], SyncToZone)
end)
