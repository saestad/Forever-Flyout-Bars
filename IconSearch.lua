-- Flyout Bars - icon search: the icons the editor's icon search panel can find
--
-- The game has no names for its icon files, so the search goes through things that have a name and an
-- icon: the bar's own entries, the spellbook, equipped gear, bags, macros, equipment sets, transmog
-- outfits, toys and collected mounts, and then every spell in the game. A spell or item ID, a file ID, an
-- exact spell name or an icon file name typed into the search also gives a result.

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

---------------------------------------------------------------------------
-- Every spell in the game: names and icons are in the game files, so they can all be read without asking
-- the server. That takes a while, so it's spread over a few seconds of frames, the first time the search
-- opens, and kept for the session. Mounts are spells, so this also finds mounts you don't have.
-- Stored as parallel lists, one row per icon, to keep memory down.
---------------------------------------------------------------------------

local MAX_SPELL_ID = 1600000 -- above the highest spell ID in use
local SCAN_BUDGET_MS = 8     -- per frame
local MAX_NAMES = 6          -- names searched per icon (many spells share one icon)

local MAX_TALLY = 12         -- names counted per icon, to pick the one most of its spells use

local spells = { icon = {}, name = {}, search = {}, count = {}, byIcon = {}, nextID = 1, done = false,
    tally = {}, tallyKeys = {} }
local scanner

-- Internal spells the game never shows (test, placeholder and "do not translate" spells).
local function IsJunk(name)
    return name:find("DNT", 1, true) or name:find("DND", 1, true) or name:find("UNUSED", 1, true)
        or name:find("[PH]", 1, true) or name:find("^[zZ][zZ]") or name:lower():find("deprecated", 1, true)
end

-- The icons in Blizzard's icon picker: the icon files the game actually has. Spells from unreleased
-- content can point at an icon file that was never shipped (it shows as a green square), and the game
-- doesn't say so when it's loaded, so only spells with an icon from this list are kept.
-- nil when the list can't be had (then every spell is kept).
local function ShippedIcons()
    local list = {}
    for _, fn in ipairs({ "GetLooseMacroIcons", "GetLooseMacroItemIcons", "GetMacroIcons", "GetMacroItemIcons" }) do
        local f = _G[fn]
        if type(f) == "function" then
            local ok, returned = pcall(f, list) -- fills the table it's given
            if ok and type(returned) == "table" and returned ~= list then -- older clients return one
                for _, icon in ipairs(returned) do list[#list + 1] = icon end
            end
        end
    end
    local set, numbers = {}, 0
    for _, icon in ipairs(list) do
        set[icon] = true
        if type(icon) == "number" then numbers = numbers + 1 end
    end
    if numbers < 1000 then return nil end -- not file IDs, or hardly any: can't tell
    return set
end

local function ScanStep()
    local getName, getIcon, question = ns.GetSpellName, ns.GetSpellIcon, ns.QUESTION_ICON
    local shipped = spells.shipped
    local start = debugprofilestop()
    local id = spells.nextID
    while id <= MAX_SPELL_ID do
        spells.nextID = id -- if this spell errors, the next step goes on after it
        local name = getName(id)
        if name and name ~= "" and not IsJunk(name) then
            local icon = getIcon(id)
            if icon and icon ~= 0 and icon ~= question and (not shipped or shipped[icon]) then
                local lower = name:lower()
                local i = spells.byIcon[icon]
                if not i then
                    i = #spells.icon + 1
                    spells.byIcon[icon] = i
                    spells.icon[i], spells.name[i], spells.search[i], spells.count[i] = icon, name, lower, 1
                    spells.tally[i], spells.tallyKeys[i] = { [name] = 1 }, 1
                else
                    local tally = spells.tally[i]
                    if tally[name] then
                        tally[name] = tally[name] + 1
                    elseif spells.tallyKeys[i] < MAX_TALLY then
                        tally[name] = 1
                        spells.tallyKeys[i] = spells.tallyKeys[i] + 1
                    end
                    if spells.count[i] < MAX_NAMES and not spells.search[i]:find(lower, 1, true) then
                        spells.search[i] = spells.search[i] .. "\n" .. lower
                        spells.count[i] = spells.count[i] + 1
                    end
                end
            end
        end
        id = id + 1
        if id % 1000 == 0 and debugprofilestop() - start > SCAN_BUDGET_MS then break end
    end
    spells.nextID = id
    if id > MAX_SPELL_ID then spells.done = true end
end

local scanErrors = 0

local function OnScanUpdate(self)
    if InCombatLockdown() then return end -- no extra work per frame in combat
    local ok = pcall(ScanStep)
    if not ok then
        -- one bad spell: skip it. Many: the game's API changed, so keep what was read so far.
        spells.nextID = spells.nextID + 1
        scanErrors = scanErrors + 1
        if scanErrors > 50 or spells.nextID > MAX_SPELL_ID then spells.done = true end
    end
    if spells.done then
        -- label each icon with the name most of its spells use, not the first one read: odd spells can
        -- share a name with another profession or class (a "Skinning" with the Jewelcrafting icon)
        for i, tally in pairs(spells.tally or {}) do
            local best = spells.name[i]
            local bestCount = tally[best] or 0
            for name, count in pairs(tally) do
                if count > bestCount then best, bestCount = name, count end
            end
            spells.name[i] = best
        end
        spells.byIcon, spells.count, spells.shipped, spells.tally, spells.tallyKeys = nil, nil, nil, nil, nil
        self:SetScript("OnUpdate", nil)
    end
    if ns.OnSpellScanProgress then ns.OnSpellScanProgress() end
end

-- Start reading all spells, if that hasn't been done yet this session.
function ns:StartSpellScan()
    if spells.done or scanner then return end
    local ok, shipped = pcall(ShippedIcons)
    spells.shipped = ok and shipped or nil
    scanner = CreateFrame("Frame")
    scanner:SetScript("OnUpdate", OnScanUpdate)
end

-- Whether all spells have been read, how far along it is (0 to 1), and how many spell icons it found.
function ns:SpellScanProgress()
    return spells.done, math.min(1, (spells.nextID - 1) / MAX_SPELL_ID), #spells.icon
end

-- Items whose names contain every word of the text (any case), up to max. Second return: how many
-- matched in all. Order: the bar's own entries, what was typed in directly, everything else you have,
-- then all other spells.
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
    local function matches(search)
        for _, w in ipairs(words) do
            if not search:find(w, 1, true) then return false end
        end
        return true
    end
    for _, item in ipairs(index) do
        if item.entry and matches(item.search) then take(item) end
    end
    if text ~= "" then
        for _, item in ipairs(DirectResults(text)) do take(item) end
    end
    for _, item in ipairs(index) do
        if not item.entry and matches(item.search) then take(item) end
    end
    if text ~= "" then
        local icons, names, searches = spells.icon, spells.name, spells.search
        for i = 1, #icons do
            local icon = icons[i]
            if not shown[icon] and matches(searches[i]) then
                shown[icon] = true
                total = total + 1
                if #results < max then results[#results + 1] = { icon = icon, name = names[i], source = "Spell" } end
            end
        end
    end
    return results, total
end
