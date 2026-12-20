<img src="Media/Icon.png" width="64" align="left" alt="Flyout Bars icon">

# Flyout Bars

**Build your own flyouts.** Put one button on your action bar, click it, and a bar of spells, items, toys, mounts, macros, pet actions, equipment sets and transmog outfits pops out next to it, like the mage portal flyout. Works in combat, with keybinds.

<br clear="left">

Use it as a macro dropdown, spell flyout or action bar popup menu: a mount flyout, a portal or teleport menu, a toy and hearthstone menu, a food and buff bar, or your profession tools, each behind one button. Frees up action bar slots. Formerly known as **Forever Macro Dropdown**.

## Why another flyout addon?

I've tried several addons like this one, but none felt polished, configurable or easy enough to use, so I spun up my own version with ease of use in mind. A few guildmates liked it, so I put it up on [CurseForge](https://www.curseforge.com/wow/addons/flyout-bars) too.

## Features

- **Up to 24 buttons per flyout**, with as many flyouts as you have macro slots
- **Opens up, down, left or right**, as a single line or a grid with as many columns/rows as you want
- **Anything you can drag**: spells, pet spells and commands, items, toys, mounts, your own macros, equipment sets and transmog outfits
- **Keybinds**: the key of the action button holding a flyout uses its first entry, and clicking the button opens the flyout. With **Keys** on, the key opens the flyout instead, and 1-0 (or keys you pick, like in Quick Keybind Mode) use its buttons
- **Pet actions**: pet spells and commands, with the pet's current command and stance highlighted, as on the pet bar
- **Your own icon and tooltip** if you want them: give a flyout's button a generic icon and its own tooltip text, or let it show the icon and cooldown of any entry in it
- **Shows cooldowns and item counts**, and tints buttons when you lack mana or can't use them, like the default bars
- **Works in combat**: opening the flyout, casting from it and its keybinds are fully supported
- **Sits next to the action button you clicked** and matches its size, on Blizzard bars, Bartender4 and ElvUI
- **Closes the way you'd expect**: click the button again, press Escape, or click anywhere else. Optional auto-hide and close-after-use.
- **Account-wide or per character**: each flyout can be on all your characters or only one
- **Bars inside bars**: put a flyout inside another one, and it opens next to its button
- **Masque support**: with [Masque](https://www.curseforge.com/wow/addons/masque) installed, skin the popup buttons with it (/msq), per bar

## Easy to set up

Type **/fbar** and the editor opens next to Blizzard's macro window.

1. Create a flyout and give it a name.
2. Drag spells, items, toys, mounts, macros, pet actions, equipment sets or transmog outfits into its grid. You can also type a name or ID, or pick outfits and equipment sets from the **Outfits** menu.
3. Drag the flyout's icon onto your action bar.

While the editor is open, your flyouts stay open, so you can see every change on your action bar as you make it. Drag to reorder, right-click to remove. The first entry sets the button's icon and cooldown, unless you ctrl-click another entry to use that one, or give the flyout an icon of its own. Hover any option in the editor to see what it does.

The editor makes room for the spellbook and professions windows, so you can drag spells straight across.

Good to know:
- Flyouts can only be edited outside combat, a Blizzard restriction. Using them works in combat.
- Each flyout uses one macro slot. The addon writes that macro's text, so set the button's icon and tooltip in the editor instead of editing the macro.
- Keybinds don't change your Key Bindings settings. The flyout borrows the action button's key while it needs it.
- **Upgrading from Forever Macro Dropdown?** This is the same addon under its new name. Your existing bars and macros carry over.

The rest of this page is the full reference: every option, command and limit.

## Install

**Easiest:** install it from [CurseForge](https://www.curseforge.com/wow/addons/flyout-bars) with the CurseForge app, or download `FlyoutBars-<version>.zip` from the [Releases page](https://github.com/saestad/Forever-Flyout-Bars/releases) and unzip it into `World of Warcraft\_forever_\Interface\AddOns\`. Both already contain the right folder. Restart the game or type `/reload`.

**From the source code** (the latest, possibly unreleased, version):

1. On [GitHub](https://github.com/saestad/Forever-Flyout-Bars), choose **Code > Download ZIP**. (Not the "Source code" ZIPs on the Releases page: they have the same folder-name problem.)
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns\`.
3. **Rename the folder to `Flyout-Bars`.** GitHub ZIPs unpack as `Forever-Flyout-Bars-main`, and WoW only loads the addon when the folder name matches `Flyout-Bars.toc`.
   **Updating from 2.0.x or older?** Also move `Legacy\ForeverMacroDropdown` out into the AddOns folder, replacing your old `ForeverMacroDropdown` folder. It loads your old bars so Flyout Bars can copy them over (see [Saved settings](#saved-settings)).
4. Restart the game or type `/reload`.

Or clone it straight into the AddOns folder. Give the folder name at the end, as below: without it, git names the folder after the repo and WoW won't load the addon.

```
cd "World of Warcraft\_forever_\Interface\AddOns"
git clone https://github.com/saestad/Forever-Flyout-Bars.git Flyout-Bars
```

The `.toc` targets WoW: Forever patch 1.60.1 (`## Interface: 16001`). After a game patch, if the addon shows as out of date or incompatible, run `/dump select(4, GetBuildInfo())` in game and put that number in the `## Interface:` line of `Flyout-Bars.toc` (and `Legacy\ForeverMacroDropdown\ForeverMacroDropdown.toc`).

## Opening the addon

The bar editor always opens together with Blizzard's macro window, attached to its right side:

- `/fbar` opens the bar editor and the macro window, or closes them. `/fbar options` (or `/fbar option`, `/fbar config`) only opens them.
- **Minimap button**: left-click does the same as `/fbar`, right-click opens the settings page, drag to move it. If another addon has loaded LibDBIcon, the button is registered through it, so minimap button collectors and square minimaps work.
- **AddOns compartment** (the menu by the minimap): same clicks as the minimap button.
- **`/macro`**: opening the macro window yourself also opens the editor next to it. The addon icon in the macro window's title bar shows or hides the editor.

How the two windows go together:
- Closing either one closes both, when they were opened together. If you opened `/macro` yourself, closing the editor leaves the macro window open.
- If the editor was already open on its own before the macro window opened, it attaches while the macro window is open, then goes back to its own position.
- Selecting one of the addon's macros in the macro window selects that bar in the editor, and selecting a bar in the editor selects its macro in the macro window (switching between the General and character tabs if needed).
- **Change Name/Icon** in the macro window opens Blizzard's icon picker where the editor sits, so the editor steps aside while the picker is open and comes back when it closes. An icon picked there for one of the addon's macros becomes that bar's icon, and a new name renames the bar.
- Other Blizzard windows (spellbook, professions, character, ...) open side by side with the macro window, and the editor moves to the right of the right-most one, clear of side tabs such as the professions window's. Nothing covers it, so you can drag spells and items straight into the grid.
- If your screen is too narrow for everything side by side, drag the editor by its title bar to put it somewhere else. It stays there until you close it, and attaches again the next time it opens.
- In combat the macro window can't be used, so the editor opens on its own.
- To always use the editor on its own, turn off "Open the bar editor together with the macro window" in the settings page.

**Settings page** (Options > AddOns > Flyout Bars, or `/fbar settings`; not in combat): an overview of your bars, a button that opens the editor, the minimap button, login message, macro window and what's new settings, a **What's new** button, the slash commands, and a copyable link to this GitHub page.

**What's new**: the first time you open the editor after an update, a small window lists what changed, once. Versions with only small fixes show nothing, and if you skipped updates it lists the ones you missed (up to three). Turn it off with "Show what's new after an update" in the settings page; `/fbar news` or the **What's new** button there shows it again.

## Use

1. Type a name in **New bar** (max 16 characters, which is also the macro name) and click **Create**. This also creates the macro.
2. Drag spells, items, toys, mounts, macros, pet actions, equipment sets or transmog outfits into the grid. You can also type a name or ID, or shift-click a link into the box under the grid. Enter adds the first match (pet command, spell, then item, macro, equipment set and outfit). The **Spell**, **Item** and **Macro** buttons say which kind you mean. Use them when a name is both a spell and an item, such as Hearthstone. The **Outfits** button lists this character's transmog outfits and equipment sets: click one to add it, or a ticked one to remove it. That's the easiest way to add a set, since a set is often named like a spell (Fishing, say).
3. Choose where the popup opens: **Up**, **Down**, **Left** or **Right**.
4. Drag the macro icon (top left of the editor), the bar in the list, or click **Pick Up Macro**, and drop it on an action bar.
5. Click that action button to open the popup, and click it again to close. Its key uses the gold-framed entry (see *Keys* below).

Grid:
- Drag an entry to another slot to reorder.
- Ctrl-click an entry, or drag it onto the icon slot or the macro icon at the top, to use it for the button: it sets the macro's icon, cooldown and tooltip from wherever it is in the grid, also after you reorder. Ctrl-click it again, or click **Reset**, to go back to the first entry.
- The entry that sets the button has a gold frame. A bar with its own icon has none.
- Shift-click an entry to make it first.
- Right-click removes an entry.

Equipment sets:
- Clicking one in the popup equips it, like an equipment set on your action bar. The set you're wearing is highlighted.
- Sets belong to one character, so a bar remembers the set by name. The same bar works on every character that has a set with that name, and the button is greyed out on characters that don't.
- The game doesn't let you change armor in combat, only weapons.

Transmog outfits:
- Pick an outfit from the **Outfits** menu under the grid, or drag one in from the outfit list at a transmogrifier or from your action bar. **Show Equipped Gear** can be added the same ways.
- Clicking an outfit in the popup switches to it, like an outfit on your action bar. Clicking the outfit you're already wearing takes it off, as in Blizzard's outfit list. The outfit you're wearing is highlighted, and the button shows the outfit swap cooldown.
- An outfit this character doesn't have (looked up by name on other characters) is greyed out.

Keys:
- The key of the action button that holds a bar uses its gold-framed entry (the first one, unless you ctrl-clicked another) right away, also in combat; clicking the action button opens the popup. With **Keys** checked, the key opens the popup instead, and pressing it again uses the gold-framed entry. Your Key Bindings settings don't change.
- The key follows the page of the action bar. When a druid form, warrior stance, stealth or Shift+number switches the bar to a page where that button shows something else, the key does what's on the button there, also in combat.
- **Keys** (under *Popup*): while the popup is open, 1-9 and 0 use its buttons, and each button shows its key, also in the editor's grid. Closing the popup gives the keys back to your action bars. Every button keeps its own key, the gold-framed one too, so with the bar on E, both E and the gold-framed button's key use it. If one of the popup keys is E itself, that button's key wins while the popup is open.
- **Set...** next to it changes the keys, as in Blizzard's Quick Keybind Mode: hover a slot in Contents and press a key (with Shift, Ctrl or Alt if you like, or mouse buttons 3-5). Backspace or right-click takes a slot's key away. Escape or **Done** finishes. The keys are the same for all bars. Right-clicking **Set...** goes back to 1-9 and 0.

Pet actions:
- Drag a pet spell or command from the pet bar or the pet tab of the spellbook, or type its name (for example *Growl*, *Attack* or *Passive*).
- Pet commands are Attack, Follow, Stay, Move To, Assist, Defensive, Passive and Aggressive. They work for whichever pet is out, also in combat. The pet's current command and mode are highlighted, as on the pet bar, and the buttons are greyed out while you have no pet.
- Pet spells are cast by name, like `/cast` in a macro, so they work for every pet that has a spell of that name.

Bars inside bars:
- Drag a bar from the bar list (or its macro) into another bar's grid, or type its name. Clicking it in the popup opens that bar next to the button, in that bar's own direction, and the outer bar stays open. This also works in combat.
- Clicking it again closes the inner bar. Only one inner bar is open at a time. Closing the outer bar closes the inner one, and clicking the game world or pressing Escape closes both.
- Set the inner bar's direction so it doesn't cover the outer bar: for a bar that opens up, an inner bar opening left or right works well.
- With **Close after use** on the inner bar, using one of its buttons closes both bars.
- A bar can't hold itself, or a bar that holds it. Deleting a bar removes it from the bars it was in.
- A bar that's only inside other bars doesn't need its own action button. The bar list shows it with a green check, as "inside another bar".

The bar list shows each bar's icon, entry count and status: green check = on an action bar or inside another bar, yellow = macro exists but isn't on a visible bar, red = macro not created on this character yet. Hover a bar for details.

Messages about what you just did (added, removed, errors) show in the editor under the grid. When the editor is closed they go to chat.

Action button (the macro's button on your action bar):
- **Icon**: drop a spell, item, toy, mount, macro, equipment set or outfit on the icon slot (or on the macro icon at the top) to use its icon. It doesn't need to be on the bar. If it is, the button also shows its cooldown, as with ctrl-click. **Change...** (or clicking the slot) opens an icon search: type part of the name of a spell, item, mount, toy, macro, equipment set or outfit, or a spell, item or icon file ID, and click an icon. It searches every spell in the game (mounts are spells too) and your equipped gear, bags, macros, toys and collected mounts. The first time it opens, reading all spells takes a few seconds; the progress shows under the icons. With nothing typed, it shows your own spells, items, toys and mounts. **All icons...** there opens Blizzard's icon picker for the bar's macro, which has every icon but no search. The bar keeps the icon you pick when you add, remove or reorder entries, and on every character. Ctrl-clicking an entry in the grid uses that entry's icon instead. **Reset** goes back to the first entry's icon. Picking the **?** icon goes back to the gold-framed entry's icon. With its own icon, the button doesn't show an entry's cooldown or item count.
- **Tooltip**: text shown when you hover over the button. Leave it blank to show the gold-framed entry's tooltip, or the bar's name if the bar has its own icon (nothing, for a bar without a name).

Options per bar:
- **Columns / Rows**: how many columns a vertical popup has (or rows, for a horizontal one). Entries fill the line nearest the action button first, then the popup grows in its direction. For example, opening up with 3 columns puts entries 1-3 in the bottom row, 4-6 above them, and so on. 1 = a single line.
- **Spacing**: gap between the popup's buttons.
- **Close after use**: hides the popup after you click one of its buttons.
- **Background**: dark backdrop and border behind the popup.
- **Auto-hide**: closes the popup after the mouse has been away from it for N seconds (0 = off).
- **Keys**: the action button's key opens the popup, and your popup keys use its buttons (see *Keys* above).
- **Character only**: the bar belongs to this character. It only shows up and works here, and its macro goes in the character's macros instead of the General (account-wide) ones. Switching moves an existing macro and keeps it on the same action bar slots. A character-only bar from before 2.3.0 is claimed by the character that has its macro.
- **Hide count**: hides the number on the bar's action button, such as the size of a stack of water or the reagents a spell needs. Its icon and cooldown stay.

Managing bars:
- **Rename** renames the bar and its macro. Leave the name empty for no name on the action button: the bar is listed as "(no name)". The macro then gets a name of only spaces, which keeps it unique, so up to 16 bars can be without a name. The macro stays on the same action bar slots. Renaming the macro with Change Name/Icon in the macro window renames the bar too.
- **Duplicate** copies a bar's contents and settings under a new name ("Name 2").
- **Delete** removes the bar and its macro, after a confirmation (ctrl-click: no confirmation). The bar above it in the list is selected next.
- **Show Popup** / **Hide Popup** opens or closes the popup next to the macro's action button.

### Adjusting a popup on the action bar

While the editor is open, popups stay open: clicks elsewhere in the UI (the editor, spellbook, bags) don't close them and auto-hide is paused. Open the popup from its action button (or with **Show Popup**), then add, remove and reorder entries or change direction, columns/rows, spacing and background, and the popup updates in place. Clicking the macro again, Escape, and clicking the game world still close it. When the editor closes, auto-hide resumes.

Popup buttons show cooldowns, item counts, and are tinted like the default action bars: blue when you lack mana/power, grey when unusable. The equipment set and transmog outfit you're wearing, and your pet's current command and mode, are highlighted.

Closing the popup:
- Click the macro again.
- Press Escape.
- Click outside the popup. Clicking the game world closes it, and that click is used up, so it doesn't target or turn the camera. Out of combat, clicking any other UI element also closes it, except while the editor is open (see above). In combat, clicks on other UI elements are left alone.

## Slash commands

`/flyoutbars` works everywhere `/fbar` does.

| Command | What it does |
| --- | --- |
| `/fbar` | Open or close the bar editor (with the macro window) |
| `/fbar options` | Open the bar editor (with the macro window). `/fbar option` and `/fbar config` do the same |
| `/fbar settings` | Open the settings page in Options > AddOns |
| `/fbar new <name>` | Create a bar (and its macro) |
| `/fbar list` | List your bars with entry count, direction, layout and whether the macro is on an action bar |
| `/fbar scan` | Re-find which action buttons hold your macros (if a popup opens in the wrong place) |
| `/fbar minimap` | Show or hide the minimap button |
| `/fbar news` | Show what's new in this version |
| `/fbar help` | List these commands in chat |

On login a single chat line shows the version and the two main commands. Turn it off in Options > AddOns.

## Limits

- Up to 24 entries per bar.
- Bar names are macro names: at most 16 characters, unique, and not the name of a macro you made yourself.
- Each bar uses one macro slot. Blizzard allows 120 general (account-wide) and 30 character-specific macros. If they're full, the addon says so and doesn't make the bar (or the copy); delete a macro first.
- Items can be added by name only if the game has seen them this session. Otherwise drag the item in, shift-click its link, or use its item ID.
- Bars can't be created or changed in combat. Popups still open, close and cast in combat, and their keys work.
- Keys can't be set or moved in combat. If you change a key binding or move a bar's macro in combat, its keys follow when combat ends.

## Troubleshooting

- **The addon isn't in the AddOns list, or is marked out of date.** Check the folder is named exactly `Flyout-Bars`. After a game patch, update the `## Interface:` number (see Install).
- **The popup opens in the middle of the screen.** The macro isn't on a visible action button, or the addon hasn't noticed yet. Put the macro on a bar and run `/fbar scan`.
- **The action button's key does what it did before, instead of using the bar.** Run `/fbar scan`. With a bar addon, the key needs to be bound to that action button (Blizzard's Key Bindings or the bar addon's own keybind mode, which use click bindings).
- **A pet command button is greyed out.** You have no pet out, or it's dead.
- **The bar list shows a red icon.** That character doesn't have the macro yet (for example a character-only bar on a new character). Drag the macro icon onto an action bar to create it.
- **"A macro named X exists but wasn't made by this addon."** You have your own macro with that name. Rename the bar or your macro.
- **I edited the macro text and my changes disappeared.** The addon writes the macro text and puts it back. For your own icon or tooltip, use **Action button** in the editor. Put custom macros in the popup as macro entries.
- **Show Popup, or right-clicking the minimap button, does nothing.** Check you're not in combat: the editor's buttons are disabled then, and the settings page can't open.
- **The macro window didn't open with the editor.** You're in combat, or "Open the bar editor together with the macro window" is turned off in `/fbar settings`.

## Saved settings

Bars and settings are saved account-wide in `WTF\Account\<account>\SavedVariables\Flyout-Bars.lua`. To start over, log out and delete that file (and `ForeverMacroDropdown.lua`, or the old bars are copied over again). This doesn't delete the macros; remove them in `/macro` (each one's text is `/click FMDToggle<number>`).

Up to 2.0.x the addon folder was called `ForeverMacroDropdown`, and WoW names the saved file after the folder. So the download also contains a small `ForeverMacroDropdown` folder, shown in the AddOns list as "Flyout Bars - old settings". It only loads the old file. On the first login with the new version, Flyout Bars copies the old bars over and says so in chat. The old file is kept as a backup. Keep it enabled until you've logged in once after updating.

On the very first login after installing (no saved bars at all), the bar editor and macro window open by themselves, with an example bar, "Flyout Example", holding the Hearthstone.

## How it works

- Each bar has a hidden secure button `FMDToggle<id>`. The macro is `/click FMDToggle<id>`, which runs a secure snippet to show or hide the popup. The popup's buttons are `SecureActionButtonTemplate` buttons.
- The popup anchors to the action button that holds the macro, and its buttons match that button's size and scale. It supports Blizzard bars and LibActionButton bars (Bartender4, ElvUI). If the macro isn't on a visible bar, the popup opens near screen centre.
- Bars can't be edited during combat (a Blizzard restriction). The editor shows "In combat - editing paused" and greys out. Changes made by events during combat are applied when combat ends.
- The addon writes the macro text. The macro is `#showtooltip <entry>`, for the first entry or the one picked with ctrl-click (for spells and items, which gives the icon and cooldown), followed by the `/click` line. A bar with its own icon leaves out `#showtooltip`, since it would replace the macro's icon.
- Changes made to a bar's macro outside the addon are caught by a post-hook on `EditMacro`: a new icon (from Change Name/Icon) becomes the bar's icon, a new name renames the bar, and edited text is put back. **All icons...** in the editor's icon search selects the macro in the macro window and clicks Change Name/Icon for you.
- The icon search has no list of icon file names (the game doesn't provide one), so it searches the names of things that have an icon: the bar's entries, the spellbook (`C_SpellBook`), equipped gear, bags (`C_Container`), macros, equipment sets, outfits, toys (`C_ToyBox`, following the Toy Box's filters) and mounts (`C_MountJournal`, collected ones only: the full list has unreleased mounts whose icons are missing). After those, it searches every spell: spell names and icons are in the game files, so `C_Spell.GetSpellName` and `GetSpellTexture` work for any spell ID without the server. The first time the search opens, IDs 1 to 1,600,000 are read over a few seconds (about 8 ms per frame, paused in combat) and kept for the session, one row per icon with up to six names. Internal spells (DNT, DND, zz…) are skipped. Only spells whose icon is in Blizzard's icon picker list (`GetMacroIcons` and friends) are kept: spells from unreleased content can point at icon files that were never shipped, which show as green squares, and loading such a file gives no error to check. Icons are listed once, but every name they were found under is searched. A typed number also gives that spell's, item's and icon file's icon, and an icon file name gives that file (`GetFileIDFromPath`).
- A bar's own tooltip comes from a post-hook on `GameTooltip:SetAction`, which Blizzard's and LibActionButton's action buttons use to show their tooltips. It only changes the tooltip of buttons that hold one of the addon's macros, and only when that bar has its own tooltip or icon.
- Masque support (`Masque.lua`) loads only when `LibStub("Masque", true)` finds Masque. Each bar is a sub-group of a "Flyout Bars" group, with a static ID so renaming the bar keeps its skin settings. Buttons are added with `AddButton(button, regions, "Action", true)`: Strict, so Masque only touches the icon, cooldown, count, highlight, pushed and checked textures, and an empty texture the addon makes for the skin's border ("Normal"). Masque re-crops the icon, so turning skinning off for a group puts the addon's own look back (`ns:ApplyDefaultLook`). Buttons are re-skinned when their size changes.
- Keys: when the anchors are scanned, the addon reads the keys bound to every action button holding a bar (`GetBindingKey` for its binding command: `ACTIONBUTTON<n>`, `MULTIACTIONBAR<n>BUTTON<n>`, or `CLICK <button>:LeftButton` for bar addons). Without **Keys**, those keys get override bindings (`SetOverrideBindingClick`) to the gold-framed popup button, so they don't change the player's Key Bindings. With **Keys**, the popup's secure `_onshow` binds the popup keys and the action button's keys with `SetBindingClick` while it's open, and `_onhide` clears them, so this works in combat. Bindings are only rebuilt when they change, since setting them fires `UPDATE_BINDINGS`. The popup key list is saved account-wide (`popupKeys`, one key or `false` per button).
- Pet commands are `/petattack`, `/petfollow` and so on, as `macrotext`, so they work for whichever pet is out. If the client has no slash command for one, the button presses its pet bar slot (`type = "pet"`). Pet spells are cast by name.
- While the editor is open, each popup has an `fmd-editing` attribute set. The secure toggle then skips registering auto-hide, and auto-hide on an already open popup is cancelled with `SecureHandlerExecute`. It is re-armed when the editor closes.
- Opening the editor loads `Blizzard_MacroUI` if needed and shows `MacroFrame` with `ShowUIPanel`. The editor attaches by hooking `MacroFrame`'s `OnShow`/`OnHide`. It is not itself a managed UI panel (that taints the panel layout code); instead it post-hooks `ShowUIPanel`, `HideUIPanel` and `UpdateUIPanelPositions` and anchors to the right-most window from `GetUIPanel("left"/"center"/"right"/"doublewide")`. It doesn't change the macro window itself, apart from adding a small button to its title bar.

## Files

| File | Purpose |
| --- | --- |
| `Core.lua` | Saved data, bar/entry management, macro creation, events, slash commands |
| `Popup.lua` | Secure toggle and popup frames, anchoring to action buttons, keys |
| `Masque.lua` | Optional Masque skinning of the popup buttons (only runs when Masque is installed) |
| `IconSearch.lua` | Collects named icons (spellbook, gear, bags, macros, toys, mounts) for the icon search |
| `Config.lua` | The bar editor window, docking to the macro window |
| `Launcher.lua` | Minimap button, AddOns compartment entry, Options > AddOns page |
| `ReleaseNotes.lua` | The short "what's new" notes per version and the window that shows them after an update |
| `Media/Icon.tga` | Addon icon used in game (128×128, 32-bit TGA) |
| `Media/Icon.png` | Same icon for GitHub |
| `LICENSE` | MIT license |
| `tools/build-release.ps1` | Builds the release ZIP (not shipped in the ZIP) |
| `tools/make-icon.ps1` | Draws the icon as TGA and PNG at any size (not shipped in the ZIP) |
| `dist/` | Build output: release ZIPs, the large icon (ignored by git) |

## Making a release

The version comes from the git tag. The `.toc` has `## Version: @project-version@`, which the CurseForge packager replaces with the tag name, so don't change that line.

1. Add a section for the new version at the top of `CHANGELOG.md` and commit it. Use a major version (3.0.0) when something players rely on stops working, such as a removed command.
2. Tag the commit and push both:
   ```
   git tag -a v<version> -m "Flyout Bars <version>"
   git push origin main
   git push origin v<version>
   ```
   CurseForge packages every new tag it sees. A tag containing `beta` or `alpha` (such as `v2.1.0-beta1`) becomes a Beta or Alpha file; anything else is a Release. `.pkgmeta` sets the folder name (`Flyout-Bars`), moves `Legacy/ForeverMacroDropdown` out to its own top-level folder, and leaves `tools/` out of the package.
3. For the GitHub release, build the ZIP:
   ```
   powershell -ExecutionPolicy Bypass -File tools\build-release.ps1
   ```
   This writes `dist\FlyoutBars-<tag>.zip` with the same two folders, `Flyout-Bars/` and `ForeverMacroDropdown/`, taking the version from the latest tag. If you add a file the game needs, add it to the list at the top of the script too.
4. On GitHub, create a release from the tag, paste the changelog section, and attach the ZIP from `dist\`.

When running the addon straight from a git clone, the version shows as `@project-version@`; packaged downloads show the real one.

For a bigger project-page icon: `powershell -ExecutionPolicy Bypass -File tools\make-icon.ps1 -OutTga dist\big.tga -OutPng dist\FlyoutBars-icon-512.png -Size 512`.

## Bugs and ideas

Report bugs or suggest features in [GitHub issues](https://github.com/saestad/Forever-Flyout-Bars/issues). Please include:

- the addon version (shown in the editor's title bar and in Options > AddOns)
- what you did, what you expected, and what happened
- any Lua error text (turn on errors with `/console scriptErrors 1`, or use BugSack)

## Changelog

See [CHANGELOG.md](CHANGELOG.md).

## A note on AI

I use generative AI as a tool while making this addon, mostly to help write and review code and documentation the same way I use it in my day job. I decide what the addon should do and how it should behave, read every change, test thoroughly and adjust before releasing updates. I know it's a sore subject for many, so I'd rather say it plainly. If something is broken, that's on me, so please report it. I care about not adding to the pile of low-effort AI junk out there.

## Author

Made by jwel ([saestad](https://github.com/saestad) on GitHub).

## License

MIT. See [LICENSE](LICENSE).
