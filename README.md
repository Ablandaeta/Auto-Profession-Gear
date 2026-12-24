# AutoProfGear (v1.1.0)

**AutoProfGear** is a lightweight World of Warcraft AddOn that manages and equips your profession tools and accessories for the expansion you are working in, both in the profession window and out in the world.

![WoW Version](https://img.shields.io/badge/WoW-12.1.7-orange)
[![License](https://img.shields.io/badge/License-GPLv3-blue)](LICENSE)

---

## Features

- **One loadout per expansion:** Selecting an expansion in the profession window equips its tool and accessories.
- **Info bar button (broker):** If you use Titan Panel, ChocolateBar or a similar addon, a button shows which Herbalism, Mining, Skinning and Fishing set you are wearing, and turns red when it does not match the zone you are in.
- **Manual or automatic:** Switch gathering sets with a click, or let the addon do it when you enter another expansion's zones.
- **Easy setup:** Save what you are wearing with one button, or drag items from your bags. Each profession is saved separately.
- **Combat safe:** A switch requested in combat is done as soon as combat ends.
- **Per-character loadouts:** Each character keeps its own loadouts. The manual/automatic mode is shared by the account.

---

## When Equipment Switches

| Professions | What switches the equipment |
| --- | --- |
| Crafting (Alchemy, Blacksmithing, Enchanting...) | Choosing an expansion in the profession window, wherever you are. |
| Gathering (Herbalism, Mining, Skinning, Fishing) | The same, and also the menu or, in automatic mode, the zone you enter. |

Each profession is independent. With Alchemy and Herbalism, for example, entering Khaz Algar can switch your Herbalism equipment, but never your Alchemy equipment.

---

## How to Use

### Installation

Copy the `AutoProfGear` folder to your `_retail_/Interface/AddOns/` directory.

### Profession window

1. Open any profession window (Alchemy, Herbalism, etc.) and choose an expansion.
2. Wear its tool and accessories and click **Save worn gear**, above the window. It saves only the profession and expansion you have open, and warns you if an item is from another expansion.
3. You can also drag items to the slots (`[Tool]`, `[Acc 1]`, `[Acc 2]`), and right-click a slot to remove its item.

From then on, selecting that expansion equips its loadout.

### Gathering sets

A gathering set is made of the loadouts you saved for an expansion, one for each gathering profession. The menu shows which ones each set has, as in "Midnight (Herbalism, Mining)".

Open the menu with the **Options** button above the profession window or with `/apg`.

There is also a button in the addon list of the minimap, and in your info bar if you use an addon that shows LibDataBroker feeds (Titan Panel, ChocolateBar, Bazooka...):

| Click | Result |
| --- | --- |
| Left-click | Equips the set of the zone you are in. If there is nothing to switch to, opens the menu. |
| Right-click | Opens the menu: choose a set or change the mode. |

**Modes** (in the menu or in Options > AddOns > Auto Profession Gear):

- **Manual** (default): sets only change when you click.
- **Automatic by zone:** equips the set of an expansion when you enter one of its zones. A set you choose by hand is kept until you enter another expansion.

Supported zones: Dragon Isles, Khaz Algar and Midnight.

---

## Project Structure

The files load in this order, and each one only uses the ones above it:

1. **`Core.lua`**: Saves the loadouts and equips them. Also has the list of supported expansions.
2. **`Gathering.lua`**: Groups the gathering loadouts of an expansion in a set and switches it by zone.
3. **`UI.lua`**: Everything you see: the menu, the buttons that open it, the slots above the profession window and the settings panel.

To support a new expansion, add it to `Core.EXPANSIONS` in `Core.lua`.

## Contributions

Contributions are welcome! If you find a bug or have an idea for a new feature, feel free to open an Issue or submit a Pull Request.

Developed with love for the WoW goblin community.
