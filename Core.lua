-- Core.lua: saves the loadouts and equips them. It does not depend on the other files.
--
-- Each loadout belongs to a "line", which is a profession in one expansion, like Midnight Mining:
--     line = { id = 2916, profession = Enum.Profession.Mining }
--     AutoProfGear_Loadouts[line.id] = { tool = item, acc1 = item, acc2 = item }
--     item = { id = 238015, name = <item link> }

local addonName, addonTable = ...

local Core = {}
addonTable.Core = Core

Core.SLOT_KEYS = { "tool", "acc1", "acc2" }

-- Expansions with profession equipment, newest first. To support another one, add it here.
--     level: expansion of its items
--     firstLine: lowest ID of its lines
--     mapID: continent that contains all of its zones
--     gathering: IDs of its gathering lines
Core.EXPANSIONS = {
    { name = "Midnight", level = LE_EXPANSION_MIDNIGHT, firstLine = 2906, mapID = 2537,
        gathering = { Herbalism = 2912, Mining = 2916, Skinning = 2917, Fishing = 2911 } },
    { name = "Khaz Algar", level = LE_EXPANSION_WAR_WITHIN, firstLine = 2871, mapID = 2274,
        gathering = { Herbalism = 2877, Mining = 2881, Skinning = 2882, Fishing = 2876 } },
    { name = "Dragon Isles", level = LE_EXPANSION_DRAGONFLIGHT, firstLine = 2822, mapID = 1978,
        gathering = { Herbalism = 2832, Mining = 2833, Skinning = 2834, Fishing = 2826 } },
}

EventUtil.ContinueOnAddOnLoaded(addonName, function()
    AutoProfGear_Loadouts = AutoProfGear_Loadouts or {}
    AutoProfGear_Settings = AutoProfGear_Settings or {}
end)

function Core.Print(message)
    print("|cFF00FFFF[AutoProfGear]|r " .. message)
end

function Core.GetLineName(line)
    return C_TradeSkillUI.GetProfessionInfoBySkillLineID(line.id).professionName
end

-- Returns the inventory slots of a profession in the order of SLOT_KEYS. The tool slot has the
-- lowest ID. Some professions have only one accessory slot.
function Core.GetSlots(line)
    local slots = C_TradeSkillUI.GetProfessionSlots(line.profession)
    table.sort(slots)
    return slots
end

--------------------------------------------------------------------------------
-- Loadouts
--------------------------------------------------------------------------------

function Core.GetLoadout(line)
    return AutoProfGear_Loadouts[line.id] or {}
end

function Core.HasLoadout(line)
    return next(Core.GetLoadout(line)) ~= nil
end

-- Warns about the items that are not from the expansion of the line.
local function WarnOtherExpansion(line, items)
    local level
    for _, expansion in ipairs(Core.EXPANSIONS) do
        if line.id >= expansion.firstLine then
            level = expansion.level
            break
        end
    end

    local links = {}
    for _, item in pairs(items) do
        local itemLevel = select(15, C_Item.GetItemInfo(item.name))
        if level and itemLevel and itemLevel ~= level then table.insert(links, item.name) end
    end
    if #links > 0 then
        Core.Print("|cFFFF2020Careful:|r saved to " .. Core.GetLineName(line)
            .. ", but from another expansion: " .. table.concat(links, ", "))
    end
end

function Core.SaveItem(line, slotKey, itemID, itemLink)
    local isTool = slotKey == "tool"
    local expectedType = isTool and Enum.InventoryType.IndexProfessionToolType or Enum.InventoryType.IndexProfessionGearType
    if C_Item.GetItemInventoryTypeByID(itemID) ~= expectedType then
        Core.Print(itemLink .. " is not a profession " .. (isTool and "tool." or "accessory."))
        return
    end

    local item = { id = itemID, name = itemLink }
    AutoProfGear_Loadouts[line.id] = Core.GetLoadout(line)
    AutoProfGear_Loadouts[line.id][slotKey] = item
    Core.Print("Saved to " .. slotKey .. ": " .. itemLink)
    WarnOtherExpansion(line, { item })
end

function Core.RemoveItem(line, slotKey)
    local loadout = Core.GetLoadout(line)
    if loadout[slotKey] then
        loadout[slotKey] = nil
        Core.Print("Removed from " .. slotKey)
    end
end

-- Replaces the loadout with the equipment of that profession the player is wearing.
function Core.SaveWorn(line)
    local loadout = {}
    for i, slotID in ipairs(Core.GetSlots(line)) do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID then
            loadout[Core.SLOT_KEYS[i]] = { id = itemID, name = GetInventoryItemLink("player", slotID) }
        end
    end
    if not next(loadout) then
        Core.Print("You are not wearing any equipment for this profession.")
        return
    end

    AutoProfGear_Loadouts[line.id] = loadout
    Core.Print("Worn equipment saved as the " .. Core.GetLineName(line) .. " loadout.")
    WarnOtherExpansion(line, loadout)
end

--------------------------------------------------------------------------------
-- Comparing a loadout with what is worn and in the bags
--------------------------------------------------------------------------------

-- Returns the slots where each item of a loadout can go: accessories can use either of theirs.
local function GetAllowedSlots(line)
    local slots = Core.GetSlots(line)
    local accessorySlots = { slots[2], slots[3] }
    return { tool = { slots[1] }, acc1 = accessorySlots, acc2 = accessorySlots }
end

local function FindWornSlot(item, slots, taken)
    for _, slotID in ipairs(slots) do
        if not taken[slotID] and GetInventoryItemID("player", slotID) == item.id then
            return slotID
        end
    end
end

-- Ignores which copy of an item is worn, so it does not need to look in the bags. A line without
-- loadout has nothing missing, so it counts as worn.
function Core.IsLoadoutWorn(line)
    local slots, taken = GetAllowedSlots(line), {}
    for slotKey, item in pairs(Core.GetLoadout(line)) do
        local slotID = FindWornSlot(item, slots[slotKey], taken)
        if not slotID then return false end
        taken[slotID] = true
    end
    return true
end

-- Returns the items in the bags, as { [itemID] = { copy, copy... } }.
local function ScanBags()
    local bags = {}
    for bag = Enum.BagIndex.Backpack, NUM_BAG_SLOTS do
        for slot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                info.bag, info.slot = bag, slot
                bags[info.itemID] = bags[info.itemID] or {}
                table.insert(bags[info.itemID], info)
            end
        end
    end
    return bags
end

-- Copies of a crafted item share the ID and differ in quality or stats, which are in the link. The
-- link also has the character's level and spec, which change over time: leave them out.
local LEVEL_AND_SPEC = "^(" .. ("[^:]*:"):rep(8) .. ")[^:]*:[^:]*:"

local function IsSameCopy(link, otherLink)
    local data, otherData = (link or ""):match("item:([^|]+)"), otherLink:match("item:([^|]+)")
    return data ~= nil and data:gsub(LEVEL_AND_SPEC, "%1") == otherData:gsub(LEVEL_AND_SPEC, "%1")
end

-- Returns the saved copy of an item. If it is gone, returns any other copy, because recrafting or
-- enchanting an item changes its link.
local function FindInBags(item, bags)
    local copies = bags[item.id] or {}
    for _, info in ipairs(copies) do
        if IsSameCopy(item.name, info.hyperlink) then return info, true end
    end
    return copies[1], false
end

local function GetUniqueCategory(itemID)
    return (select(4, C_Item.GetItemUniquenessByID(itemID)))
end

-- Only one accessory of each unique category (hat, apron...) can be worn, so a new one has to
-- replace the worn one. Otherwise an empty slot is preferred.
local function ChooseSlot(itemID, slots, taken)
    local category, choice = GetUniqueCategory(itemID), nil
    for _, slotID in ipairs(slots) do
        if not taken[slotID] then
            local wornID = GetInventoryItemID("player", slotID)
            if wornID and category and GetUniqueCategory(wornID) == category then return slotID end
            if not choice or not wornID then choice = slotID end
        end
    end
    return choice
end

-- Returns the bag items to equip, each with its targetSlot, and the names of the items not found.
local function PlanEquip(line, bags)
    local loadout, slots = Core.GetLoadout(line), GetAllowedSlots(line)
    local moves, missing, taken, found = {}, {}, {}, {}

    -- First the slots that stay as they are, so that no new item takes them.
    for _, slotKey in ipairs(Core.SLOT_KEYS) do
        local item = loadout[slotKey]
        if item then
            local wornSlot = FindWornSlot(item, slots[slotKey], taken)
            local info, isSaved = FindInBags(item, bags)
            if wornSlot and (not isSaved or IsSameCopy(item.name, GetInventoryItemLink("player", wornSlot))) then
                taken[wornSlot] = true
            elseif info then
                found[slotKey] = info
            else
                table.insert(missing, item.name or "item " .. item.id)
            end
        end
    end

    for _, slotKey in ipairs(Core.SLOT_KEYS) do
        local info = found[slotKey]
        local targetSlot = info and ChooseSlot(info.itemID, slots[slotKey], taken)
        if targetSlot then
            info.targetSlot = targetSlot
            taken[targetSlot] = true
            table.insert(moves, info)
        end
    end
    return moves, missing
end

--------------------------------------------------------------------------------
-- Equipping
--
-- Equipping takes a moment and the game can refuse it (combat, locked item, busy cursor...). So
-- requests wait in a queue, and each pass equips what is missing until the loadout is worn.
--------------------------------------------------------------------------------

local RETRY_DELAY = 0.5
local MAX_ATTEMPTS = 5

local queue = {} -- [profession] = { line, isManual, attempts }
local isQueueScheduled = false
local ProcessQueue

local function ScheduleQueue(delay)
    if isQueueScheduled then return end
    isQueueScheduled = true
    C_Timer.After(delay, function()
        isQueueScheduled = false
        ProcessQueue()
    end)
end

local function EquipFromBag(info)
    if info.isLocked or IsInventoryItemLocked(info.targetSlot) or GetCursorInfo() then return end

    C_Container.PickupContainerItem(info.bag, info.slot)
    if C_PaperDollInfo.CursorCanGoInSlot(info.targetSlot) then
        PickupInventoryItem(info.targetSlot)
        -- An unbound item stays on the cursor while the game asks to confirm the binding.
        if not info.isBound then return end
    end
    ClearCursor()
end

function ProcessQueue()
    if InCombatLockdown() then return end -- PLAYER_REGEN_ENABLED resumes the queue.

    local bags = ScanBags()
    for profession, request in pairs(queue) do
        local moves, missing = PlanEquip(request.line, bags)

        if #moves > 0 and request.attempts < MAX_ATTEMPTS then
            request.attempts = request.attempts + 1
            for _, info in ipairs(moves) do EquipFromBag(info) end
            ScheduleQueue(RETRY_DELAY)
        else
            queue[profession] = nil
            if #moves > 0 then
                Core.Print("Could not equip the whole " .. Core.GetLineName(request.line) .. " set. Please try again.")
            elseif request.attempts > 0 then
                Core.Print(Core.GetLineName(request.line) .. " set equipped.")
            end
            if #missing > 0 and (request.isManual or request.attempts > 0) then
                Core.Print("Not in your bags: " .. table.concat(missing, ", "))
            end
        end
    end
end

-- Equips a loadout now, or when combat ends. It replaces any earlier request of that profession, also
-- when the line has no loadout. isManual marks a direct request from the player.
function Core.RequestEquip(line, isManual)
    local request = queue[line.profession]
    if not Core.HasLoadout(line) then
        queue[line.profession] = nil
    elseif not request or request.line.id ~= line.id then
        queue[line.profession] = { line = line, isManual = isManual, attempts = 0 }
        ScheduleQueue(0)
    end
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
eventFrame:SetScript("OnEvent", function()
    if next(queue) then ScheduleQueue(0) end
end)
