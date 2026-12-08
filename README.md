# ClassTint

A modern look for the **World of Warcraft: Wrath of the Lich King 3.3.5a** default UI (Warmane and other 3.3.5a servers), modeled on the newer "Forever" client style.

By **Ghosu**.

![ClassTint UI: character window with stats pane, Combined Backpack, centered unit frames and bronze action bars](screenshots/ui.jpg)

ClassTint keeps Blizzard's own frames and restyles them, so it's light and plays well with other addons.

## Features

**Unit frames**
- Class-colored health bars and names (player, pet, target, target of target, focus, party). NPCs use reaction colors.
- Player and target frames centered above the action bars.
- Unlock mode: drag frames to move them, use the mouse wheel to resize, right-click to reset.
- Percent and value text on the player, pet, target and focus bars. Smooth or flat bar textures.

**Action bars**
- Main bar art and gryphons tinted Bronze, Gold or a color you pick.

**Character window**
- Stats pane on the right: General (with average item level), Attributes, Melee, Ranged, Spell and Defense.
- Darker bronze window, class-colored class name.
- Opens higher so it doesn't cover your player frame.
- Hides Blizzard's stat boxes under the character model.

**Bags** (with [Bagnon](#recommended-addons))
- Dark window with a bronze border and a "Combined Backpack" title.
- Sort button that stacks and sorts your bags. At the bank, the bank window's button sorts the bank.
- Sort order: hearthstone first, then item type, subtype, quality, item level and name. Gray junk goes last. Special bags (quivers, soul bags, herb bags) are left alone.

## Install

1. Download the latest `ClassTint-x.y.z.zip` from the **Releases** page.
2. Unzip it into `World of Warcraft/Interface/AddOns/`. You should end up with `Interface/AddOns/ClassTint/ClassTint.toc`.
3. Restart the game (a `/reload` isn't enough for a new addon).

If you use GitHub's green **Code → Download ZIP** button instead, the folder is named `ClassTint-main`. Rename it to `ClassTint`, or WoW won't load it.

## Recommended addons

These aren't included. Get the 3.3.5a versions.

| Addon | Why |
|---|---|
| **Bagnon** (2.13.x) | One combined bag window. ClassTint skins it and adds the sort button. |
| **Leatrix Plus** | Quality-of-life options. ClassTint works with its character window changes. |
| **OmniCC** | Cooldown numbers on buttons. |
| **Questie** | Quest helper. |

ClassTint works without any of them. Without Bagnon you can still sort with `/ctint sort`.

## Settings

`/ctint` opens the options (also under Interface → AddOns → ClassTint, with Layout, Action bars and Bags pages).

| Command | What it does |
|---|---|
| `/ctint unlock` / `lock` | Move and resize frames |
| `/ctint layout forever\|blizzard` | Centered frames or Blizzard's positions |
| `/ctint scale <frame> <size>` | Resize a frame |
| `/ctint text` | Percent + value bar text on/off |
| `/ctint texture blizzard\|smooth\|flat` | Bar texture |
| `/ctint mode class\|health` | Class colors or green-to-red health colors |
| `/ctint bars bronze\|gold\|blizzard\|custom` | Action bar color |
| `/ctint stats` | Stats pane on/off |
| `/ctint charframe off\|dark\|darker` | Character window tint |
| `/ctint charup 0-150` | How far up the character window opens |
| `/ctint blizzstats` | Hide/show Blizzard's stat boxes |
| `/ctint bagskin` | Bagnon look on/off |
| `/ctint sort` / `sort bank` | Sort your bags or bank |
| `/ctint reset` | Reset all settings |

## Notes

- Frames can't be moved in combat; ClassTint applies changes when combat ends.
- Sorting moves one item at a time and waits for the server, so it takes a few seconds. Click the sort button again to stop.

## License

MIT. See [LICENSE](LICENSE).
