local addonName, addonTable = ...

local Core = {}
addonTable.Core = Core

local SLOT_KEYS = { "tool", "acc1", "acc2" }
local RETRY_DELAY = 0.5
local MAX_ATTEMPTS = 5

-- Inventory slots that can hold profession equipment, keyed by slot ID.
local PROFESSION_SLOTS = {}
for _, slotName in ipairs({
    "Prof0ToolSlot", "Prof0Gear0Slot", "Prof0Gear1Slot",
    "Prof1ToolSlot", "Prof1Gear0Slot", "Prof1Gear1Slot",
    "CookingToolSlot", "CookingGear0Slot",
    "FishingToolSlot", "FishingGear0Slot", "FishingGear1Slot",
}) do
    local slotID = C_PaperDollInfo.GetInventorySlotInfo(slotName)
    if slotID then
        PROFESSION_SLOTS[slotID] = {
            name = slotName,
            isTool = slotName:find("Tool", 1, true) ~= nil,
        }
    end
end

-- Expansion skill line and profession currently open in the profession window.
local currentProfessionID, currentProfession

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, loadedAddon)
    if loadedAddon == addonName then
        if type(AutoProfGear_Loadouts) ~= "table" then
            AutoProfGear_Loadouts = {}
        end
        if type(AutoProfGear_Settings) ~= "table" then
            AutoProfGear_Settings = {}
        end
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

function Core.Print(message)
    print("|cFF00FFFF[AutoProfGear]|r " .. message)
end

function Core.GetLineInfo(skillLineID)
    return C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLineID)
end

function Core.HasLoadout(skillLineID)
    local loadout = AutoProfGear_Loadouts[skillLineID]
    return loadout ~= nil and next(loadout) ~= nil
end

-- Returns the enabled tool slots and accessory slots of a profession.
function Core.GetSlots(profession)
    local toolSlots, gearSlots = {}, {}
    for _, slotID in ipairs(C_TradeSkillUI.GetProfessionSlots(profession)) do
        local slot = PROFESSION_SLOTS[slotID]
        if slot and C_PaperDollInfo.IsInventorySlotEnabled(slot.name) then
            table.insert(slot.isTool and toolSlots or gearSlots, slotID)
        end
    end
    table.sort(gearSlots)
    return toolSlots, gearSlots
end

--------------------------------------------------------------------------------
-- Finding items
--------------------------------------------------------------------------------

-- Two crafted items can share an itemID and differ in quality or stats, so items are compared by
-- link. The link also holds the character's level and spec, which change over time: drop them.
local LINK_LEVEL_AND_SPEC = "^(" .. ("[^:]*:"):rep(8) .. ")[^:]*:[^:]*:"

local function GetFingerprint(itemLink)
    local payload = itemLink and itemLink:match("item:([^|]+)")
    return payload and (payload:gsub(LINK_LEVEL_AND_SPEC, "%1::"))
end

-- Finds a saved item. Returns its inventory slot if it is worn, or nil and its position in the bags.
-- An exact match wins; otherwise any copy of the item is accepted, because recrafting or enchanting
-- an item changes its link.
local function FindItem(item, slots, taken)
    local fingerprint = GetFingerprint(item.name)
    local wornSlot

    for _, slotID in ipairs(slots) do
        if not taken[slotID] and GetInventoryItemID("player", slotID) == item.id then
            if GetFingerprint(GetInventoryItemLink("player", slotID)) == fingerprint then
                return slotID
            end
            wornSlot = wornSlot or slotID
        end
    end

    local best, bestLevel
    for bag = Enum.BagIndex.Backpack, NUM_BAG_SLOTS do
        for bagSlot = 1, C_Container.GetContainerNumSlots(bag) do
            local info = C_Container.GetContainerItemInfo(bag, bagSlot)
            if info and info.itemID == item.id then
                local found = { bag = bag, bagSlot = bagSlot, isLocked = info.isLocked, isBound = info.isBound }
                if GetFingerprint(info.hyperlink) == fingerprint then
                    return nil, found
                end
                local level = C_Item.GetDetailedItemLevelInfo(info.hyperlink) or 0
                if not best or level > bestLevel then
                    best, bestLevel = found, level
                end
            end
        end
    end

    if wornSlot then
        return wornSlot
    end
    return nil, best
end

-- Compares a loadout with what is worn. Returns the moves needed to complete it, the items that are
-- neither worn nor in the bags, and the slots that already hold the right item.
function Core.PlanLoadout(skillLineID, profession)
    local moves, missing, taken = {}, {}, {}
    local loadout = AutoProfGear_Loadouts[skillLineID]
    if not loadout then return moves, missing, taken end

    local toolSlots, gearSlots = Core.GetSlots(profession)
    local usedGearSlots = 0

    for _, slotKey in ipairs(SLOT_KEYS) do
        local item = loadout[slotKey]
        local slots = slotKey == "tool" and toolSlots or gearSlots
        local hasRoom = #slots > 0
        if item and slots == gearSlots then
            usedGearSlots = usedGearSlots + 1
            hasRoom = usedGearSlots <= #gearSlots
        end

        if item and hasRoom then
            local wornSlot, position = FindItem(item, slots, taken)
            if wornSlot then
                taken[wornSlot] = true
            elseif position then
                table.insert(moves, { item = item, slots = slots, position = position })
            else
                table.insert(missing, item)
            end
        end
    end

    return moves, missing, taken
end

--------------------------------------------------------------------------------
-- Equipping
--------------------------------------------------------------------------------

local function GetUniqueCategory(itemID)
    return (select(4, C_Item.GetItemUniquenessByID(itemID)))
end

-- Accessories can be unique-equipped per category (one hat, one apron...), so a new item has to
-- replace the worn item of its own category. Otherwise an empty slot is preferred.
local function ChooseSlot(item, slots, taken)
    local category = GetUniqueCategory(item.id)
    local choice, choiceIsEmpty

    for _, slotID in ipairs(slots) do
        if not taken[slotID] then
            local wornID = GetInventoryItemID("player", slotID)
            if wornID and category and GetUniqueCategory(wornID) == category then
                return slotID
            end
            if not choice or (not wornID and not choiceIsEmpty) then
                choice, choiceIsEmpty = slotID, not wornID
            end
        end
    end

    return choice
end

local function RunMoves(moves, taken)
    for _, move in ipairs(moves) do
        local slotID = ChooseSlot(move.item, move.slots, taken)
        if slotID then
            taken[slotID] = true

            local position = move.position
            local isBusy = position.isLocked or IsInventoryItemLocked(slotID) or GetCursorInfo() ~= nil
            if not isBusy then
                C_Container.PickupContainerItem(position.bag, position.bagSlot)
                if C_PaperDollInfo.CursorCanGoInSlot(slotID) then
                    PickupInventoryItem(slotID)
                    -- Unbound items stay on the cursor while the game asks to confirm the binding.
                    if position.isBound and CursorHasItem() then ClearCursor() end
                else
                    ClearCursor()
                end
            end
        end
    end
end

local queue = {} -- [profession] = { skillLineID, isManual, attempts }
local queueTimer
local reportedMissing = {}
local ProcessQueue

local function ScheduleQueue(delay)
    if queueTimer then return end
    queueTimer = C_Timer.NewTimer(delay, function()
        queueTimer = nil
        ProcessQueue()
    end)
end

local function ReportMissing(request, missing)
    local names = {}
    for _, item in ipairs(missing) do
        local key = request.skillLineID .. ":" .. item.id
        if request.isManual or not reportedMissing[key] then
            reportedMissing[key] = true
            table.insert(names, item.name or C_Item.GetItemNameByID(item.id) or tostring(item.id))
        end
    end
    if #names > 0 then
        Core.Print("Not in your bags: " .. table.concat(names, ", "))
    end
end

-- Equipping is asynchronous and can be refused (locked item, busy cursor, casting...), so every pass
-- compares the loadout with what is really worn and tries again until it matches.
function ProcessQueue()
    if InCombatLockdown() then return end -- PLAYER_REGEN_ENABLED resumes the queue.

    local needsRetry = false
    for profession, request in pairs(queue) do
        local moves, missing, taken = Core.PlanLoadout(request.skillLineID, profession)
        local name = Core.GetLineInfo(request.skillLineID).professionName

        if #moves == 0 then
            queue[profession] = nil
            if request.attempts > 0 then
                Core.Print(name .. " set equipped.")
            end
            ReportMissing(request, missing)
        elseif request.attempts >= MAX_ATTEMPTS then
            queue[profession] = nil
            Core.Print("Could not equip the whole " .. name .. " set. Please try again.")
        else
            request.attempts = request.attempts + 1
            RunMoves(moves, taken)
            needsRetry = true
        end
    end

    if needsRetry then ScheduleQueue(RETRY_DELAY) end
    addonTable.Broker.Refresh()
end

-- Equips a loadout now, or as soon as combat ends. isManual marks a direct request from the player.
function Core.RequestEquip(skillLineID, profession, isManual)
    if not Core.HasLoadout(skillLineID) then
        queue[profession] = nil
        return
    end

    local request = queue[profession]
    if request and request.skillLineID == skillLineID then
        request.isManual = request.isManual or isManual
    else
        queue[profession] = { skillLineID = skillLineID, isManual = isManual, attempts = 0 }
    end
    ScheduleQueue(0)
end

--------------------------------------------------------------------------------
-- Editing loadouts
--------------------------------------------------------------------------------

local function RefreshViews()
    if currentProfessionID then
        addonTable.UI.UpdateView(
            Core.GetLineInfo(currentProfessionID).professionName,
            AutoProfGear_Loadouts[currentProfessionID],
            currentProfession
        )
    end
    addonTable.Broker.Refresh()
end

function Core.SaveItemToLoadout(slotKey, itemID, itemLink)
    if not currentProfessionID then return end

    local expectedType = slotKey == "tool" and Enum.InventoryType.IndexProfessionToolType
        or Enum.InventoryType.IndexProfessionGearType
    if C_Item.GetItemInventoryTypeByID(itemID) ~= expectedType then
        Core.Print((itemLink or itemID) .. " is not a profession " .. (slotKey == "tool" and "tool." or "accessory."))
        return
    end

    AutoProfGear_Loadouts[currentProfessionID] = AutoProfGear_Loadouts[currentProfessionID] or {}
    AutoProfGear_Loadouts[currentProfessionID][slotKey] = { id = itemID, name = itemLink }
    Core.Print("Saved to " .. slotKey .. ": " .. (itemLink or itemID))
    RefreshViews()
end

function Core.RemoveItemFromLoadout(slotKey)
    local loadout = currentProfessionID and AutoProfGear_Loadouts[currentProfessionID]
    if not loadout or not loadout[slotKey] then return end

    loadout[slotKey] = nil
    Core.Print("Removed from " .. slotKey)
    RefreshViews()
end

-- Saves the worn equipment of a profession as a loadout. Returns false if nothing is worn.
function Core.SaveEquipped(skillLineID, profession)
    local toolSlots, gearSlots = Core.GetSlots(profession)
    local slotIDs = { tool = toolSlots[1], acc1 = gearSlots[1], acc2 = gearSlots[2] }
    local loadout = {}

    for slotKey, slotID in pairs(slotIDs) do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID then
            loadout[slotKey] = { id = itemID, name = GetInventoryItemLink("player", slotID) }
        end
    end

    if not next(loadout) then return false end

    AutoProfGear_Loadouts[skillLineID] = loadout
    RefreshViews()
    return true
end

--------------------------------------------------------------------------------
-- Profession window
--------------------------------------------------------------------------------

function Core.IsWindowOpen()
    return currentProfessionID ~= nil
end

-- The window can also show NPC crafting, the guild's recipes or another player's linked profession.
local function IsOwnProfession()
    return not (C_TradeSkillUI.IsNPCCrafting()
        or C_TradeSkillUI.IsTradeSkillGuild()
        or C_TradeSkillUI.IsTradeSkillGuildMember()
        or C_TradeSkillUI.IsTradeSkillLinked())
end

local function CheckCurrentState(profInfo)
    if not profInfo or not profInfo.professionID then
        profInfo = C_TradeSkillUI.GetChildProfessionInfo()
    end

    if not IsOwnProfession() or not profInfo or profInfo.professionID == 0 or not profInfo.profession then
        currentProfessionID, currentProfession = nil, nil
        addonTable.UI.Hide()
        return
    end

    if currentProfessionID ~= profInfo.professionID then
        currentProfessionID, currentProfession = profInfo.professionID, profInfo.profession
        RefreshViews()
        Core.RequestEquip(currentProfessionID, currentProfession, false)
    end
end

EventRegistry:RegisterCallback("Professions.SelectSkillLine", function(owner, profInfoNew)
    CheckCurrentState(profInfoNew)
end, Core)

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("TRADE_SKILL_SHOW")
eventFrame:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
eventFrame:RegisterEvent("TRADE_SKILL_CLOSE")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

eventFrame:SetScript("OnEvent", function(self, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if next(queue) then ScheduleQueue(0) end
    elseif event == "TRADE_SKILL_CLOSE" then
        currentProfessionID, currentProfession = nil, nil
        -- Changing profession also closes the previous one, so wait to see if the window stays closed.
        C_Timer.After(RETRY_DELAY, function()
            if not Core.IsWindowOpen() then addonTable.Gathering.SyncToZone() end
        end)
    elseif ProfessionsFrame and ProfessionsFrame:IsVisible() and not C_TradeSkillUI.IsDataSourceChanging() then
        CheckCurrentState(nil)
    end
end)
