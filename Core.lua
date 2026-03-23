-- =========================================================================
-- CORE.LUA: Lógica principal y manejo de datos (Back-end)
-- =========================================================================

-- Magia de WoW: Recibimos el nombre del AddOn y una tabla compartida
local addonName, addonTable = ...

-- Creamos un "Namespace" (espacio de nombres) para nuestras funciones lógicas
addonTable.Core = {}

-- Estado interno: recordará qué profesión estamos viendo actualmente
local profesionActualID = nil

-- =========================================================================
-- INICIALIZACIÓN DE BASE DE DATOS
-- =========================================================================
local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("ADDON_LOADED")
initFrame:SetScript("OnEvent", function(self, event, loadedAddon)
    if loadedAddon == addonName then
        -- Si es la primera vez que el jugador usa el AddOn, creamos la tabla vacía
        if type(AutoProfGear_Loadouts) ~= "table" then
            AutoProfGear_Loadouts = {}
        end
        -- Dejamos de escuchar el evento para ahorrar memoria
        self:UnregisterEvent("ADDON_LOADED")
    end
end)

-- =========================================================================
-- MÉTODOS PÚBLICOS
-- =========================================================================

-- Ahora recibimos la llave del slot (ej: "tool", "acc1", "acc2")
function addonTable.Core.GuardarObjetoEnLoadout(slotKey, itemID, itemName)
    if not profesionActualID then return end -- Si no sabemos qué profesión es, no hacemos nada

    if not AutoProfGear_Loadouts[profesionActualID] then
        AutoProfGear_Loadouts[profesionActualID] = {}
    end

    -- Guardamos el objeto en la ranura específica
    AutoProfGear_Loadouts[profesionActualID][slotKey] = { id = itemID, name = itemName }
    print("|cFF00FFFF[AutoProfGear]|r Guardado en " .. slotKey .. ": " .. (itemName or itemID))
end

-- =========================================================================
-- MÉTODOS PRIVADOS
-- =========================================================================

local function EquiparLoadout(profID)
    local loadoutActual = AutoProfGear_Loadouts[profID]
    
    if loadoutActual then
        if InCombatLockdown() then return end 
        
        -- Equipamos cada objeto si existe en la base de datos
        if loadoutActual.tool then C_Item.EquipItemByName(loadoutActual.tool.id) end
        if loadoutActual.acc1 then C_Item.EquipItemByName(loadoutActual.acc1.id) end
        if loadoutActual.acc2 then C_Item.EquipItemByName(loadoutActual.acc2.id) end
        
        print("|cFF00FF00[AutoProfGear]|r -> Loadout de expansión equipado.")
    end
end

-- =========================================================================
-- EVENTOS DEL JUEGO (Corregido)
-- =========================================================================

-- Ahora nuestra función puede recibir profInfo como parámetro opcional
local function VerificarEstadoActual(profInfo)
    
    -- Si no nos pasaron profInfo (ej: al abrir la ventana), lo buscamos manualmente
    if not profInfo or not profInfo.professionID then
        profInfo = C_TradeSkillUI.GetChildProfessionInfo()
    end
    
    if profInfo and profInfo.professionID then
        if profesionActualID ~= profInfo.professionID then
            
            profesionActualID = profInfo.professionID
            local loadout = AutoProfGear_Loadouts[profesionActualID]
            
            if addonTable.UI and addonTable.UI.ActualizarVista then
                local nombre = profInfo.professionName or profInfo.expansionName
                addonTable.UI.ActualizarVista(nombre, loadout)
            end
            
            EquiparLoadout(profesionActualID)
        end
    end
end

-- EVENTO 1: Cuando el jugador toca el filtro desplegable
-- Usamos una función anónima para atrapar los datos nuevos y pasárselos a nuestro cerebro
EventRegistry:RegisterCallback("Professions.SelectSkillLine", function(owner, profInfoNuevo)
    VerificarEstadoActual(profInfoNuevo)
end)

-- EVENTO 2: Cuando el jugador abre la ventana o cambia desde el libro
local gestorEventos = CreateFrame("Frame")
gestorEventos:RegisterEvent("TRADE_SKILL_SHOW")        
gestorEventos:RegisterEvent("TRADE_SKILL_LIST_UPDATE") 
gestorEventos:RegisterEvent("TRADE_SKILL_CLOSE")       

gestorEventos:SetScript("OnEvent", function(self, event)
    if event == "TRADE_SKILL_CLOSE" then
        profesionActualID = nil
    elseif ProfessionsFrame and ProfessionsFrame:IsVisible() then
        -- Le pasamos 'nil' para que la función sepa que debe buscar los datos manualmente
        VerificarEstadoActual(nil) 
    end
end)