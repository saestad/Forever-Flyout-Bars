-- ForeverMacroDropdown - Config window (/fbar)

local ADDON, ns = ...

local frame

local WIDTH, HEIGHT = 660, 592
local LIST_W, ROW_H = 168, 32
local GRID_COLS, SLOT, SLOT_GAP = 8, 40, 4

local COLOR = {
    error = { 1, 0.35, 0.3 },
    ok    = { 0.4, 1, 0.4 },
    info  = { 0.85, 0.85, 0.85 },
}

local STATUS_INDICATOR = {
    placed   = READY_CHECK_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Ready",
    unplaced = READY_CHECK_WAITING_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Waiting",
    missing  = READY_CHECK_NOT_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-NotReady",
    nested   = READY_CHECK_READY_TEXTURE or "Interface\\RaidFrame\\ReadyCheck-Ready",
}

local function SelectedBar()
    return ns.selectedBarId and ns:GetBar(ns.selectedBarId)
end

---------------------------------------------------------------------------
-- Widget helpers
---------------------------------------------------------------------------

local function CreateButton(parent, text, width)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width, 22)
    b:SetText(text)
    return b
end

local function CreateLabel(parent, text, font)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontNormal")
    fs:SetText(text)
    fs:SetJustifyH("LEFT")
    return fs
end

local function SetTooltip(widget, title, ...)
    local lines = { ... }
    local function show(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 1, 1)
        for _, line in ipairs(lines) do GameTooltip:AddLine(line, nil, nil, nil, true) end
        GameTooltip:Show()
    end
    -- a stepper: its - and + buttons show the same tooltip
    for _, w in ipairs({ widget, widget.minus, widget.plus }) do
        w:HookScript("OnEnter", show)
        w:HookScript("OnLeave", GameTooltip_Hide)
    end
end

local function CreateEditBox(parent, width, numeric)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(width, 20)
    e:SetAutoFocus(false)
    if numeric then
        e:SetNumeric(true)
        e:SetMaxLetters(3)
        e:SetJustifyH("CENTER")
    end
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    return e
end

-- Grey hint text shown in an empty, unfocused edit box.
local function AddPlaceholder(box, text)
    local ph = box:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ph:SetPoint("LEFT", 2, 0)
    ph:SetPoint("RIGHT", -2, 0)
    ph:SetJustifyH("LEFT")
    ph:SetText(text)
    local function update() ph:SetShown(box:GetText() == "" and not box:HasFocus()) end
    box:HookScript("OnTextChanged", update)
    box:HookScript("OnEditFocusGained", update)
    box:HookScript("OnEditFocusLost", update)
    box.placeholder = ph
end

-- Section title with a thin rule to its right.
local function CreateHeader(parent, text, y)
    local fs = CreateLabel(parent, text, "GameFontNormal")
    fs:SetPoint("TOPLEFT", 0, y)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 0.82, 0, 0.25)
    line:SetHeight(1)
    line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    return fs
end

local function AddBorder(f, r, g, b, a)
    f.edges = {}
    for i, pts in ipairs({
        { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
        { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false },
    }) do
        local t = f:CreateTexture(nil, "BORDER")
        t:SetColorTexture(r, g, b, a)
        t:SetPoint(pts[1])
        t:SetPoint(pts[2])
        if pts[3] then t:SetHeight(1) else t:SetWidth(1) end
        f.edges[i] = t
    end
end

local function SetBorderColor(f, r, g, b, a)
    for _, t in ipairs(f.edges) do t:SetColorTexture(r, g, b, a) end
end

-- Flat toggle button used for the direction selector.
local function CreateSegment(parent, text, width)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 22)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    b.bg:SetColorTexture(1, 1, 1, 0.08)
    b.sel = b:CreateTexture(nil, "BORDER")
    b.sel:SetAllPoints()
    b.sel:SetColorTexture(1, 0.82, 0, 0.35)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.text:SetPoint("CENTER")
    b.text:SetText(text)
    AddBorder(b, 0, 0, 0, 0.6)
    function b:SetSelected(on)
        self.sel:SetShown(on)
        self.text:SetFontObject(on and "GameFontNormalSmall" or "GameFontHighlightSmall")
    end
    return b
end

-- [-] [ n ] [+] number input. onCommit(value) is called with the clamped value.
local function CreateStepper(parent, min, max, onCommit)
    local box = CreateEditBox(parent, 30, true)
    local minus = CreateButton(parent, "-", 22)
    local plus = CreateButton(parent, "+", 22)
    minus:SetPoint("RIGHT", box, "LEFT", -6, 0)
    plus:SetPoint("LEFT", box, "RIGHT", 2, 0)

    local function commit(v)
        v = tonumber(v)
        if v then onCommit(math.max(min, math.min(max, math.floor(v)))) end
        ns:RefreshConfig()
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:HookScript("OnEditFocusLost", function(self) commit(self:GetText()) end)
    minus:SetScript("OnClick", function() commit((tonumber(box:GetText()) or min) - 1) end)
    plus:SetScript("OnClick", function() commit((tonumber(box:GetText()) or min) + 1) end)

    box.minus, box.plus = minus, plus
    return box
end

local function CreateCheck(parent, text, onClick)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(24, 24)
    c.label = CreateLabel(parent, text, "GameFontHighlight")
    c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
    -- the label is part of the checkbox: hovering it shows the tooltip, clicking it ticks the box
    c:SetHitRectInsets(0, -(c.label:GetStringWidth() + 4), 0, 0)
    c:SetScript("OnClick", function(self)
        onClick(self:GetChecked() and true or false)
        ns:RefreshConfig()
    end)
    return c
end

-- Change a simple per-bar setting from the UI.
local function SetOption(key, value)
    local bar = SelectedBar()
    if not bar or bar[key] == value or not ns:CheckCombat() then return end
    bar[key] = value
    ns:OnBarChanged(bar)
end

---------------------------------------------------------------------------
-- Inline feedback (used by ns:Notify)
---------------------------------------------------------------------------

function ns:ShowConfigFeedback(msg, level)
    if not frame or not frame:IsShown() then return false end
    local c = COLOR[level] or COLOR.error
    frame.feedback:SetText(msg)
    frame.feedback:SetTextColor(c[1], c[2], c[3])
    frame.feedback:SetAlpha(1)
    if frame.feedbackTimer then frame.feedbackTimer:Cancel() end
    frame.feedbackTimer = C_Timer.NewTimer(level == "error" and 8 or 4, function()
        frame.feedback:SetText("")
    end)
    return true
end

---------------------------------------------------------------------------
-- Drag & drop from outside (spellbook, bags, toy box, mount journal, macro UI)
---------------------------------------------------------------------------

local lastDrop
function ns:ConfigDrop(index)
    local bar = SelectedBar()
    if not bar or not GetCursorInfo() then return end
    -- OnReceiveDrag and OnClick can both fire for the same release
    local now = GetTime()
    if lastDrop == now then return end
    lastDrop = now

    local entry, err = self:EntryFromCursor()
    if entry then
        if self:AddEntry(bar, entry, index) then ClearCursor() end
    elseif err then
        self:Notify(err)
    end
end

-- Something dropped on the icon slot (or the macro icon in the header): its icon becomes the button's
-- own icon. Something that's on the bar already becomes the button entry instead, as with ctrl-click,
-- so the button also shows its cooldown.
function ns:IconDrop()
    local bar = SelectedBar()
    if not bar or not GetCursorInfo() then return end
    local now = GetTime()
    if lastDrop == now then return end
    lastDrop = now
    if not self:CheckCombat() then return end

    local entry, err = self:EntryFromCursor()
    if not entry then
        if err then self:Notify(err) end
        return
    end
    local index = self:FindEntry(bar, entry)
    if index then
        self:SetButtonEntry(bar, index, true)
    else
        local _, icon = self:EntryInfo(entry)
        if not icon or icon == self.QUESTION_ICON then
            self:Notify("Couldn't find an icon for " .. (self:EntryInfo(entry)) .. ".")
            return
        end
        self:SetBarIcon(bar, icon)
    end
    ClearCursor()
end

-- Highlight the grid and the icon slot while the cursor holds something we can accept.
local function UpdateDropHint()
    if not frame or not frame:IsShown() then return end
    local kind = GetCursorInfo()
    local accept = (kind == "spell" or kind == "item" or kind == "mount" or kind == "macro" or kind == "companion"
        or kind == "equipmentset" or kind == "outfit" or kind == "petaction") and SelectedBar() ~= nil
    if accept then SetBorderColor(frame.grid, 1, 0.82, 0, 0.9) else SetBorderColor(frame.grid, 1, 1, 1, 0.15) end
    if accept then SetBorderColor(frame.iconWell, 1, 0.82, 0, 0.9) else SetBorderColor(frame.iconWell, 0, 0, 0, 0.6) end
    frame.grid.dropText:SetShown(accept)
    frame.gridHint:SetShown(not accept)
end

---------------------------------------------------------------------------
-- Reordering inside the grid (drag an entry to another slot)
---------------------------------------------------------------------------

local ghost

local function SlotUnderMouse()
    for _, s in ipairs(frame.slots) do
        if s:IsVisible() and s:IsMouseOver() then return s end
    end
end

---------------------------------------------------------------------------
-- Key mode (Set... next to Keys): hover a grid slot and press a key, and that popup button gets the key,
-- as in Blizzard's Quick Keybind Mode. The keys are the same for all bars (ns:SetPopupKey).
---------------------------------------------------------------------------

local keyMode = false
local GRID_HINT = "Drag to reorder, right-click to remove, ctrl-click for the icon."
local KEY_HINT = "Hover a slot and press a key. Esc to exit. Same for all bars."
local MODIFIER_KEYS = {
    LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, UNKNOWN = true,
}
local MOUSE_KEYS = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }

-- "Q" with Shift held: "SHIFT-Q" (in the order key bindings use)
local function WithModifiers(key)
    local prefix = ""
    if IsAltKeyDown() then prefix = prefix .. "ALT-" end
    if IsControlKeyDown() then prefix = prefix .. "CTRL-" end
    if IsShiftKeyDown() then prefix = prefix .. "SHIFT-" end
    if IsMetaKeyDown and IsMetaKeyDown() then prefix = prefix .. "META-" end
    return prefix .. key
end

local function SetKeyMode(on)
    keyMode = on and not InCombatLockdown() and true or false
    if frame then
        frame.keyCatcher:EnableKeyboard(keyMode)
        frame.keysBtn:SetText(keyMode and "Done" or "Set...")
    end
    ns:RefreshConfig()
end

local function SetSlotKey(slot, key)
    ns:SetPopupKey(slot.index, key)
    if slot:IsMouseOver() then slot:GetScript("OnEnter")(slot) end -- show the new key
end

-- Keys pass through unless the mouse is over a slot (so you can still move); Escape ends key mode.
local function KeyCatcher_OnKeyDown(self, key)
    if InCombatLockdown() then return end
    if key == "ESCAPE" then
        self:SetPropagateKeyboardInput(false)
        SetKeyMode(false)
        return
    end
    local slot = SlotUnderMouse()
    if not slot or MODIFIER_KEYS[key] then
        self:SetPropagateKeyboardInput(true)
        return
    end
    self:SetPropagateKeyboardInput(false)
    if key == "BACKSPACE" or key == "DELETE" then
        SetSlotKey(slot, nil)
    else
        SetSlotKey(slot, WithModifiers(key))
    end
end

local function StartSlotDrag(slot)
    local bar = SelectedBar()
    if keyMode or not bar or not bar.entries[slot.index] or InCombatLockdown() then return end
    if not ghost then
        ghost = CreateFrame("Frame", nil, UIParent)
        ghost:SetFrameStrata("TOOLTIP")
        ghost:SetSize(SLOT, SLOT)
        ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
        ghost.icon:SetAllPoints()
        ghost.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ghost:SetAlpha(0.75)
        ghost:SetScript("OnUpdate", function(self)
            local x, y = GetCursorPosition()
            local s = self:GetEffectiveScale()
            self:ClearAllPoints()
            self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
            local over = SlotUnderMouse()
            for _, sl in ipairs(frame.slots) do sl.dropMark:SetShown(sl == over and sl.index ~= self.from) end
            -- over the icon slot or the macro icon: dropping there makes this entry the button's icon
            if frame.iconWell:IsMouseOver() then
                SetBorderColor(frame.iconWell, 1, 0.82, 0, 0.9)
            else
                SetBorderColor(frame.iconWell, 0, 0, 0, 0.6)
            end
            if frame.macroBtn:IsMouseOver() then
                frame.macroBtn.border:SetVertexColor(1, 0.82, 0)
            else
                frame.macroBtn.border:SetVertexColor(1, 1, 1)
            end
        end)
    end
    ghost.from = slot.index
    ghost:SetScale(frame:GetEffectiveScale() / UIParent:GetEffectiveScale())
    ghost.icon:SetTexture(select(2, ns:EntryInfo(bar.entries[slot.index])))
    ghost:Show()
    slot.icon:SetAlpha(0.3)
    GameTooltip:Hide()
end

local function StopSlotDrag()
    if not ghost or not ghost:IsShown() then return end
    ghost:Hide()
    for _, s in ipairs(frame.slots) do s.dropMark:Hide() end
    local bar = SelectedBar()
    local target = SlotUnderMouse()
    frame.macroBtn.border:SetVertexColor(1, 1, 1)
    if bar and (frame.iconWell:IsMouseOver() or frame.macroBtn:IsMouseOver()) then
        ns:SetButtonEntry(bar, ghost.from, true) -- an entry dragged onto the icon slot or the macro icon
    elseif bar and target then
        ns:MoveEntryTo(bar, ghost.from, target.index)
    elseif bar and frame.grid:IsMouseOver() then
        ns:MoveEntryTo(bar, ghost.from, #bar.entries)
    end
    ns:RefreshConfig()
end

---------------------------------------------------------------------------
-- Bar list
---------------------------------------------------------------------------

local function CreateListButton(i)
    local b = CreateFrame("Button", nil, frame.listChild)
    b:SetSize(LIST_W, ROW_H - 2)
    b:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)

    b.selected = b:CreateTexture(nil, "BACKGROUND")
    b.selected:SetAllPoints()
    b.selected:SetColorTexture(1, 0.82, 0, 0.18)
    b.selectedBar = b:CreateTexture(nil, "BORDER")
    b.selectedBar:SetPoint("TOPLEFT")
    b.selectedBar:SetPoint("BOTTOMLEFT")
    b.selectedBar:SetWidth(2)
    b.selectedBar:SetColorTexture(1, 0.82, 0, 0.9)

    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)

    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(24, 24)
    b.icon:SetPoint("LEFT", 5, 0)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.status = b:CreateTexture(nil, "OVERLAY")
    b.status:SetSize(14, 14)
    b.status:SetPoint("RIGHT", -2, 0)

    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetPoint("TOPLEFT", b.icon, "TOPRIGHT", 6, 1)
    b.text:SetPoint("RIGHT", b.status, "LEFT", -2, 0)
    b.text:SetJustifyH("LEFT")
    b.text:SetWordWrap(false)

    b.sub = b:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    b.sub:SetPoint("BOTTOMLEFT", b.icon, "BOTTOMRIGHT", 6, -1)
    b.sub:SetJustifyH("LEFT")

    b:SetScript("OnClick", function(self)
        ns.selectedBarId = self.barId
        ns:RefreshConfig()
    end)

    -- dragging a bar name picks up its macro, ready to drop on an action bar
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        local bar = ns:GetBar(self.barId)
        if bar then ns:PickupBarMacro(bar) end
    end)
    b:SetScript("OnEnter", function(self)
        local bar = ns:GetBar(self.barId)
        if not bar then return end
        local status = ns:BarStatus(bar)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns:BarLabel(bar), 1, 1, 1)
        GameTooltip:AddLine(#bar.entries .. " entries, opens " .. bar.direction:lower(), nil, nil, nil, true)
        if status == "placed" then
            GameTooltip:AddLine("On your action bar.", 0.4, 1, 0.4)
        elseif status == "unplaced" then
            GameTooltip:AddLine("Not on a visible action bar.", 1, 0.82, 0.25)
        elseif status == "nested" then
            local names = {}
            for _, parent in ipairs(ns:BarParents(bar)) do names[#names + 1] = ns:BarLabel(parent) end
            GameTooltip:AddLine("Inside " .. table.concat(names, ", ") .. ".", 0.4, 1, 0.4, true)
        else
            GameTooltip:AddLine("Macro not created on this character yet.", 1, 0.4, 0.3)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Drag onto an action bar to place the macro.", 0.5, 0.8, 1, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)

    frame.listButtons[i] = b
    return b
end

---------------------------------------------------------------------------
-- Entry grid slot
---------------------------------------------------------------------------

local function CreateSlot(parent, i)
    local s = CreateFrame("Button", nil, parent)
    s:SetSize(SLOT, SLOT)
    local col, row = (i - 1) % GRID_COLS, math.floor((i - 1) / GRID_COLS)
    s:SetPoint("TOPLEFT", 3 + col * (SLOT + SLOT_GAP), -(3 + row * (SLOT + SLOT_GAP)))

    s.bg = s:CreateTexture(nil, "BACKGROUND")
    s.bg:SetAllPoints()
    s.bg:SetColorTexture(1, 1, 1, 0.06)

    s.icon = s:CreateTexture(nil, "ARTWORK")
    s.icon:SetAllPoints()
    s.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    s.num = s:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    s.num:SetPoint("TOPLEFT", 2, -2)

    -- the popup button's key, with Keys checked (same text as on the popup, see ApplyKeys)
    s.key = s:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
    s.key:SetPoint("TOPRIGHT", -2, -2)

    -- "+" in the first free slot
    s.plus = s:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
    s.plus:SetPoint("CENTER")
    s.plus:SetText("+")

    -- gold frame on the button entry: it sets the macro's icon
    AddBorder(s, 0, 0, 0, 0)

    s.dropMark = s:CreateTexture(nil, "OVERLAY")
    s.dropMark:SetPoint("TOPLEFT", -2, 0)
    s.dropMark:SetPoint("BOTTOMLEFT", -2, 0)
    s.dropMark:SetWidth(3)
    s.dropMark:SetColorTexture(1, 0.82, 0, 1)
    s.dropMark:Hide()

    s:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    s.index = i
    s:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    s:RegisterForDrag("LeftButton")

    s:SetScript("OnReceiveDrag", function(self) ns:ConfigDrop(self.index) end)
    s:SetScript("OnDragStart", StartSlotDrag)
    s:SetScript("OnDragStop", StopSlotDrag)
    s:SetScript("OnMouseDown", function(self, button)
        if keyMode and MOUSE_KEYS[button] then SetSlotKey(self, WithModifiers(MOUSE_KEYS[button])) end
    end)
    s:SetScript("OnClick", function(self, button)
        if keyMode then
            if button == "RightButton" then SetSlotKey(self, nil) end
            return
        end
        if GetCursorInfo() then
            ns:ConfigDrop(self.index)
            return
        end
        local bar = SelectedBar()
        if not bar or not bar.entries[self.index] then return end
        if button == "RightButton" then
            ns:RemoveEntry(bar, self.index)
        elseif IsControlKeyDown() then
            ns:SetButtonEntry(bar, self.index)
        elseif IsShiftKeyDown() then
            ns:MoveEntryTo(bar, self.index, 1)
        end
    end)
    s:SetScript("OnEnter", function(self)
        local bar = SelectedBar()
        local e = bar and bar.entries[self.index]
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if keyMode then
            local key = ns:PopupKeys()[self.index]
            local name = key and (GetBindingText and GetBindingText(key) or key) or "no key"
            GameTooltip:SetText(("Button %d: %s"):format(self.index, name), 1, 1, 1)
            GameTooltip:AddLine("Press a key to set it. Right-click: no key.", nil, nil, nil, true)
            GameTooltip:Show()
            return
        end
        if not e then
            GameTooltip:SetText("Empty slot", 1, 1, 1)
            GameTooltip:AddLine("Drop a spell, item, toy, mount, macro, equipment set, transmog outfit or another bar here.", nil, nil, nil, true)
            GameTooltip:Show()
            return
        end
        ns:SetEntryTooltip(GameTooltip, e)
        GameTooltip:AddLine(" ")
        local _, buttonIndex = ns:ButtonEntry(bar)
        local isButton = self.index == buttonIndex and not bar.icon
        if isButton then
            GameTooltip:AddLine(bar.buttonEntry and "Sets the button's icon, cooldown and tooltip."
                or "First entry: sets the button's icon, cooldown and tooltip.", 1, 0.82, 0, true)
        end
        GameTooltip:AddLine("Drag: move to another slot", 0.5, 0.8, 1)
        if not isButton then
            GameTooltip:AddLine("Ctrl-click: use for the button's icon", 0.5, 0.8, 1)
        elseif bar.buttonEntry then
            GameTooltip:AddLine("Ctrl-click: go back to the first entry", 0.5, 0.8, 1)
        end
        if self.index > 1 then
            GameTooltip:AddLine("Shift-click: make first", 0.5, 0.8, 1)
        end
        GameTooltip:AddLine("Right-click: remove", 0.5, 0.8, 1)
        GameTooltip:Show()
    end)
    s:SetScript("OnLeave", GameTooltip_Hide)
    return s
end

---------------------------------------------------------------------------
-- Outfits menu: this character's transmog outfits and equipment sets, to add without dragging
---------------------------------------------------------------------------

local ENTRY_ICON = "|T%s:16:16:0:0:64:64:5:59:5:59|t %s"

local function OpenGearMenu(owner)
    if not SelectedBar() or not ns:CheckCombat() then return end
    if not (MenuUtil and MenuUtil.CreateContextMenu) then
        ns:Notify("Drag an outfit or equipment set onto the grid, or type its name.", "info")
        return
    end
    local outfits, sets, canList = ns:GearMenuItems()
    MenuUtil.CreateContextMenu(owner, function(_, root)
        local function Note(text)
            root:CreateButton("|cff808080" .. text .. "|r", function() end):SetEnabled(false)
        end
        local function Add(item)
            local cb = root:CreateCheckbox(ENTRY_ICON:format(item.icon or ns.QUESTION_ICON, item.name),
                function()
                    local bar = SelectedBar()
                    return bar ~= nil and ns:FindEntry(bar, item.entry) ~= nil
                end,
                function() ns:ToggleEntry(SelectedBar(), item.entry) end)
            if item.disabled then cb:SetEnabled(false) end
        end

        root:CreateTitle("Transmog outfits")
        if not canList then
            Note("Drag outfits in from a transmogrifier or your action bar.")
        else
            if #outfits == 0 then Note("This character has no outfits.") end
            for _, item in ipairs(outfits) do Add(item) end
        end
        root:CreateDivider()
        root:CreateTitle("Equipment sets")
        if #sets == 0 then Note("This character has no equipment sets.") end
        for _, item in ipairs(sets) do Add(item) end
    end)
end

---------------------------------------------------------------------------
-- Icon search panel (Change... and the icon slot): find an icon by name (see IconSearch.lua)
---------------------------------------------------------------------------

local SEARCH_COLS, SEARCH_ROWS, SEARCH_SIZE, SEARCH_GAP = 10, 6, 34, 5
local search

local function CloseIconSearch()
    if search then search:Hide() end
end

local function PickSearchResult(item)
    local bar = SelectedBar()
    if not bar or not item then return end
    local index = item.entry and ns:FindEntry(bar, item.entry)
    if index then
        ns:SetButtonEntry(bar, index, true) -- on the bar: also show its cooldown
    else
        ns:SetBarIcon(bar, item.icon)
    end
    CloseIconSearch()
end

local function UpdateIconSearch()
    if not search.index then return end
    local text = strtrim(search.box:GetText() or "")
    local results, total = ns:SearchIcons(search.index, text, #search.buttons)
    local shown = #results
    for i, b in ipairs(search.buttons) do
        b.item = results[i]
        if b.item then
            b.icon:SetTexture(b.item.icon)
            b:Show()
        else
            b:Hide()
        end
    end

    local scanned, progress, spellIcons = ns:SpellScanProgress()
    local msg, font = nil, "GameFontNormalSmall"
    if not scanned then
        msg = ("Reading all spells in the game: %d%%. More results appear as it goes."):format(progress * 100)
    elseif text == "" then
        msg = ("Showing your own spells, items, toys and mounts. Type to search every spell and mount in the "
            .. "game (%d icons), or an item or icon ID."):format(spellIcons)
    else
        font = "GameFontDisableSmall"
        if total <= 0 then
            msg = "Nothing found. Try a spell or item ID, or an icon file name."
        elseif total > shown then
            msg = ("Showing %d of %d. Type more to narrow it down."):format(shown, total)
        else
            msg = total == 1 and "1 icon" or (total .. " icons")
        end
    end
    search.footer:SetFontObject(font)
    search.footer:SetText(msg)
end

local function CreateIconSearch()
    search = CreateFrame("Frame", nil, frame)
    local gridW = SEARCH_COLS * (SEARCH_SIZE + SEARCH_GAP) - SEARCH_GAP
    local gridH = SEARCH_ROWS * (SEARCH_SIZE + SEARCH_GAP) - SEARCH_GAP
    search:SetSize(gridW + 20, gridH + 106) -- room for a two-line footer
    search:SetPoint("TOPLEFT", frame.iconWell, "BOTTOMLEFT", -66, -6) -- left edge of the editor's right side
    search:SetFrameLevel(frame:GetFrameLevel() + 100)
    search:EnableMouse(true) -- clicks don't go through to the editor underneath
    local bg = search:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.05, 0.05, 0.07, 0.97)
    AddBorder(search, 1, 0.82, 0, 0.5)

    CreateLabel(search, "Choose an icon", "GameFontNormal"):SetPoint("TOPLEFT", 10, -10)
    local close = CreateFrame("Button", nil, search, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", CloseIconSearch)

    -- while all spells are being read (the first time the search opens), show the progress and
    -- refresh the results now and then, and once more when it's done
    local lastRefresh = 0
    ns.OnSpellScanProgress = function()
        if not search:IsShown() then return end
        local done = ns:SpellScanProgress()
        if done or GetTime() - lastRefresh > 0.2 then
            lastRefresh = GetTime()
            UpdateIconSearch()
        end
    end

    local box = CreateEditBox(search, 250)
    box:SetPoint("TOPLEFT", 16, -34)
    AddPlaceholder(box, "Spell, mount, item or toy name, or an ID")
    box:HookScript("OnTextChanged", UpdateIconSearch) -- SetScript would drop the placeholder's hook
    box:SetScript("OnEscapePressed", CloseIconSearch)
    box:SetScript("OnEnterPressed", function() PickSearchResult(search.buttons[1].item) end)
    search.box = box

    local browse = CreateButton(search, "All icons...", 110)
    browse:SetPoint("LEFT", box, "RIGHT", 10, 0)
    browse:SetScript("OnClick", function()
        local bar = SelectedBar()
        CloseIconSearch()
        if bar then ns:ChooseBarIcon(bar) end
    end)
    SetTooltip(browse, "All icons", "Blizzard's icon picker: every icon, no search.")

    search.buttons = {}
    for i = 1, SEARCH_COLS * SEARCH_ROWS do
        local b = CreateFrame("Button", nil, search)
        b:SetSize(SEARCH_SIZE, SEARCH_SIZE)
        local col, row = (i - 1) % SEARCH_COLS, math.floor((i - 1) / SEARCH_COLS)
        b:SetPoint("TOPLEFT", 10 + col * (SEARCH_SIZE + SEARCH_GAP), -64 - row * (SEARCH_SIZE + SEARCH_GAP))
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetAllPoints()
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
        b:SetScript("OnClick", function(self) PickSearchResult(self.item) end)
        b:SetScript("OnEnter", function(self)
            local item = self.item
            if not item then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(item.name, 1, 1, 1)
            GameTooltip:AddLine(item.source, 0.6, 0.6, 0.6)
            if item.entry then
                GameTooltip:AddLine("Click: use this entry. The button also shows its cooldown.", 0.5, 0.8, 1, true)
            else
                GameTooltip:AddLine("Click: use this icon", 0.5, 0.8, 1)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", GameTooltip_Hide)
        search.buttons[i] = b
    end

    search.footer = CreateLabel(search, "", "GameFontDisableSmall")
    search.footer:SetPoint("TOPLEFT", 10, -64 - gridH - 8)
    search.footer:SetPoint("RIGHT", search, "RIGHT", -10, 0)
    search.footer:SetWordWrap(true)

    search:SetScript("OnHide", function(self) self.index = nil end) -- the next open collects again
    frame:HookScript("OnHide", CloseIconSearch)
end

-- Open (or close) the icon search panel for the selected bar.
function ns:ToggleIconSearch()
    if search and search:IsShown() then
        CloseIconSearch()
        return
    end
    local bar = SelectedBar()
    if not bar or not self:CheckCombat() then return end
    if not search then CreateIconSearch() end
    search.barId = bar.id
    search.index = self:BuildIconIndex(bar)
    self:StartSpellScan()
    search:Show()
    search.box:SetText("")
    search.box:SetFocus()
    UpdateIconSearch()
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------

local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    ns.db.window = { point = point, relPoint = relPoint, x = x, y = y }
end

local function RestorePosition()
    local w = ns.db.window
    frame:ClearAllPoints()
    if w and w.point then
        frame:SetPoint(w.point, UIParent, w.relPoint or w.point, w.x or 0, w.y or 0)
    else
        frame:SetPoint("CENTER")
    end
end

local HELP_LINES = {
    "1. Create a bar and give it a name (this is also the macro name).",
    "2. Drag spells, items, toys, mounts, macros, equipment sets or outfits into the grid.",
    "3. Drag the macro icon (or the bar in the list) onto an action bar.",
    "4. Click that action button to open the popup. Click again, press Escape, or click elsewhere to close it.",
    " ",
    "The popup works in combat. Bars can only be edited out of combat.",
}

function ns:CreateConfig()
    if frame then return frame end

    frame = CreateFrame("Frame", "ForeverMacroDropdownConfig", UIParent, "BasicFrameTemplateWithInset")
    frame:SetSize(WIDTH, HEIGHT)
    -- Same layer as Blizzard's windows (spellbook, macro window, ...), so they don't open behind it.
    -- Toplevel: whichever of them was clicked last comes to the front.
    frame:SetFrameStrata("MEDIUM")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        -- Dragging a docked editor detaches it until it closes (for screens too narrow to fit everything).
        if self.docked then
            self.userMoved = true
            self.docked = false
        end
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        SavePosition()
    end)
    frame:SetScript("OnShow", function()
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN or 839)
        frame.hiddenForPicker = false -- reopened (e.g. /fbar) while the icon picker is up: it's a normal open again
        ns:ApplyDock()
        ns:SetEditMode(true) -- open popups stay open while editing
        ns:RefreshConfig()
        ns:CheckWhatsNew() -- first open after an update: what changed
    end)
    frame:SetScript("OnHide", function(self)
        StopSlotDrag()
        -- only stepping aside for the macro icon picker: keep editing mode and the macro window
        if self.hiddenForPicker then return end
        PlaySound(SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE or 840)
        self.userMoved = false -- docks again next time
        ns:SetEditMode(false)
        -- the two windows belong together: if we opened the macro window, close it with the editor
        if ns.openedMacroWindow then
            ns.openedMacroWindow = false
            local mf = _G.MacroFrame
            if mf and mf:IsShown() then HideUIPanel(mf) end
        end
    end)
    frame:Hide()
    RestorePosition()
    tinsert(UISpecialFrames, frame:GetName()) -- close with Escape

    -- title bar: icon, title, version, combat indicator, help
    local titleIcon = frame:CreateTexture(nil, "OVERLAY")
    titleIcon:SetSize(16, 16)
    titleIcon:SetPoint("TOPLEFT", 8, -4)
    titleIcon:SetTexture(ns.ADDON_ICON)
    local titleText = ns.TITLE .. (ns.VERSION ~= "" and ("  |cff808080v" .. ns.VERSION .. "|r") or "")
    if frame.TitleText then
        frame.TitleText:SetText(titleText)
    else
        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", 0, -5)
        title:SetText(titleText)
    end

    frame.combatText = CreateLabel(frame, "|cffff4040In combat - editing paused|r", "GameFontNormalSmall")
    frame.combatText:SetPoint("TOPLEFT", titleIcon, "TOPRIGHT", 6, -2)

    local help = CreateFrame("Button", nil, frame)
    help:SetSize(18, 18)
    help:SetPoint("TOPRIGHT", -28, -3)
    help:SetNormalFontObject("GameFontNormal")
    help:SetHighlightFontObject("GameFontHighlight")
    help:SetText("?")
    help:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMLEFT")
        GameTooltip:SetText("How to use", 1, 1, 1)
        for _, line in ipairs(HELP_LINES) do GameTooltip:AddLine(line, nil, nil, nil, true) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("/fbar new <name>, /fbar list, /fbar scan, /fbar minimap, /fbar settings", 0.5, 0.8, 1, true)
        GameTooltip:Show()
    end)
    help:SetScript("OnLeave", GameTooltip_Hide)

    -------------------------------------------------------------- left side
    CreateLabel(frame, "Bars"):SetPoint("TOPLEFT", 16, -34)

    local scroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -52)
    scroll:SetSize(LIST_W, 436)
    local child = CreateFrame("Frame", nil, scroll)
    child:SetSize(LIST_W, 1)
    scroll:SetScrollChild(child)
    frame.listChild = child
    frame.listButtons = {}

    frame.listEmpty = CreateLabel(frame, "No bars yet.\nCreate one below.", "GameFontDisableSmall")
    frame.listEmpty:SetPoint("TOP", scroll, "TOP", 0, -20)
    frame.listEmpty:SetJustifyH("CENTER")

    CreateLabel(frame, "New bar", "GameFontNormalSmall"):SetPoint("TOPLEFT", 16, -498)
    local newBox = CreateEditBox(frame, 112)
    newBox:SetPoint("TOPLEFT", 22, -514)
    newBox:SetMaxLetters(ns.MAX_NAME)
    AddPlaceholder(newBox, "Name (max " .. ns.MAX_NAME .. ")")
    frame.newBox = newBox
    local newBtn = CreateButton(frame, "Create", 64)
    newBtn:SetPoint("LEFT", newBox, "RIGHT", 6, 0)
    local function DoCreate()
        local bar = ns:CreateBar(newBox:GetText())
        if bar then
            newBox:SetText("")
            newBox:ClearFocus()
            ns.selectedBarId = bar.id
            ns:Notify("Created \"" .. bar.name .. "\". Now drag spells or items into the grid.", "ok")
            ns:RefreshConfig()
        end
    end
    newBtn:SetScript("OnClick", DoCreate)
    newBox:SetScript("OnEnterPressed", DoCreate)
    SetTooltip(newBox, "New bar", "Type a name and press Enter. Empty: no name on the button.")
    SetTooltip(newBtn, "Create", "Creates the bar and its macro.")

    frame.minimapCheck = CreateCheck(frame, "Minimap button", function(on) ns:SetMinimapShown(on) end)
    frame.minimapCheck:SetPoint("BOTTOMLEFT", 12, 8)
    frame.minimapCheck.label:SetFontObject("GameFontHighlightSmall")
    frame.minimapCheck:SetHitRectInsets(0, -(frame.minimapCheck.label:GetStringWidth() + 4), 0, 0)
    SetTooltip(frame.minimapCheck, "Minimap button", "Show a minimap button that opens this window.")

    local divider = frame:CreateTexture(nil, "ARTWORK")
    divider:SetColorTexture(1, 1, 1, 0.1)
    divider:SetWidth(1)
    divider:SetPoint("TOPLEFT", 214, -30)
    divider:SetPoint("BOTTOMLEFT", 214, 10)

    -------------------------------------------------------------- right side
    local right = CreateFrame("Frame", nil, frame)
    right:SetPoint("TOPLEFT", 228, -30)
    right:SetPoint("BOTTOMRIGHT", -14, 12)
    frame.right = right

    -- welcome / empty state
    local empty = CreateFrame("Frame", nil, frame)
    empty:SetAllPoints(right)
    frame.empty = empty
    local welcomeIcon = empty:CreateTexture(nil, "ARTWORK")
    welcomeIcon:SetSize(64, 64)
    welcomeIcon:SetPoint("TOP", 0, -40)
    welcomeIcon:SetTexture(ns.ADDON_ICON)
    local welcome = CreateLabel(empty, "Welcome to " .. ns.TITLE, "GameFontNormalLarge")
    welcome:SetPoint("TOP", welcomeIcon, "BOTTOM", 0, -12)
    local steps = CreateLabel(empty, table.concat(HELP_LINES, "\n"), "GameFontHighlight")
    steps:SetPoint("TOP", welcome, "BOTTOM", 0, -16)
    steps:SetWidth(340)
    steps:SetSpacing(4)
    local startBtn = CreateButton(empty, "Create your first bar", 170)
    startBtn:SetPoint("TOP", steps, "BOTTOM", 0, -20)
    startBtn:SetScript("OnClick", function() newBox:SetFocus() end)
    SetTooltip(startBtn, "Create your first bar", "Type a name in the New bar box, bottom left.")

    -- header: draggable macro icon + name + status
    local macroBtn = CreateFrame("Button", nil, right)
    macroBtn:SetSize(44, 44)
    macroBtn:SetPoint("TOPLEFT", 0, -4)
    macroBtn.icon = macroBtn:CreateTexture(nil, "ARTWORK")
    macroBtn.icon:SetAllPoints()
    macroBtn.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local mbBorder = macroBtn:CreateTexture(nil, "OVERLAY")
    mbBorder:SetTexture("Interface\\Buttons\\UI-Quickslot2")
    mbBorder:SetSize(78, 78)
    mbBorder:SetPoint("CENTER", 0, -1)
    macroBtn.border = mbBorder
    macroBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    macroBtn:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    macroBtn:RegisterForDrag("LeftButton")
    local function Pickup()
        local bar = SelectedBar()
        if bar then ns:PickupBarMacro(bar) end
    end
    macroBtn:SetScript("OnDragStart", Pickup)
    -- holding something: use its icon (picking up the macro would swap it onto the cursor)
    macroBtn:SetScript("OnReceiveDrag", function() ns:IconDrop() end)
    macroBtn:SetScript("OnClick", function()
        if GetCursorInfo() then ns:IconDrop() else Pickup() end
    end)
    SetTooltip(macroBtn, "Macro", "Drag or click: pick up the macro for your action bar.", "Drop something here to use its icon.")
    frame.macroBtn = macroBtn

    local nameBox = CreateEditBox(right, 150)
    nameBox:SetPoint("TOPLEFT", macroBtn, "TOPRIGHT", 16, -2)
    nameBox:SetMaxLetters(ns.MAX_NAME)
    nameBox:SetFontObject("GameFontHighlightLarge")
    frame.nameBox = nameBox
    SetTooltip(nameBox, "Name", "Also the macro's name. Edit and press Enter. Empty: no name on the button.")
    local renameBtn = CreateButton(right, "Rename", 70)
    renameBtn:SetPoint("LEFT", nameBox, "RIGHT", 6, 0)
    local function DoRename()
        local bar = SelectedBar()
        if bar and ns:RenameBar(bar, nameBox:GetText()) then nameBox:ClearFocus() end
        ns:RefreshConfig()
    end
    renameBtn:SetScript("OnClick", DoRename)
    nameBox:SetScript("OnEnterPressed", DoRename)
    nameBox:SetScript("OnEscapePressed", function(self)
        local bar = SelectedBar()
        if bar then self:SetText(bar.name) end
        self:ClearFocus()
    end)
    renameBtn:SetMotionScriptsWhileDisabled(true)
    SetTooltip(renameBtn, "Rename", "Renames the bar and its macro.")

    frame.status = CreateLabel(right, "", "GameFontHighlightSmall")
    frame.status:SetPoint("TOPLEFT", macroBtn, "TOPRIGHT", 12, -26)
    frame.status:SetPoint("RIGHT", right, "RIGHT", 0, 0)
    frame.status:SetWordWrap(true)

    -- action button section: the macro's icon and tooltip
    CreateHeader(right, "Action button", -62)

    CreateLabel(right, "Icon", "GameFontHighlight"):SetPoint("TOPLEFT", 0, -88)
    -- icon slot: shows the button's icon and takes drops
    local well = CreateFrame("Button", nil, right)
    well:SetSize(22, 22)
    well:SetPoint("TOPLEFT", 66, -84)
    well.icon = well:CreateTexture(nil, "ARTWORK")
    well.icon:SetAllPoints()
    well.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    AddBorder(well, 0, 0, 0, 0.6)
    well:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    well:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    well:SetMotionScriptsWhileDisabled(true)
    well:SetScript("OnReceiveDrag", function() ns:IconDrop() end)
    well:SetScript("OnClick", function(_, button)
        if GetCursorInfo() then ns:IconDrop() return end
        local bar = SelectedBar()
        if not bar then return end
        if button == "RightButton" then ns:SetBarIcon(bar, nil) else ns:ToggleIconSearch() end
    end)
    SetTooltip(well, "Button icon", "Drop something here to use its icon.", "Click: search. Right-click: reset.")
    frame.iconWell = well

    local iconBtn = CreateButton(right, "Change...", 80)
    iconBtn:SetPoint("LEFT", well, "RIGHT", 6, 0)
    iconBtn:SetScript("OnClick", function() ns:ToggleIconSearch() end)
    iconBtn:SetMotionScriptsWhileDisabled(true)
    SetTooltip(iconBtn, "Change icon", "Search icons by name or ID.")
    local iconReset = CreateButton(right, "Reset", 60)
    iconReset:SetPoint("LEFT", iconBtn, "RIGHT", 4, 0)
    iconReset:SetScript("OnClick", function()
        local bar = SelectedBar()
        if bar then ns:SetBarIcon(bar, nil) end
    end)
    iconReset:SetMotionScriptsWhileDisabled(true)
    SetTooltip(iconReset, "Reset icon", "Back to the first entry's icon and cooldown.")
    frame.iconReset = iconReset
    frame.iconState = CreateLabel(right, "", "GameFontDisableSmall")
    frame.iconState:SetPoint("LEFT", iconReset, "RIGHT", 8, 0)
    frame.iconState:SetPoint("RIGHT", right, "RIGHT")
    frame.iconState:SetWordWrap(false)

    CreateLabel(right, "Tooltip", "GameFontHighlight"):SetPoint("TOPLEFT", 0, -114)
    local tipBox = CreateEditBox(right, 344)
    tipBox:SetPoint("TOPLEFT", 66, -110)
    tipBox:SetMaxLetters(80)
    AddPlaceholder(tipBox, "Blank: the entry's tooltip")
    -- remember which bar is being edited, in case another bar is selected before the text is committed
    tipBox:HookScript("OnEditFocusGained", function(self) self.barId = ns.selectedBarId end)
    tipBox:HookScript("OnEditFocusLost", function(self)
        local bar = ns:GetBar(self.barId or ns.selectedBarId or 0)
        self.barId = nil
        if bar then ns:SetBarTooltip(bar, self:GetText()) end
        ns:RefreshConfig()
    end)
    tipBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    tipBox:SetScript("OnEscapePressed", function(self)
        local bar = ns:GetBar(self.barId or ns.selectedBarId or 0)
        self:SetText(bar and bar.tooltip or "")
        self:ClearFocus()
    end)
    SetTooltip(tipBox, "Tooltip", "Text shown when hovering the action button.", "Blank: the gold-framed entry's tooltip.")
    frame.tooltipBox = tipBox

    -- layout section
    CreateHeader(right, "Popup", -136)

    CreateLabel(right, "Opens", "GameFontHighlight"):SetPoint("TOPLEFT", 0, -162)
    frame.dirButtons = {}
    local prev
    for _, d in ipairs({ { "UP", "Up" }, { "DOWN", "Down" }, { "LEFT", "Left" }, { "RIGHT", "Right" } }) do
        local b = CreateSegment(right, d[2], 52)
        if prev then b:SetPoint("LEFT", prev, "RIGHT", 2, 0) else b:SetPoint("TOPLEFT", 60, -158) end
        b:SetScript("OnClick", function() SetOption("direction", d[1]) ns:RefreshConfig() end)
        SetTooltip(b, "Opens " .. d[2]:lower(), "Which way the popup opens from its button.")
        frame.dirButtons[d[1]] = b
        prev = b
    end

    frame.spacingBox = CreateStepper(right, 0, 20, function(v) SetOption("spacing", v) end)
    frame.spacingBox:SetPoint("TOPRIGHT", -26, -159)
    local spacingLabel = CreateLabel(right, "Spacing", "GameFontHighlight")
    spacingLabel:SetPoint("RIGHT", frame.spacingBox.minus, "LEFT", -8, 0)
    SetTooltip(frame.spacingBox, "Spacing", "Gap between buttons, in pixels.")

    frame.closeCheck = CreateCheck(right, "Close after use", function(on) SetOption("closeOnUse", on) end)
    frame.closeCheck:SetPoint("TOPLEFT", -4, -186)
    SetTooltip(frame.closeCheck, "Close after use", "Close the popup after using a button.")

    frame.bgCheck = CreateCheck(right, "Background", function(on) SetOption("showBackground", on) end)
    frame.bgCheck:SetPoint("TOPLEFT", 136, -186)
    SetTooltip(frame.bgCheck, "Background", "Dark backdrop behind the popup.")

    frame.hideBox = CreateStepper(right, 0, 30, function(v) SetOption("autoHide", v) end)
    frame.hideBox:SetPoint("TOPRIGHT", -26, -187)
    local hideLabel = CreateLabel(right, "Auto-hide (s)", "GameFontHighlight")
    hideLabel:SetPoint("RIGHT", frame.hideBox.minus, "LEFT", -8, 0)
    SetTooltip(frame.hideBox, "Auto-hide", "Close after the mouse is away this many seconds. 0: never.")

    frame.charCheck = CreateCheck(right, "Character only", function(on)
        local bar = SelectedBar()
        if bar then ns:SetBarScope(bar, on) end
    end)
    frame.charCheck:SetPoint("TOPLEFT", -4, -212)

    frame.numCheck = CreateCheck(right, "Keys", function(on)
        local bar = SelectedBar()
        if bar then ns:SetNumberKeys(bar, on) end
    end)
    frame.numCheck:SetPoint("TOPLEFT", 136, -212)
    SetTooltip(frame.numCheck, "Keys",
        "On: the button's key opens the popup, and your keys pick from it.",
        "Off: the button's key uses the gold-framed entry.")

    -- key mode for the key list, one for all bars (see SetKeyMode)
    local keysBtn = CreateButton(right, "Set...", 56)
    keysBtn:SetPoint("LEFT", frame.numCheck.label, "RIGHT", 6, 0)
    keysBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    keysBtn:SetScript("OnClick", function(_, button)
        if not ns:CheckCombat() then return end
        if button == "RightButton" then ns:ResetPopupKeys() else SetKeyMode(not keyMode) end
    end)
    keysBtn:SetMotionScriptsWhileDisabled(true)
    SetTooltip(keysBtn, "Set keys", "Hover a slot in Contents and press a key.", "Right-click: back to 1-0.")
    frame.keysBtn = keysBtn

    -- catches keys in key mode (keyboard is only on then)
    local catcher = CreateFrame("Frame", nil, frame)
    catcher:EnableKeyboard(false)
    catcher:SetScript("OnKeyDown", KeyCatcher_OnKeyDown)
    catcher:RegisterEvent("PLAYER_REGEN_DISABLED")
    catcher:SetScript("OnEvent", function() if keyMode then SetKeyMode(false) end end)
    catcher:SetScript("OnHide", function() if keyMode then SetKeyMode(false) end end)
    frame.keyCatcher = catcher

    frame.linesBox = CreateStepper(right, 1, 12, function(v) SetOption("lines", v) end)
    frame.linesBox:SetPoint("TOPRIGHT", -26, -213)
    frame.linesLabel = CreateLabel(right, "Columns", "GameFontHighlight")
    frame.linesLabel:SetPoint("RIGHT", frame.linesBox.minus, "LEFT", -8, 0)
    local function LinesTooltip(self)
        local bar = SelectedBar()
        local horizontal = bar and (bar.direction == "LEFT" or bar.direction == "RIGHT")
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(horizontal and "Rows" or "Columns", 1, 1, 1)
        GameTooltip:AddLine(("How many %s the popup has. 1: a single line."):format(horizontal and "rows" or "columns"),
            nil, nil, nil, true)
        GameTooltip:Show()
    end
    for _, w in ipairs({ frame.linesBox, frame.linesBox.minus, frame.linesBox.plus }) do
        w:HookScript("OnEnter", LinesTooltip)
        w:HookScript("OnLeave", GameTooltip_Hide)
    end
    SetTooltip(frame.charCheck, "Character only", "Only on this character. Off: on all your characters.")

    frame.countCheck = CreateCheck(right, "Hide count", function(on) SetOption("hideCount", on) end)
    frame.countCheck:SetPoint("TOPLEFT", -4, -238)
    SetTooltip(frame.countCheck, "Hide count", "Hide the item or reagent count on the action button.")

    -- contents section
    frame.contentsHeader = CreateHeader(right, "Contents", -272)
    local hint = CreateLabel(right, GRID_HINT, "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 0, -290)
    hint:SetPoint("RIGHT", right, "RIGHT")
    hint:SetWordWrap(false) -- a second line would run into the grid
    frame.gridHint = hint

    local grid = CreateFrame("Button", nil, right)
    grid:SetPoint("TOPLEFT", 0, -310)
    grid:SetSize(GRID_COLS * (SLOT + SLOT_GAP) + 2, 3 * (SLOT + SLOT_GAP) + 2)
    grid.bg = grid:CreateTexture(nil, "BACKGROUND")
    grid.bg:SetAllPoints()
    grid.bg:SetColorTexture(0, 0, 0, 0.3)
    AddBorder(grid, 1, 1, 1, 0.15)
    grid.dropText = CreateLabel(grid, "Drop here to add it", "GameFontNormalSmall")
    grid.dropText:SetPoint("TOPLEFT", hint, "TOPLEFT") -- replaces the hint while dragging
    grid.dropText:Hide()
    grid:SetScript("OnReceiveDrag", function() ns:ConfigDrop() end)
    grid:SetScript("OnMouseUp", function() ns:ConfigDrop() end)
    frame.grid = grid
    frame.slots = {}
    for i = 1, ns.MAX_ENTRIES do frame.slots[i] = CreateSlot(grid, i) end

    -- add by text
    local addBox = CreateEditBox(right, 160)
    addBox:SetPoint("TOPLEFT", 6, -454)
    AddPlaceholder(addBox, "Name, ID, or shift-click a link")
    frame.addBox = addBox
    local function Adder(kind)
        return function()
            local bar = SelectedBar()
            if not bar then return end
            local entry, err = ns:EntryFromText(kind, addBox:GetText())
            if entry then
                if ns:AddEntry(bar, entry) then addBox:SetText("") end
            else
                ns:Notify(err)
            end
        end
    end
    addBox:SetScript("OnEnterPressed", Adder("auto"))
    SetTooltip(addBox, "Add by name or ID", "Enter: add the first match. Or use a button to pick the kind.")
    local addSpell = CreateButton(right, "Spell", 52)
    addSpell:SetPoint("LEFT", addBox, "RIGHT", 8, 0)
    addSpell:SetScript("OnClick", Adder("spell"))
    local addItem = CreateButton(right, "Item", 52)
    addItem:SetPoint("LEFT", addSpell, "RIGHT", 4, 0)
    addItem:SetScript("OnClick", Adder("item"))
    local addMacro = CreateButton(right, "Macro", 52)
    addMacro:SetPoint("LEFT", addItem, "RIGHT", 4, 0)
    addMacro:SetScript("OnClick", Adder("macro"))
    SetTooltip(addSpell, "Add spell", "Adds the spell or pet command in the box.")
    SetTooltip(addItem, "Add item", "Adds the item or toy in the box. An ID or link works best.")
    SetTooltip(addMacro, "Add macro", "Adds the macro or bar in the box.")
    local addGear = CreateButton(right, "Outfits", 66)
    addGear:SetPoint("LEFT", addMacro, "RIGHT", 4, 0)
    addGear:SetScript("OnClick", function(self) OpenGearMenu(self) end)
    addGear:SetMotionScriptsWhileDisabled(true)
    SetTooltip(addGear, "Outfits", "Add or remove this character's outfits and equipment sets.")

    -- feedback line
    frame.feedback = CreateLabel(right, "", "GameFontHighlightSmall")
    frame.feedback:SetPoint("TOPLEFT", 0, -482)
    frame.feedback:SetPoint("RIGHT", right, "RIGHT")
    frame.feedback:SetWordWrap(true)

    -- bottom buttons
    local pickup = CreateButton(right, "Pick Up Macro", 112)
    pickup:SetPoint("BOTTOMLEFT", 0, 4)
    pickup:SetScript("OnClick", Pickup)
    SetTooltip(pickup, "Pick Up Macro", "Put the macro on your cursor, for an action bar.")
    local preview = CreateButton(right, "Show Popup", 96)
    ns.previewButton = preview
    frame.previewBtn = preview
    preview:SetPoint("LEFT", pickup, "RIGHT", 4, 0)
    preview:SetScript("OnClick", function()
        local bar = SelectedBar()
        if bar then ns:PreviewBar(bar) end
    end)
    SetTooltip(preview, "Show / Hide Popup", "Opens the popup, to see your changes.")
    local dup = CreateButton(right, "Duplicate", 80)
    dup:SetPoint("LEFT", preview, "RIGHT", 4, 0)
    dup:SetScript("OnClick", function()
        local bar = SelectedBar()
        local copy = bar and ns:DuplicateBar(bar)
        if copy then
            ns.selectedBarId = copy.id
            ns:RefreshConfig()
        end
    end)
    SetTooltip(dup, "Duplicate", "Copies this bar.")
    local delete = CreateButton(right, "Delete", 80)
    delete:SetPoint("BOTTOMRIGHT", 0, 4)
    delete:SetScript("OnClick", function()
        local bar = SelectedBar()
        if not bar then return end
        if IsControlKeyDown() then
            ns:DeleteBarNow(bar.id) -- no confirmation
        else
            StaticPopup_Show("FMD_DELETE_BAR", ns:BarLabel(bar), nil, bar.id)
        end
    end)
    SetTooltip(delete, "Delete", "Deletes this bar and its macro.", "Ctrl-click: no confirmation.")
    frame.editButtons = { renameBtn, well, iconBtn, iconReset, addSpell, addItem, addMacro, addGear, pickup, preview, dup, delete, newBtn, frame.keysBtn }

    -- cursor highlight for the grid
    local cursorWatcher = CreateFrame("Frame", nil, frame)
    pcall(cursorWatcher.RegisterEvent, cursorWatcher, "CURSOR_CHANGED")
    pcall(cursorWatcher.RegisterEvent, cursorWatcher, "CURSOR_UPDATE")
    cursorWatcher:SetScript("OnEvent", UpdateDropHint)

    return frame
end

-- Delete a bar from the editor, and say so.
function ns:DeleteBarNow(id)
    local bar = self:GetBar(id)
    local label = bar and self:BarLabel(bar)
    self:DeleteBar(id)
    if label and not self:GetBar(id) then self:Notify("Deleted \"" .. label .. "\".", "info") end
end

StaticPopupDialogs["FMD_DELETE_BAR"] = {
    text = "Delete the popup bar \"%s\" and its macro?",
    button1 = DELETE or YES,
    button2 = CANCEL or NO,
    OnAccept = function(_, id) ns:DeleteBarNow(id) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
}

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

local STATUS_TEXT = {
    placed   = "|cff40ff40On your action bar.|r Click it to open the popup - it stays open while this window is open.",
    unplaced = "|cffffd040Not on a visible action bar.|r Drag the icon onto one.",
    missing  = "|cffff6040No macro on this character yet.|r Drag the icon onto an action bar to create it.",
    nested   = "|cff40ff40Inside another bar.|r It opens from there. It can go on an action bar too.",
}

function ns:RefreshConfig()
    if not frame or not frame:IsShown() then return end
    local bars = self:Bars()
    local inCombat = InCombatLockdown()

    local selected = self.selectedBarId and self:GetBar(self.selectedBarId)
    if not (selected and self:BarHere(selected)) then self.selectedBarId = nil end
    if not self.selectedBarId and bars[1] then self.selectedBarId = bars[1].id end
    -- a different bar picked in the editor: select its macro in the macro window too
    if self.selectedBarId ~= frame.lastSelectedId then
        if frame.lastSelectedId ~= nil then self:QueueMacroWindowSync(true) end
        frame.lastSelectedId = self.selectedBarId
    end

    for i, bar in ipairs(bars) do
        local b = frame.listButtons[i] or CreateListButton(i)
        local sel = bar.id == self.selectedBarId
        b.barId = bar.id
        b.text:SetText(self:BarLabel(bar))
        b.sub:SetText(#bar.entries == 1 and "1 entry" or (#bar.entries .. " entries"))
        b.icon:SetTexture(self:BarIcon(bar))
        b.status:SetTexture(STATUS_INDICATOR[self:BarStatus(bar)])
        b.selected:SetShown(sel)
        b.selectedBar:SetShown(sel)
        b:Show()
    end
    for i = #bars + 1, #frame.listButtons do frame.listButtons[i]:Hide() end
    frame.listChild:SetHeight(math.max(1, #bars * ROW_H))
    frame.listEmpty:SetShown(#bars == 0)

    frame.combatText:SetShown(inCombat)
    frame.right:SetAlpha(inCombat and 0.5 or 1)
    for _, b in ipairs(frame.editButtons) do b:SetEnabled(not inCombat) end
    frame.minimapCheck:SetChecked(not self.db.minimap.hide)

    local bar = SelectedBar()
    frame.right:SetShown(bar ~= nil)
    frame.empty:SetShown(bar == nil)
    UpdateDropHint()
    if search and search:IsShown() and (not bar or search.barId ~= bar.id or inCombat) then CloseIconSearch() end
    if not bar then return end

    frame.macroBtn.icon:SetTexture(self:BarIcon(bar))
    frame.iconWell.icon:SetTexture(self:BarIcon(bar))
    frame.previewBtn:SetText(self:IsPopupShown(bar) and "Hide Popup" or "Show Popup")
    if not frame.nameBox:HasFocus() then frame.nameBox:SetText(bar.name) end
    for dir, b in pairs(frame.dirButtons) do b:SetSelected(dir == bar.direction) end
    frame.closeCheck:SetChecked(bar.closeOnUse)
    frame.bgCheck:SetChecked(bar.showBackground ~= false)
    frame.charCheck:SetChecked(bar.perCharacter)
    frame.numCheck:SetChecked(bar.numberKeys)
    frame.countCheck:SetChecked(bar.hideCount)
    if not frame.hideBox:HasFocus() then frame.hideBox:SetText(tostring(bar.autoHide)) end
    if not frame.spacingBox:HasFocus() then frame.spacingBox:SetText(tostring(bar.spacing)) end
    if not frame.linesBox:HasFocus() then frame.linesBox:SetText(tostring(bar.lines or 1)) end
    frame.linesLabel:SetText((bar.direction == "LEFT" or bar.direction == "RIGHT") and "Rows" or "Columns")
    local buttonEntry, buttonIndex = self:ButtonEntry(bar)
    if bar.icon then
        frame.iconState:SetText("Its own icon.")
    elseif bar.buttonEntry and buttonEntry then
        frame.iconState:SetText("From " .. (self:EntryInfo(buttonEntry)) .. ".")
    else
        frame.iconState:SetText("The first entry's icon and cooldown.")
    end
    frame.iconReset:SetEnabled((bar.icon ~= nil or bar.buttonEntry ~= nil) and not inCombat)
    if not frame.tooltipBox:HasFocus() then frame.tooltipBox:SetText(bar.tooltip or "") end

    local n = #bar.entries
    frame.contentsHeader:SetText(("Contents  |cff808080%d / %d|r"):format(n, self.MAX_ENTRIES))
    local fr = self.frames[bar.id]
    if keyMode and inCombat then SetKeyMode(false) return end -- (redraws)
    frame.gridHint:SetText(keyMode and KEY_HINT or GRID_HINT)
    local keyList = keyMode and self:PopupKeys()
    for i, s in ipairs(frame.slots) do
        local e = bar.entries[i]
        if keyMode then
            -- each slot's own key from the list, also on empty slots (other bars may have more entries)
            s.key:SetText(keyList[i] and self.KeyLabel(keyList[i]) or "")
        else
            -- what the popup button shows (the gold-framed button without a key of its own shows the action button's, see ApplyKeys)
            local popupButton = e and bar.numberKeys and fr and fr.buttons[i]
            s.key:SetText(popupButton and popupButton.hotkey:GetText() or "")
        end
        if e then
            local _, icon = self:EntryInfo(e)
            s.icon:SetTexture(icon)
            s.icon:SetAlpha((ghost and ghost:IsShown() and ghost.from == i) and 0.3 or 1)
            s.icon:Show()
            s.num:SetText(i)
        else
            s.icon:Hide()
            s.num:SetText(keyMode and i or "")
        end
        s.plus:SetShown(i == n + 1 and not keyMode)
        if keyMode then
            SetBorderColor(s, 0.4, 0.7, 1, 0.8)
        elseif e and i == buttonIndex and not bar.icon then
            SetBorderColor(s, 1, 0.82, 0, 1)
        else
            SetBorderColor(s, 0, 0, 0, 0)
        end
    end

    local status, idx = self:BarStatus(bar)
    local scope = idx and (self.IsCharacterMacro(idx) and "Character macro. " or "Account-wide macro. ") or ""
    frame.status:SetText(scope .. STATUS_TEXT[status])
end

function ns:ToggleConfig()
    self:CreateConfig()
    if frame:IsShown() then frame:Hide() else self:OpenConfig() end
end

---------------------------------------------------------------------------
-- Docking to Blizzard's macro window (/macro)
-- While the macro window is open, the editor sits against its right edge and opens/closes with it.
---------------------------------------------------------------------------

local function MacroWindow()
    local mf = _G.MacroFrame
    return mf and mf:IsShown() and mf or nil
end

-- Blizzard lays out its windows (spellbook, professions, character, macro window, ...) side by side
-- in "left", "center" and "right" slots. The docked editor goes to the right of the right-most one,
-- so none of them cover it and spells can be dragged across.
local PANEL_AREAS = { "left", "center", "right", "doublewide" }
local MAX_OVERHANG = 80 -- how far tabs etc. may stick out past a window's edge and still count

-- A window's right edge in screen units, including parts that stick out past it, such as the
-- side tabs on the professions window and spellbook. Only children that start at or inside the
-- edge count, so unrelated frames parented to the window don't push the editor away.
local function VisualRight(f)
    local scale = f:GetEffectiveScale()
    local right = (f:GetRight() or 0) * scale
    local edge, limit = right, right + MAX_OVERHANG * scale
    local function scan(parent, depth)
        for _, c in ipairs({ parent:GetChildren() }) do
            if c:IsVisible() then
                local s = c:GetEffectiveScale()
                local l, r = c:GetLeft(), c:GetRight()
                if l and r and l * s <= right + 4 * scale and r * s > edge and r * s <= limit then
                    edge = r * s
                end
                if depth < 3 then scan(c, depth + 1) end
            end
        end
    end
    pcall(scan, f, 1)
    return edge, right
end

-- The right-most open window, and how far its visible right edge (tabs included) sticks out past its frame.
local function RightmostWindow(mf)
    local best = mf
    local bestEdge, bestFrameRight = VisualRight(mf)
    local function consider(f)
        if type(f) ~= "table" or f == frame or not f.IsShown or not f:IsShown() then return end
        local edge, frameRight = VisualRight(f)
        if edge > bestEdge then best, bestEdge, bestFrameRight = f, edge, frameRight end
    end
    if GetUIPanel then
        for _, area in ipairs(PANEL_AREAS) do
            local ok, f = pcall(GetUIPanel, area)
            if ok then consider(f) end
        end
    end
    consider(_G.MacroPopupFrame) -- the macro icon picker ("Change Name/Icon") isn't a managed window
    return best, bestEdge - bestFrameRight
end

-- Attach to the macro window if it is open (and docking is enabled), otherwise use the saved position.
function ns:ApplyDock()
    if not frame then return end
    local mf = self.db.dockToMacro ~= false and MacroWindow()
    frame:StopMovingOrSizing()
    if mf and frame.userMoved then
        frame.docked = false -- dragged away by the user: stay put until closed
    elseif mf then
        frame.docked = true
        local anchor, overhang = RightmostWindow(mf)
        -- overhang is in screen units; SetPoint offsets are in the editor's own scale
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 2 + overhang / frame:GetEffectiveScale(), 0)
    else
        frame.docked = false
        RestorePosition()
    end
end

-- Follow Blizzard's window layout: re-dock whenever it opens, closes or rearranges a window.
local relayoutQueued
local function QueueRelayout()
    if relayoutQueued then return end
    relayoutQueued = true
    C_Timer.After(0, function() -- next frame, once Blizzard has finished moving its windows
        relayoutQueued = false
        if frame and frame:IsShown() and frame.docked then ns:ApplyDock() end
    end)
end
for _, fn in ipairs({ "ShowUIPanel", "HideUIPanel", "UpdateUIPanelPositions" }) do
    if type(_G[fn]) == "function" then hooksecurefunc(fn, QueueRelayout) end
end

-- Any change to a macro (the addon rewriting a bar's icon, a new bar's macro) makes the macro window
-- refresh when the game reports it (UPDATE_MACROS, sometimes a moment later), and it then selects
-- whatever macro is at its selected position again: after a delete, the one below. Selections in the
-- seconds after the addon changed a macro are that refresh, not the player, so the editor ignores them,
-- unless the mouse is over the macro window: clicking a macro there saves the previous one first
-- (a macro change), and that click still counts.
local REFRESH_WINDOW = 2 -- seconds after the addon changed a macro in which the macro window may still refresh
local lastMacroChange = 0
local selectingFromEditor = false
local syncQueued = false
local resyncUntil, resyncForce = 0, false

local function MacroWindowName()
    local fs = _G.MacroFrameSelectedMacroName
    local name = fs and fs:GetText()
    return name ~= "" and name or nil
end

local function IsBarMacroName(name)
    for _, bar in ipairs(ns:Bars()) do
        if bar.name == name then return true end
    end
    return false
end

-- The macro list index of a position in the macro window's current tab.
local function MacroDataIndex(mf, i)
    if mf.GetMacroDataIndex then return mf:GetMacroDataIndex(i) end
    return i + (mf.macroBase or 0)
end

-- Save what the player typed in the macro window, as clicking another macro there would; switching tabs
-- saves too. Only if the macro at the selected position is still the one shown: right after a macro was
-- deleted, before the window has refreshed, the position holds the macro below while the text box still
-- shows the deleted one's text, and saving would write that text into the macro below.
local function SaveMacroWindowText(mf)
    local sel = mf.GetSelectedIndex and mf:GetSelectedIndex()
    local name = sel and GetMacroInfo(MacroDataIndex(mf, sel))
    if name and name == MacroWindowName() then
        if mf.SaveMacro then mf:SaveMacro() end
    else
        mf.textChanged = nil
    end
end

-- Select the bar's macro in the macro window, switching tabs if needed.
local function SelectInMacroWindow(bar)
    local mf = MacroWindow()
    if not mf or not bar or not mf.SelectMacro or InCombatLockdown() then return end
    if MacroWindowName() == bar.name then return end
    selectingFromEditor = true
    pcall(function()
        SaveMacroWindowText(mf)
        local idx = ns:FindBarMacro(bar)
        if not idx or idx == 0 then return end
        local tab = ns.IsCharacterMacro(idx) and 2 or 1
        if PanelTemplates_GetSelectedTab(mf) ~= tab and mf.ChangeTab then mf:ChangeTab(tab) end
        mf:SelectMacro(idx - (MacroDataIndex(mf, 1) - 1), true)
    end)
    selectingFromEditor = false
end

-- Put the editor's bar in the macro window, if it shows another one. With resyncForce also when it
-- shows a macro that isn't a bar's (the editor picked another bar, or a macro was made or deleted).
-- Otherwise only when it shows another bar's macro, so a macro the player picked there stays selected.
local function SyncMacroWindow()
    if not frame or not frame:IsShown() then return end
    local bar = SelectedBar()
    local name = MacroWindowName()
    if not bar or name == bar.name then return end
    if resyncForce or not name or IsBarMacroName(name) then SelectInMacroWindow(bar) end
end

-- Put the editor's bar in the macro window shortly, and again each time the window refreshes in the next
-- seconds (HookMacroWindow), since a refresh may come after this and select another macro. force: see
-- SyncMacroWindow.
function ns:QueueMacroWindowSync(force)
    local now = GetTime()
    if now > resyncUntil then resyncForce = false end
    resyncForce = resyncForce or force
    resyncUntil = now + REFRESH_WINDOW
    if syncQueued then return end
    syncQueued = true
    C_Timer.After(0.1, function()
        syncQueued = false
        SyncMacroWindow()
    end)
end

for _, fn in ipairs({ "CreateMacro", "EditMacro", "DeleteMacro" }) do
    if type(_G[fn]) == "function" then
        hooksecurefunc(fn, function()
            lastMacroChange = GetTime()
            local mf = MacroWindow()
            if mf and not mf:IsMouseOver() and not selectingFromEditor then
                ns:QueueMacroWindowSync(fn ~= "EditMacro") -- the addon changed it, not the macro window
            end
        end)
    end
end

-- Select the bar whose macro is selected in the macro window. force: also right after a macro change
-- (the macro window was just opened).
local function SyncSelectionFromMacroWindow(force)
    if not frame or not frame:IsShown() or selectingFromEditor then return end
    if not force and GetTime() - lastMacroChange < REFRESH_WINDOW then
        local mf = MacroWindow()
        if not (mf and mf:IsMouseOver()) then return end
    end
    local fs = _G.MacroFrameSelectedMacroName
    local name = fs and fs:GetText()
    if not name then return end
    for _, bar in ipairs(ns:Bars()) do
        if bar.name == name then
            ns.selectedBarId = bar.id
            ns:RefreshConfig()
            return
        end
    end
end

local function HookMacroWindow()
    local mf = _G.MacroFrame
    if not mf or mf.fmdHooked then return end
    mf.fmdHooked = true

    mf:HookScript("OnShow", function()
        if ns.db.dockToMacro == false then return end
        ns:CreateConfig()
        if frame:IsShown() then
            frame.openedByDock = false
            ns:ApplyDock()
        else
            frame.openedByDock = true
            frame:Show()
        end
        SyncSelectionFromMacroWindow(true)
    end)
    mf:HookScript("OnHide", function()
        ns.openedMacroWindow = false
        if not frame or not frame:IsShown() then return end
        if frame.openedByDock then
            frame:Hide() -- opened together, close together (also when dragged away)
        elseif frame.docked then
            ns:ApplyDock() -- was open before /macro: go back to its own position
        end
    end)

    -- After the window's own refresh (it selects the macro at its selected position again): put the
    -- editor's bar back, if the addon changed a macro a moment ago.
    mf:HookScript("OnEvent", function(_, event)
        if event == "UPDATE_MACROS" and GetTime() < resyncUntil and not selectingFromEditor then
            SyncMacroWindow()
        end
    end)

    local function OnSelectMacro() SyncSelectionFromMacroWindow(false) end
    if mf.SelectMacro then
        hooksecurefunc(mf, "SelectMacro", OnSelectMacro)
    elseif _G.MacroFrame_SelectMacro then
        hooksecurefunc("MacroFrame_SelectMacro", OnSelectMacro)
    end

    -- "Change Name/Icon" opens an icon picker in the spot where the editor is docked, and below it.
    -- Step aside while it's open, and come back when it closes.
    local picker = _G.MacroPopupFrame
    if picker then
        picker:HookScript("OnShow", function()
            if frame and frame:IsShown() and frame.docked then
                frame.hiddenForPicker = true
                frame:Hide()
            end
        end)
        picker:HookScript("OnHide", function()
            if not frame or not frame.hiddenForPicker then return end
            frame.hiddenForPicker = false
            if MacroWindow() then
                frame:Show() -- docks to the macro window again
            elseif not frame.openedByDock then
                frame:Show() -- was open on its own before /macro: back to its own position
            else
                ns:SetEditMode(false) -- the macro window closed meanwhile; the editor stays closed
            end
        end)
    end

    -- addon icon in the macro window's title bar: show / hide the docked editor
    local b = CreateFrame("Button", "ForeverMacroDropdownMacroWindowButton", mf)
    b:SetSize(18, 18)
    b:SetFrameLevel(mf:GetFrameLevel() + 10)
    local close = mf.CloseButton or _G.MacroFrameCloseButton
    if close then b:SetPoint("RIGHT", close, "LEFT", -2, 0) else b:SetPoint("TOPRIGHT", -28, -3) end
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(ns.ADDON_ICON)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:SetScript("OnClick", function()
        ns:CreateConfig()
        if frame:IsShown() then
            frame:Hide()
        else
            frame.openedByDock = true
            frame:Show()
            SyncSelectionFromMacroWindow()
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ns.TITLE, 1, 1, 1)
        GameTooltip:AddLine("Show or hide the popup bar editor next to this window.", nil, nil, nil, true)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", GameTooltip_Hide)
end

-- Blizzard_MacroUI is load-on-demand: hook it whenever it shows up.
local macroWatcher = CreateFrame("Frame")
macroWatcher:RegisterEvent("ADDON_LOADED")
macroWatcher:RegisterEvent("PLAYER_LOGIN")
macroWatcher:SetScript("OnEvent", function(self)
    if _G.MacroFrame then
        HookMacroWindow()
        self:UnregisterAllEvents()
    end
end)

function ns:SetDockToMacro(on)
    self.db.dockToMacro = on and true or false
    if frame and frame:IsShown() then self:ApplyDock() end
end

-- Blizzard_MacroUI is load-on-demand; load it so the macro window can be opened with the editor.
local function LoadMacroWindow()
    if not _G.MacroFrame then
        if UIParentLoadAddOn then
            pcall(UIParentLoadAddOn, "Blizzard_MacroUI")
        else
            local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
            if load then pcall(load, "Blizzard_MacroUI") end
        end
    end
    HookMacroWindow()
    return _G.MacroFrame
end

-- Open the editor. By default it opens together with the macro window, docked to its right edge.
-- In combat, or with docking turned off, it opens on its own.
function ns:OpenConfig()
    self:CreateConfig()
    local mf = self.db.dockToMacro ~= false and not InCombatLockdown() and LoadMacroWindow()
    if mf and not mf:IsShown() then
        ShowUIPanel(mf) -- the macro window's OnShow hook shows the docked editor
        if mf:IsShown() then self.openedMacroWindow = true end
    end
    if not frame:IsShown() then
        frame.openedByDock = mf and mf:IsShown() or false
        frame:Show()
    end
    self:ApplyDock()
    frame:Raise()
end

-- Open Blizzard's icon picker (Change Name/Icon in the macro window) for the bar's macro. The EditMacro
-- hook in Core.lua saves the icon picked there to the bar. If the macro window can't be driven like this
-- (a game patch changed it, say), say how to do it by hand instead.
function ns:ChooseBarIcon(bar)
    if not self:CheckCombat() then return end
    local idx = self:SyncMacro(bar, true) -- the macro has to exist on this character
    if not idx or idx == 0 then return end

    local mf = LoadMacroWindow()
    local picker, editButton, selectedName = _G.MacroPopupFrame, _G.MacroEditButton, _G.MacroFrameSelectedMacroName
    local opened = false
    if mf and picker and editButton and selectedName then
        if not mf:IsShown() then
            ShowUIPanel(mf)
            if mf:IsShown() then self.openedMacroWindow = true end
        end
        -- select the macro: General tab (1) for account-wide macros, the character's tab (2) otherwise
        local selected = mf:IsShown() and pcall(function()
            SaveMacroWindowText(mf)
            local tab = self.IsCharacterMacro(idx) and 2 or 1
            if PanelTemplates_GetSelectedTab(mf) ~= tab then mf:ChangeTab(tab) end
            mf:SelectMacro(idx - (MacroDataIndex(mf, 1) - 1), true)
        end)
        if selected and selectedName:GetText() == bar.name and editButton:IsEnabled() then
            editButton:Click()
            opened = picker:IsShown()
        end
    end
    if not opened then
        self:Notify(("Open the macro window (/macro), select \"%s\" and click Change Name/Icon."):format(bar.name), "info")
    end
end

---------------------------------------------------------------------------
-- Shift-click links into the "add" box
---------------------------------------------------------------------------

local function OnInsertLink(link)
    if frame and frame.addBox and frame.addBox:HasFocus() and type(link) == "string" then
        frame.addBox:Insert(link)
    end
end

if ChatFrameUtil and ChatFrameUtil.InsertLink then
    hooksecurefunc(ChatFrameUtil, "InsertLink", OnInsertLink)
elseif ChatEdit_InsertLink then
    hooksecurefunc("ChatEdit_InsertLink", OnInsertLink)
end
