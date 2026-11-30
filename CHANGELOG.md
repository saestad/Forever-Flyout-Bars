# Changelog

## 2.2.0 (in testing)

Being tested as Beta and Alpha files on CurseForge. Each one adds to the one before.

2.2.0-alpha10:
- Icon search: green squares are filtered a new way. The game doesn't report icon files it doesn't have, so the alpha9 check didn't work. Now only spells whose icon is in Blizzard's icon picker are kept, since that list only has icon files the game ships.
- Icon search: with nothing typed, the text under the icons also says how many spell icons were found, so you can see the spell list was read in full. The reading progress there updates more often (it usually takes about a second).

2.2.0-alpha9:
- Icon search: the progress of reading all spells now shows under the icons, where it's easier to see. With nothing typed, the text there says what's listed (your own spells, items, toys and mounts) and that typing searches every spell in the game.
- Icon search: spells from unreleased content whose icon file isn't in the game (green squares) are left out, if the game reports them as missing.
- Icon search: reading all spells skips a spell that gives an error, instead of stopping there.

2.2.0-alpha8:
- Drag an entry from the grid onto the big macro icon at the top to use it for the button, the same as dropping it on the icon slot or ctrl-clicking it. The icon frame turns gold while you're over it.
- A bar can't be put inside another bar any more: its popup opened in the middle of the screen. Bars inside bars are planned for 2.3.0.
- Icon search finds every spell in the game, not only your own, so also mounts and abilities you don't have. The first time the search opens, it reads all spells over a few seconds ("Reading all spells" at the top), and the results fill in as it goes. Your own spells, gear and items are still listed first.

2.2.0-alpha7:
- Fixed: with the macro window open, changing a bar (ctrl-clicking an entry, a new bar's first entry, and so on) could switch the editor to another bar. The macro window re-selects its macro after any macro change, and the editor followed that. It now only follows macros you click there.
- Outfits menu: outfit slots a character hasn't set up ("Outfit 1" with a ? icon) are left out, and **Show Equipped Gear** is only listed when there's an outfit.
- Icon search: only collected mounts. The full list has unreleased mounts whose icons don't exist in the game, which showed as green squares.
- The icon slot lights up while you drag an entry from the grid over it.

2.2.0-alpha6:
- Icon search: **Change...** (or clicking the icon slot) opens a search over the editor. Type part of a name to find icons from your spellbook, equipped gear, bags, macros, equipment sets, outfits, toys and all mounts, or type a spell, item or icon file ID, or an icon file name. Click an icon to use it; one of the bar's own entries is picked as with ctrl-click, so the button also shows its cooldown. Enter picks the first result. **All icons...** opens Blizzard's icon picker, which has every icon but no search.

2.2.0-alpha5:
- Icon slot in the *Action button* section: drop a spell, item, toy, mount, macro, equipment set or outfit on it to use its icon for the bar's button. It doesn't need to be on the bar. If it is on the bar, the button also shows its cooldown, as with ctrl-click. You can also drag an entry onto it from the grid. Click the slot for Blizzard's icon picker, right-click to reset.
- Dropping something on the big macro icon at the top of the editor does the same. Before, clicking it there picked up the macro and left the dropped thing on the cursor.

2.2.0-alpha4:
- Any entry can give the bar's button its icon: ctrl-click it in the grid. The button then shows that entry's icon, cooldown and tooltip, the same as the first entry did, without moving it to the front. It stays picked when you reorder. The gold frame shows which entry it is. Ctrl-click it again, or click **Reset**, to go back to the first entry. Picking an entry replaces an icon set with **Change...**.
- **Outfits** button next to Spell, Item and Macro: a menu of this character's transmog outfits (and **Show Equipped Gear**) and equipment sets. Click one to add it, or click a ticked one to remove it. No need to put it on an action bar or stand at a transmogrifier first.

2.2.0-beta3:
- Transmog outfits in popups: drag an outfit in from the outfit list at a transmogrifier or from your action bar (or type its name). Clicking it switches to that outfit; clicking the one you're wearing takes it off, as in Blizzard's outfit list. **Show Equipped Gear** can be added too. The outfit you're wearing is highlighted, and the button shows the outfit swap cooldown.

2.2.0-beta2:
- Equipment sets in popups: drag a set in from the Equipment Manager on the character window (or type its name). Clicking it equips the set, and the set you're wearing is highlighted. Sets belong to one character, so the bar remembers the set by name: the same bar works on every character with a set of that name, and is greyed out on the others.

2.2.0-beta1:
- Your own icon for a bar's button: **Change...** under the new *Action button* section of the editor opens Blizzard's icon picker for the bar's macro. The bar keeps that icon when you add, remove or reorder entries, and on every character. **Reset**, or picking the **?** icon, goes back to the first entry's icon. A button with its own icon doesn't show a cooldown.
- Your own tooltip for a bar's button: type it under *Action button*. Hovering the button shows that text and a list of what's in the popup. Leave it blank to show the first entry's tooltip.
- Changing a bar's macro in Blizzard's macro window now sticks: an icon picked with Change Name/Icon becomes the bar's icon, and a new name renames the bar. Edited macro text is put back right away, with a note saying where the icon and tooltip settings are.
- Fixed: renaming a bar's macro in the macro window cut it off from the bar, so its popup opened in the middle of the screen.
- The bar editor is a little taller, to fit the new section.

## 2.1.0

- The addon folder is now `Flyout-Bars` (was `ForeverMacroDropdown`). The download also contains a small `ForeverMacroDropdown` folder ("Flyout Bars - old settings" in the AddOns list): it loads the bars saved by older versions, and Flyout Bars copies them over on the first login and says so in chat. Keep it enabled. It also stops an old copy of the addon from loading next to the new one.
- First login after installing: the bar editor opens together with the macro window, with an example bar ("Flyout Example", holding the Hearthstone) to show how it works. Existing users who update don't get the example bar or the auto-open.

## 2.0.2

- Clearer addon description in the in-game AddOns list.

## 2.0.1

- Published automatically to CurseForge. The addon folder in the download stays `ForeverMacroDropdown`, and the version number comes from the release tag.

## 2.0.0

Renamed from Forever Macro Dropdown to **Flyout Bars**. The command is now `/fbar` (or `/flyoutbars`), replacing `/fmd`, `/ffm` and `/macrodropdown`. The folder name, saved settings and existing macros are unchanged.

New:
- Addon icon, minimap button (uses LibDBIcon when available), and an entry in the AddOns compartment menu.
- Settings page under Options > AddOns: bar overview, minimap button, login message and macro window settings, slash commands, GitHub link. `/fbar settings` opens it.
- The bar editor always opens together with Blizzard's macro window (`/macro`), attached to its right side, and they close together. `/fbar`, `/fbar options`, the minimap button and the compartment all open both. Selecting one of the addon's macros there selects that bar. Can be turned off in the settings page.
- Popups stay open while the editor is open (no auto-hide, UI clicks don't close them), so they can be adjusted on the action bar.
- Columns/rows setting: popups can be a grid instead of a single line.
- Spacing and Background settings in the editor.
- Duplicate bar.
- Drag entries in the grid to reorder them. Shift-click makes an entry first (the macro's icon).
- Bar list shows each bar's icon, entry count and whether its macro is on an action bar.
- Popup buttons are tinted when you lack power or can't use them.
- Feedback (added, removed, errors) shows in the editor instead of only in chat.
- Login message with version and commands (can be turned off).
- `/fbar minimap`, `/fbar options` (opens the editor), `/fbar settings` (opens the settings page).
- Licensed under MIT (see LICENSE).

Changed:
- Redesigned editor window: draggable macro icon, welcome screen, help tooltip, combat indicator, remembers its position.
- Plain left-click on a grid entry no longer moves it.
- "Preview" is now "Show Popup" / "Hide Popup".

Fixed:
- Dropping something on a grid slot could show "already on the bar" twice.
- The Show Popup button could open and immediately close the popup.
- The hint text under Contents overlapped the grid.
- The macro window's icon picker (Change Name/Icon) opened behind the editor. The editor now steps aside while it is open.
- Blizzard windows such as the spellbook and professions opened over or under the editor, so spells couldn't be dragged into it. The editor now uses the same layer as Blizzard's windows and moves to the right of whatever windows are open, including side tabs that stick out of them (professions). A docked editor can also be dragged elsewhere.

## 1.0.0

- First release: popup bars of spells, items, toys, mounts and macros, opened from an action-bar macro, working in combat.
