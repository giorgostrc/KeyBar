local addonName, ns = ...

local Keyboard, Editing, ControlsList, CharacterBinds, EditMode = ns.Keyboard, ns.Editing, ns.ControlsList, ns.CharacterBinds, ns.EditMode

local DEFAULTS = {
    shown = true,
    locked = false,
    showTitle = true,
    setUpCharacters = {},
    skin = "minimal",
    scale = 1,
    locale = "qwerty",
    form = "tkl",
    rows = { fn = true, num = true, top = true, home = true, bottom = true, space = true, numpad = false, mouse = false },
}

-- Settings picked from a list, each shown in the menu and as a slash command.
local CHOICE_SETTINGS = {
    { field = "locale", command = "layout", label = "Layout", options = ns.LOCALE_OPTIONS },
    { field = "form", command = "size", label = "Size", options = ns.FORM_OPTIONS },
    { field = "skin", command = "skin", label = "Skin", options = ns.SKIN_OPTIONS },
}

local SCALE_OPTIONS = {
    { id = 0.6, name = "60%" },
    { id = 0.75, name = "75%" },
    { id = 0.9, name = "90%" },
    { id = 1, name = "100%" },
    { id = 1.25, name = "125%" },
}

local function ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            target[key] = target[key] or {}
            ApplyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

local function FindOption(options, id)
    for _, option in ipairs(options) do
        if tostring(option.id) == id then return option end
    end
end

local function OptionIds(options)
    local ids = {}
    for _, option in ipairs(options) do
        ids[#ids + 1] = tostring(option.id)
    end
    return table.concat(ids, ", ")
end

local function AddRadioGroup(parent, options, isSelected, onSelect)
    for _, option in ipairs(options) do
        parent:CreateRadio(option.name, function() return isSelected(option.id) end, function() onSelect(option.id) end)
    end
end

function ns.OpenMenu(owner)
    MenuUtil.CreateContextMenu(owner, function(_, root)
        root:CreateTitle(addonName)
        for _, setting in ipairs(CHOICE_SETTINGS) do
            AddRadioGroup(root:CreateButton(setting.label), setting.options,
                function(id) return ns.db[setting.field] == id end, function(id) Keyboard:SetOption(setting.field, id) end)
        end
        AddRadioGroup(root:CreateButton("Scale"), SCALE_OPTIONS,
            function(id) return ns.db.scale == id end, function(id) Keyboard:SetClampedScale(id) end)

        local rows = root:CreateButton("Rows")
        for _, row in ipairs(ns.ROW_OPTIONS) do
            rows:CreateCheckbox(row.name, function() return ns.db.rows[row.id] end, function() Keyboard:ToggleRow(row.id) end)
        end

        local resetBinds = root:CreateButton("Reset keybinds")
        for _, option in ipairs(CharacterBinds.RESET_OPTIONS) do
            resetBinds:CreateButton(option.name .. "...", function() CharacterBinds:ConfirmReset(option) end)
        end

        root:CreateDivider()
        root:CreateCheckbox("Show title bar", function() return ns.db.showTitle end,
            function() Keyboard:SetOption("showTitle", not ns.db.showTitle) end)
        root:CreateCheckbox("Lock keys and position", function() return ns.db.locked end, function() Keyboard:ToggleLocked() end)
        root:CreateCheckbox("Game controls list", function() return ControlsList:IsShown() end,
            function() ControlsList:Toggle() end)
        root:CreateButton("Hide", function() Keyboard:SetVisible(false) end)
    end)
end

local function ChooseOption(options, field, arg)
    local option = FindOption(options, arg)
    if not option then return ns.Print(("Options: %s"):format(OptionIds(options))) end
    Keyboard:SetOption(field, option.id)
end

local SLASH_COMMANDS = {
    [""] = function() Keyboard:SetVisible(not Keyboard:IsShown()) end,
    show = function() Keyboard:SetVisible(true) end,
    hide = function() Keyboard:SetVisible(false) end,
    lock = function()
        Keyboard:ToggleLocked()
        ns.Print(ns.db.locked and "Locked." or "Unlocked.")
    end,
    controls = function() ControlsList:Toggle() end,
    menu = function() ns.OpenMenu(Keyboard) end,
    title = function() Keyboard:SetOption("showTitle", not ns.db.showTitle) end,
    row = function(arg)
        if not FindOption(ns.ROW_OPTIONS, arg) then return ns.Print(("Rows: %s"):format(OptionIds(ns.ROW_OPTIONS))) end
        Keyboard:ToggleRow(arg)
    end,
    scale = function(arg)
        local scale = tonumber(arg)
        if not scale then return ns.Print(("Usage: /keybar scale %s-%s"):format(ns.MIN_SCALE, ns.MAX_SCALE)) end
        Keyboard:SetClampedScale(scale)
    end,
    reset = function() Keyboard:ResetPosition() end,
    keytest = function()
        ns.keytest = not ns.keytest
        ns.Print(ns.keytest and "Printing key tokens. Run again to stop." or "Stopped printing key tokens.")
    end,
}

local HELP = {
    "/keybar - toggle the keyboard",
    "/keybar controls - toggle the grouped game controls list",
    "/keybar lock - lock or unlock keys and position",
    "/keybar menu - open options (or hover the keyboard and click the gear)",
    "/keybar row <" .. OptionIds(ns.ROW_OPTIONS) .. "> - toggle a row",
    "/keybar title - show or hide the title bar",
    "/keybar scale <number>",
    "/keybar reset - reset position",
    "/keybar keytest - print the token of each key you press",
}

for _, setting in ipairs(CHOICE_SETTINGS) do
    SLASH_COMMANDS[setting.command] = function(arg) ChooseOption(setting.options, setting.field, arg) end
    table.insert(HELP, ("/keybar %s <%s>"):format(setting.command, OptionIds(setting.options)))
end

SLASH_KEYBAR1 = "/keybar"
SlashCmdList.KEYBAR = function(input)
    local command, arg = input:lower():match("^(%S*)%s*(.-)$")
    local handler = SLASH_COMMANDS[command]
    if handler then return handler(arg) end
    for _, line in ipairs(HELP) do
        ns.Print(line)
    end
end

-- Events like UPDATE_BINDINGS and SPELL_UPDATE_COOLDOWN fire in bursts; each burst costs one pass on the next frame.
local function OncePerFrame(fn)
    local pending = false
    local function run()
        pending = false
        fn()
    end
    return function()
        if pending then return end
        pending = true
        C_Timer.After(0, run)
    end
end

local RequestRefresh = OncePerFrame(function() Keyboard:Refresh() end)
-- Bars, spells, macros and bags change what a bind resolves to, so cached bindings are dropped first.
local RequestResolve = OncePerFrame(function()
    ns.ClearBindingCache()
    Keyboard:Refresh()
end)
local RefreshCooldowns = OncePerFrame(function() Keyboard:RefreshCooldowns() end)
local OnBindingsChanged = OncePerFrame(function()
    Keyboard:RefreshBindings()
    ControlsList:Refresh()
    ns.RefreshSpellbook()
end)

local EVENT_HANDLERS = {
    MODIFIER_STATE_CHANGED = function(key, down)
        Keyboard:SetTokenPressed(key, down == 1)
        RequestRefresh()
    end,
    GLOBAL_MOUSE_DOWN = function(button)
        Keyboard:OnMouseButton(button, true)
        Editing:OnGlobalMouseDown()
    end,
    GLOBAL_MOUSE_UP = function(button) Keyboard:OnMouseButton(button, false) end,
    -- Binds can't be edited in combat, so a held game control is dropped.
    PLAYER_REGEN_DISABLED = function() Editing:Release() end,
    UPDATE_BINDINGS = OnBindingsChanged,
    ACTIONBAR_SLOT_CHANGED = RequestRefresh,
    ACTIONBAR_PAGE_CHANGED = RequestRefresh,
    UPDATE_BONUS_ACTIONBAR = RequestRefresh,
    UPDATE_MACROS = RequestResolve,
    SPELLS_CHANGED = RequestResolve,
    UPDATE_SHAPESHIFT_FORMS = RequestRefresh,
    PET_BAR_UPDATE = RequestRefresh,
    BAG_UPDATE_DELAYED = RequestResolve,
    SPELL_UPDATE_COOLDOWN = RefreshCooldowns,
    ACTIONBAR_UPDATE_COOLDOWN = RefreshCooldowns,
    BAG_UPDATE_COOLDOWN = RefreshCooldowns,
}

local function Start()
    KeyBarDB = ApplyDefaults(KeyBarDB or {}, DEFAULTS)
    ns.db = KeyBarDB
    Keyboard:Init()
    EditMode:Init()

    local events = CreateFrame("Frame")
    for event in pairs(EVENT_HANDLERS) do
        events:RegisterEvent(event)
    end
    events:SetScript("OnEvent", function(_, event, ...)
        EVENT_HANDLERS[event](...)
    end)
    CharacterBinds:TryRun()
end

-- SavedVariables are loaded by PLAYER_LOGIN. Secure keys can't be set up in combat,
-- so a /reload mid-fight waits for combat to end.
EventUtil.RegisterOnceFrameEventAndCallback("PLAYER_LOGIN", function() ns.RunOutOfCombat(Start) end)
