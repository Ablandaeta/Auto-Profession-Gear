# 🟠 AutoProfGear (v1.0)

**AutoProfGear** es un AddOn ligero para World of Warcraft diseñado para gestionar y equipar automáticamente tu herramientas y accesorios de profesión basándose en la expansión seleccionada en la interfaz de usuario.

![WoW Version](https://img.shields.io/badge/WoW-11.0.2%20%2F%2012.0-orange)
![License](https://img.shields.io/badge/License-MIT-blue)

---

## 🚀 Características Principal

- **Carga Inteligente (Event-Driven):** Utiliza el sistema moderno `EventRegistry` de Blizzard para detectar cambios de expansión sin sobrecargar el CPU.
- **Arquitectura MVC:** Código separado en `Core.lua` (Lógica/Datos) y `UI.lua` (Interfaz) siguiendo principios de diseño SOLID.
- **Sistema de Drag & Drop:** Configura tus loadouts simplemente arrastrando los objetos desde tu mochila a los slots de la interfaz.
- **Persistencia por Personaje:** Guarda configuraciones independientes para cada uno de tus personajes y sus respectivas profesiones.

## 🛠️ Arquitectura del Proyecto

El proyecto ha sido refactorizado para mantener una separación clara de responsabilidades:

- **`Core.lua`**: Maneja el estado de la aplicación, la base de datos `SavedVariables` y la lógica de equipamiento mediante `C_Item.EquipItemByName`.
- **`UI.lua`**: Gestiona la creación dinámica de frames, anclajes a la `ProfessionsFrame` oficial y el feedback visual de los iconos.
- **`AutoProfGear.toc`**: Índice de carga y metadatos del AddOn.

---

## 📖 Cómo utilizarlo

1. **Instalación:** Copia la carpeta `AutoProfGear` en tu directorio `_retail_/Interface/AddOns/`.
2. **Configuración Inicial:** Abre cualquier ventana de profesión (Alquimia, Encantamiento, etc.).
3. **Selección de Expansión:** Elige una expansión en el menú de filtros (ej: *Midnight*). El título de la interfaz cambiará a "Midnight Loadout".
4. **Asignación de Equipo:** Arrastra tu herramienta y accesorios a los 3 slots correspondientes (`[Tool]`, `[Acc 1]`, `[Acc 2]`).
5. **Automatización:** ¡Listo! La próxima vez que cambies entre expansiones o profesiones, el equipo se cambiará solo.

> ⚠️ **Nota:** Por seguridad del juego, el cambio de equipo no se realizará si te encuentras en combate.

---

## 💻 Fragmento de Código (Event Bus)

Implementación del suscriptor al bus de eventos moderno de la UI de Blizzard:

```lua
-- Escuchamos el cambio de filtro de expansión
EventRegistry:RegisterCallback("Professions.SelectSkillLine", function(owner, profInfo)
    -- Lógica de actualización de Loadout aquí
end)
```
# 🤝 Contribuciones

¡Las contribuciones son bienvenidas! Si encuentras un bug o tienes una idea para una nueva funcionalidad, no dudes en abrir un Issue o enviar un Pull Request.

Desarrollado con ❤️ para la comunidad goblin de WoW.