local addonName, addonTable = ...

local Core = addonTable.Core
local Gathering = addonTable.Gathering
local Options = {}
addonTable.Options = Options

local category

local function GetModeOptions()
    local container = Settings.CreateControlTextContainer()
    container:Add(Gathering.MODE_MANUAL, "Manual", "Sets only change when you click the broker or its menu.")
    container:Add(Gathering.MODE_AUTO, "Automatic by zone",
        "Equips the set of an expansion when you enter one of its zones, or as soon as combat ends.")
    return container:GetData()
end

function Options.Open()
    if InCombatLockdown() then
        Core.Print("The settings cannot be opened in combat.")
    else
        Settings.OpenToCategory(category:GetID())
    end
end

EventUtil.ContinueOnPlayerLogin(function()
    category = Settings.RegisterVerticalLayoutCategory("Auto Profession Gear")

    local setting = Settings.RegisterProxySetting(category, "AUTOPROFGEAR_GATHERING_MODE", Settings.VarType.String,
        "Gathering sets", Gathering.MODE_MANUAL, Gathering.GetMode, Gathering.SetMode)
    Settings.CreateDropdown(category, setting, GetModeOptions,
        "How the Herbalism, Mining, Skinning and Fishing sets change while you are out in the world.")

    Settings.RegisterAddOnCategory(category)
end)
