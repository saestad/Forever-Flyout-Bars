-- ForeverMacroDropdown - Core
-- Saved data, bar/entry management, macro creation and slash commands.

local ADDON, ns = ...
_G.ForeverMacroDropdown = ns

ns.QUESTION_ICON = 134400 -- INV_Misc_QuestionMark
ns.ADDON_ICON = "Interface\\AddOns\\" .. ADDON .. "\\Media\\Icon"
ns.TITLE = "Flyout Bars"
local GetMetadata = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata or function() end
-- the packager fills in the tag name, "v2.5.0"; the "v" is added where the version is shown
ns.VERSION = ((GetMetadata(ADDON, "Version") or ""):gsub("^[vV]", ""))
ns.AUTHOR = GetMetadata(ADDON, "Author") or "saestad"
ns.WEBSITE = GetMetadata(ADDON, "X-Website") or "https://github.com/saestad/Forever-Flyout-Bars"
ns.MAX_ENTRIES = 24
ns.MAX_NAME = 16 -- WoW macro name limit

local DEFAULTS = {
    direction = "UP", -- UP / DOWN = vertical, RIGHT / LEFT = horizontal
    spacing = 4,
    lines = 1, -- columns (vertical popups) or rows (horizontal popups)
    closeOnUse = true,
    autoHide = 3, -- seconds the mouse may be away before the popup closes; 0 = never
    perCharacter = false, -- create the macro under the character's macros instead of the account-wide ones
    showBackground = true, -- dark backdrop and border behind the popup's buttons
    numberKeys = false, -- while the popup is open, 1-9 and 0 use its buttons (see ApplyKeys)
    hideCount = false, -- hide the item or reagent count on the action button (see ApplyHideCount)
}
ns.DEFAULTS = DEFAULTS

local MAX_ACTION_SLOTS = 180
local GetActionInfo = GetActionInfo or (C_ActionBar and C_ActionBar.GetActionInfo)
local GetActionText = GetActionText or (C_ActionBar and C_ActionBar.GetActionText)

local function IsCharacterMacro(index)
    return index > (MAX_ACCOUNT_MACROS or 120)
end
ns.IsCharacterMacro = IsCharacterMacro

-- Blizzard sets MAX_CHARACTER_MACROS only once the macro window has loaded (it loads when first opened),
-- so it can't be counted on: characters have 30 macro slots. CreateMacroChecked still checks that the
-- macro was really made.
local function HasRoomForMacro(perCharacter)
    local numAccount, numCharacter = GetNumMacros()
    if perCharacter then
        return numCharacter < math.max(MAX_CHARACTER_MACROS or 0, 30), "character"
    end
    return numAccount < (MAX_ACCOUNT_MACROS or 120), "account-wide"
end

-- CreateMacro, but returns nil (and "character" or "account-wide") when the macro wasn't made.
local function CreateMacroChecked(name, icon, body, perCharacter)
    local room, scope = HasRoomForMacro(perCharacter)
    if not room then return nil, scope end
    local which = perCharacter and 2 or 1
    local before = select(which, GetNumMacros())
    local ok, idx = pcall(CreateMacro, name, icon, body, perCharacter and true or nil)
    if not ok or type(idx) ~= "number" or idx == 0 or select(which, GetNumMacros()) <= before then
        return nil, scope
    end
    return idx
end

---------------------------------------------------------------------------
-- API compatibility helpers
---------------------------------------------------------------------------

local function GetSpellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    return GetSpellInfo and (GetSpellInfo(id))
end

local function GetSpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    return GetSpellTexture and GetSpellTexture(id)
end

local function LookupSpellID(nameOrID)
    if C_Spell and C_Spell.GetSpellInfo then
        local info = C_Spell.GetSpellInfo(nameOrID)
        return info and info.spellID
    end
    if GetSpellInfo then return select(7, GetSpellInfo(nameOrID)) end
end

local function LookupItemID(nameOrID)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    return f and (f(nameOrID))
end

local function GetItemName(id)
    if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(id) end
    return GetItemInfo and (GetItemInfo(id))
end

local function GetItemIcon(id)
    if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
    return _G.GetItemIcon and _G.GetItemIcon(id)
end

local GetSpellSubtext = (C_Spell and C_Spell.GetSpellSubtext) or _G.GetSpellSubtext

-- The name to cast the spell by, and for #showtooltip. The bare name casts the highest rank you know,
-- so a spell with ranks gets its rank too, as in "Frostbolt(Rank 1)", to cast the rank that was added.
local function SpellCastName(id)
    local name = GetSpellName(id)
    if not name then return end
    local ok, sub = false, nil
    if GetSpellSubtext then ok, sub = pcall(GetSpellSubtext, id) end
    if ok and type(sub) == "string" and sub ~= "" then
        local ranked = name .. "(" .. sub .. ")"
        -- only if that finds this spell, or if it's a rank ("Rank 1") and the bare name finds another one
        if LookupSpellID(ranked) == id or (sub:find("%d") and (LookupSpellID(name) or id) ~= id) then
            return ranked
        end
    end
    return name
end

ns.GetSpellName = GetSpellName
ns.SpellCastName = SpellCastName
ns.GetSpellIcon = GetSpellIcon
ns.LookupSpellID = LookupSpellID
ns.LookupItemID = LookupItemID
ns.GetItemName = GetItemName
ns.GetItemIcon = GetItemIcon

---------------------------------------------------------------------------
-- Utilities
---------------------------------------------------------------------------

function ns:Print(...)
    print("|cff33ccff" .. ns.TITLE .. ":|r", ...)
end

-- User-facing feedback. Shown inline in the config window when it is open, otherwise printed to chat.
-- level: "error" (default), "ok" or "info"
function ns:Notify(msg, level)
    if not msg then return end
    if self.ShowConfigFeedback and self:ShowConfigFeedback(msg, level or "error") then return end
    self:Print(msg)
end

function ns:CheckCombat()
    if InCombatLockdown() then
        self:Notify("Bars can't be changed in combat.")
        return false
    end
    return true
end

function ns.ToggleName(bar)
    return "FMDToggle" .. bar.id
end

---------------------------------------------------------------------------
-- Saved variables
---------------------------------------------------------------------------

local function CopyDeep(t)
    if type(t) ~= "table" then return t end
    local c = {}
    for k, v in pairs(t) do c[k] = CopyDeep(v) end
    return c
end

function ns:InitDB()
    local db = FlyoutBarsDB
    -- Up to 2.0.x the data was saved under the folder name ForeverMacroDropdown. The small
    -- ForeverMacroDropdown addon shipped alongside still loads it; copy it over once and leave
    -- the original as a backup.
    local old = _G.ForeverMacroDropdownDB
    if db == nil and type(old) == "table" then
        db = CopyDeep(old)
        self.migrated = true
    end
    -- No saved data at all = first login on this account since installing the addon.
    self.firstRun = db == nil
    db = db or {}
    FlyoutBarsDB = db
    db.bars = db.bars or {}
    db.nextId = db.nextId or 1
    db.minimap = db.minimap or {} -- LibDBIcon-compatible: { hide = bool, minimapPos = degrees }
    if db.minimap.minimapPos == nil then db.minimap.minimapPos = 200 end
    for _, bar in ipairs(db.bars) do
        for k, v in pairs(DEFAULTS) do
            if bar[k] == nil then bar[k] = v end
        end
        bar.key = nil -- a bar's own key, only in 2.4.0 test versions
        bar.entries = bar.entries or {}
        if bar.id >= db.nextId then db.nextId = bar.id + 1 end
    end
    self.db = db
end

function ns:GetBar(id)
    for _, bar in ipairs(self.db.bars) do
        if bar.id == id then return bar end
    end
end

function ns:GetBarByName(name)
    if not name then return end
    for _, bar in ipairs(self.db.bars) do
        if bar.name == name then return bar end
    end
end

-- Bars are saved for the whole account. A character-specific bar (its macro is in the character's own
-- macros) belongs to that character: bar.owner is "Name-Realm", and the bar only shows up there.
local function CharKey()
    local name, realm = UnitFullName("player")
    if not name then return end
    if not realm or realm == "" then
        realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or GetRealmName()
    end
    return name .. "-" .. (realm or "")
end
ns.CharKey = CharKey

-- Whether the bar is used on this character (see CharKey).
function ns:BarHere(bar)
    if not bar.perCharacter then return true end
    local me = CharKey()
    if not me then return true end
    if bar.owner then return bar.owner == me end
    -- a character-specific bar from before 2.3.0, without an owner: it belongs to the character whose own
    -- macros hold its macro
    local idx = self:FindBarMacro(bar)
    if idx and IsCharacterMacro(idx) then
        bar.owner = me
        return true
    end
    return false
end

-- The bars used on this character, in order. self.db.bars also has other characters' own bars.
function ns:Bars()
    local list = {}
    for _, bar in ipairs(self.db.bars) do
        if self:BarHere(bar) then list[#list + 1] = bar end
    end
    return list
end

-- Character-specific bars from before 2.3.0 are claimed once the character's macros are loaded
-- (see BarHere); build the ones that turn out to be this character's.
function ns:ClaimCharacterBars()
    for _, bar in ipairs(self.db.bars) do
        if bar.perCharacter and not bar.owner and self:BarHere(bar) then self:BuildBar(bar) end
    end
end

---------------------------------------------------------------------------
-- Entries
---------------------------------------------------------------------------
-- An entry is one of:
--   { type = "spell",   id = spellID }
--   { type = "item",    id = itemID }
--   { type = "toy",     id = itemID }
--   { type = "macro",   name = macroName }
--   { type = "equipset", name = setName }
--   { type = "outfit",  id = outfitID, name = outfitName }   (id 0: show your equipped gear, no transmog)
--   { type = "bar",     id = barID }   another bar, which opens next to this entry's button (bars in bars)
--   { type = "petcmd",  cmd = "attack" }   a pet command (see PET_COMMANDS); pet spells are spell entries

local OutfitAPI = C_TransmogOutfitInfo
local OUTFIT_CONSTS = (Constants and Constants.TransmogOutfitDataConsts) or {}
ns.OUTFIT_EQUIP_SPELL = OUTFIT_CONSTS.EQUIP_TRANSMOG_OUTFIT_MANUAL_SPELL_ID or 1247613 -- its cooldown is the outfit swap cooldown
ns.OUTFIT_CLEAR_SPELL = OUTFIT_CONSTS.CLEAR_TRANSMOG_OUTFIT_MANUAL_SPELL_ID or 1247917 -- "Show Equipped Gear"

-- Transmog outfits: entries store the outfit's ID and name. If this character has no outfit with that ID,
-- the name is tried, so a bar can also work on other characters with an outfit of the same name.
-- Returns the outfit's info (outfitID, name, icon, isDisabled, playerFacingOutfitIndex, ...) or nil.
local function OutfitInfo(e)
    if not OutfitAPI or e.id == 0 then return end
    local info = e.id and OutfitAPI.GetOutfitInfo and OutfitAPI.GetOutfitInfo(e.id)
    if not info and e.name and OutfitAPI.GetOutfitInfoByName then info = OutfitAPI.GetOutfitInfoByName(e.name) end
    if info and info.outfitID == e.id and info.name and info.name ~= e.name then e.name = info.name end -- renamed
    return info
end
ns.OutfitInfo = OutfitInfo

-- An outfit entry made from an outfit ID (0 = show equipped gear), or nil.
local function OutfitEntry(outfitID)
    if outfitID == 0 then return { type = "outfit", id = 0 } end
    local info = type(outfitID) == "number" and OutfitAPI and OutfitAPI.GetOutfitInfo and OutfitAPI.GetOutfitInfo(outfitID)
    if info then return { type = "outfit", id = info.outfitID or outfitID, name = info.name } end
end

-- Equipment sets belong to one character. Entries store the set's name (which is also what the secure
-- "equipmentset" button action takes), so a bar works on every character that has a set with that name.
-- Returns setID, icon and isEquipped on this character, or nil if it has no such set.
local function EquipmentSetInfo(name)
    if not (C_EquipmentSet and type(name) == "string") then return end
    local id = C_EquipmentSet.GetEquipmentSetID(name)
    if not id then return end
    local _, icon, setID, isEquipped = C_EquipmentSet.GetEquipmentSetInfo(id)
    return setID or id, icon, isEquipped
end
ns.EquipmentSetInfo = EquipmentSetInfo

-- The real name of this character's equipment set with this name (or set ID), or nil.
local function EquipmentSetName(nameOrID)
    if not C_EquipmentSet then return end
    local id = nameOrID
    if type(id) == "string" then id = C_EquipmentSet.GetEquipmentSetID(id) end
    if type(id) ~= "number" then return end
    local name = C_EquipmentSet.GetEquipmentSetInfo(id)
    if type(name) == "string" and name ~= "" then return name end
end

-- Pet commands: the pet bar's Attack, Follow, Stay and Move To, and the Assist, Defensive and Passive
-- modes. They aren't spells, so they're entries of their own. A popup button runs the matching slash
-- command, which works in combat and for whichever pet is out.
-- token: the name GetPetActionInfo gives the command on the pet bar, also the global with its
-- localized name. texture: the global with its icon.
local PET_COMMANDS = {
    { cmd = "attack", token = "PET_ACTION_ATTACK", name = "Attack", slash = "/petattack",
      texture = "PET_ATTACK_TEXTURE", icon = "Interface\\Icons\\Ability_GhoulFrenzy",
      text = "Your pet attacks your target." },
    { cmd = "follow", token = "PET_ACTION_FOLLOW", name = "Follow", slash = "/petfollow",
      texture = "PET_FOLLOW_TEXTURE", icon = "Interface\\Icons\\Ability_Tracking",
      text = "Your pet stops what it's doing and follows you." },
    { cmd = "stay", token = "PET_ACTION_WAIT", name = "Stay", slash = "/petstay",
      texture = "PET_WAIT_TEXTURE", icon = "Interface\\Icons\\Spell_Nature_TimeStop",
      text = "Your pet stays where it is." },
    { cmd = "moveto", token = "PET_ACTION_MOVE_TO", name = "Move To", slash = "/petmoveto",
      texture = "PET_MOVE_TO_TEXTURE", icon = "Interface\\Icons\\Ability_Hunter_Pet_Goto",
      text = "Click a spot on the ground to send your pet there." },
    { cmd = "assist", token = "PET_MODE_ASSIST", name = "Assist", slash = "/petassist",
      texture = "PET_ASSIST_TEXTURE", icon = "Interface\\Icons\\Ability_Hunter_Pet_Assist",
      text = "Your pet attacks whatever you attack." },
    { cmd = "defensive", token = "PET_MODE_DEFENSIVEASSIST", alt = "PET_MODE_DEFENSIVE", name = "Defensive",
      slash = "/petdefensiveassist", fallbackSlash = "/petdefensive",
      texture = "PET_DEFENSIVE_TEXTURE", icon = "Interface\\Icons\\Ability_Defend",
      text = "Your pet attacks whatever attacks you or it." },
    { cmd = "passive", token = "PET_MODE_PASSIVE", name = "Passive", slash = "/petpassive",
      texture = "PET_PASSIVE_TEXTURE", icon = "Interface\\Icons\\Ability_Seal",
      text = "Your pet doesn't attack anything by itself." },
    { cmd = "aggressive", token = "PET_MODE_AGGRESSIVE", name = "Aggressive", slash = "/petaggressive",
      texture = "PET_AGGRESSIVE_TEXTURE", icon = "Interface\\Icons\\Ability_Racial_BloodRage",
      text = "Your pet attacks any enemy near it." },
}

local function PetCommand(cmd)
    for _, c in ipairs(PET_COMMANDS) do
        if c.cmd == cmd then return c end
    end
end

local function PetCommandName(c)
    local name = _G[c.token] or (c.alt and _G[c.alt])
    return type(name) == "string" and name ~= "" and name or c.name
end

local function PetCommandIcon(c)
    local icon = _G[c.texture]
    if type(icon) ~= "string" and type(icon) ~= "number" then icon = c.icon end
    if type(icon) == "string" and GetFileIDFromPath then icon = GetFileIDFromPath(icon) or icon end
    return icon
end

-- Whether a slash command exists on this client (not every client has every pet command). The pet
-- commands are secure commands (SecureCmdList); other addons' and most of Blizzard's are in SlashCmdList.
local slashExists = {}
local function SlashExists(slash)
    if slashExists[slash] == nil then
        slashExists[slash] = false
        for _, list in ipairs({ SecureCmdList or {}, SlashCmdList or {} }) do
            for key in pairs(list) do
                for i = 1, 9 do
                    local s = _G["SLASH_" .. key .. i]
                    if type(s) ~= "string" then break end
                    if s:lower() == slash then slashExists[slash] = true end
                end
            end
        end
    end
    return slashExists[slash]
end

-- The pet command with this name: its name in any form the pet bar, a slash command or a player uses.
local function PetCommandByName(text)
    if type(text) ~= "string" then return end
    local t = strtrim(text):lower()
    if t == "" then return end
    for _, c in ipairs(PET_COMMANDS) do
        if t == c.cmd or t == c.slash or t == c.name:lower() or t == PetCommandName(c):lower()
            or t == c.token:lower() or (c.alt and t == c.alt:lower())
            or (c.fallbackSlash and t == c.fallbackSlash) then
            return c
        end
    end
end

-- The pet bar slot with this command, and whether it's the active command or mode. nil without a pet.
local function PetBarSlot(c)
    if not GetPetActionInfo then return end
    for slot = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local name, _, isToken, isActive = GetPetActionInfo(slot)
        if isToken and (name == c.token or (c.alt and name == c.alt)) then return slot, isActive and true or false end
    end
end

-- The slash command a popup button runs for this entry, or nil if this client has none for it
-- (then the button presses the command's slot on the pet bar, see PetCommandSlot).
function ns:PetCommandMacro(e)
    local c = PetCommand(e.cmd)
    if not c then return end
    if SlashExists(c.slash) then return c.slash end
    if c.fallbackSlash and SlashExists(c.fallbackSlash) then return c.fallbackSlash end
end

-- The pet bar slot with this command, or nil (no pet out, or the pet has no such command).
function ns:PetCommandSlot(e)
    local c = PetCommand(e.cmd)
    return c and (PetBarSlot(c))
end

-- Whether the pet is doing this command or in this mode (highlighted like on the pet bar).
function ns:PetCommandActive(e)
    local c = PetCommand(e.cmd)
    if not c then return false end
    local _, active = PetBarSlot(c)
    return active or false
end

-- What was last picked up from the pet bar or the pet spellbook. Pet commands on the cursor don't say
-- which command they are (GetCursorInfo gives no spell for them), so this tells.
local lastPetPickup
if PickupPetAction then
    hooksecurefunc("PickupPetAction", function(slot) lastPetPickup = { slot = slot } end)
end
if C_SpellBook and C_SpellBook.PickupSpellBookItem then
    pcall(hooksecurefunc, C_SpellBook, "PickupSpellBookItem", function(index, bank)
        lastPetPickup = { index = index, bank = bank }
    end)
end

-- The entry for a "petaction" on the cursor: a pet command, or a pet spell (a spell entry, cast by name).
function ns:PetActionEntry(spellID)
    local name, picked
    local p = lastPetPickup
    if p and p.slot and GetPetActionInfo then
        local n, _, _, _, _, _, id = GetPetActionInfo(p.slot)
        name, picked = n, id
    elseif p and p.index and C_SpellBook and C_SpellBook.GetSpellBookItemInfo
        and (not (Enum and Enum.SpellBookSpellBank) or p.bank == Enum.SpellBookSpellBank.Pet) then
        local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, p.index, p.bank)
        if ok and type(info) == "table" then name, picked = info.name, info.spellID end
    end
    local cursorName = type(spellID) == "number" and spellID > 4 and GetSpellName(spellID)
    if cursorName and picked and picked ~= spellID then name, picked = nil, nil end -- picked up something else since

    local c = PetCommandByName(name) or PetCommandByName(cursorName)
    if c then return { type = "petcmd", cmd = c.cmd } end
    if cursorName then return { type = "spell", id = spellID } end
    if type(picked) == "number" and picked > 4 and GetSpellName(picked) then return { type = "spell", id = picked } end
    return nil, name -- (for the error message: what the game calls it)
end

local infoDepth = 0 -- bars in bars: guards against a loop of bars (AddEntry refuses those anyway)

function ns:EntryInfo(e)
    if e.type == "bar" then
        local child = self:GetBar(e.id)
        if not child then return "Deleted bar", self.QUESTION_ICON end
        if infoDepth > 5 then return self:BarLabel(child), self.QUESTION_ICON end
        infoDepth = infoDepth + 1
        local ok, icon = pcall(self.BarIcon, self, child)
        infoDepth = infoDepth - 1
        return self:BarLabel(child), (ok and icon) or self.QUESTION_ICON
    elseif e.type == "spell" then
        return GetSpellName(e.id) or ("Spell #" .. e.id), GetSpellIcon(e.id) or self.QUESTION_ICON
    elseif e.type == "item" or e.type == "toy" then
        return GetItemName(e.id) or ("Item #" .. e.id), GetItemIcon(e.id) or self.QUESTION_ICON
    elseif e.type == "macro" then
        local _, icon = GetMacroInfo(e.name)
        return e.name, icon or self.QUESTION_ICON
    elseif e.type == "equipset" then
        local _, icon = EquipmentSetInfo(e.name)
        return e.name, icon or self.QUESTION_ICON
    elseif e.type == "outfit" then
        if e.id == 0 then
            return _G.TRANSMOG_SHOW_EQUIPPED_GEAR or GetSpellName(self.OUTFIT_CLEAR_SPELL) or "Show Equipped Gear",
                GetSpellIcon(self.OUTFIT_CLEAR_SPELL) or self.QUESTION_ICON
        end
        local info = OutfitInfo(e)
        return (info and info.name) or e.name or "Outfit", (info and info.icon) or self.QUESTION_ICON
    elseif e.type == "petcmd" then
        local c = PetCommand(e.cmd)
        if not c then return "Pet command", self.QUESTION_ICON end
        return PetCommandName(c), PetCommandIcon(c) or self.QUESTION_ICON
    end
    return "?", self.QUESTION_ICON
end

local tooltipDepth = 0 -- bars in bars: an inner bar's tooltip can come from a bar inside it

function ns:SetEntryTooltip(tt, e)
    if e.type == "bar" then
        -- the same tooltip as that bar's own action button: its tooltip text if it has one, otherwise
        -- the tooltip of its gold-framed entry
        local child = self:GetBar(e.id)
        if child and tooltipDepth < 5 and (child.tooltip or child.icon or self:ButtonEntry(child)) then
            tooltipDepth = tooltipDepth + 1
            local ok = pcall(self.FillBarTooltip, self, tt, child)
            tooltipDepth = tooltipDepth - 1
            if ok then return end
        end
        tt:SetText(child and self:BarLabel(child) or "Deleted bar") -- an empty bar
        tt:Show()
    elseif e.type == "spell" then
        tt:SetSpellByID(e.id)
    elseif e.type == "toy" and tt.SetToyByItemID then
        tt:SetToyByItemID(e.id)
    elseif e.type == "item" or e.type == "toy" then
        tt:SetItemByID(e.id)
    elseif e.type == "macro" then
        tt:SetText(e.name)
        local _, _, body = GetMacroInfo(e.name)
        if body then tt:AddLine(body, 1, 1, 1, true) else tt:AddLine("Macro not found", 1, 0.2, 0.2) end
        tt:Show()
    elseif e.type == "equipset" then
        local setID = EquipmentSetInfo(e.name)
        if setID and tt.SetEquipmentSet then
            local ok, shown = pcall(tt.SetEquipmentSet, tt, setID)
            if ok and shown ~= false then return end
        end
        tt:SetText(e.name)
        tt:AddLine("Equipment set", 1, 1, 1)
        if not setID then tt:AddLine("This character has no equipment set with this name.", 1, 0.2, 0.2, true) end
        tt:Show()
    elseif e.type == "outfit" then
        if e.id == 0 then
            tt:SetSpellByID(self.OUTFIT_CLEAR_SPELL)
            return
        end
        local info = OutfitInfo(e)
        if info and tt.SetOutfit then
            local ok, shown = pcall(tt.SetOutfit, tt, info.outfitID)
            if ok and shown ~= false then return end
        end
        tt:SetText((info and info.name) or e.name or "Outfit")
        tt:AddLine("Transmog outfit", 1, 1, 1)
        if not info then tt:AddLine("This character has no outfit with this name.", 1, 0.2, 0.2, true) end
        tt:Show()
    elseif e.type == "petcmd" then
        local c = PetCommand(e.cmd)
        tt:SetText(c and PetCommandName(c) or "Pet command")
        if c then tt:AddLine(c.text, 1, 1, 1, true) end
        if not UnitExists("pet") then tt:AddLine("You have no pet out.", 1, 0.2, 0.2) end
        tt:Show()
    end
end

-- A copy of an entry (for duplicated bars and the picked button entry).
local function CopyEntry(e)
    return { type = e.type, id = e.id, name = e.name, cmd = e.cmd }
end
ns.CopyEntry = CopyEntry

local function SameEntry(a, b)
    if a.type == "outfit" then return b.type == "outfit" and a.id == b.id end -- outfits can be renamed
    if a.type == "petcmd" then return b.type == "petcmd" and a.cmd == b.cmd end
    return a.type == b.type and a.id == b.id and a.name == b.name
end

-- The entry for a macro: one of this addon's bars becomes a bar entry (bars in bars), anything else a macro.
function ns:MacroEntry(index)
    local name, _, body = GetMacroInfo(index)
    if not name then return end
    local id = body and tonumber(body:match("/click FMDToggle(%d+)"))
    if id and self:GetBar(id) then return { type = "bar", id = id } end
    return { type = "macro", name = name }
end

function ns:ItemEntry(itemID)
    if PlayerHasToy and PlayerHasToy(itemID) then
        return { type = "toy", id = itemID }
    end
    return { type = "item", id = itemID }
end

-- Build an entry from whatever is on the cursor (spellbook, bags, toy box, mount journal, macro UI).
function ns:EntryFromCursor()
    local kind, a, b, c, d = GetCursorInfo()
    if kind == "spell" then
        -- Retail: "spell", slotIndex, bookType, spellID, baseSpellID
        local id = c or d
        if type(id) == "number" then return { type = "spell", id = id } end
    elseif kind == "item" then
        if type(a) == "number" then return self:ItemEntry(a) end
    elseif kind == "mount" then
        local spellID
        if C_MountJournal then
            if C_MountJournal.GetMountInfoByID then spellID = select(2, C_MountJournal.GetMountInfoByID(a)) end
            if not spellID and C_MountJournal.GetDisplayedMountInfo and b then
                spellID = select(2, C_MountJournal.GetDisplayedMountInfo(b))
            end
        end
        if spellID then return { type = "spell", id = spellID } end
    elseif kind == "companion" then
        -- older clients: "companion", index, "MOUNT" | "CRITTER"
        if GetCompanionInfo and (b == "MOUNT" or b == "CRITTER") then
            local spellID = select(3, GetCompanionInfo(b, a))
            if spellID then return { type = "spell", id = spellID } end
        end
    elseif kind == "macro" then
        local entry = self:MacroEntry(a) -- a bar's macro (from the bar list or an action bar) adds that bar
        if entry then return entry end
    elseif kind == "equipmentset" then
        -- dragged from the Equipment Manager on the character window: the set's name (or ID)
        local name = EquipmentSetName(a)
        if name then return { type = "equipset", name = name } end
    elseif kind == "outfit" then
        -- dragged from the outfit list at a transmogrifier, or from an action bar: the outfit's ID
        -- (0 is "Show Equipped Gear")
        local entry = OutfitEntry(a)
        if entry then return entry end
    elseif kind == "petaction" then
        -- from the pet bar or the pet spellbook: "petaction", spellID (none for pet commands), spellbook index
        local entry, gameName = self:PetActionEntry(a)
        if entry then return entry end
        return nil, ("Couldn't tell which pet action that is%s. Try typing its name."):format(
            type(gameName) == "string" and (" (" .. gameName .. ")") or "")
    end
    return nil, kind and ("Can't add that (" .. tostring(kind) .. ").") or nil
end

-- kind: "spell", "item", "macro" or "auto" (tries spell, then item, then macro, then equipment set, then outfit)
function ns:EntryFromText(kind, text)
    text = strtrim(text or "")
    if text == "" then return nil, "Type a name, ID or link first." end

    local spellLink = text:match("|Hspell:(%d+)")
    local itemLink = text:match("|Hitem:(%d+)") or text:match("^item:(%d+)$")

    if kind == "auto" then
        if spellLink then kind = "spell" elseif itemLink then kind = "item" end
    end

    if kind == "spell" or kind == "auto" then
        -- pet commands first: some of their names may also be spells, which casting by name can't use
        local c = not spellLink and PetCommandByName(text)
        if c then return { type = "petcmd", cmd = c.cmd } end
        local id = tonumber(spellLink or text) or LookupSpellID(text)
        if id and GetSpellName(id) then return { type = "spell", id = id } end
        if kind == "spell" then return nil, "Unknown spell: " .. text end
    end
    if kind == "item" or kind == "auto" then
        local id = tonumber(itemLink or text)
        id = id and LookupItemID(id) or LookupItemID(text)
        if id then return self:ItemEntry(id) end
        if kind == "item" then
            return nil, "Unknown item: " .. text .. " (items must be cached - try the item ID, a link, or drag it in)"
        end
    end
    if kind == "macro" or kind == "auto" then
        local idx = GetMacroIndexByName(text)
        if idx and idx > 0 then return self:MacroEntry(idx) end
        -- a bar's name works even where its macro doesn't exist (a character macro on another character)
        local bar = self:GetBarByName(text)
        if bar then return { type = "bar", id = bar.id } end
        if kind == "macro" then return nil, "No macro named " .. text end
    end
    if kind == "auto" then
        local setName = EquipmentSetName(text)
        if setName then return { type = "equipset", name = setName } end
        local outfit = OutfitAPI and OutfitAPI.GetOutfitInfoByName and OutfitAPI.GetOutfitInfoByName(text)
        if outfit then return { type = "outfit", id = outfit.outfitID, name = outfit.name } end
    end
    return nil, "Couldn't find a spell, pet command, item, macro, equipment set or outfit called " .. text
end

function ns:AddEntry(bar, entry, pos)
    if not self:CheckCombat() then return end
    if entry.type == "bar" then
        local child = self:GetBar(entry.id)
        if not (child and self:BarHere(child)) then return end -- another character's own bar
        if child.id == bar.id then
            self:Notify("A bar can't be put inside itself.")
            return
        end
        if self:BarContains(child, bar.id) then
            self:Notify(("\"%s\" is already inside \"%s\", so it can't hold it too."):format(self:BarLabel(bar), self:BarLabel(child)))
            return
        end
    end
    if #bar.entries >= self.MAX_ENTRIES then
        self:Notify("A bar can hold at most " .. self.MAX_ENTRIES .. " entries.")
        return
    end
    for _, e in ipairs(bar.entries) do
        if SameEntry(e, entry) then
            self:Notify((self:EntryInfo(entry)) .. " is already on the bar.")
            return
        end
    end
    if not pos or pos > #bar.entries + 1 then pos = #bar.entries + 1 end
    tinsert(bar.entries, pos, entry)
    self:OnBarChanged(bar)
    self:Notify("Added " .. (self:EntryInfo(entry)) .. ".", "ok")
    return true
end

-- Whether the bar holds the bar with this id, directly or inside one of its own bars.
function ns:BarContains(bar, id, seen)
    seen = seen or {}
    if seen[bar.id] then return false end
    seen[bar.id] = true
    for _, e in ipairs(bar.entries) do
        if e.type == "bar" then
            if e.id == id then return true end
            local child = self:GetBar(e.id)
            if child and self:BarContains(child, id, seen) then return true end
        end
    end
    return false
end

-- The bars that hold this bar as an entry.
function ns:BarParents(bar)
    local list = {}
    for _, other in ipairs(self:Bars()) do
        for _, e in ipairs(other.entries) do
            if e.type == "bar" and e.id == bar.id then
                list[#list + 1] = other
                break
            end
        end
    end
    return list
end

-- The index of an entry like this one on the bar, or nil.
function ns:FindEntry(bar, entry)
    for i, e in ipairs(bar.entries) do
        if SameEntry(e, entry) then return i end
    end
end

-- Add the entry, or remove it if it's on the bar already (the editor's Outfits menu).
function ns:ToggleEntry(bar, entry)
    if not bar then return end
    local i = self:FindEntry(bar, entry)
    if i then
        self:RemoveEntry(bar, i)
    else
        self:AddEntry(bar, { type = entry.type, id = entry.id, name = entry.name })
    end
end

-- What the editor's Outfits menu lists: this character's transmog outfits (with Show Equipped Gear last)
-- and equipment sets. Each item: { entry, name, icon, disabled }. The third return is false when the
-- game has no way to list outfits.
function ns:GearMenuItems()
    local outfits, sets = {}, {}
    local canList = OutfitAPI and OutfitAPI.GetOutfitsInfo and true or false
    if canList then
        local list = OutfitAPI.GetOutfitsInfo() or {}
        local sorted = {}
        for _, info in ipairs(list) do sorted[#sorted + 1] = info end
        table.sort(sorted, function(a, b)
            return (a.playerFacingOutfitIndex or a.outfitID or 0) < (b.playerFacingOutfitIndex or b.outfitID or 0)
        end)
        for _, info in ipairs(sorted) do
            -- outfit slots this character hasn't set up yet come back without an icon ("Outfit 1", ...)
            local icon = info.icon
            if info.outfitID and info.name and icon and icon ~= 0 and icon ~= self.QUESTION_ICON then
                outfits[#outfits + 1] = { entry = { type = "outfit", id = info.outfitID, name = info.name },
                    name = info.name, icon = icon, disabled = info.isDisabled }
            end
        end
        if #outfits > 0 then -- Show Equipped Gear only means something with an outfit to take off
            local gear = OutfitEntry(0)
            local name, icon = self:EntryInfo(gear)
            outfits[#outfits + 1] = { entry = gear, name = name, icon = icon }
        end
    end
    if C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs then
        for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs() or {}) do
            local name, icon = C_EquipmentSet.GetEquipmentSetInfo(id)
            if type(name) == "string" and name ~= "" then
                sets[#sets + 1] = { entry = { type = "equipset", name = name }, name = name, icon = icon }
            end
        end
    end
    return outfits, sets, canList
end

-- Move an entry to a new position (used by drag-to-reorder in the grid).
function ns:MoveEntryTo(bar, from, to)
    if not self:CheckCombat() then return end
    local n = #bar.entries
    if not bar.entries[from] then return end
    to = math.max(1, math.min(n, to))
    if to == from then return end
    local e = tremove(bar.entries, from)
    tinsert(bar.entries, to, e)
    self:OnBarChanged(bar)
    return true
end

-- The entry that gives the bar's action button its icon, cooldown and tooltip: the one picked with
-- ctrl-click in the editor (bar.buttonEntry, found wherever it is on the bar), or the first entry.
-- Second return: its index.
function ns:ButtonEntry(bar)
    local pick = bar.buttonEntry
    if pick then
        for i, e in ipairs(bar.entries) do
            if SameEntry(e, pick) then return e, i end
        end
    end
    if bar.entries[1] then return bar.entries[1], 1 end
end

-- Ctrl-click in the editor: this entry gives the button its icon, cooldown and tooltip, wherever it is
-- on the bar. It replaces the bar's own icon. Ctrl-clicking the picked entry again goes back to the first
-- entry; with keep (a drop on the editor's icon slot), it stays picked.
function ns:SetButtonEntry(bar, index, keep)
    if not self:CheckCombat() then return end
    local e = bar.entries[index]
    if not e then return end
    local name = (self:EntryInfo(e))
    local _, current = self:ButtonEntry(bar)
    local msg
    if current == index and not bar.icon then
        if keep or not bar.buttonEntry then
            self:Notify(("%s already sets the button's icon. Ctrl-click another entry to use that one."):format(name), "info")
            return
        end
        bar.buttonEntry = nil
        msg = ("\"%s\" shows its first entry's icon and cooldown again."):format(self:BarLabel(bar))
    else
        bar.buttonEntry = CopyEntry(e)
        bar.icon = nil
        msg = ("\"%s\" shows the icon and cooldown of %s."):format(self:BarLabel(bar), name)
    end
    self:SyncMacro(bar, false, true)
    self:ApplyKeys() -- the bar's key uses the button entry
    self:RefreshConfig()
    self:Notify(msg, "ok")
end

function ns:RemoveEntry(bar, index)
    if not self:CheckCombat() then return end
    local e = bar.entries[index]
    if e then
        if bar.buttonEntry and SameEntry(e, bar.buttonEntry) then bar.buttonEntry = nil end
        tremove(bar.entries, index)
        self:OnBarChanged(bar)
        self:Notify("Removed " .. (self:EntryInfo(e)) .. ".", "info")
    end
end

function ns:MoveEntry(bar, index, delta)
    if not self:CheckCombat() then return end
    local j = index + delta
    if not bar.entries[index] or j < 1 or j > #bar.entries then return end
    bar.entries[index], bar.entries[j] = bar.entries[j], bar.entries[index]
    self:OnBarChanged(bar)
end

function ns:OnBarChanged(bar)
    self:BuildBar(bar)
    self:SyncMacro(bar, false)
    self:RefreshConfig()
end

---------------------------------------------------------------------------
-- Bars
---------------------------------------------------------------------------

function ns:IsOurMacro(index, bar)
    local _, _, body = GetMacroInfo(index)
    if not body then return false end
    if bar then return body:find("/click " .. self.ToggleName(bar), 1, true) ~= nil end
    return body:find("/click FMDToggle%d") ~= nil
end

-- A bar without a name: its macro, and so the action button, shows no name. The addon finds a bar's
-- macro by name, so names stay unique: a blank name is stored as one or more spaces, the fewest that no
-- other bar or macro uses (up to MAX_NAME, so 16 bars without a name).
local function IsBlankName(name)
    return type(name) == "string" and strtrim(name) == ""
end
ns.IsBlankName = IsBlankName

local function BlankName(self, ignoreBar)
    if ignoreBar and IsBlankName(ignoreBar.name) then return ignoreBar.name end -- keep the one it has
    for n = 1, self.MAX_NAME do
        local name = string.rep(" ", n)
        local taken = false
        for _, b in ipairs(self.db.bars) do
            if b ~= ignoreBar and b.name == name then taken = true break end
        end
        local idx = not taken and GetMacroIndexByName(name)
        if not taken and not (idx and idx > 0 and not self:IsOurMacro(idx)) then return name end
    end
end

-- The bar's name as shown in the editor and in messages: "(no name)" for a bar without one.
function ns:BarLabel(bar)
    return IsBlankName(bar.name) and "(no name)" or bar.name
end

function ns:ValidateName(name, ignoreBar)
    if IsBlankName(name or "") then
        local blank = BlankName(self, ignoreBar)
        if blank then return blank end
        return nil, ("At most %d bars can be without a name."):format(self.MAX_NAME)
    end
    name = strtrim(name)
    if #name > self.MAX_NAME then return nil, "Names can be at most " .. self.MAX_NAME .. " characters (macro name limit)." end
    for _, b in ipairs(self.db.bars) do
        if b ~= ignoreBar and b.name:lower() == name:lower() then
            return nil, "A bar named \"" .. b.name .. "\" already exists."
        end
    end
    local idx = GetMacroIndexByName(name)
    if idx and idx > 0 and not self:IsOurMacro(idx) then
        return nil, "You already have a macro named \"" .. name .. "\". Pick another name."
    end
    return name
end

function ns:CreateBar(name)
    if not self:CheckCombat() then return end
    local valid, err = self:ValidateName(name)
    if not valid then self:Notify(err) return end

    local bar = { id = self.db.nextId, name = valid, entries = {} }
    for k, v in pairs(DEFAULTS) do bar[k] = v end
    self.db.nextId = self.db.nextId + 1
    if not self:AddBarWithMacro(bar) then return end
    self:RefreshConfig()
    return bar
end

-- Add a new bar and make its macro. A bar whose macro can't be made (the macro slots are full) isn't
-- kept: it would only be in the addon, with no macro to put on an action bar. SyncMacro says why.
function ns:AddBarWithMacro(bar)
    tinsert(self.db.bars, bar)
    if not self:SyncMacro(bar, true) then
        for i = #self.db.bars, 1, -1 do
            if self.db.bars[i] == bar then tremove(self.db.bars, i) break end
        end
        self:RefreshConfig()
        return false
    end
    self:BuildBar(bar)
    return true
end

-- Copy a bar (entries and settings) under a free name like "Name 2".
function ns:DuplicateBar(src)
    if not self:CheckCombat() then return end
    local name
    for n = 2, 99 do
        local suffix = " " .. n
        local candidate = strtrim(src.name:sub(1, self.MAX_NAME - #suffix)) .. suffix
        if self:ValidateName(candidate) then name = candidate break end
    end
    if not name then self:Notify("Couldn't find a free name for the copy.") return end

    local bar = { id = self.db.nextId, name = name, entries = {}, icon = src.icon, tooltip = src.tooltip }
    self.db.nextId = self.db.nextId + 1
    for k in pairs(DEFAULTS) do bar[k] = src[k] end
    for i, e in ipairs(src.entries) do bar.entries[i] = CopyEntry(e) end
    if src.buttonEntry then bar.buttonEntry = CopyEntry(src.buttonEntry) end
    -- (no key: a key belongs to one bar)
    if bar.perCharacter then bar.owner = CharKey() end
    if not self:AddBarWithMacro(bar) then return end
    self:Notify("Created \"" .. name .. "\" as a copy of \"" .. src.name .. "\".", "ok")
    self:RefreshConfig()
    return bar
end

function ns:RenameBar(bar, newName)
    if not self:CheckCombat() then return end
    local name, err = self:ValidateName(newName, bar)
    if not name then self:Notify(err) return end
    if name == bar.name then return true end

    local idx = self:FindBarMacro(bar)
    bar.name = name
    if idx then
        self:WriteMacro(idx, name, self:MacroIcon(bar), self:MacroBody(bar))
    end
    self:Notify("Renamed to \"" .. name .. "\".", "ok")
    self:RequestScan()
    self:RefreshConfig()
    return true
end

-- Icon shown for a bar in lists: its own icon if it has one, otherwise the button entry's icon.
function ns:BarIcon(bar)
    if bar.icon then return bar.icon end
    local e = self:ButtonEntry(bar)
    if e then return select(2, self:EntryInfo(e)) end
    return self.QUESTION_ICON
end

-- "missing" (no macro on this character), "unplaced" (macro exists, not on a visible bar) or "placed".
-- Second return: the macro index, if any.
function ns:BarStatus(bar)
    local idx = GetMacroIndexByName(bar.name)
    if idx == 0 then idx = nil end
    if idx and self:IsBarOnActionBar(bar) then return "placed", idx end
    -- inside another bar: it opens from there, so it doesn't need its own action button
    if #self:BarParents(bar) > 0 then return "nested", idx end
    if not idx then return "missing" end
    return "unplaced", idx
end

function ns:DeleteBar(id)
    if not self:CheckCombat() then return end
    -- the bar above it in the editor's list gets selected next (the one below, for the first bar)
    local nextSelected
    if self.selectedBarId == id then
        local list = self:Bars()
        for i, bar in ipairs(list) do
            if bar.id == id then
                local other = list[i - 1] or list[i + 1]
                nextSelected = other and other.id
                break
            end
        end
    end
    for i, bar in ipairs(self.db.bars) do
        if bar.id == id then
            local idx = self:FindBarMacro(bar)
            if idx then DeleteMacro(idx) end
            tremove(self.db.bars, i)
            self:ReleaseBar(id)
            break
        end
    end
    -- take it out of the bars that held it
    for _, other in ipairs(self.db.bars) do
        local changed = false
        for j = #other.entries, 1, -1 do
            local e = other.entries[j]
            if e.type == "bar" and e.id == id then
                tremove(other.entries, j)
                changed = true
            end
        end
        if other.buttonEntry and other.buttonEntry.type == "bar" and other.buttonEntry.id == id then
            other.buttonEntry = nil
        end
        if changed then self:OnBarChanged(other) end
    end
    if self.selectedBarId == id then self.selectedBarId = nextSelected end
    self:RefreshConfig()
end

---------------------------------------------------------------------------
-- Macros
---------------------------------------------------------------------------

-- The macro clicks the bar's secure toggle. Without an icon of its own, it also shows the button
-- entry's icon and cooldown via #showtooltip. With one, there's no #showtooltip, so the macro's own
-- icon shows (#showtooltip would replace it).
function ns:MacroBody(bar)
    local e, tip = self:ButtonEntry(bar), nil
    -- (a spell whose name finds another spell gets its own icon instead, see AmbiguousSpellIcon)
    if e and not bar.icon and not self:AmbiguousSpellIcon(e) then
        if e.type == "spell" then
            tip = SpellCastName(e.id)
        elseif e.type == "item" or e.type == "toy" then
            tip = "item:" .. e.id
        end
    end
    local body = "/click " .. self.ToggleName(bar)
    if tip then body = "#showtooltip " .. tip .. "\n" .. body end
    return body
end

-- #showtooltip names the spell, and the game looks the name up. Some names belong to more than one spell
-- (there's more than one "Skinning"), and the lookup can find another one, with another icon and tooltip.
-- Returns the spell's own icon when its name finds a spell with a different icon, otherwise nil.
function ns:AmbiguousSpellIcon(e)
    if not e or e.type ~= "spell" then return end
    local own, name = GetSpellIcon(e.id), GetSpellName(e.id)
    if not own or not name then return end
    local found = GetSpellIcon(name)
    if found and found ~= own then return own end
end

-- The macro's icon: the bar's own icon, or that of a button entry that #showtooltip can't show
-- (a macro, equipment set, outfit or bar, or a spell whose name finds another spell). "?" lets
-- #showtooltip pick the icon, which also follows a spell whose icon changes.
function ns:MacroIcon(bar)
    if bar.icon then return bar.icon end
    local e = self:ButtonEntry(bar)
    if e and (e.type == "macro" or e.type == "equipset" or e.type == "outfit" or e.type == "bar" or e.type == "petcmd") then
        local _, icon = self:EntryInfo(e)
        if icon and icon ~= self.QUESTION_ICON then return icon end
    end
    local own = self:AmbiguousSpellIcon(e)
    if own then return own end
    return self.QUESTION_ICON
end

-- "?" is the game's "use the icon of whatever the macro casts" icon.
local function IsQuestionMark(icon)
    if icon == ns.QUESTION_ICON then return true end
    return type(icon) == "string" and icon:lower():find("inv_misc_questionmark", 1, true) ~= nil
end

local GetSelectedMacroIcon = C_Macro and C_Macro.GetSelectedMacroIcon

-- The bar id in a macro made by this addon ("/click FMDToggle<id>"), or nil.
local function MacroBarId(index)
    local _, _, body = GetMacroInfo(index)
    return body and tonumber(body:match("/click FMDToggle(%d+)"))
end

-- The index of this bar's macro on this character, or nil. Looks it up by name first, then by the
-- /click line, so a macro renamed outside the addon is still found.
function ns:FindBarMacro(bar)
    local idx = GetMacroIndexByName(bar.name)
    if idx and idx > 0 and MacroBarId(idx) == bar.id then return idx end
    local numAccount, numCharacter = GetNumMacros()
    local maxAccount = MAX_ACCOUNT_MACROS or 120
    for i = 1, numAccount do
        if MacroBarId(i) == bar.id then return i end
    end
    for i = maxAccount + 1, maxAccount + numCharacter do
        if MacroBarId(i) == bar.id then return i end
    end
end

-- EditMacro for the addon's own changes. The EditMacro hook below ignores these.
function ns:WriteMacro(idx, name, icon, body)
    self.writingMacro = true
    local ok, result = pcall(EditMacro, idx, name, icon, body)
    self.writingMacro = false
    if not ok then error(result, 0) end
    return result
end

-- Creates (if create is true) or updates the bar's macro: name, icon and text. Returns the macro index.
function ns:SyncMacro(bar, create, force)
    if InCombatLockdown() then self.pendingRefresh = true return end
    local body, icon = self:MacroBody(bar), self:MacroIcon(bar)
    local idx = self:FindBarMacro(bar)
    if idx then
        local name, _, current = GetMacroInfo(idx)
        local stored = GetSelectedMacroIcon and GetSelectedMacroIcon(idx)
        if force or name ~= bar.name or strtrim(current or "") ~= body
            or (type(icon) == "number" and stored and stored ~= icon) then
            idx = self:WriteMacro(idx, bar.name, icon, body) or idx
        end
        return idx
    end
    local other = GetMacroIndexByName(bar.name)
    if other and other > 0 then
        self:Notify("A macro named \"" .. bar.name .. "\" exists but wasn't made by this addon; leaving it alone.")
        return
    end
    if create then
        local newIdx, scope = CreateMacroChecked(bar.name, icon, body, bar.perCharacter)
        if not newIdx then
            self:Notify("Couldn't make the macro: your " .. scope .. " macro slots are full. Delete a macro and try again.")
        end
        return newIdx
    end
end

-- The bar's own icon for its action button, or nil (Reset) to use the first entry's icon and cooldown
-- again. Reset also drops an entry picked with ctrl-click.
function ns:SetBarIcon(bar, icon)
    if not self:CheckCombat() then return end
    if IsQuestionMark(icon) then icon = nil end
    if bar.icon == icon and (icon or not bar.buttonEntry) then return end
    bar.icon = icon
    if not icon then bar.buttonEntry = nil end
    self:SyncMacro(bar, false, true)
    self:RefreshConfig()
    self:Notify(icon and ("\"%s\" now has its own icon."):format(self:BarLabel(bar))
        or ("\"%s\" shows its first entry's icon and cooldown again."):format(self:BarLabel(bar)), "ok")
end

-- Text shown when hovering the bar's action button. Blank shows the first entry's tooltip.
function ns:SetBarTooltip(bar, text)
    text = strtrim(text or "")
    if text == "" then text = nil end
    if bar.tooltip == text then return end
    bar.tooltip = text
    self:RefreshConfig()
end

-- The keys for popup buttons (bars with Keys on), in button order. One list for all bars.
local DEFAULT_POPUP_KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0" }

-- A list of MAX_ENTRIES: the key of button n, or false for none. Set in the editor's key mode.
function ns:PopupKeys()
    local saved = self.db and self.db.popupKeys
    local keys = {}
    for i = 1, self.MAX_ENTRIES do
        local key
        if type(saved) == "table" then key = saved[i] else key = DEFAULT_POPUP_KEYS[i] end
        keys[i] = type(key) == "string" and key ~= "" and key or false
    end
    return keys
end

-- Give button n of every popup this key (nil: no key). If another button had it, that one loses it.
function ns:SetPopupKey(index, key)
    if not self:CheckCombat() then return end
    local keys = self:PopupKeys()
    if key then
        for i, k in ipairs(keys) do
            if k == key then keys[i] = false end
        end
    end
    keys[index] = key or false
    self.db.popupKeys = keys
    self:ApplyKeys() -- (also redraws the editor)
end

-- Back to 1-9 and 0.
function ns:ResetPopupKeys()
    if not self:CheckCombat() then return end
    self.db.popupKeys = nil
    self:ApplyKeys()
end

-- A key as action buttons show it (for example "s-Q" for SHIFT-Q).
function ns.KeyLabel(key)
    local ok, text = pcall(GetBindingText, key, true)
    return ok and type(text) == "string" and text ~= "" and text or key
end

function ns:SetNumberKeys(bar, on)
    if not self:CheckCombat() then return end
    bar.numberKeys = on and true or false
    self:OnBarChanged(bar)
end

---------------------------------------------------------------------------
-- Changes made to the addon's macros outside it, such as with Change Name/Icon in Blizzard's macro window
---------------------------------------------------------------------------

-- The bar whose macro was just changed by EditMacro(index, name, ...), and the macro's index and name.
local function EditedBar(index, name)
    local idx = index
    if type(idx) == "string" then idx = GetMacroIndexByName(idx) end
    if type(name) == "string" and name ~= "" and (type(idx) ~= "number" or GetMacroInfo(idx) ~= name) then
        idx = GetMacroIndexByName(name) -- a rename re-sorts the macros, so the old index may be another macro now
    end
    if type(idx) ~= "number" or idx <= 0 then return end
    local id = MacroBarId(idx)
    return id and ns:GetBar(id), idx, (GetMacroInfo(idx))
end

-- Blizzard's macro window (or another addon) changed one of our macros:
--  * a new icon becomes the bar's own icon; the "?" icon goes back to the button entry's icon
--  * a new name renames the bar, if it's a valid bar name
--  * changed text is put back, since the addon writes the macro's text
function ns:OnMacroEdited(index, name, icon, body)
    if self.writingMacro or not self.db or InCombatLockdown() then return end
    local bar, _, macroName = EditedBar(index, name)
    if not bar then return end

    local changed, msg, level = false, nil, "ok"
    if icon ~= nil then
        icon = tonumber(icon) or icon
        if IsQuestionMark(icon) then
            if bar.icon then
                bar.icon, changed = nil, true
                local e = self:ButtonEntry(bar)
                msg = ("\"%s\" shows the icon and cooldown of %s again."):format(self:BarLabel(bar),
                    e and (self:EntryInfo(e)) or "its first entry")
            end
        elseif icon ~= self:MacroIcon(bar) then
            bar.icon, changed = icon, true
            msg = ("\"%s\" now has its own icon."):format(self:BarLabel(bar))
        end
    end
    if macroName and macroName ~= bar.name then
        changed = true
        local valid, err = self:ValidateName(macroName, bar)
        if valid then
            bar.name = valid
            msg = ("Renamed the bar to \"%s\"."):format(valid)
        else
            msg, level = err .. " Kept the name \"" .. bar.name .. "\".", "error"
        end
    end
    if body ~= nil and strtrim(body) ~= self:MacroBody(bar) then
        changed = true
        msg, level = ("The addon writes the text of the macro \"%s\" and has put it back. Set its icon and "
            .. "tooltip under Action button in the bar editor (/fbar)."):format(self:BarLabel(bar)), "info"
    end
    if not changed then return end

    -- Rewrite the macro on the next frame, after Blizzard's macro window has finished its own update
    -- (and the icon picker has closed, so the bar editor is back to show the message).
    C_Timer.After(0, function()
        if InCombatLockdown() then
            ns.pendingRefresh = true
        else
            ns:OnBarChanged(bar)
            ns:RequestScan()
        end
        if msg then ns:Notify(msg, level) end
    end)
end

hooksecurefunc("EditMacro", function(...) ns:OnMacroEdited(...) end)

---------------------------------------------------------------------------
-- Action button tooltip
---------------------------------------------------------------------------

-- A bar with its own tooltip text shows only that text.
-- A bar with its own icon but no tooltip text shows the bar's name (a bar without a name: an empty tooltip).
-- Otherwise the button entry's tooltip (also for a spell whose name finds another spell, see MacroIcon).
function ns:FillBarTooltip(tt, bar)
    if bar.tooltip then
        tt:SetText(bar.tooltip, 1, 1, 1, 1, true)
        tt:Show()
    elseif bar.icon then
        tt:SetText(IsBlankName(bar.name) and " " or bar.name, 1, 1, 1)
        tt:Show()
    elseif self:ButtonEntry(bar) then
        self:SetEntryTooltip(tt, (self:ButtonEntry(bar)))
    end
end

-- Blizzard's action buttons, and LibActionButton ones (Bartender4, ElvUI), show their tooltip with
-- GameTooltip:SetAction(slot). Replace it when the slot holds one of our macros.
local function OnSetActionTooltip(tt, slot)
    if not ns.db or type(slot) ~= "number" or GetActionInfo(slot) ~= "macro" then return end
    local bar = ns:GetBarByName(GetActionText(slot))
    -- also when #showtooltip's spell name finds another spell: show the right spell's tooltip
    if bar and (bar.tooltip or bar.icon or ns:AmbiguousSpellIcon(ns:ButtonEntry(bar))) then
        ns:FillBarTooltip(tt, bar)
    end
end

if GameTooltip and GameTooltip.SetAction then
    hooksecurefunc(GameTooltip, "SetAction", function(tt, slot) pcall(OnSetActionTooltip, tt, slot) end)
end

-- Switch a bar's macro between account-wide and character-specific.
-- An existing macro is recreated in the other list and put back on the same action bar slots.
function ns:SetBarScope(bar, perCharacter)
    if not self:CheckCombat() then return end
    perCharacter = perCharacter and true or false
    if bar.perCharacter == perCharacter then return end

    local idx = self:FindBarMacro(bar)
    if idx and IsCharacterMacro(idx) ~= perCharacter then
        local slots = {}
        for slot = 1, MAX_ACTION_SLOTS do
            if GetActionInfo(slot) == "macro" and GetActionText(slot) == bar.name then
                slots[#slots + 1] = slot
            end
        end

        -- make the new macro first: if that fails, the old one is still there
        local newIdx, scope = CreateMacroChecked(bar.name, self:MacroIcon(bar), self:MacroBody(bar), perCharacter)
        if not newIdx then
            self:Notify("Your " .. scope .. " macro slots are full; can't move the macro.")
            self:RefreshConfig()
            return
        end
        bar.perCharacter = perCharacter
        bar.owner = perCharacter and CharKey() or nil
        -- the old macro is in the other list, so deleting it doesn't move the new one
        DeleteMacro(idx)
        ClearCursor()
        for _, slot in ipairs(slots) do
            PickupMacro(newIdx)
            PlaceAction(slot)
            ClearCursor()
        end
    else
        local was, wasOwner = bar.perCharacter, bar.owner
        bar.perCharacter = perCharacter
        bar.owner = perCharacter and CharKey() or nil
        -- no macro on this character yet (its slots were full when the bar was made): make it now
        if not idx and not self:SyncMacro(bar, true) then
            bar.perCharacter, bar.owner = was, wasOwner
            self:RefreshConfig()
            return
        end
    end

    self:Notify(("\"%s\" is now %s."):format(self:BarLabel(bar), perCharacter
        and "only on this character" or "on all your characters"), "ok")
    self:RequestScan()
    self:RefreshConfig()
end

function ns:SyncAllMacros()
    if InCombatLockdown() then self.pendingRefresh = true return end
    for _, bar in ipairs(self:Bars()) do self:SyncMacro(bar, false) end
end

function ns:PickupBarMacro(bar)
    if not self:CheckCombat() then return end
    local idx = self:SyncMacro(bar, true)
    if idx and idx > 0 then
        PickupMacro(idx)
    end
end

---------------------------------------------------------------------------
-- First run
---------------------------------------------------------------------------

local EXAMPLE_BAR_NAME = "Flyout Example"
local EXAMPLE_ENTRIES = {
    { type = "item", id = 6948 }, -- Hearthstone: every character has one
}

-- First login after installing: add an example bar and open the editor with the macro window.
-- Waits until combat ends if needed. Existing users (who already have saved data) never see this.
function ns:RunFirstTimeSetup()
    if not self.firstRun or InCombatLockdown() then return end
    self.firstRun = false

    if #self.db.bars == 0 and self:ValidateName(EXAMPLE_BAR_NAME) then
        local bar = self:CreateBar(EXAMPLE_BAR_NAME)
        if bar then
            for i, e in ipairs(EXAMPLE_ENTRIES) do bar.entries[i] = { type = e.type, id = e.id } end
            self:BuildBar(bar)
            self:SyncMacro(bar, false)
            self.selectedBarId = bar.id
        end
    end

    self:OpenConfig()
    if self:GetBar(self.selectedBarId or 0) then
        self:Notify("Here's an example bar. Drag spells, items, toys, mounts, macros, equipment sets or outfits into it, "
            .. "then drag its icon onto an action bar. Delete it any time.", "info")
    end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:RegisterEvent("PLAYER_REGEN_DISABLED")
for _, e in ipairs({
    "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_MACROS", "EDIT_MODE_LAYOUTS_UPDATED", "EQUIPMENT_SETS_CHANGED", "TRANSMOG_OUTFITS_CHANGED",
    "UPDATE_BINDINGS", "SPELLS_CHANGED",
}) do
    pcall(events.RegisterEvent, events, e) -- tolerate events that don't exist on this client
end

-- SPELLS_CHANGED comes in bursts: refresh the spell names once, a moment later (see RefreshSpellNames)
local spellRefreshQueued = false
local function QueueSpellRefresh(delay)
    if spellRefreshQueued then return end
    spellRefreshQueued = true
    C_Timer.After(delay, function()
        spellRefreshQueued = false
        ns:RefreshSpellNames()
    end)
end

events:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == ADDON then
            ns:InitDB()
            if ns.InitWhatsNew then ns:InitWhatsNew() end
            self:UnregisterEvent("ADDON_LOADED")
        end
    elseif not ns.db then
        return
    elseif event == "PLAYER_LOGIN" then
        ns:BuildAll()
        if ns.InitLauncher then ns:InitLauncher() end
        if ns.migrated then
            ns:Print(("Brought over %d bar(s) from the old ForeverMacroDropdown folder."):format(#ns.db.bars))
        end
        if ns.db.loginMessage ~= false then
            print(("|cff33ccff%s|r%s - |cffffd100/fbar|r to edit bars, |cffffd100/fbar settings|r for settings."):format(
                ns.TITLE, ns.VERSION ~= "" and (" v" .. ns.VERSION) or ""))
        end
    elseif event == "PLAYER_REGEN_DISABLED" then
        ns:RefreshConfig()
    elseif event == "PLAYER_ENTERING_WORLD" then
        -- (not on UPDATE_MACROS: our own EditMacro calls fire that event)
        ns:ClaimCharacterBars()
        ns:SyncAllMacros()
        ns:RebuildOutfitBars() -- outfit data may not have been loaded yet when the bars were built at login
        QueueSpellRefresh(3) -- the same for spell ranks, in case SPELLS_CHANGED came before this
        ns:RequestScan()
        if ns.firstRun then
            -- a moment after the loading screen, once macros and the UI are ready
            C_Timer.After(2, function() ns:RunFirstTimeSetup() end)
        end
    elseif event == "EQUIPMENT_SETS_CHANGED" then
        -- a set was made, changed or deleted: a button entry's set icon (the macro's icon) may have changed
        ns:SyncAllMacros()
        ns:RefreshConfig()
    elseif event == "TRANSMOG_OUTFITS_CHANGED" then
        -- an outfit was made, changed, moved or deleted: its number in the outfit list may have changed
        ns:RebuildOutfitBars()
        ns:SyncAllMacros()
        ns:RefreshConfig()
    elseif event == "UPDATE_BINDINGS" then
        -- key bindings changed: the action buttons' keys that use a popup's gold-framed entry while it's open
        -- (no rescan: our own bindings fire this event too)
        ns:ApplyKeys()
    elseif event == "SPELLS_CHANGED" then
        QueueSpellRefresh(0.5)
    elseif event == "PLAYER_REGEN_ENABLED" then
        if ns.firstRun then ns:RunFirstTimeSetup() end
        if ns.pendingRefresh then
            ns.pendingRefresh = false
            ns:BuildAll()
            ns:SyncAllMacros()
            ns:ApplyEditMode()
        end
        ns:RefreshConfig()
        ns:RequestScan()
    else
        ns:RequestScan()
    end
end)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------

SLASH_FOREVERMACRODROPDOWN1 = "/fbar"
SLASH_FOREVERMACRODROPDOWN2 = "/flyoutbars"
SlashCmdList.FOREVERMACRODROPDOWN = function(msg)
    local cmd, rest = (msg or ""):match("^(%S*)%s*(.-)%s*$")
    cmd = cmd:lower()
    if cmd == "" then
        ns:ToggleConfig() -- bar editor, opened together with the macro window
    elseif cmd == "config" or cmd == "option" or cmd == "options" then
        ns:OpenConfig()
    elseif cmd == "settings" then
        ns:OpenOptions() -- the page under Options > AddOns
    elseif cmd == "new" then
        local bar = ns:CreateBar(rest)
        if bar then
            ns.selectedBarId = bar.id
            ns:Print("Created bar \"" .. ns:BarLabel(bar) .. "\". Open /fbar to add spells and items.")
        end
    elseif cmd == "list" then
        if #ns:Bars() == 0 then ns:Print("No bars yet.") end
        local statusText = { placed = "on action bar", unplaced = "not on a visible bar", missing = "macro missing" }
        for _, bar in ipairs(ns:Bars()) do
            local horizontal = bar.direction == "LEFT" or bar.direction == "RIGHT"
            ns:Print(("%s - %d entries, opens %s in %d %s, %s"):format(ns:BarLabel(bar), #bar.entries, bar.direction:lower(),
                bar.lines, horizontal and (bar.lines == 1 and "row" or "rows") or (bar.lines == 1 and "column" or "columns"),
                statusText[ns:BarStatus(bar)]))
        end
    elseif cmd == "scan" then
        ns:ScanAnchors()
        ns:Print("Rescanned action bars.")
    elseif cmd == "minimap" then
        ns:SetMinimapShown(ns.db.minimap.hide)
        ns:Print("Minimap button " .. (ns.db.minimap.hide and "hidden" or "shown") .. ".")
    elseif cmd == "news" then
        ns:ShowWhatsNew()
    else
        ns:Print("Commands:")
        print("  /fbar - open or close the bar editor (opens with the macro window)")
        print("  /fbar options - open the bar editor (same as /fbar, but only opens)")
        print("  /fbar new <name> - create a new popup bar")
        print("  /fbar list - list your bars")
        print("  /fbar scan - re-find which action buttons hold your macros")
        print("  /fbar minimap - show or hide the minimap button")
        print("  /fbar news - show what's new in this version")
        print("  /fbar settings - open this addon's page in Options > AddOns")
    end
end
