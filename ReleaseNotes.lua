-- ForeverMacroDropdown - What's new
-- A short list of what changed, shown once the first time the bar editor opens after an update.

local ADDON, ns = ...

-- Newest first. Only versions with something worth telling get an entry: a version without one
-- shows nothing. Keep each list short; the full changelog is on CurseForge and GitHub.
-- version: the release that shows the notes. label: the version in the heading, if it's another one.
ns.RELEASE_NOTES = {
    {
        version = "2.6.0",
        notes = {
            "The action button's key follows druid forms, stances, stealth and Shift+number pages, also in combat: on another page it does what's on the button there.",
            "After deleting a bar, the macro window selects the same bar as the editor.",
        },
    },
    {
        -- 2.5.0's notes: 2.5.1 came out right after it and didn't show them to players who skipped 2.5.0
        version = "2.5.2",
        label = "2.5",
        notes = {
            "|cffffd100Hide count|r (under Popup): hides the stack or reagent count on the action button.",
            "Spells added at a lower rank (Rank 1, say) cast that rank, not the highest.",
            "Character-only bars can use all 30 character macro slots. When the slots are full, the addon says so instead of making a bar without a macro.",
            "Ctrl-click |cffffd100Delete|r to skip the confirmation.",
            "The editor and the macro window keep the same bar selected.",
            "This window: it shows once after an update. Turn it off in /fbar settings.",
        },
    },
}

local MAX_SHOWN = 3 -- versions shown at once, when several updates were skipped

-- "v2.5.0-beta2" -> { 2, 5, 0 }; nil when there's no version number (running straight from git)
local function ParseVersion(v)
    local a, b, c = tostring(v or ""):match("(%d+)%.(%d+)%.?(%d*)")
    if not a then return end
    return { tonumber(a), tonumber(b), tonumber(c) or 0 }
end

local function Newer(a, b) -- a > b
    for i = 1, 3 do
        if a[i] ~= b[i] then return a[i] > b[i] end
    end
    return false
end

local function BaseVersion(v)
    local p = ParseVersion(v)
    return p and ("%d.%d.%d"):format(p[1], p[2], p[3])
end

-- Release notes newer than the version last seen, up to the installed one, newest first.
-- seen nil: updated from a version before this window existed, so none of them have been seen.
local function NotesSince(seen, current)
    local cur = ParseVersion(current)
    if not cur then return {} end
    local last = ParseVersion(seen)
    local list = {}
    for _, entry in ipairs(ns.RELEASE_NOTES) do
        local v = ParseVersion(entry.version)
        if v and not Newer(v, cur) and (not last or Newer(v, last)) then
            list[#list + 1] = entry
            if #list >= MAX_SHOWN then break end
        end
    end
    return list
end

-- First login after installing: nothing to tell, the example bar explains the addon.
function ns:InitWhatsNew()
    local current = BaseVersion(self.VERSION)
    if self.firstRun and current then self.db.seenVersion = current end
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------

local WIDTH = 380
local TEXT_WIDTH = WIDTH - 76
local MAX_TEXT_HEIGHT = 300 -- taller notes (several versions at once) scroll
local SCROLLBAR_WIDTH = 22
local win

local function CreateWindow()
    win = CreateFrame("Frame", "ForeverMacroDropdownWhatsNew", UIParent, "BasicFrameTemplateWithInset")
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)

    local title = win.TitleText or win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    if not win.TitleText then title:SetPoint("TOP", 0, -5) end
    title:SetText(ns.TITLE .. ": what's new")

    win.icon = win:CreateTexture(nil, "ARTWORK")
    win.icon:SetSize(32, 32)
    win.icon:SetPoint("TOPLEFT", 14, -32)
    win.icon:SetTexture(ns.ADDON_ICON)

    win.scroll = CreateFrame("ScrollFrame", nil, win, "UIPanelScrollFrameTemplate")
    win.scroll:SetPoint("TOPLEFT", win.icon, "TOPRIGHT", 10, 0)
    win.scroll.scrollBarHideable = true -- no scroll bar when everything fits
    win.child = CreateFrame("Frame", nil, win.scroll)
    win.child:SetSize(TEXT_WIDTH, 1)
    win.scroll:SetScrollChild(win.child)

    win.text = win.child:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    win.text:SetPoint("TOPLEFT")
    win.text:SetWidth(TEXT_WIDTH)
    win.text:SetJustifyH("LEFT")
    win.text:SetSpacing(3)

    win.footer = win:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    win.footer:SetPoint("TOPLEFT", win.scroll, "BOTTOMLEFT", 0, -12)
    win.footer:SetWidth(TEXT_WIDTH)
    win.footer:SetJustifyH("LEFT")
    win.footer:SetText("Full changelog on CurseForge and GitHub.")

    local ok = CreateFrame("Button", nil, win, "UIPanelButtonTemplate")
    ok:SetSize(96, 22)
    ok:SetPoint("BOTTOM", 0, 12)
    ok:SetText(OKAY or "OK")
    ok:SetScript("OnClick", function() win:Hide() end)

    win:SetScript("OnShow", function() PlaySound(SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPEN or 850) end)
    win:Hide()
end

-- Show the notes. list: entries from RELEASE_NOTES (default: the newest).
function ns:ShowWhatsNew(list)
    if not list or #list == 0 then
        list = { self.RELEASE_NOTES[1] }
    end
    if #list == 0 then return end
    if not win then CreateWindow() end

    local lines = {}
    for i, entry in ipairs(list) do
        if i > 1 then lines[#lines + 1] = " " end
        lines[#lines + 1] = "|cff33ccffVersion " .. (entry.label or entry.version) .. "|r"
        for _, note in ipairs(entry.notes) do lines[#lines + 1] = "- " .. note end
    end
    win.text:SetText(table.concat(lines, "\n"))
    local textHeight = win.text:GetStringHeight()
    local shown = math.min(textHeight, MAX_TEXT_HEIGHT)
    local scrolls = textHeight > MAX_TEXT_HEIGHT
    win.child:SetHeight(textHeight)
    win.scroll:SetSize(TEXT_WIDTH, shown)
    win.scroll:SetVerticalScroll(0) -- start at the newest version
    if win.scroll.ScrollBar then win.scroll.ScrollBar:SetShown(scrolls) end
    -- the scroll bar sits to the right of the text: make room for it
    win:SetSize(WIDTH + (scrolls and SCROLLBAR_WIDTH or 0), 32 + shown + 12 + win.footer:GetStringHeight() + 46)

    win:ClearAllPoints()
    local editor = _G.ForeverMacroDropdownConfig
    if editor and editor:IsShown() then
        win:SetPoint("TOP", editor, "TOP", 0, -60)
    else
        win:SetPoint("CENTER", UIParent, "CENTER", 0, 80)
    end
    win:Show()
    win:Raise()
end

-- Called when the bar editor opens: the notes for an update, once.
function ns:CheckWhatsNew()
    local current = BaseVersion(self.VERSION)
    if not current or self.db.seenVersion == current then return end
    local list = NotesSince(self.db.seenVersion, self.VERSION)
    self.db.seenVersion = current
    if self.db.whatsNew == false or #list == 0 then return end
    -- after the editor has finished opening and docking
    C_Timer.After(0.2, function() ns:ShowWhatsNew(list) end)
end
