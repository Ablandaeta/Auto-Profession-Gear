local addonName, addonTable = ...

local Core = addonTable.Core
local UI = {}
addonTable.UI = UI

local container, titleText, menuButton
local uiSlots = {}

local function ShowSlotTooltip(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    if self.item then
        if self.item.name then
            GameTooltip:SetHyperlink(self.item.name)
        else
            GameTooltip:SetItemByID(self.item.id)
        end
        GameTooltip:AddLine("Right-click to remove it from the loadout", 0.5, 0.5, 0.5)
    else
        GameTooltip:SetText(self.slotLabel)
        GameTooltip:AddLine("Drag an item here to add it to the loadout", 0.5, 0.5, 0.5)
    end
    GameTooltip:Show()
end

local function CreateSlot(parent, name, slotKey, slotLabel, placeholder, xOffset)
    local btn = CreateFrame("Button", name, parent)
    btn:SetSize(40, 40)
    btn:SetPoint("LEFT", parent, "LEFT", xOffset, 0)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn.slotLabel = slotLabel

    btn.iconTexture = btn:CreateTexture(nil, "BACKGROUND")
    btn.iconTexture:SetAllPoints()

    btn.placeholderText = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.placeholderText:SetPoint("CENTER")
    btn.placeholderText:SetText(placeholder)

    local function OnReceiveItem()
        local infoType, itemID, itemLink = GetCursorInfo()
        if infoType == "item" and itemID then
            ClearCursor()
            Core.SaveItemToLoadout(slotKey, itemID, itemLink)
        end
    end

    btn:SetScript("OnReceiveDrag", OnReceiveItem)
    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            Core.RemoveItemFromLoadout(slotKey)
        else
            OnReceiveItem()
        end
    end)
    btn:SetScript("OnEnter", ShowSlotTooltip)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    uiSlots[slotKey] = btn
end

local function CreateButton(parent, name, text, point, onClick, description)
    local btn = CreateFrame("Button", name, parent, "UIPanelButtonTemplate")
    btn:SetSize(120, 20)
    btn:SetPoint(point .. "RIGHT", parent, point .. "LEFT", -10, 0)
    btn:SetText(text)
    btn:SetScript("OnClick", onClick)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:AddLine(description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
    return btn
end

local function UpdateSlot(btn, item, isAvailable)
    btn.item = item
    if item then
        btn.iconTexture:SetTexture(C_Item.GetItemIconByID(item.id))
    else
        btn.iconTexture:SetColorTexture(0.15, 0.15, 0.15, 1)
    end
    btn.placeholderText:SetShown(not item)
    -- A saved item stays visible so that it can always be removed.
    btn:SetShown(isAvailable or item ~= nil)

    if GameTooltip:IsOwned(btn) then ShowSlotTooltip(btn) end
end

function UI.UpdateView(professionName, loadout, profession)
    if not container then return end

    local slots = Core.GetSlots(profession)
    titleText:SetText(professionName .. " Loadout")
    UpdateSlot(uiSlots.tool, loadout.tool, #slots.tool >= 1)
    UpdateSlot(uiSlots.acc1, loadout.acc1, #slots.acc1 >= 1)
    UpdateSlot(uiSlots.acc2, loadout.acc2, #slots.acc2 >= 2)
    menuButton:SetShown(addonTable.Gathering.EXPANSIONS[1].lines[profession] ~= nil)
    container:Show()
end

function UI.Hide()
    if container then container:Hide() end
end

EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", function()
    container = CreateFrame("Frame", "AutoProfGear_Container", ProfessionsFrame)
    container:SetSize(140, 40)
    container:SetPoint("BOTTOMRIGHT", ProfessionsFrame, "TOPRIGHT", 0, 0)
    container:SetFrameStrata("HIGH")
    container:Hide()

    titleText = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("BOTTOM", container, "TOP", 0, 5)

    CreateSlot(container, "APG_Slot_Acc2", "acc2", "Accessory 2", "[Acc 2]", 0)
    CreateSlot(container, "APG_Slot_Acc1", "acc1", "Accessory 1", "[Acc 1]", 50)
    CreateSlot(container, "APG_Slot_Tool", "tool", "Tool", "[Tool]", 100)

    CreateButton(container, "APG_SaveButton", "Save worn gear", "TOP", Core.SaveWorn,
        "Saves the equipment you are wearing for the profession and expansion of this window. Your other professions do not change.")
    menuButton = CreateButton(container, "APG_MenuButton", "Gathering sets", "BOTTOM", function(self) addonTable.Broker.OpenMenu(self) end,
        "Switch to the set of another expansion, or choose between manual and automatic mode.")
end)
