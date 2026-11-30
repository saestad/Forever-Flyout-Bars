-- Flyout Bars - icon search: the icons the editor's icon search panel can find
--
-- The game has no names for its icon files, so the search goes through things that have a name and an
-- icon: the bar's own entries, the spellbook, equipped gear, bags, macros, equipment sets, transmog
-- outfits, toys and collected mounts. A spell or item ID, a file ID, an exact spell name or an icon file name
-- typed into the search also gives a result.

local _, ns = ...

-- Each item: { icon, name, source, search (lowercase names to match), entry (bar entries only) }.
-- Items with the same icon are merged: the first one is shown, and all their names are searched.
local function Add(list, seen, icon, name, source, entry)
    if not icon or icon == ns.QUESTION_ICON or type(name) ~= "string" or name == "" then return end
    local item = seen[icon]
    if item then
        item.search = item.search .. "\n" .. name:lower()
        return
    end
    item = { icon = icon, name = name, source = source, entry = entry, search = name:lower() }
    seen[icon] = item
    list[#list + 1] = item
end

local function CollectSpellbook(list, seen)
    local SB = C_SpellBook
    if not (SB and SB.GetNumSpellBookSkillLines and SB.GetSpellBookSkillLineInfo and SB.GetSpellBookItemInfo) then
        return
    end
    local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
    for line = 1, SB.GetNumSpellBookSkillLines() or 0 do
        local info = SB.GetSpellBookSkillLineInfo(line)
        if info and info.itemIndexOffset and info.numSpellBookItems then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local spell = SB.GetSpellBookItemInfo(slot, bank)
                if spell then Add(list, seen, spell.iconID, spell.name, "Spellbook") end
            end
        end
    end
end

local function CollectEquipped(list, seen)
    if not (GetInventoryItemID and GetInventoryItemTexture) then return end
    for slot = 1, 19 do
        local id = GetInventoryItemID("player", slot)
        if id then Add(list, seen, GetInventoryItemTexture("player", slot), ns.GetItemName(id), "Equipped") end
    end
end

local function CollectBags(list, seen)
    local C = C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return end
    for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
        for slot = 1, C.GetContainerNumSlots(bag) or 0 do
            local info = C.GetContainerItemInfo(bag, slot)
            if info and info.itemID then
                Add(list, seen, info.iconFileID, ns.GetItemName(info.itemID) or info.itemName, "Bags")
            end
        end
    end
end

local function CollectMacros(list, seen)
    local numAccount, numCharacter = GetNumMacros()
    local maxAccount = MAX_ACCOUNT_MACROS or 120
    local function each(i)
        if ns:IsOurMacro(i) then return end -- the addon's own macros show a bar's icon
        local name, icon = GetMacroInfo(i)
        Add(list, seen, icon, name, "Macro")
    end
    for i = 1, numAccount or 0 do each(i) end
    for i = maxAccount + 1, maxAccount + (numCharacter or 0) do each(i) end
end

local function CollectGear(list, seen)
    local outfits, sets = ns:GearMenuItems()
    for _, item in ipairs(sets) do Add(list, seen, item.icon, item.name, "Equipment set") end
    for _, item in ipairs(outfits) do Add(list, seen, item.icon, item.name, "Transmog outfit") end
end

local function CollectToys(list, seen)
    local T = C_ToyBox
    if not (T and T.GetNumFilteredToys and T.GetToyFromIndex and T.GetToyInfo) then return end
    for i = 1, T.GetNumFilteredToys() or 0 do
        local itemID = T.GetToyFromIndex(i)
        if itemID and itemID > 0 then
            local _, name, icon = T.GetToyInfo(itemID)
            Add(list, seen, icon, name, "Toy")
        end
    end
end

local function CollectMounts(list, seen)
    local M = C_MountJournal
    if not (M and M.GetMountIDs and M.GetMountInfoByID) then return end
    -- Collected mounts only: the full list also has mounts that were never released, whose icon
    -- files aren't in the game (they show as green squares).
    for _, id in ipairs(M.GetMountIDs() or {}) do
        local name, _, icon, _, _, _, _, _, _, _, isCollected = M.GetMountInfoByID(id)
        if isCollected then Add(list, seen, icon, name, "Mount") end
    end
end

-- Everything the search can find, for this bar. Its own entries come first: picking one of those makes
-- it the button entry, which also shows its cooldown. Each source is guarded, so a changed game API
-- only loses that source.
function ns:BuildIconIndex(bar)
    local list, seen = {}, {}
    if bar then
        for _, e in ipairs(bar.entries) do
            local name, icon = self:EntryInfo(e)
            Add(list, seen, icon, name, "On this bar", e)
        end
    end
    for _, collect in ipairs({ CollectSpellbook, CollectEquipped, CollectBags, CollectMacros, CollectGear,
        CollectToys, CollectMounts }) do
        pcall(collect, list, seen)
    end
    return list
end

-- Results typed in directly: spell, item and file IDs, an exact spell or item name, an icon file name.
local function DirectResults(text)
    local out, seen = {}, {}
    local n = tonumber(text)
    if n then
        Add(out, seen, ns.GetSpellIcon(n), ns.GetSpellName(n), "Spell ID " .. n)
        Add(out, seen, ns.GetItemIcon(n), ns.GetItemName(n) or ("Item " .. n), "Item ID " .. n)
        if n > 0 and n == math.floor(n) then Add(out, seen, n, "File " .. n, "Icon file ID") end
        return out
    end
    local spellID = ns.LookupSpellID(text)
    if spellID then Add(out, seen, ns.GetSpellIcon(spellID), ns.GetSpellName(spellID), "Spell") end
    local itemID = ns.LookupItemID(text)
    if itemID then Add(out, seen, ns.GetItemIcon(itemID), ns.GetItemName(itemID), "Item") end
    local fromPath = _G.GetFileIDFromPath
    if fromPath and not text:find("%s") then
        local path = text:find("[\\/]") and text or ("Interface\\Icons\\" .. text)
        local ok, fileID = pcall(fromPath, path)
        if ok and fileID then Add(out, seen, fileID, text, "Icon file") end
    end
    return out
end

-- Items whose names contain every word of the text (any case), up to max. Second return: how many
-- matched in all.
function ns:SearchIcons(index, text, max)
    text = strtrim(text or "")
    local words = {}
    for w in text:lower():gmatch("%S+") do words[#words + 1] = w end

    local results, total, shown = {}, 0, {}
    local function take(item)
        if shown[item.icon] then return end
        shown[item.icon] = true
        total = total + 1
        if #results < max then results[#results + 1] = item end
    end
    local function matches(item)
        for _, w in ipairs(words) do
            if not item.search:find(w, 1, true) then return false end
        end
        return true
    end
    -- the bar's own entries first, then what was typed in directly, then the rest
    for _, item in ipairs(index) do
        if item.entry and matches(item) then take(item) end
    end
    if text ~= "" then
        for _, item in ipairs(DirectResults(text)) do take(item) end
    end
    for _, item in ipairs(index) do
        if not item.entry and matches(item) then take(item) end
    end
    return results, total
end
