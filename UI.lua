local addonName, addonTable = ...

addonTable.UI = {}

local titleContainer
local uiSlots = {}

local function CreateSlot(parent, name, slotKey, labelText, xOffset)
    local btn = CreateFrame("Button", name, parent, "BackdropTemplate")
    btn:SetSize(40, 40)
    btn:SetPoint("LEFT", parent, "LEFT", xOffset, 0)
    
    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetAllPoints()
    icon:SetColorTexture(0.15, 0.15, 0.15, 1) 
    btn.iconTexture = icon
    
    local placeholderText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    placeholderText:SetPoint("CENTER", btn, "CENTER", 0, 0)
    placeholderText:SetText(labelText)
    btn.placeholderText = placeholderText
    
    local function OnReceiveItem(self)
        local infoType, itemID, itemLink = GetCursorInfo()
        if infoType == "item" and itemID then
            addonTable.Core.SaveItemToLoadout(slotKey, itemID, itemLink)
            
            local realTexture = C_Item.GetItemIconByID(itemID)
            if realTexture then
                self.iconTexture:SetTexture(realTexture)
                self.placeholderText:Hide()
            end
            ClearCursor()
        end
    end

    btn:SetScript("OnReceiveDrag", OnReceiveItem)
    btn:SetScript("OnClick", OnReceiveItem)
    btn:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" then
            addonTable.Core.RemoveItemFromLoadout(slotKey)
            self.iconTexture:SetTexture(nil)
            self.iconTexture:SetColorTexture(0.15, 0.15, 0.15, 1)
            self.placeholderText:Show()
        end
    end)
    
    uiSlots[slotKey] = btn
    return btn
end

function addonTable.UI.UpdateView(expansionName, currentLoadout)
    if not titleContainer then return end
    
    titleContainer:SetText(expansionName .. " Loadout")
    
    for slotKey, btn in pairs(uiSlots) do
        if currentLoadout and currentLoadout[slotKey] then
            local realTexture = C_Item.GetItemIconByID(currentLoadout[slotKey].id)
            btn.iconTexture:SetTexture(realTexture)
            btn.placeholderText:Hide()
        else
            btn.iconTexture:SetTexture(nil)
            btn.iconTexture:SetColorTexture(0.15, 0.15, 0.15, 1)
            btn.placeholderText:Show()
        end
    end
end

local function DrawUI()
    local container = CreateFrame("Frame", "AutoProfGear_Container", ProfessionsFrame)
    container:SetSize(140, 40) 
    container:SetPoint("BOTTOMRIGHT", ProfessionsFrame, "TOPRIGHT", 0, 0)
    container:SetFrameStrata("HIGH")

    titleContainer = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleContainer:SetPoint("BOTTOM", container, "TOP", 0, 5) 
    titleContainer:SetText("Waiting for expansion...")

    CreateSlot(container, "APG_Slot_Acc2", "acc2", "[Acc 2]", 0)
    CreateSlot(container, "APG_Slot_Acc1", "acc1", "[Acc 1]", 50)
    CreateSlot(container, "APG_Slot_Tool", "tool", "[Tool]", 100)
end

local watcher = CreateFrame("Frame")
watcher:RegisterEvent("ADDON_LOADED")
watcher:SetScript("OnEvent", function(self, event, loadedAddon)
    if loadedAddon == "Blizzard_Professions" then
        DrawUI()
        self:UnregisterEvent("ADDON_LOADED")
    end
end)