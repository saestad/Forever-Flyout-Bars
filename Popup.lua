-- ForeverMacroDropdown - Popup
-- Secure frames: a hidden toggle button the macro /clicks, and the popup bar of secure action buttons.
-- Everything shown/hidden here goes through the restricted (secure) environment, so it also works in combat.

local ADDON, ns = ...

ns.frames = {} -- [bar.id] = { toggle, popup, buttons, anchor }

local GAP = 2 -- space between the action button and the popup
local PAD = 3 -- padding inside the popup
local DEFAULT_SIZE = 40 -- button size when the macro isn't on an action bar
-- Frame level of a popup, raised per level of bars in bars so an inner bar draws over the bar it opens from
-- (a popup's buttons, cooldowns and glows sit a few levels above the popup itself)
local LEVEL_BASE, LEVEL_STEP = 10, 20

-- popup point, anchor point, x, y
local ANCHORS = {
    UP    = { "BOTTOM", "TOP",    0,    GAP },
    DOWN  = { "TOP",    "BOTTOM", 0,   -GAP },
    RIGHT = { "LEFT",   "RIGHT",  GAP,  0   },
    LEFT  = { "RIGHT",  "LEFT",  -GAP,  0   },
}

-- Grid layout per direction: the popup corner the first button sits in, the x/y step "outward"
-- (away from the action button) and the x/y step "across" (to the next column/row of the same line).
local GRID = {
    UP    = { point = "BOTTOMLEFT", out = { 0,  1 }, across = { 1,  0 } },
    DOWN  = { point = "TOPLEFT",    out = { 0, -1 }, across = { 1,  0 } },
    RIGHT = { point = "TOPLEFT",    out = { 1,  0 }, across = { 0, -1 } },
    LEFT  = { point = "TOPRIGHT",   out = { -1, 0 }, across = { 0, -1 } },
}

local ACTION_ATTRIBUTES = { "type", "spell", "item", "toy", "macro", "macrotext", "equipmentset", "outfit-index", "action" }


-- Runs in the restricted environment when the macro does /click FMDToggleN.
local TOGGLE_SNIPPET = [[
    local popup = self:GetFrameRef("popup")
    if not popup then return end
    if popup:IsShown() then
        popup:Hide()
    else
        -- back next to the action button: after opening inside another bar, the popup may sit there
        if self:GetAttribute("fmd-anchored") then
            local anchor = self:GetFrameRef("anchor")
            if anchor then
                popup:ClearAllPoints()
                popup:SetPoint(self:GetAttribute("fmd-p1"), anchor, self:GetAttribute("fmd-p2"),
                    self:GetAttribute("fmd-x"), self:GetAttribute("fmd-y"))
            end
        end
        popup:Show()
        local delay = popup:GetAttribute("fmd-autohide")
        -- no auto-hide while the config window is open, so the popup can be adjusted in place
        if delay and delay > 0 and not popup:GetAttribute("fmd-editing") then
            popup:RegisterAutoHide(delay)
            local anchor = self:GetFrameRef("anchor")
            if anchor then popup:AddToAutoHide(anchor) end
        end
    end
]]

-- Run on an open popup when the config window opens / closes.
local PAUSE_AUTOHIDE = [[ self:UnregisterAutoHide() ]]
local REARM_AUTOHIDE = [[
    local delay = self:GetAttribute("fmd-autohide")
    if delay and delay > 0 then
        self:RegisterAutoHide(delay)
        local anchor = self:GetFrameRef("anchor")
        if anchor then self:AddToAutoHide(anchor) end
    end
]]

-- Runs in the restricted environment after a popup button is clicked.
-- The action itself fires on key-down or key-up depending on the ActionButtonUseKeyDown CVar;
-- the release always comes last, so we close on release. A bar opened inside other bars closes
-- those too.
local CLOSE_AFTER_CLICK = [[
    if not down and self:GetAttribute("fmd-close") then
        owner:Hide()
        local n = owner:GetAttribute("fmd-nparents") or 0
        for i = 1, n do
            local parent = owner:GetFrameRef("fmd-parent" .. i)
            if parent then parent:Hide() end
        end
    end
]]

-- Bars in bars: runs in the restricted environment when a popup button holding another bar is clicked
-- (so also in combat). Opens that bar next to the button, in its own direction, and keeps this one open.
-- Only one inner bar is open at a time. With auto-hide, the two bars count as one area.
local OPEN_NESTED = [[
    if down or not self:GetAttribute("fmd-nested") then return end
    local child = self:GetFrameRef("fmd-child")
    if not child then return end
    if child:IsShown() then
        child:Hide()
        return
    end
    local n = owner:GetAttribute("fmd-nchildren") or 0
    for i = 1, n do
        local other = owner:GetFrameRef("fmd-child" .. i)
        if other and other ~= child then other:Hide() end
    end
    child:ClearAllPoints()
    child:SetPoint(self:GetAttribute("fmd-p1"), self, self:GetAttribute("fmd-p2"),
        self:GetAttribute("fmd-x"), self:GetAttribute("fmd-y"))
    child:Show()
    if not owner:GetAttribute("fmd-editing") then
        local delay = owner:GetAttribute("fmd-autohide")
        if delay and delay > 0 then
            owner:RegisterAutoHide(delay)
            owner:AddToAutoHide(child)
            local anchor = owner:GetFrameRef("anchor")
            if anchor then owner:AddToAutoHide(anchor) end
        end
        local childDelay = child:GetAttribute("fmd-autohide")
        if childDelay and childDelay > 0 then
            child:RegisterAutoHide(childDelay)
            child:AddToAutoHide(owner)
        end
    end
]]

-- Opening a popup binds Escape to close it, and with number keys turned on, 1-9 and 0 to its first ten
-- buttons. ON_HIDE takes the bindings away again. An inner bar's keys win over its outer bar's while open.
local ON_SHOW = [[
    self:SetBindingClick(true, "ESCAPE", self:GetAttribute("fmd-closer"))
    local n = self:GetAttribute("fmd-numkeys") or 0
    for i = 1, n do
        local key, button = self:GetAttribute("fmd-numkey" .. i), self:GetAttribute("fmd-numbtn" .. i)
        if key and button then self:SetBindingClick(true, key, button) end
    end
    -- the keys of the action button(s) holding the bar: pressing the key that opened the popup again
    -- uses the gold-framed entry (ApplyKeys leaves out a key that's another button's popup key)
    local first = self:GetAttribute("fmd-firstbtn")
    if first then
        n = self:GetAttribute("fmd-nopenkeys") or 0
        for i = 1, n do
            local key = self:GetAttribute("fmd-openkey" .. i)
            if key then self:SetBindingClick(true, key, first) end
        end
    end
]]

-- Closing a popup closes the bars opened inside it.
local ON_HIDE = [[
    self:ClearBindings()
    local n = self:GetAttribute("fmd-nchildren") or 0
    for i = 1, n do
        local child = self:GetFrameRef("fmd-child" .. i)
        if child then child:Hide() end
    end
]]

-- Clicking the game world or pressing Escape closes the popup, and the bars it was opened inside.
local CLOSER_CLICK = [[
    local popup = self:GetFrameRef("popup")
    popup:Hide()
    local n = popup:GetAttribute("fmd-nparents") or 0
    for i = 1, n do
        local parent = popup:GetFrameRef("fmd-parent" .. i)
        if parent then parent:Hide() end
    end
]]

local GetActionInfo = GetActionInfo or (C_ActionBar and C_ActionBar.GetActionInfo)
local GetActionText = GetActionText or (C_ActionBar and C_ActionBar.GetActionText)

---------------------------------------------------------------------------
-- Button visuals
---------------------------------------------------------------------------

local function UpdateCooldown(b, e)
    local start, duration
    if e.type == "spell" then
        if C_Spell and C_Spell.GetSpellCooldown then
            local info = C_Spell.GetSpellCooldown(e.id)
            if info then start, duration = info.startTime, info.duration end
        elseif GetSpellCooldown then
            start, duration = GetSpellCooldown(e.id)
        end
    elseif e.type == "item" or e.type == "toy" then
        local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
        if f then start, duration = f(e.id) end
    elseif e.type == "outfit" and C_Spell and C_Spell.GetSpellCooldown then
        -- switching outfits has one shared cooldown, kept on Blizzard's outfit-swap spell
        local info = C_Spell.GetSpellCooldown(e.id == 0 and ns.OUTFIT_CLEAR_SPELL or ns.OUTFIT_EQUIP_SPELL)
        if info then start, duration = info.startTime, info.duration end
    end
    if start and duration then
        b.cooldown:SetCooldown(start, duration)
    else
        b.cooldown:Clear()
    end
end

-- How many times a spell with a reagent (a portal and its runes, say) can be cast, as action buttons show it.
-- Spells Blizzard flags as consumable show 0 too; for the others a count of 0 can't be told apart from
-- "needs no reagent", so it shows only above 0, as on Blizzard's action buttons.
local function SpellReagentCount(id)
    local getCount = (C_Spell and C_Spell.GetSpellCastCount) or GetSpellCount
    if not getCount then return end
    local ok, n = pcall(getCount, id)
    if not ok or type(n) ~= "number" then
        local name = ns.SpellCastName(id)
        if not name then return end
        ok, n = pcall(getCount, name)
        if not ok or type(n) ~= "number" then return end
    end
    local isConsumable = (C_Spell and C_Spell.IsConsumableSpell) or IsConsumableSpell
    local consumable = isConsumable and select(2, pcall(isConsumable, id)) == true
    if n > 0 or consumable then return n > 9999 and "*" or n end
end

local function UpdateCount(b, e)
    if e.type == "spell" then
        b.count:SetText(SpellReagentCount(e.id) or "")
        b.icon:SetDesaturated(false)
    elseif e.type == "item" then
        local f = (C_Item and C_Item.GetItemCount) or GetItemCount
        local count = f(e.id, false, true) or 0
        b.count:SetText(count ~= 1 and count or "")
        b.icon:SetDesaturated(count == 0)
    elseif e.type == "equipset" then
        b.count:SetText("")
        b.icon:SetDesaturated(ns.EquipmentSetInfo(e.name) == nil) -- not a set this character has
    elseif e.type == "outfit" then
        b.count:SetText("")
        local unavailable = false
        if e.id ~= 0 then
            local info = ns.OutfitInfo(e)
            unavailable = info == nil or info.isDisabled == true
        end
        b.icon:SetDesaturated(unavailable)
    else
        b.count:SetText("")
        b.icon:SetDesaturated(false)
    end
end

-- Highlight the equipment set or transmog outfit you're wearing, like action buttons do.
local function UpdateChecked(b, e)
    local active = false
    if e.type == "equipset" then
        local _, _, isEquipped = ns.EquipmentSetInfo(e.name)
        active = isEquipped and true or false
    elseif e.type == "outfit" and C_TransmogOutfitInfo then
        if e.id == 0 then
            local f = C_TransmogOutfitInfo.IsEquippedGearOutfitDisplayed
            active = f and f() and true or false
        else
            local info = ns.OutfitInfo(e)
            active = info ~= nil and C_TransmogOutfitInfo.GetActiveOutfitID() == info.outfitID
        end
    elseif e.type == "petcmd" then
        active = ns:PetCommandActive(e) -- the pet's current command and mode, as on the pet bar
    end
    b.checked:SetShown(active)
end

-- Tint like the default action bars: blue when out of power, grey when unusable.
local function UpdateUsable(b, e)
    local usable, noPower = true, false
    if e.type == "spell" then
        local f = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
        if f then usable, noPower = f(e.id) end
    elseif e.type == "item" then
        local f = (C_Item and C_Item.IsUsableItem) or IsUsableItem
        if f then usable, noPower = f(e.id) end
    elseif e.type == "petcmd" then
        usable = UnitExists("pet") and not UnitIsDead("pet")
    end
    if usable then
        b.icon:SetVertexColor(1, 1, 1)
    elseif noPower then
        b.icon:SetVertexColor(0.5, 0.5, 1)
    else
        b.icon:SetVertexColor(0.4, 0.4, 0.4)
    end
end

function ns:UpdatePopupButtons(fr)
    for _, b in ipairs(fr.buttons) do
        local e = b.entry
        if e then
            local _, icon = self:EntryInfo(e)
            b.icon:SetTexture(icon or self.QUESTION_ICON)
            -- pcall: some combat values may be "secret" on Midnight-era clients
            pcall(UpdateCooldown, b, e)
            pcall(UpdateCount, b, e)
            pcall(UpdateUsable, b, e)
            pcall(UpdateChecked, b, e)
        end
    end
end

local updater = CreateFrame("Frame")
for _, e in ipairs({
    "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE", "BAG_UPDATE_COOLDOWN", "BAG_UPDATE_DELAYED", "UNIT_POWER_FREQUENT",
    "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "PLAYER_EQUIPMENT_CHANGED",
    "TRANSMOG_DISPLAYED_OUTFIT_CHANGED", "TRANSMOG_OUTFITS_CHANGED",
    "PET_BAR_UPDATE", "PET_BAR_UPDATE_COOLDOWN", "UNIT_PET", "PLAYER_REGEN_ENABLED",
}) do
    pcall(updater.RegisterEvent, updater, e)
end
updater:SetScript("OnEvent", function(_, event, unit)
    if event == "UNIT_POWER_FREQUENT" and unit ~= "player" then return end
    if event == "PET_BAR_UPDATE" or event == "UNIT_PET" or event == "PLAYER_REGEN_ENABLED" then
        ns:RefreshPetButtons()
    end
    for _, fr in pairs(ns.frames) do
        if fr.popup:IsVisible() then ns:UpdatePopupButtons(fr) end
    end
end)

---------------------------------------------------------------------------
-- Frame creation
---------------------------------------------------------------------------

local function PopupButton_OnEnter(self)
    if not self.entry then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    ns:SetEntryTooltip(GameTooltip, self.entry)
end

local function PopupButton_OnLeave()
    GameTooltip:Hide()
end

local HIGHLIGHT_TEXTURE = "Interface\\Buttons\\ButtonHilight-Square"
local PUSHED_TEXTURE = "Interface\\Buttons\\UI-Quickslot-Depress"
local CHECKED_TEXTURE = "Interface\\Buttons\\CheckButtonHilight"

-- The addon's own look for a popup button. Also puts it back after Masque skinning is turned off
-- (a Masque skin moves, resizes and re-crops these regions).
function ns:ApplyDefaultLook(b)
    b.icon:ClearAllPoints()
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.icon:SetDrawLayer("ARTWORK")

    for _, region in ipairs({ b:GetHighlightTexture(), b:GetPushedTexture(), b.checked }) do
        region:ClearAllPoints()
        region:SetAllPoints()
        region:SetTexCoord(0, 1, 0, 1)
        region:SetVertexColor(1, 1, 1, 1)
    end
    b:GetHighlightTexture():SetTexture(HIGHLIGHT_TEXTURE)
    b:GetHighlightTexture():SetBlendMode("ADD")
    b:GetPushedTexture():SetTexture(PUSHED_TEXTURE)
    b:GetPushedTexture():SetBlendMode("BLEND")
    b.checked:SetTexture(CHECKED_TEXTURE)
    b.checked:SetBlendMode("ADD")

    b.cooldown:ClearAllPoints()
    b.cooldown:SetAllPoints()
    b.count:ClearAllPoints()
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b.hotkey:ClearAllPoints()
    b.hotkey:SetPoint("TOPRIGHT", -2, -3)

    -- the border a Masque skin draws (its "Normal" region); the addon's own look has none
    b.normal:SetTexture(nil)
    b.normal:Hide()
end

function ns:CreatePopupButton(fr, i)
    local popup = fr.popup
    local b = CreateFrame("Button", popup:GetName() .. "Button" .. i, popup, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyUp", "AnyDown")

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.normal = b:CreateTexture(nil, "BORDER")
    b:SetHighlightTexture(HIGHLIGHT_TEXTURE, "ADD")
    b:SetPushedTexture(PUSHED_TEXTURE)
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    -- its number key (1-9, 0), when the bar has number keys turned on
    b.hotkey = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    -- shown on the equipment set you're wearing, like the "checked" state of action buttons
    b.checked = b:CreateTexture(nil, "OVERLAY")
    b.checked:Hide()
    self:ApplyDefaultLook(b)

    b:SetScript("OnEnter", PopupButton_OnEnter)
    b:SetScript("OnLeave", PopupButton_OnLeave)

    b:SetScript("PostClick", function() end) -- give the wrapper a script to wrap
    SecureHandlerWrapScript(b, "PostClick", popup, CLOSE_AFTER_CLICK)
    SecureHandlerWrapScript(b, "OnClick", popup, OPEN_NESTED)
    -- out of combat, size an inner bar like this button before it opens (in combat it keeps its last size)
    b:SetScript("PreClick", function(self) ns:SizeNestedTo(self) end)

    fr.buttons[i] = b
    return b
end

function ns:GetFrames(bar)
    local fr = self.frames[bar.id]
    if fr then return fr end

    local id = bar.id
    local popup = CreateFrame("Frame", "FMDPopup" .. id, UIParent, "SecureHandlerShowHideTemplate")
    popup:SetFrameStrata("DIALOG")
    popup:SetClampedToScreen(true)
    popup:Hide()
    popup.bg = popup:CreateTexture(nil, "BACKGROUND")
    popup.bg:SetAllPoints()
    popup.bg:SetColorTexture(0, 0, 0, 0.55)
    -- 1px border, drawn as four edge textures
    popup.edges = {}
    for i, pts in ipairs({
        { "TOPLEFT", "TOPRIGHT", 0, 1 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 0, -1 },
        { "TOPLEFT", "BOTTOMLEFT", -1, 0 }, { "TOPRIGHT", "BOTTOMRIGHT", 1, 0 },
    }) do
        local t = popup:CreateTexture(nil, "BORDER")
        t:SetColorTexture(0.45, 0.55, 0.65, 0.8)
        t:SetPoint(pts[1], popup, pts[1], pts[3], pts[4])
        t:SetPoint(pts[2], popup, pts[2], pts[3], pts[4])
        if pts[3] == 0 then t:SetHeight(1) else t:SetWidth(1) end
        popup.edges[i] = t
    end

    -- Secure "close" button. It is shown only while the popup is open and serves two purposes:
    --  * it covers the screen at BACKGROUND strata (below all other UI), so clicking the game world closes the popup
    --  * Escape is bound to it while the popup is open
    -- Both work in combat.
    local closer = CreateFrame("Button", "FMDPopup" .. id .. "Close", popup, "SecureHandlerClickTemplate")
    closer:SetFrameStrata("BACKGROUND")
    closer:SetPoint("TOPLEFT", UIParent, "TOPLEFT")
    closer:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT")
    closer:EnableMouse(true)
    closer:RegisterForClicks("AnyDown")
    SecureHandlerSetFrameRef(closer, "popup", popup)
    closer:SetAttribute("_onclick", CLOSER_CLICK)

    popup:SetAttribute("fmd-closer", closer:GetName())
    popup:SetAttribute("_onshow", ON_SHOW)
    popup:SetAttribute("_onhide", ON_HIDE)

    -- No size, so it's invisible; it exists only to be /clicked by the macro.
    local toggle = CreateFrame("Button", self.ToggleName(bar), UIParent, "SecureHandlerClickTemplate")
    toggle:RegisterForClicks("AnyUp", "AnyDown")
    toggle:SetAttribute("_onclick", TOGGLE_SNIPPET)
    SecureHandlerSetFrameRef(toggle, "popup", popup)
    SecureHandlerSetFrameRef(toggle, "anchor", popup)
    -- Out of combat, anchor the popup to whichever action button was actually clicked.
    toggle:SetScript("PreClick", function() ns:AnchorFromMouse(id) end)

    fr = { id = id, popup = popup, toggle = toggle, buttons = {} }
    popup:HookScript("OnShow", function()
        ns:RefreshOutfitButtons(fr)
        ns:UpdatePopupButtons(fr)
        ns:RefreshConfig()
    end)
    popup:HookScript("OnHide", function() ns:RefreshConfig() end)

    self.frames[id] = fr
    return fr
end

local function ConfigureButton(b, e, bar)
    for _, attr in ipairs(ACTION_ATTRIBUTES) do b:SetAttribute(attr, nil) end
    b:SetAttribute("fmd-nested", nil) -- set again by LinkNested for bar entries
    if e.type == "bar" then
        -- no secure action: OPEN_NESTED opens the other bar, and the popup stays open
        b:SetAttribute("fmd-close", nil)
        b.entry = e
        return
    elseif e.type == "spell" then
        b:SetAttribute("type", "spell")
        -- by name, with its rank if it has one (see SpellCastName); fall back to the ID
        b:SetAttribute("spell", ns.SpellCastName(e.id) or e.id)
    elseif e.type == "item" then
        b:SetAttribute("type", "item")
        b:SetAttribute("item", "item:" .. e.id)
    elseif e.type == "toy" then
        b:SetAttribute("type", "toy")
        b:SetAttribute("toy", e.id)
    elseif e.type == "macro" then
        b:SetAttribute("type", "macro")
        b:SetAttribute("macro", e.name)
    elseif e.type == "equipset" then
        -- Blizzard's secure "equipmentset" action looks the set up by name and equips it
        b:SetAttribute("type", "equipmentset")
        b:SetAttribute("equipmentset", e.name)
    elseif e.type == "outfit" then
        -- Blizzard's secure "outfit" action switches to the outfit with this number in your outfit list.
        -- Its default action, "toggle", takes the outfit off if you're already wearing it, as clicking it
        -- in Blizzard's outfit list does. "clear" shows your equipped gear.
        b:SetAttribute("type", "outfit")
        if e.id == 0 then
            b:SetAttribute("action", "clear")
        else
            local info = ns.OutfitInfo(e)
            b:SetAttribute("outfit-index", info and info.playerFacingOutfitIndex or nil)
        end
    elseif e.type == "petcmd" then
        -- the pet command's slash command (/petattack, ...): works in combat, for whichever pet is out
        local text = ns:PetCommandMacro(e)
        if text then
            b:SetAttribute("type", "macro")
            b:SetAttribute("macrotext", text)
        else
            -- no slash command for it on this client: press its slot on the pet bar (RefreshPetButtons)
            b:SetAttribute("type", "pet")
            b:SetAttribute("action", ns:PetCommandSlot(e))
        end
    end
    b:SetAttribute("fmd-close", bar.closeOnUse and true or nil)
    b.entry = e
end

-- Out of combat, point outfit buttons at the outfit's current number in the outfit list.
-- The number changes when outfits are added, moved or deleted.
function ns:RefreshOutfitButtons(fr)
    if InCombatLockdown() then return end
    for _, b in ipairs(fr.buttons) do
        local e = b.entry
        if e and e.type == "outfit" and e.id ~= 0 then
            local info = self.OutfitInfo(e)
            local index = info and info.playerFacingOutfitIndex or nil
            if b:GetAttribute("outfit-index") ~= index then b:SetAttribute("outfit-index", index) end
        end
    end
end

-- Out of combat, point pet command buttons that press a pet bar slot at the command's current slot
-- (there's none while no pet is out).
function ns:RefreshPetButtons()
    if InCombatLockdown() then return end
    for _, fr in pairs(self.frames) do
        for _, b in ipairs(fr.buttons) do
            local e = b.entry
            if e and e.type == "petcmd" and b:GetAttribute("type") == "pet" then
                local slot = self:PetCommandSlot(e)
                if slot and b:GetAttribute("action") ~= slot then b:SetAttribute("action", slot) end
            end
        end
    end
end

-- Spells cast by name with their rank (SpellCastName). When the bars are built at login, the spellbook may not
-- be loaded yet, so the bare name (the highest rank) was used: once it is, point the popup buttons and the
-- macros at the rank that was added. Also after learning a spell. Waits for the end of combat if needed.
function ns:RefreshSpellNames()
    if InCombatLockdown() then self.pendingRefresh = true return end
    for _, bar in ipairs(self:Bars()) do
        local fr = self.frames[bar.id]
        if fr then
            for i, e in ipairs(bar.entries) do
                local b = fr.buttons[i]
                if b and e.type == "spell" and b.entry == e then
                    local name = self.SpellCastName(e.id) or e.id
                    if b:GetAttribute("spell") ~= name then b:SetAttribute("spell", name) end
                end
            end
        end
    end
    self:SyncAllMacros()
end

-- Rebuild the bars that hold outfits (see RefreshOutfitButtons). Waits for the end of combat if needed.
function ns:RebuildOutfitBars()
    for _, bar in ipairs(self:Bars()) do
        for _, e in ipairs(bar.entries) do
            if e.type == "outfit" then
                self:BuildBar(bar)
                break
            end
        end
    end
end

-- Position the popup's buttons for a given button size (in the popup's own scale).
-- bar.lines is the number of columns (vertical popups) or rows (horizontal popups).
-- The line nearest the action button fills first, then the popup grows outward.
local function LayoutBar(bar, fr, size)
    local popup = fr.popup
    local n, spacing = #bar.entries, bar.spacing
    local g = GRID[bar.direction] or GRID.UP
    local across = math.max(1, math.min(bar.lines or 1, math.max(n, 1)))
    local outward = math.max(1, math.ceil(n / across))
    local stride = size + spacing

    for i = 1, n do
        local b = fr.buttons[i]
        if b then -- (a bar not built yet has no buttons; it's laid out again when it's built)
            local o, a = math.floor((i - 1) / across), (i - 1) % across
            local x = g.out[1] * (PAD + o * stride) + g.across[1] * (PAD + a * stride)
            local y = g.out[2] * (PAD + o * stride) + g.across[2] * (PAD + a * stride)
            b:SetSize(size, size)
            b:ClearAllPoints()
            b:SetPoint(g.point, popup, g.point, x, y)
        end
    end

    local long = outward * size + (outward - 1) * spacing + 2 * PAD
    local short = across * size + (across - 1) * spacing + 2 * PAD
    if bar.direction == "LEFT" or bar.direction == "RIGHT" then
        popup:SetSize(long, short)
    else
        popup:SetSize(short, long)
    end
end

function ns:BuildBar(bar)
    if InCombatLockdown() then self.pendingRefresh = true return end
    local fr = self:GetFrames(bar)
    local popup = fr.popup
    local n = #bar.entries

    popup:SetAttribute("fmd-autohide", bar.autoHide or 0)
    popup:SetAttribute("fmd-editing", self.editing or nil)
    local showBg = bar.showBackground ~= false
    popup.bg:SetShown(showBg)
    for _, t in ipairs(popup.edges) do t:SetShown(showBg) end

    for i, entry in ipairs(bar.entries) do
        local b = fr.buttons[i] or self:CreatePopupButton(fr, i)
        ConfigureButton(b, entry, bar)
        b:Show()
    end
    for i = n + 1, #fr.buttons do
        local b = fr.buttons[i]
        for _, attr in ipairs(ACTION_ATTRIBUTES) do b:SetAttribute(attr, nil) end
        b:SetAttribute("fmd-nested", nil)
        b.hotkey:SetText("")
        b.entry = nil
        b:Hide()
    end

    self:ApplyAnchor(bar, fr.anchor) -- also lays out the buttons
    self:LinkNested()
    self:ApplyKeys()
    if popup:IsShown() then self:UpdatePopupButtons(fr) end
    self:RequestScan()
end

---------------------------------------------------------------------------
-- Keys: the key of a bar's action button uses its button entry, the gold-framed one (without number keys),
-- or opens the popup and then uses it (with number keys). Override bindings: they don't change the player's
-- key bindings, and they win over them while the addon is loaded. Set out of combat, whenever a bar is
-- built, its button entry changes, the anchors are scanned or the key bindings change.
---------------------------------------------------------------------------

local keyOwner = CreateFrame("Frame")

-- Druid forms, warrior stances, stealth and the action bar page (Shift+number) switch the main bar to
-- another page, also in combat, when override bindings can't be changed. A key bound to the popup's
-- entry because the button showed the bar's macro would then still use that entry, although the
-- button now shows another action. So keys of buttons that change page are bound by a secure state
-- driver instead: only while the bar is on the page it was on when the keys were set (ApplyKeys).
-- On any other page the key does what it normally does.
local PAGE_STATE
do
    local clauses = {}
    for page = 1, 6 do
        for bonus = 1, 5 do clauses[#clauses + 1] = ("[actionbar:%d,bonusbar:%d] %d-%d"):format(page, bonus, page, bonus) end
        clauses[#clauses + 1] = ("[actionbar:%d] %d-0"):format(page, page)
    end
    PAGE_STATE = table.concat(clauses, "; ") .. "; 0-0"
end

local PAGED_BINDS = [[
    self:ClearBindings()
    local state = self:GetAttribute("state-fmdpage")
    local n = self:GetAttribute("fmd-nbinds") or 0
    for i = 1, n do
        if self:GetAttribute("fmd-bindstate" .. i) == state then
            self:SetBindingClick(false, self:GetAttribute("fmd-bindkey" .. i), self:GetAttribute("fmd-bindbtn" .. i))
        end
    end
]]

local pagedKeyOwner = CreateFrame("Frame", nil, UIParent, "SecureHandlerStateTemplate")
pagedKeyOwner:SetAttribute("_onstate-fmdpage", PAGED_BINDS)
RegisterStateDriver(pagedKeyOwner, "fmdpage", PAGE_STATE)

-- Whether the button shows another action when the bar changes page: Blizzard's main bar, and bars of
-- bar addons that page with a state driver on the bar (Bartender4, ElvUI, ...).
local function ButtonPages(f)
    local name = f:GetName()
    if name and name:match("^ActionButton%d+$") then return true end
    local parent = f:GetParent()
    return parent ~= nil and parent.GetAttribute ~= nil and parent:GetAttribute("state-page") ~= nil
end

-- The binding commands that can press this action button: Blizzard's bars (ACTIONBUTTON2,
-- MULTIACTIONBAR1BUTTON2, ...) and click bindings, which bar addons use (Bartender4, Dominos, ElvUI, ...).
local function BindingCommands(f)
    local cmds, seen = {}, {}
    local function add(cmd)
        if type(cmd) == "string" and cmd ~= "" and not seen[cmd] then
            seen[cmd] = true
            cmds[#cmds + 1] = cmd
        end
    end
    add(f.commandName)
    add(f.bindingAction)
    if type(f.GetBindingAction) == "function" then
        local ok, cmd = pcall(f.GetBindingAction, f)
        if ok then add(cmd) end
    end
    local name = f:GetName()
    local id = f.GetID and f:GetID()
    if type(f.buttonType) == "string" and id and id > 0 then
        add(f.buttonType .. id)
    elseif name and name:match("^ActionButton%d+$") and id and id > 0 then
        add("ACTIONBUTTON" .. id)
    end
    if name then
        add("CLICK " .. name .. ":LeftButton")
        add("CLICK " .. name .. ":Keybind")
        add("CLICK " .. name .. ":HOTKEY")
    end
    return cmds
end

-- The keys bound to the action buttons holding the bar (found by ScanAnchors), as a sorted list, and
-- for each key whether its button changes page (ButtonPages).
local function OpenKeys(fr)
    local set, list, paged = {}, {}, {}
    for _, f in ipairs(fr.holders or {}) do
        local ok, cmds = pcall(BindingCommands, f)
        if ok then
            local okPages, pages = pcall(ButtonPages, f)
            for _, cmd in ipairs(cmds) do
                for _, key in ipairs({ GetBindingKey(cmd) }) do
                    if type(key) == "string" and not set[key] then
                        set[key] = true
                        list[#list + 1] = key
                        paged[key] = okPages and pages or false
                    end
                end
            end
        end
    end
    table.sort(list)
    return list, paged
end

local appliedKeys -- what ApplyKeys last bound, so it only rebinds when something changed
local rebinds, rebindWindow = 0, 0

function ns:ApplyKeys()
    if InCombatLockdown() then self.pendingRefresh = true return end
    local binds, sig = {}, {}
    local used = {}
    local state = SecureCmdOptionParse(PAGE_STATE) or "0-0" -- the page the bars are on now
    for _, bar in ipairs(self:Bars()) do
        local fr = self.frames[bar.id]
        if fr then
            local e, index = self:ButtonEntry(bar)
            local b = e and e.type ~= "bar" and fr.buttons[index]
            local first = b and b:GetName() or nil

            -- the keys of the action button(s) holding the bar
            local keys, paged = {}, {}
            if first then keys, paged = OpenKeys(fr) end
            local popup = fr.popup

            -- Popup keys (1-9 and 0, or the player's own list): button n gets the n-th key, the gold-framed
            -- button too. While the popup is open, the action button's keys also use the gold-framed entry,
            -- unless another button has that key as its popup key: then that button's key wins.
            local numKeys = 0
            local openKeys = keys
            for _, button in ipairs(fr.buttons) do button.hotkey:SetText("") end
            if bar.numberKeys then
                local list = self:PopupKeys()
                local popupKey = {} -- key -> the button index it belongs to
                for i = 1, #bar.entries do
                    local key = list[i]
                    local button = fr.buttons[i]
                    if key and button then -- (a button set to no key keeps none)
                        popupKey[key] = i
                        numKeys = numKeys + 1
                        popup:SetAttribute("fmd-numkey" .. numKeys, key)
                        popup:SetAttribute("fmd-numbtn" .. numKeys, button:GetName())
                        button.hotkey:SetText(self.KeyLabel(key))
                    end
                end
                openKeys = {}
                for _, key in ipairs(keys) do
                    local owner = popupKey[key]
                    if not owner or owner == index then openKeys[#openKeys + 1] = key end
                end
                -- a gold-framed button with no popup key of its own shows the action button's key
                local gold = first and fr.buttons[index]
                if gold and not list[index] and openKeys[1] then gold.hotkey:SetText(self.KeyLabel(openKeys[1])) end
            end
            popup:SetAttribute("fmd-numkeys", numKeys)
            popup:SetAttribute("fmd-firstbtn", first)
            popup:SetAttribute("fmd-nopenkeys", #openKeys)
            for k, key in ipairs(openKeys) do popup:SetAttribute("fmd-openkey" .. k, key) end

            -- Without number keys, the keys of the bar's action button use the gold-framed entry right away;
            -- clicking the action button still opens the popup. With number keys, the keys open the popup,
            -- and pressing them again uses the entry (bound while it's open, see ON_SHOW).
            if first and not bar.numberKeys then
                for _, key in ipairs(keys) do
                    if not used[key] then
                        used[key] = true
                        binds[#binds + 1] = { key, first, paged[key] }
                        sig[#sig + 1] = key .. "=" .. first .. (paged[key] and ("@" .. state) or "")
                    end
                end
            end
        end
    end
    if self.RefreshConfig then self:RefreshConfig() end -- the editor's grid shows the same keys
    local signature = table.concat(sig, ";")
    if signature == appliedKeys then return end -- SetOverrideBinding fires UPDATE_BINDINGS, which calls this again
    -- safety net: if the bindings keep changing back and forth, stop for a moment instead of looping
    local now = GetTime()
    if now - rebindWindow > 2 then rebindWindow, rebinds = now, 0 end
    rebinds = rebinds + 1
    if rebinds > 20 then return end
    appliedKeys = signature
    ClearOverrideBindings(keyOwner)
    local n = 0
    for _, bind in ipairs(binds) do
        if bind[3] then
            n = n + 1
            pagedKeyOwner:SetAttribute("fmd-bindkey" .. n, bind[1])
            pagedKeyOwner:SetAttribute("fmd-bindbtn" .. n, bind[2])
            pagedKeyOwner:SetAttribute("fmd-bindstate" .. n, state)
        else
            SetOverrideBindingClick(keyOwner, false, bind[1], bind[2], "LeftButton")
        end
    end
    pagedKeyOwner:SetAttribute("fmd-nbinds", n)
    pagedKeyOwner:Execute(PAGED_BINDS)
end

function ns:BuildAll()
    if InCombatLockdown() then self.pendingRefresh = true return end
    for _, bar in ipairs(self:Bars()) do
        -- one bar with a problem mustn't keep the bars after it from being built
        local ok, err = pcall(self.BuildBar, self, bar)
        if not ok then geterrorhandler()(err) end
    end
end

-- Frames can't be destroyed; a deleted bar's frames are emptied and left hidden.
function ns:ReleaseBar(id)
    local fr = self.frames[id]
    if not fr then return end
    fr.popup:Hide()
    for _, b in ipairs(fr.buttons) do
        for _, attr in ipairs(ACTION_ATTRIBUTES) do b:SetAttribute(attr, nil) end
        b:SetAttribute("fmd-nested", nil)
        b.entry = nil
        b:Hide()
    end
    fr.popup:SetAttribute("fmd-nchildren", 0)
    fr.popup:SetAttribute("fmd-nparents", 0)
    fr.popup:SetAttribute("fmd-numkeys", 0)
    self.frames[id] = nil
    self:ApplyKeys() -- its key goes too
end

---------------------------------------------------------------------------
-- Bars in bars: a popup button holding another bar opens that bar next to itself (OPEN_NESTED).
-- The secure snippets need to know, per popup, which bars can open inside it ("fmd-child<n>") and
-- which bars it can be opened inside ("fmd-parent<n>"), so closing one closes the others.
-- Set up out of combat, whenever a bar is built or the anchors are scanned.
---------------------------------------------------------------------------

-- Size a bar's popup buttons like the given button (an action button, or a popup button it opens from).
local function SizeTo(bar, fr, anchor)
    local size, scale = DEFAULT_SIZE, 1
    if anchor then
        local w = anchor:GetWidth()
        if w and w > 1 then
            size = w
            scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
        end
    end
    fr.popup:SetScale(scale)
    LayoutBar(bar, fr, size)
end
ns.SizeBarTo = SizeTo

function ns:LinkNested()
    if InCombatLockdown() then self.pendingRefresh = true return end
    local parents, parentIds = {}, {}
    for _, bar in ipairs(self:Bars()) do
        local fr = self.frames[bar.id]
        if fr then
            local n = 0
            for i, e in ipairs(bar.entries) do
                local b = fr.buttons[i]
                local child = e.type == "bar" and self:GetBar(e.id)
                if b and child and child.id ~= bar.id and self:BarHere(child) then
                    local cfr = self:GetFrames(child)
                    n = n + 1
                    SecureHandlerSetFrameRef(fr.popup, "fmd-child" .. n, cfr.popup)
                    SecureHandlerSetFrameRef(b, "fmd-child", cfr.popup)
                    local a = ANCHORS[child.direction] or ANCHORS.UP
                    b:SetAttribute("fmd-p1", a[1])
                    b:SetAttribute("fmd-p2", a[2])
                    b:SetAttribute("fmd-x", a[3])
                    b:SetAttribute("fmd-y", a[4])
                    b:SetAttribute("fmd-nested", true)
                    parents[child.id] = parents[child.id] or {}
                    tinsert(parents[child.id], fr.popup)
                    parentIds[child.id] = parentIds[child.id] or {}
                    tinsert(parentIds[child.id], bar.id)
                    -- only inside bars: size it like the button it opens from. If it comes after this bar
                    -- in the list it isn't built yet; its own BuildBar links and sizes it again.
                    if not cfr.anchor and #cfr.buttons >= #child.entries then ns.SizeBarTo(child, cfr, b) end
                end
            end
            fr.popup:SetAttribute("fmd-nchildren", n)
        end
    end
    -- how deep each bar sits inside other bars (0 = not inside one): deeper bars draw on top
    local depths = {}
    local function Depth(id, guard)
        if depths[id] then return depths[id] end
        local d = 0
        if guard < 10 then
            for _, parentId in ipairs(parentIds[id] or {}) do d = math.max(d, Depth(parentId, guard + 1) + 1) end
        end
        depths[id] = d
        return d
    end
    for _, bar in ipairs(self:Bars()) do
        local fr = self.frames[bar.id]
        if fr then
            local list = parents[bar.id] or {}
            for i, popup in ipairs(list) do SecureHandlerSetFrameRef(fr.popup, "fmd-parent" .. i, popup) end
            fr.popup:SetAttribute("fmd-nparents", #list)
            fr.popup:SetFrameLevel(LEVEL_BASE + LEVEL_STEP * Depth(bar.id, 0))
        end
    end
end

-- PreClick of a popup button: out of combat, size the bar it opens like that button.
function ns:SizeNestedTo(button)
    if InCombatLockdown() then return end
    local e = button.entry
    local child = e and e.type == "bar" and self:GetBar(e.id)
    local cfr = child and self.frames[child.id]
    if cfr and not cfr.popup:IsShown() then ns.SizeBarTo(child, cfr, button) end
end

---------------------------------------------------------------------------
-- Anchoring the popup to the action button that holds the macro
---------------------------------------------------------------------------

local function GetButtonSlot(f)
    local slot
    if f._state_type == "action" then slot = f._state_action end -- LibActionButton (Bartender4, ElvUI, ...)
    if type(slot) ~= "number" then slot = f.action end            -- Blizzard bars, Dominos, ...
    if type(slot) == "number" and slot > 0 then return slot end
end

local function ButtonHoldsMacro(f, name)
    local slot = GetButtonSlot(f)
    return slot and GetActionInfo(slot) == "macro" and GetActionText(slot) == name
end

function ns:ApplyAnchor(bar, anchor)
    if InCombatLockdown() then return end
    local fr = self.frames[bar.id]
    if not fr then return end
    local popup = fr.popup

    -- Match the action button's size and on-screen scale (bar addons and Edit Mode "Icon Size" scale bars).
    ns.SizeBarTo(bar, fr, anchor)

    popup:ClearAllPoints()
    if anchor then
        local a = ANCHORS[bar.direction] or ANCHORS.UP
        popup:SetPoint(a[1], anchor, a[2], a[3], a[4])
        SecureHandlerSetFrameRef(fr.toggle, "anchor", anchor)
        SecureHandlerSetFrameRef(popup, "anchor", anchor)
        -- for TOGGLE_SNIPPET, to put the popup back here after it was opened inside another bar
        fr.toggle:SetAttribute("fmd-anchored", true)
        fr.toggle:SetAttribute("fmd-p1", a[1])
        fr.toggle:SetAttribute("fmd-p2", a[2])
        fr.toggle:SetAttribute("fmd-x", a[3])
        fr.toggle:SetAttribute("fmd-y", a[4])
    else
        -- macro isn't on a visible action button: show near the middle of the screen
        popup:SetPoint("CENTER", UIParent, "CENTER", 0, 150)
        SecureHandlerSetFrameRef(fr.toggle, "anchor", popup)
        SecureHandlerSetFrameRef(popup, "anchor", popup)
        fr.toggle:SetAttribute("fmd-anchored", nil)
    end
    fr.anchor = anchor
end

function ns:AnchorFromMouse(id)
    if InCombatLockdown() then return end
    local bar = self:GetBar(id)
    if not bar then return end
    local focus
    if GetMouseFoci then
        focus = GetMouseFoci()[1]
    elseif GetMouseFocus then
        focus = GetMouseFocus()
    end
    if type(focus) == "table" then
        local ok, holds = pcall(ButtonHoldsMacro, focus, bar.name)
        if ok and holds then self:ApplyAnchor(bar, focus) end
    end
end

-- Walk all frames looking for visible action buttons that hold one of our macros.
function ns:ScanAnchors()
    if InCombatLockdown() then self.pendingRefresh = true return end
    local byName, found, holders = {}, {}, {}
    for _, bar in ipairs(self:Bars()) do byName[bar.name] = bar end

    if next(byName) then
        local function check(f)
            if f:IsVisible() then
                local slot = GetButtonSlot(f)
                if slot and GetActionInfo(slot) == "macro" then
                    local bar = byName[GetActionText(slot) or ""]
                    if bar then
                        if not found[bar.id] then found[bar.id] = f end
                        holders[bar.id] = holders[bar.id] or {}
                        tinsert(holders[bar.id], f) -- all of them, for their keys (ApplyKeys)
                    end
                end
            end
        end

        if EnumerateFrames then
            local f = EnumerateFrames()
            while f do
                if not (f.IsForbidden and f:IsForbidden()) then pcall(check, f) end
                f = EnumerateFrames(f)
            end
        elseif ActionBarButtonEventsFrame and ActionBarButtonEventsFrame.frames then
            for _, f in pairs(ActionBarButtonEventsFrame.frames) do pcall(check, f) end
        end
    end

    for _, bar in ipairs(self:Bars()) do
        self:ApplyAnchor(bar, found[bar.id])
        local fr = self.frames[bar.id]
        if fr then fr.holders = holders[bar.id] end
    end
    self:LinkNested() -- after the anchors: bars only inside other bars take the size of the button they open from
    self:ApplyKeys() -- the keys of the action buttons holding each bar
    self:ApplyHideCount()
    self:RefreshConfig()
end

-- "Hide count": the item or reagent count (a stack of water, say) on the action buttons holding the bar is
-- made transparent, so the button's own updates don't bring it back. Its icon and cooldown stay.
-- Set whenever the anchors are scanned; a button that no longer holds such a bar gets its count back.
local hiddenCounts = {} -- [count font string] = true

local function CountRegion(f)
    local c = f.Count
    if type(c) ~= "table" then
        local name = f:GetName()
        c = name and _G[name .. "Count"]
    end
    if type(c) == "table" and type(c.SetAlpha) == "function" then return c end
end

function ns:ApplyHideCount()
    local hide = {}
    for _, bar in ipairs(self:Bars()) do
        local fr = self.frames[bar.id]
        if bar.hideCount and fr and fr.holders then
            for _, f in ipairs(fr.holders) do
                local ok, c = pcall(CountRegion, f)
                if ok and c then hide[c] = true end
            end
        end
    end
    for c in pairs(hiddenCounts) do
        if not hide[c] then
            c:SetAlpha(1)
            hiddenCounts[c] = nil
        end
    end
    for c in pairs(hide) do
        c:SetAlpha(0)
        hiddenCounts[c] = true
    end
end

-- Coalesce bursts of action bar events into one scan.
function ns:RequestScan()
    if self.scanQueued then return end
    self.scanQueued = true
    C_Timer.After(0.25, function()
        ns.scanQueued = false
        if InCombatLockdown() then
            ns.pendingRefresh = true
        else
            ns:ScanAnchors()
        end
    end)
end

function ns:IsBarOnActionBar(bar)
    local fr = self.frames[bar.id]
    return fr and fr.anchor ~= nil
end

---------------------------------------------------------------------------
-- Editing mode: while the config window is open, popups stay open
-- (no auto-hide, no closing on UI clicks) so they can be adjusted on the action bar.
-- The macro toggle, Escape and world clicks still close them.
---------------------------------------------------------------------------

function ns:SetEditMode(on)
    self.editing = on and true or nil
    self:ApplyEditMode()
end

function ns:ApplyEditMode()
    if InCombatLockdown() then self.pendingRefresh = true return end
    for _, fr in pairs(self.frames) do
        local popup = fr.popup
        popup:SetAttribute("fmd-editing", self.editing)
        if popup:IsShown() and SecureHandlerExecute then
            SecureHandlerExecute(popup, self.editing and PAUSE_AUTOHIDE or REARM_AUTOHIDE)
        end
    end
end

function ns:IsPopupShown(bar)
    local fr = self.frames[bar.id]
    return fr and fr.popup:IsShown()
end

---------------------------------------------------------------------------
-- Out of combat: close when clicking any other UI element too
-- (in combat only world clicks and Escape close it, via the secure closer)
---------------------------------------------------------------------------

local clickWatcher = CreateFrame("Frame")
pcall(clickWatcher.RegisterEvent, clickWatcher, "GLOBAL_MOUSE_DOWN")
clickWatcher:SetScript("OnEvent", function()
    if InCombatLockdown() or ns.editing then return end
    local focus
    if GetMouseFoci then
        focus = GetMouseFoci()[1]
    elseif GetMouseFocus then
        focus = GetMouseFocus()
    end
    -- clicking the minimap button opens the config window: keep the popup so it can be edited
    if focus and focus == ns.minimapButton then return end
    -- a click inside any open popup keeps them all: with bars in bars, the inner and outer bar are both open
    for _, fr in pairs(ns.frames) do
        if fr.popup:IsShown() and fr.popup:IsMouseOver() then return end
    end
    for id, fr in pairs(ns.frames) do
        local popup = fr.popup
        if popup:IsShown() and not popup:IsMouseOver() and focus ~= ns.previewButton
            and not (fr.anchor and fr.anchor:IsMouseOver()) then
            -- leave it to the macro's own toggle if the click is on a button holding the macro
            local bar = ns:GetBar(id)
            local ok, onMacro = false, false
            if bar and type(focus) == "table" then ok, onMacro = pcall(ButtonHoldsMacro, focus, bar.name) end
            if not (ok and onMacro) then popup:Hide() end
        end
    end
end)

-- Show / hide a bar's popup from the config window.
-- Done directly rather than via fr.toggle:Click(): the toggle is registered for both down and up clicks
-- (needed for the macro's /click), so a scripted Click() can fire it twice and reopen-then-close the popup.
-- Showing a secure frame from addon code is allowed out of combat, and its _onshow still binds Escape.
function ns:PreviewBar(bar)
    if not self:CheckCombat() then return end
    if not self.frames[bar.id] then self:BuildBar(bar) end
    local fr = self.frames[bar.id]
    if not fr then return end
    local popup = fr.popup
    if popup:IsShown() then
        popup:Hide()
        return
    end
    self:ApplyAnchor(bar, fr.anchor) -- next to the macro's action button, or screen centre if it isn't on one
    popup:Show()
    if not self.editing and SecureHandlerExecute then
        SecureHandlerExecute(popup, REARM_AUTOHIDE)
    end
end
