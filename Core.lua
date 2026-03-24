local addonName, addonTable = ...

addonTable.Core = {}

local currentProfessionID = nil

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, loadedAddon)
    if loadedAddon == addonName then
        if type(AutoProfGear_Loadouts) ~= "table" then
            AutoProfGear_Loadouts = {}
        end
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

function addonTable.Core.SaveItemToLoadout(slotKey, itemID, itemName)
    if not currentProfessionID then return end

    if not AutoProfGear_Loadouts[currentProfessionID] then
        AutoProfGear_Loadouts[currentProfessionID] = {}
    end

    AutoProfGear_Loadouts[currentProfessionID][slotKey] = { id = itemID, name = itemName }
    print("|cFF00FFFF[AutoProfGear]|r Saved to " .. slotKey .. ": " .. (itemName or itemID))
end

function addonTable.Core.RemoveItemFromLoadout(slotKey)
    if not currentProfessionID then return end

    if AutoProfGear_Loadouts[currentProfessionID] then
        AutoProfGear_Loadouts[currentProfessionID][slotKey] = nil
        print("|cFF00FFFF[AutoProfGear]|r Removed from " .. slotKey)
    end
end

local function EquipLoadout(profID)
    local loadoutData = AutoProfGear_Loadouts[profID]
    
    if loadoutData then
        if InCombatLockdown() then return end 
        
        if loadoutData.tool then C_Item.EquipItemByName(loadoutData.tool.id) end
        if loadoutData.acc1 then C_Item.EquipItemByName(loadoutData.acc1.id) end
        if loadoutData.acc2 then C_Item.EquipItemByName(loadoutData.acc2.id) end
        
        print("|cFF00FF00[AutoProfGear]|r -> Expansion loadout equipped.")
    end
end

local function CheckCurrentState(profInfo)
    if not profInfo or not profInfo.professionID then
        profInfo = C_TradeSkillUI.GetChildProfessionInfo()
    end
    
    if profInfo and profInfo.professionID then
        if currentProfessionID ~= profInfo.professionID then
            
            currentProfessionID = profInfo.professionID
            local loadout = AutoProfGear_Loadouts[currentProfessionID]
            
            if addonTable.UI and addonTable.UI.UpdateView then
                local name = profInfo.professionName or profInfo.expansionName
                addonTable.UI.UpdateView(name, loadout)
            end
            
            EquipLoadout(currentProfessionID)
        end
    end
end

EventRegistry:RegisterCallback("Professions.SelectSkillLine", function(owner, profInfoNew)
    CheckCurrentState(profInfoNew)
end)

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("TRADE_SKILL_SHOW")        
eventFrame:RegisterEvent("TRADE_SKILL_LIST_UPDATE") 
eventFrame:RegisterEvent("TRADE_SKILL_CLOSE")       

eventFrame:SetScript("OnEvent", function(self, event)
    if event == "TRADE_SKILL_CLOSE" then
        currentProfessionID = nil
    elseif ProfessionsFrame and ProfessionsFrame:IsVisible() then
        CheckCurrentState(nil) 
    end
end)