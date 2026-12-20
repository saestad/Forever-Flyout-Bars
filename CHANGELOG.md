# Changelog

## 2.6.0

Changed:
- The **What's new** window scrolls when the notes are long, such as after skipping several updates.

Fixed:
- The key of the action button holding a bar kept using the bar's gold-framed entry after a druid form, warrior stance, stealth or Shift+number switched the action bar to another page in combat, even though the button then showed another action. The key now does what's on the button on that page, and uses the gold-framed entry again when the bar is back on the page with the macro.
- After deleting a bar, the macro window sometimes selected the macro below it instead of the bar the editor selected.
- Deleting a bar while its macro was selected in the macro window could, at the wrong moment, save the deleted macro's text into the macro below it.

## 2.5.2

Fixed:
- The **What's new** window didn't show for players who updated straight from 2.4.1 or earlier to 2.5.1. It now shows the 2.5 notes once for everyone, also if you already saw them in 2.5.0.

## 2.5.1

Changed:
- The author is shown as jwel (in the AddOns list and on the settings page).

## 2.5.0

New:
- **Hide count** (under *Popup*, below *Character only*): hides the number on the bar's action button, such as the size of a stack of water or the reagents a spell needs. The icon and cooldown stay.
- Ctrl-click **Delete** to delete a bar without the confirmation.
- **What's new**: the first time you open the editor after an update, a small window lists what changed, once. Turn it off in the settings page (Options > AddOns > Flyout Bars), where the **What's new** button shows it again, as does `/fbar news`.

Changed:
- Deleting a bar selects the bar above it in the list, instead of the first bar.
- The bar editor is a little taller, to fit the new option.
- Selecting a bar in the editor selects its macro in the macro window too, switching tabs if needed. After deleting, copying or making a bar, the macro window shows the bar the editor shows.

Fixed:
- Spells that use a reagent (portals and their runes, say) now show how many times you can cast them on their popup button, as on an action button. Only items showed a count before.
- Clicking one of the addon's macros in the macro window sometimes didn't select its bar in the editor.
- The list of bars on the Options > AddOns page ran out of the window with many bars. It scrolls now, and the page fits inside its frame.
- The version showed as "vv2.4.1" in the editor, on the settings page and in the login message.
- Character-only bars stopped at 18 macros; characters have 30 macro slots.
- When the macro slots are full, creating or copying a bar no longer leaves a bar with no macro. The addon says the slots are full and doesn't make the bar. Ticking or unticking **Character only** on a bar that has no macro yet now makes it, and moving a macro between the lists no longer loses it if the other list is full.
- A spell added at a lower rank (Rank 1, say) now casts that rank, from the popup and from the action button, instead of the highest rank you know. Bars made before this update switch to the right rank once the spellbook has loaded after login.

## 2.4.1

Changed:
- **Keys**: every popup button keeps its own key, the gold-framed one too. With keys 1, 2, 3 and the bar on E, both E and 1 use the gold-framed first entry while the popup is open. If one of the popup keys is E itself, that button keeps E while the popup is open. Before, the gold-framed button had only the action button's key, and the button that would have had that key got another one.

## 2.4.0

New:
- **Pet actions** in popups: drag a pet spell or command from the pet bar or the pet tab of the spellbook, or type its name. The pet commands (Attack, Follow, Stay, Move To, Assist, Defensive, Passive, Aggressive) work in combat and for whichever pet is out. The pet's current command and mode are highlighted, as on the pet bar, and they're greyed out while you have no pet.
- **The action button's key uses the gold-framed entry**: pressing the key of the action button that holds a bar uses its gold-framed entry (the first one, unless you ctrl-clicked another) right away, also in combat, and clicking the action button opens the popup. With **Keys** checked, the key opens the popup instead, and pressing it again uses the gold-framed entry. Works with Blizzard's action bars, and should work with bar addons that use click bindings. Your Key Bindings settings don't change.
- **Keys**: with **Keys** checked for a bar, 1-9 and 0 use the buttons of its popup while it's open, and each button shows its key, in the popup and in the editor's Contents. Closing the popup gives the keys back to your action bars. Every button has one key: the gold-framed button shows the action button's own key, and the button that would have had that key gets the gold-framed button's key instead. With the third entry gold-framed and the bar on 2, the buttons show 1, 3, 2, 4 and so on. **Set...** next to it changes the keys, as in Blizzard's Quick Keybind Mode: hover a slot in Contents and press a key, or press Backspace to take it away. The keys are the same for all bars; right-clicking **Set...** goes back to 1-9 and 0.
- Tooltips for every button, box and checkbox in the editor. Hovering a checkbox's text shows its tooltip, and clicking the text ticks it.

## 2.3.0

New:
- **Bars inside bars**: drag a bar from the bar list into another bar's grid, or type its name. Clicking it in the popup opens that bar next to the button, in that bar's own direction, on top of the outer bar, which stays open. Works in combat. Clicking it again, closing the outer bar, clicking the game world or pressing Escape closes it. A bar can't hold itself or a bar that holds it. A bar that's only inside other bars shows as "inside another bar" in the bar list, and doesn't need its own action button.
- **Masque support**: with Masque installed, the popup buttons can be skinned in Masque (/msq). Each bar has its own group under "Flyout Bars", so bars can have different skins. Without Masque, nothing changes. Turning skinning off for a bar in Masque puts the addon's own look back.
- **Bars without a name**: leave the name empty (or type only spaces) when creating or renaming a bar, and its action button shows no name. The editor lists it as "(no name)". Up to 16 bars can be without a name.

Changed:
- A button with your own tooltip text shows only that text, not the list of what's in the popup.
- A bar with its own icon and no tooltip text shows the bar's name as its tooltip (nothing, for a bar without a name), instead of the first entry's tooltip.
- An inner bar's button shows the same tooltip as that bar's own action button.

Fixed:
- A **Character only** bar showed up on all your characters. It now belongs to the character it was made on, and only shows up and works there. Older character-only bars are claimed by the character that has the bar's macro.
- A spell that shares its name with another spell could give the button the other spell's icon and tooltip, for example Skinning showing the Jewelcrafting icon. Such a spell now gives the button its own icon and tooltip; its cooldown doesn't show on the button.
- Icon search: each spell icon is labelled with the name most of its spells use, so the Jewelcrafting icon no longer shows as "Skinning".

## 2.2.0

New:
- **Equipment sets** in popups: drag a set in from the Equipment Manager on the character window, pick it from the **Outfits** menu, or type its name. Clicking it equips the set, and the set you're wearing is highlighted. Sets belong to one character, so a bar remembers the set by name: the same bar works on every character with a set of that name, and is greyed out on the others.
- **Transmog outfits** in popups: pick one from the **Outfits** menu, drag it in from the outfit list at a transmogrifier or from your action bar, or type its name. Clicking it switches to that outfit; clicking the one you're wearing takes it off, as in Blizzard's outfit list. **Show Equipped Gear** can be added too. The outfit you're wearing is highlighted, and the button shows the outfit swap cooldown.
- **Outfits** button next to Spell, Item and Macro: a menu of this character's transmog outfits and equipment sets. Click one to add it, or click a ticked one to remove it.
- **Your own icon** for a bar's button, in the new *Action button* section of the editor:
  - **Change...** (or clicking the icon slot) opens an icon search. Type part of a name to search every spell and mount in the game, and your own items, toys, macros, equipment sets and outfits. A spell, item or icon file ID, or an icon file name, works too. Your own things are listed first. **All icons...** there opens Blizzard's icon picker.
  - Or drop a spell, item, toy, mount, macro, equipment set or outfit on the icon slot, or on the big macro icon at the top of the editor.
  - The bar keeps its icon when you add, remove or reorder entries, and on every character. A button with its own icon doesn't show a cooldown.
- **Any entry can set the button**: ctrl-click it in the grid, or drag it onto the icon slot or the macro icon. The button then shows that entry's icon, cooldown and tooltip, without moving it to the front, and keeps it when you reorder. The gold frame shows which entry it is. Ctrl-click it again, or click **Reset**, to go back to the first entry.
- **Your own tooltip** for a bar's button: type it under *Action button*. Hovering the button shows that text and a list of what's in the popup. Leave it blank to show the gold-framed entry's tooltip.
- Changing a bar's macro in Blizzard's macro window sticks: an icon picked with Change Name/Icon becomes the bar's icon, and a new name renames the bar. Edited macro text is put back, with a note saying where the icon and tooltip settings are.

Changed:
- A bar can't be put inside another bar: its popup opened in the middle of the screen. Bars inside bars are planned for 2.3.0.
- The bar editor is a little taller, to fit the new section.

Fixed:
- Renaming a bar's macro in the macro window cut it off from the bar, so its popup opened in the middle of the screen.
- Clicking the big macro icon in the editor while holding something picked up the macro and left the other thing on the cursor.

## 2.1.1

- Same addon as 2.1.0, re-released with a cleaned-up release history. Nothing in the addon changed.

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
