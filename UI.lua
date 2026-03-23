-- =========================================================================
-- UI.LUA: Interfaz gráfica
-- =========================================================================
local addonName, addonTable = ...

-- Creamos el "namespace" para que el Core pueda hablar con la UI
addonTable.UI = {}

-- Variables globales para nuestros elementos visuales
local tituloContenedor
local slotsUI = {} -- Guardaremos los botones aquí para actualizarlos fácilmente

-- ==========================================
-- FÁBRICA DE SLOTS
-- ==========================================
local function CrearSlot(padre, nombre, slotKey, labelTexto, xOffset)
    local btn = CreateFrame("Button", nombre, padre, "BackdropTemplate")
    btn:SetSize(40, 40)
    btn:SetPoint("LEFT", padre, "LEFT", xOffset, 0)
    
    local icon = btn:CreateTexture(nil, "BACKGROUND")
    icon:SetAllPoints()
    icon:SetColorTexture(0.15, 0.15, 0.15, 1) 
    btn.texturaIcono = icon
    
    -- NUEVO: El texto de placeholder (ej: "[Tool]")
    local textoPlaceholder = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    textoPlaceholder:SetPoint("CENTER", btn, "CENTER", 0, 0)
    textoPlaceholder:SetText(labelTexto)
    btn.textoPlaceholder = textoPlaceholder -- Lo guardamos para poder ocultarlo luego
    
    local function AlRecibirObjeto(self)
        local infoType, itemID, itemLink = GetCursorInfo()
        if infoType == "item" and itemID then
            addonTable.Core.GuardarObjetoEnLoadout(slotKey, itemID, itemLink)
            
            local texturaReal = C_Item.GetItemIconByID(itemID)
            if texturaReal then
                self.texturaIcono:SetTexture(texturaReal)
                self.textoPlaceholder:Hide() -- Ocultamos el texto si hay imagen
            end
            ClearCursor()
        end
    end

    btn:SetScript("OnReceiveDrag", AlRecibirObjeto)
    btn:SetScript("OnClick", AlRecibirObjeto)
    
    slotsUI[slotKey] = btn
    return btn
end

-- ==========================================
-- ACTUALIZAR VISTA (Llamada desde Core.lua)
-- ==========================================
function addonTable.UI.ActualizarVista(nombreExpansion, loadoutActual)
    if not tituloContenedor then return end -- Si la UI no existe, no hacemos nada
    
    -- 1. Actualizamos el título dinámicamente
    tituloContenedor:SetText(nombreExpansion .. " Loadout")
    
    -- 2. Recorremos los slots para poner los iconos guardados o vaciarlos
    for slotKey, btn in pairs(slotsUI) do
        if loadoutActual and loadoutActual[slotKey] then
            -- Si hay un objeto guardado, mostramos su icono
            local texturaReal = C_Item.GetItemIconByID(loadoutActual[slotKey].id)
            btn.texturaIcono:SetTexture(texturaReal)
            btn.textoPlaceholder:Hide()
        else
            -- Si está vacío, volvemos al gris y mostramos el texto
            btn.texturaIcono:SetTexture(nil)
            btn.texturaIcono:SetColorTexture(0.15, 0.15, 0.15, 1)
            btn.textoPlaceholder:Show()
        end
    end
end

-- ==========================================
-- DIBUJAR LA INTERFAZ
-- ==========================================
local function DibujarUI()
    local contenedor = CreateFrame("Frame", "AutoProfGear_Contenedor", ProfessionsFrame)
    contenedor:SetSize(140, 40) 
    contenedor:SetPoint("BOTTOMRIGHT", ProfessionsFrame, "TOPRIGHT", 0, 0)
    contenedor:SetFrameStrata("HIGH")

    -- NUEVO: El título del contenedor
    tituloContenedor = contenedor:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    -- Lo anclamos justo arriba de los botones
    tituloContenedor:SetPoint("BOTTOM", contenedor, "TOP", 0, 5) 
    tituloContenedor:SetText("Esperando expansión...")

    -- Creamos los slots en el orden que pediste: Acc2, Acc1, Tool
    CrearSlot(contenedor, "APG_Slot_Acc2", "acc2", "[Acc 2]", 0)
    CrearSlot(contenedor, "APG_Slot_Acc1", "acc1", "[Acc 1]", 50)
    CrearSlot(contenedor, "APG_Slot_Tool", "tool", "[Tool]", 100)
end

local vigilante = CreateFrame("Frame")
vigilante:RegisterEvent("ADDON_LOADED")
vigilante:SetScript("OnEvent", function(self, event, addonCargado)
    if addonCargado == "Blizzard_Professions" then
        DibujarUI()
        self:UnregisterEvent("ADDON_LOADED")
    end
end)