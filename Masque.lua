-- Flyout Bars - optional Masque support
--
-- With Masque installed, the popup buttons can be skinned in Masque (/msq): a "Flyout Bars" group with one
-- sub-group per bar. Without Masque nothing here runs, and the buttons keep the addon's own look.
-- Every Masque call is wrapped in pcall, so a Masque problem can't break the bars themselves.

local _, ns = ...

local Masque = LibStub and LibStub("Masque", true)
if not Masque then return end

local groups = {} -- [bar.id] = Masque sub-group

-- The regions Masque may skin. Strict (in AddButton) keeps it to these; "Normal" is the addon's own empty
-- texture, so Masque draws its border there instead of creating a texture of its own.
local function Regions(b)
    return {
        Icon = b.icon,
        Normal = b.normal,
        Cooldown = b.cooldown,
        Count = b.count,
        HotKey = b.hotkey,
        Highlight = b:GetHighlightTexture(),
        Pushed = b:GetPushedTexture(),
        Checked = b.checked,
    }
end

-- Masque skinning turned off for a bar's group (or the whole addon's): back to the addon's own look.
local function RestoreLook(id)
    local fr = ns.frames[id]
    if not fr then return end
    for _, b in ipairs(fr.buttons) do ns:ApplyDefaultLook(b) end
end

local function GroupFor(bar)
    local group = groups[bar.id]
    if group then return group end
    -- the static ID keeps the group's skin settings when the bar is renamed
    local ok, created = pcall(Masque.Group, Masque, ns.TITLE, ns:BarLabel(bar), "bar" .. bar.id)
    if not ok or not created then return end
    local id = bar.id
    if created.RegisterCallback then
        pcall(created.RegisterCallback, created, function(_, option, value)
            if option == "Disabled" and value then RestoreLook(id) end
        end)
    end
    groups[id] = created
    return created
end

-- After a bar is built: add its buttons in use to its group, take out the ones no longer used, and skin them
-- at their current size.
local function SkinBar(bar)
    local fr = ns.frames[bar.id]
    if not fr then return end
    local group = GroupFor(bar)
    if not group then return end
    for i, b in ipairs(fr.buttons) do
        if i <= #bar.entries then
            if b.msqGroup ~= group then
                if pcall(group.AddButton, group, b, Regions(b), "Action", true) then b.msqGroup = group end
            end
        elseif b.msqGroup then
            pcall(b.msqGroup.RemoveButton, b.msqGroup, b)
            b.msqGroup = nil
            ns:ApplyDefaultLook(b)
        end
    end
    pcall(group.ReSkin, group)
end

hooksecurefunc(ns, "BuildBar", function(_, bar)
    if not InCombatLockdown() then SkinBar(bar) end
end)

-- The buttons were resized (they match the action button, or the button an inner bar opens from):
-- Masque reads the new size when it skins again.
hooksecurefunc(ns, "SizeBarTo", function(bar)
    local group = groups[bar.id]
    if group then pcall(group.ReSkin, group) end
end)

hooksecurefunc(ns, "RenameBar", function(_, bar)
    local group = bar and groups[bar.id]
    if group and group.SetName then pcall(group.SetName, group, ns:BarLabel(bar)) end
end)

-- A deleted bar: remove its group from Masque.
hooksecurefunc(ns, "ReleaseBar", function(_, id)
    local group = groups[id]
    if not group then return end
    if group.Delete then pcall(group.Delete, group) end
    groups[id] = nil
end)
