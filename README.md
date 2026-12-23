# AutoProfGear (v1.1.0)

**AutoProfGear** is a lightweight World of Warcraft AddOn that manages and equips your profession tools and accessories for the expansion you are working in, both in the profession window and out in the world.

![WoW Version](https://img.shields.io/badge/WoW-12.1.7-orange)
[![License](https://img.shields.io/badge/License-GPLv3-blue)](LICENSE)

---

## Features

- **One loadout per expansion:** Selecting an expansion in the profession window equips its tool and accessories.
- **Gathering broker:** A LibDataBroker feed shows which Herbalism, Mining, Skinning and Fishing set you are wearing, and turns red when it does not match the zone you are in.
- **Manual or automatic:** Switch gathering sets with a click, or let the addon do it when you enter another expansion's zones.
- **Drag & Drop:** Configure a loadout by dragging items from your bags, or save what you are wearing from the broker menu.
- **Combat safe:** A switch requested in combat is done as soon as combat ends.
- **Per-character loadouts:** Each character keeps its own loadouts. The manual/automatic mode is shared by the account.

---

## How to Use

### Installation

Copy the `AutoProfGear` folder to your `_retail_/Interface/AddOns/` directory.

### Profession window

1. Open any profession window (Alchemy, Herbalism, etc.) and choose an expansion.
2. Drag your tool and accessories to the slots above the window (`[Tool]`, `[Acc 1]`, `[Acc 2]`).
3. Right-click a slot to remove its item.

From then on, selecting that expansion equips its loadout.

### Gathering sets

The broker needs a display addon (Titan Panel, ChocolateBar, Bazooka...). Without one, use the addon button on the minimap or `/apg`.

| Action | Result |
| --- | --- |
| Left-click | Equips the set of the zone you are in. If there is nothing to switch to, opens the menu. |
| Right-click | Opens the menu: choose a set, save the worn equipment as a set, or change the mode. |

To create a set, wear the equipment and choose **Save worn equipment as** in the menu.

**Modes** (in the menu or in Options > AddOns > Auto Profession Gear):

- **Manual** (default): sets only change when you click.
- **Automatic by zone:** equips the set of an expansion when you enter one of its zones. A set you choose by hand is kept until you enter another expansion.

Supported zones: Dragon Isles, Khaz Algar and Midnight.

### Commands

| Command | Result |
| --- | --- |
| `/apg` | Opens the menu |
| `/apg zone` | Equips the set of the zone you are in |
| `/apg auto`, `/apg manual` | Changes the mode |
| `/apg settings` | Opens the settings |

---

## Project Structure

- **`Core.lua`**: Loadout storage, item matching, the equip queue and the profession window events.
- **`UI.lua`**: The slots above the profession window.
- **`Gathering.lua`**: Expansions, zone detection, gathering sets and the manual/automatic mode.
- **`Broker.lua`**: The LibDataBroker feed, its menu, the minimap addon button and the slash command.
- **`Options.lua`**: The settings panel.
- **`Libs/`**: LibStub, CallbackHandler-1.0 and LibDataBroker-1.1.

## Contributions

Contributions are welcome! If you find a bug or have an idea for a new feature, feel free to open an Issue or submit a Pull Request.

Developed with love for the WoW goblin community.
