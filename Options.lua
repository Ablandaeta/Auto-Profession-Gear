local addonName, addonTable = ...

local Gathering = addonTable.Gathering

local function GetModeOptions()
    local container = Settings.CreateControlTextContainer()
    for _, mode in ipairs(Gathering.MODES) do
        container:Add(mode.id, mode.name, mode.tooltip)
    end
    return container:GetData()
end

EventUtil.ContinueOnPlayerLogin(function()
    local category = Settings.RegisterVerticalLayoutCategory("Auto Profession Gear")
    local setting = Settings.RegisterProxySetting(category, "AUTOPROFGEAR_GATHERING_MODE", Settings.VarType.String,
        "Gathering sets", "manual", Gathering.GetMode, Gathering.SetMode)
    Settings.CreateDropdown(category, setting, GetModeOptions,
        "How the Herbalism, Mining, Skinning and Fishing sets change while you are out in the world.")
    Settings.RegisterAddOnCategory(category)
end)
