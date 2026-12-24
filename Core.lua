local addonName, addonTable = ...

local Core = {}
addonTable.Core = Core

local SLOT_KEYS = { "tool", "acc1", "acc2" }
local RETRY_DELAY = 0.5
local MAX_ATTEMPTS = 5

-- Expansion skill line and profession open in the profession window.
local currentProfessionID, currentProfession

EventUtil.ContinueOnAddOnLoaded(addonName, function()
    AutoProfGear_Loadouts = AutoProfGear_Loadouts or {}
    AutoProfGear_Settings = AutoProfGear_Settings or {}
end)

function Core.Print(message)
    print("|cFF00FFFF[AutoProfGear]|r " .. message)
end

local function GetLineName(skillLineID)
    return C_TradeSkillUI.GetProfessionInfoBySkillLineID(skillLineID).professionName
end

function Core.HasLoadout(skillLineID)
    return next(AutoProfGear_Loadouts[skillLineID] or {}) ~= nil
end

-- Returns the inventory slots where each item of a loadout can go. A profession has one tool slot,
-- which has the lowest ID, and up to two accessory slots.
function Core.GetSlots(profession)
    local slots = C_TradeSkillUI.GetProfessionSlots(profession)
    table.sort(slots)
    local accessorySlots = { slots[2], slots[3] }
    return { tool = { slots[1] }, acc1 = accessorySlots, acc2 = accessorySlots }
end

--------------------------------------------------------------------------------
-- Comparing a loadout with what is worn and in the bags
--------------------------------------------------------------------------------

local function FindWornSlot(item, slots, taken)
    for _, slotID in ipairs(slots) do
        if not taken[slotID] and GetInventoryItemID("player", slotID) == item.id then
            return slotID
        end
    end
end

-- Ignores which copy of an item is worn, so it does not need to look in the bags.
function Core.IsLoadoutWorn(skillLineID, profession)
    local slots, taken = Core.GetSlots(profession), {}
    for slotKey, item in pairs(AutoProfGear_Loadouts[skillLineID]) do
        local slotID = FindWornSlot(item, slots[slotKey], taken)
        if not slotID then return false end
        taken[slotID] = true
    end
    return true
end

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
local function PlanLoadout(loadout, profession, bags)
    local slots = Core.GetSlots(profession)
    local moves, missing, taken, found = {}, {}, {}, {}

    for _, slotKey in ipairs(SLOT_KEYS) do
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

    for _, slotKey in ipairs(SLOT_KEYS) do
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
--------------------------------------------------------------------------------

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

local queue = {} -- [profession] = { skillLineID, isManual, attempts }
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

-- Equipping takes a moment and the game can refuse it (locked item, busy cursor, casting...), so
-- each pass compares the loadout with what is really worn and tries again until it matches.
function ProcessQueue()
    if InCombatLockdown() then return end -- PLAYER_REGEN_ENABLED resumes the queue.

    local bags = ScanBags()
    for profession, request in pairs(queue) do
        local name = GetLineName(request.skillLineID)
        local moves, missing = PlanLoadout(AutoProfGear_Loadouts[request.skillLineID], profession, bags)

        if #moves > 0 and request.attempts < MAX_ATTEMPTS then
            request.attempts = request.attempts + 1
            for _, info in ipairs(moves) do EquipFromBag(info) end
            ScheduleQueue(RETRY_DELAY)
        else
            queue[profession] = nil
            if #moves > 0 then
                Core.Print("Could not equip the whole " .. name .. " set. Please try again.")
            elseif request.attempts > 0 then
                Core.Print(name .. " set equipped.")
            end
            if #missing > 0 and (request.isManual or request.attempts > 0) then
                Core.Print("Not in your bags: " .. table.concat(missing, ", "))
            end
        end
    end
end

-- Equips a loadout now, or when combat ends. isManual marks a direct request from the player.
function Core.RequestEquip(skillLineID, profession, isManual)
    local request = queue[profession]
    if not Core.HasLoadout(skillLineID) then
        queue[profession] = nil
    elseif not request or request.skillLineID ~= skillLineID then
        queue[profession] = { skillLineID = skillLineID, isManual = isManual, attempts = 0 }
        ScheduleQueue(0)
    end
end

--------------------------------------------------------------------------------
-- Editing loadouts
--------------------------------------------------------------------------------

local function RefreshViews()
    if currentProfessionID then
        local loadout = AutoProfGear_Loadouts[currentProfessionID] or {}
        addonTable.UI.UpdateView(GetLineName(currentProfessionID), loadout, currentProfession)
    end
    addonTable.Broker.Refresh()
end

-- Skill lines are numbered by expansion. Add the next one here and in Gathering.EXPANSIONS.
local function GetLineExpansion(skillLineID)
    return skillLineID >= 2906 and LE_EXPANSION_MIDNIGHT
        or skillLineID >= 2871 and LE_EXPANSION_WAR_WITHIN
        or skillLineID >= 2822 and LE_EXPANSION_DRAGONFLIGHT
end

-- Warns about saved items that are not from the expansion in the profession window.
local function WarnOtherExpansion(items)
    local expansion, links = GetLineExpansion(currentProfessionID), {}
    for _, item in pairs(items) do
        local itemExpansion = select(15, C_Item.GetItemInfo(item.name))
        if expansion and itemExpansion and itemExpansion ~= expansion then
            table.insert(links, item.name)
        end
    end
    if #links > 0 then
        Core.Print("|cFFFF2020Careful:|r saved to " .. GetLineName(currentProfessionID)
            .. ", but from another expansion: " .. table.concat(links, ", "))
    end
end

function Core.SaveItemToLoadout(slotKey, itemID, itemLink)
    if not currentProfessionID then return end

    local isTool = slotKey == "tool"
    local expectedType = isTool and Enum.InventoryType.IndexProfessionToolType or Enum.InventoryType.IndexProfessionGearType
    if C_Item.GetItemInventoryTypeByID(itemID) ~= expectedType then
        Core.Print(itemLink .. " is not a profession " .. (isTool and "tool." or "accessory."))
        return
    end

    AutoProfGear_Loadouts[currentProfessionID] = AutoProfGear_Loadouts[currentProfessionID] or {}
    AutoProfGear_Loadouts[currentProfessionID][slotKey] = { id = itemID, name = itemLink }
    Core.Print("Saved to " .. slotKey .. ": " .. itemLink)
    WarnOtherExpansion({ AutoProfGear_Loadouts[currentProfessionID][slotKey] })
    RefreshViews()
end

function Core.RemoveItemFromLoadout(slotKey)
    local loadout = AutoProfGear_Loadouts[currentProfessionID]
    if loadout and loadout[slotKey] then
        loadout[slotKey] = nil
        Core.Print("Removed from " .. slotKey)
        RefreshViews()
    end
end

-- Saves the worn equipment of the profession in the window, and only that one, as its loadout.
function Core.SaveWorn()
    if not currentProfessionID then return end

    local slots = Core.GetSlots(currentProfession)
    local loadout = {}
    for slotKey, slotID in pairs({ tool = slots.tool[1], acc1 = slots.acc1[1], acc2 = slots.acc2[2] }) do
        local itemID = GetInventoryItemID("player", slotID)
        if itemID then
            loadout[slotKey] = { id = itemID, name = GetInventoryItemLink("player", slotID) }
        end
    end
    if not next(loadout) then
        Core.Print("You are not wearing any equipment for this profession.")
        return
    end

    AutoProfGear_Loadouts[currentProfessionID] = loadout
    Core.Print("Worn equipment saved as the " .. GetLineName(currentProfessionID) .. " loadout.")
    WarnOtherExpansion(loadout)
    RefreshViews()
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
    if not IsOwnProfession() or profInfo.professionID == 0 or not profInfo.profession then
        currentProfessionID = nil
        addonTable.UI.Hide()
    elseif currentProfessionID ~= profInfo.professionID then
        currentProfessionID, currentProfession = profInfo.professionID, profInfo.profession
        RefreshViews()
        Core.RequestEquip(currentProfessionID, currentProfession, false)
    end
end

EventRegistry:RegisterCallback("Professions.SelectSkillLine", function(owner, profInfo)
    CheckCurrentState(profInfo)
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
        currentProfessionID = nil
        -- Changing profession also closes the previous one: give the window time to open again.
        C_Timer.After(RETRY_DELAY, addonTable.Gathering.SyncToZone)
    elseif ProfessionsFrame and ProfessionsFrame:IsVisible() and not C_TradeSkillUI.IsDataSourceChanging() then
        CheckCurrentState(C_TradeSkillUI.GetChildProfessionInfo())
    end
end)
