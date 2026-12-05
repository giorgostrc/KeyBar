local _, ns = ...

-- Copy of Blizzard's selection layout, which is local to Blizzard_EditMode.
local SELECTION_LAYOUT = {
    TopRightCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = 8 },
    TopLeftCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = 8 },
    BottomLeftCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = -8 },
    BottomRightCorner = { atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = -8 },
    TopEdge = { atlas = "_%s-NineSlice-EdgeTop" },
    BottomEdge = { atlas = "_%s-NineSlice-EdgeBottom" },
    LeftEdge = { atlas = "!%s-NineSlice-EdgeLeft" },
    RightEdge = { atlas = "!%s-NineSlice-EdgeRight" },
    Center = { atlas = "%s-NineSlice-Center", x = -8, y = 8, x1 = 8, y1 = -8 },
}
local HIGHLIGHT_TEXTURE_KIT = "editmode-actionbar-highlight"
-- Above the keys and corner controls, so a drag anywhere on the keyboard moves it instead of picking up a bind.
local OVERLAY_LEVEL_OFFSET = 100

-- Registering as a real Edit Mode system would taint Blizzard's frames, so the keyboard follows Edit Mode from
-- the outside: it shows, highlights and drags like Blizzard's frames while Edit Mode is open.
local EditMode = {}
ns.EditMode = EditMode

function EditMode:Init()
    local keyboard = ns.Keyboard
    local overlay = CreateFrame("Frame", nil, keyboard, "NineSliceCodeTemplate")
    overlay:SetAllPoints()
    overlay:SetFrameLevel(keyboard:GetFrameLevel() + OVERLAY_LEVEL_OFFSET)
    overlay:EnableMouse(true)
    overlay:RegisterForDrag("LeftButton")
    overlay:SetScript("OnDragStart", function() keyboard:StartDragging() end)
    overlay:SetScript("OnDragStop", function() keyboard:StopDragging() end)
    NineSliceUtil.ApplyLayout(overlay, SELECTION_LAYOUT, HIGHLIGHT_TEXTURE_KIT)
    overlay:Hide()
    self.overlay = overlay

    EventRegistry:RegisterCallback("EditMode.Enter", self.OnEnter, self)
    EventRegistry:RegisterCallback("EditMode.Exit", self.OnExit, self)
end

-- The keys are secure buttons, so the keyboard only appears or hides out of combat.
function EditMode:OnEnter()
    if not InCombatLockdown() then ns.Keyboard:Show() end
    self.overlay:Show()
end

function EditMode:OnExit()
    self.overlay:Hide()
    if not InCombatLockdown() then ns.Keyboard:SetShown(ns.db.shown) end
end
