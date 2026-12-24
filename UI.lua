-- UI.lua: everything the player sees and clicks. Uses Core.lua and Gathering.lua.
--
--     1. The menu, which also opens with /apg
--     2. The slots and buttons above the profession window
--     3. The settings panel

local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = addonTable.Gathering

--------------------------------------------------------------------------------
-- 1. The menu
--------------------------------------------------------------------------------

local function IsMode(modeID)
    return Gathering.GetMode() == modeID
end

local function BuildMenu(owner, root)
    root:CreateTitle("Gathering sets")
    local hasSets = false
    for _, expansion in ipairs(Core.EXPANSIONS) do
        local option = root:CreateRadio(Gathering.GetSetName(expansion), Gathering.IsSetWorn, Gathering.ChooseSet, expansion)
        option:SetEnabled(Gathering.HasSet(expansion))
        hasSets = hasSets or Gathering.HasSet(expansion)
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

local function OpenMenu(owner)
    -- Wait a frame: a click inside another menu closes every open menu right after its callback.
    C_Timer.After(0, function()
        MenuUtil.CreateContextMenu(owner, BuildMenu)
    end)
end

SLASH_AUTOPROFGEAR1 = "/apg"
SlashCmdList.AUTOPROFGEAR = function()
    OpenMenu(UIParent)
end

--------------------------------------------------------------------------------
-- 2. The profession window
--------------------------------------------------------------------------------

local openLine -- Line (see Core.lua) open in the window, or nil.
local container, titleText
local slotButtons = {}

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
        GameTooltip:SetText(self.label)
        GameTooltip:AddLine("Drag an item here to add it to the loadout", 0.5, 0.5, 0.5)
    end
    GameTooltip:Show()
end

local function UpdateSlot(btn, item, isAvailable)
    btn.item = item
    if item then
        btn.icon:SetTexture(C_Item.GetItemIconByID(item.id))
    else
        btn.icon:SetColorTexture(0.15, 0.15, 0.15, 1)
    end
    btn.placeholder:SetShown(not item)
    -- A saved item stays visible so that it can always be removed.
    btn:SetShown(isAvailable or item ~= nil)

    if GameTooltip:IsOwned(btn) then ShowSlotTooltip(btn) end
end

local function UpdateWindow()
    if not container then return end

    container:SetShown(openLine ~= nil)
    if openLine then
        titleText:SetText(Core.GetLineName(openLine) .. " Loadout")
        local loadout, slots = Core.GetLoadout(openLine), Core.GetSlots(openLine)
        for i, slotKey in ipairs(Core.SLOT_KEYS) do
            UpdateSlot(slotButtons[slotKey], loadout[slotKey], slots[i] ~= nil)
        end
    end
end

-- Runs one of the Core functions that change a loadout, on the open one.
local function EditLoadout(edit, ...)
    if not openLine then return end
    edit(openLine, ...)
    UpdateWindow()
end

local function CreateSlot(slotKey, label, placeholder, xOffset)
    local btn = CreateFrame("Button", "APG_Slot_" .. slotKey, container)
    btn:SetSize(40, 40)
    btn:SetPoint("LEFT", container, "LEFT", xOffset, 0)
    btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    btn.label = label

    btn.icon = btn:CreateTexture(nil, "BACKGROUND")
    btn.icon:SetAllPoints()

    btn.placeholder = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btn.placeholder:SetPoint("CENTER")
    btn.placeholder:SetText(placeholder)

    local function OnReceiveItem()
        local infoType, itemID, itemLink = GetCursorInfo()
        if infoType == "item" and itemID then
            ClearCursor()
            EditLoadout(Core.SaveItem, slotKey, itemID, itemLink)
        end
    end

    btn:SetScript("OnReceiveDrag", OnReceiveItem)
    btn:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            EditLoadout(Core.RemoveItem, slotKey)
        else
            OnReceiveItem()
        end
    end)
    btn:SetScript("OnEnter", ShowSlotTooltip)
    btn:SetScript("OnLeave", GameTooltip_Hide)

    slotButtons[slotKey] = btn
end

-- point is "TOP" or "BOTTOM", next to the slots.
local function CreateButton(name, text, point, description, onClick)
    local btn = CreateFrame("Button", name, container, "UIPanelButtonTemplate")
    btn:SetSize(120, 20)
    btn:SetPoint(point .. "RIGHT", container, point .. "LEFT", -10, 0)
    btn:SetText(text)
    btn:SetScript("OnClick", onClick)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(text)
        GameTooltip:AddLine(description, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", GameTooltip_Hide)
end

EventUtil.ContinueOnAddOnLoaded("Blizzard_Professions", function()
    container = CreateFrame("Frame", "AutoProfGear_Container", ProfessionsFrame)
    container:SetSize(140, 40)
    container:SetPoint("BOTTOMRIGHT", ProfessionsFrame, "TOPRIGHT", 0, 0)
    container:SetFrameStrata("HIGH")
    container:Hide()

    titleText = container:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    titleText:SetPoint("BOTTOM", container, "TOP", 0, 5)

    CreateSlot("acc2", "Accessory 2", "[Acc 2]", 0)
    CreateSlot("acc1", "Accessory 1", "[Acc 1]", 50)
    CreateSlot("tool", "Tool", "[Tool]", 100)

    CreateButton("APG_SaveButton", "Save worn gear", "TOP",
        "Saves the equipment you are wearing for the profession and expansion of this window. Your other professions do not change.",
        function() EditLoadout(Core.SaveWorn) end)
    CreateButton("APG_MenuButton", "Options", "BOTTOM", "Choose how your profession equipment switches.", OpenMenu)
end)

-- The window can also show NPC crafting, the guild's recipes or another player's linked profession.
local function IsOwnProfession()
    return not (C_TradeSkillUI.IsNPCCrafting()
        or C_TradeSkillUI.IsTradeSkillGuild()
        or C_TradeSkillUI.IsTradeSkillGuildMember()
        or C_TradeSkillUI.IsTradeSkillLinked())
end

-- Equips the loadout of the profession and expansion chosen in the window.
local function OnLineChosen(info)
    if not IsOwnProfession() or info.professionID == 0 or not info.profession then
        openLine = nil
        UpdateWindow()
    elseif not openLine or openLine.id ~= info.professionID then
        openLine = { id = info.professionID, profession = info.profession }
        UpdateWindow()
        Core.RequestEquip(openLine, false)
    end
end

EventRegistry:RegisterCallback("Professions.SelectSkillLine", function(owner, info)
    OnLineChosen(info)
end, addonTable)

local windowFrame = CreateFrame("Frame")
windowFrame:RegisterEvent("TRADE_SKILL_SHOW")
windowFrame:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
windowFrame:RegisterEvent("TRADE_SKILL_CLOSE")
windowFrame:SetScript("OnEvent", function(self, event)
    if event == "TRADE_SKILL_CLOSE" then
        openLine = nil
        UpdateWindow()
    elseif ProfessionsFrame and ProfessionsFrame:IsVisible() and not C_TradeSkillUI.IsDataSourceChanging() then
        OnLineChosen(C_TradeSkillUI.GetChildProfessionInfo())
    end
end)

--------------------------------------------------------------------------------
-- 3. The settings panel (Options > AddOns > Auto Profession Gear)
--------------------------------------------------------------------------------

local function GetModeOptions()
    local options = Settings.CreateControlTextContainer()
    for _, mode in ipairs(Gathering.MODES) do
        options:Add(mode.id, mode.name, mode.tooltip)
    end
    return options:GetData()
end

EventUtil.ContinueOnPlayerLogin(function()
    local category = Settings.RegisterVerticalLayoutCategory("Auto Profession Gear")
    local setting = Settings.RegisterProxySetting(category, "AUTOPROFGEAR_GATHERING_MODE", Settings.VarType.String,
        "Switch gathering sets", "manual", Gathering.GetMode, Gathering.SetMode)
    Settings.CreateDropdown(category, setting, GetModeOptions,
        "How the Herbalism, Mining, Skinning and Fishing sets change while you are out in the world.")
    Settings.RegisterAddOnCategory(category)
end)
