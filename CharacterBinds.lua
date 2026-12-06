local _, ns = ...

-- Every character keeps its own WoW binding set. Its first login with KeyBar asks where that set starts;
-- after that KeyBar never changes it on its own.

local START_DIALOG_TEXT = [[How should %s's keybinds start?

|cffffd200Keep current binds|r: this character's own binds, or else the account's binds without other characters' spells, items and macros.

|cffffd200KeyBar defaults|r: Blizzard's defaults with 1 to =, Q, E, R, T, F, G, Z, X, C and V cleared, with and without Shift. Character on ",", friendly and enemy nameplates on "[" and "]", Autorun on "\", strafe on A and D.]]

-- Freed for the player's own spells, items and macros; WASD stays as movement.
local DEFAULTS_CLEARED_KEYS = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "Q", "E", "R", "T", "F", "G", "Z", "X", "C", "V" }
local DEFAULTS_CLEARED_PREFIXES = { "", "SHIFT-" }

-- Spell, item, macro and click binds carry a payload ("SPELL Frostbolt"); controls are bare commands.
local function IsCharacterBind(command)
    return (ns.ParseCommand(command)) ~= nil
end

-- WoW's account set mixes in every character's spells, items and macros, so only its controls are kept.
local function KeepCurrentBinds()
    if GetCurrentBindingSet() == Enum.BindingSet.Character then return end
    for _, token in ipairs(ns.AllKeyTokens(ns.db.locale)) do
        for _, layer in ipairs(ns.LAYERS) do
            local key = ns.ModifierPrefix(layer) .. token
            if IsCharacterBind(GetBindingAction(key)) then
                SetBinding(key)
            end
        end
    end
end

local function MoveBinding(command, key)
    for _, oldKey in ipairs({ GetBindingKey(command) }) do
        SetBinding(oldKey)
    end
    SetBinding(key, command)
end

local function LoadWoWDefaults()
    LoadBindings(Enum.BindingSet.Default)
end

local function LoadKeyBarDefaults()
    LoadWoWDefaults()
    for _, prefix in ipairs(DEFAULTS_CLEARED_PREFIXES) do
        for _, key in ipairs(DEFAULTS_CLEARED_KEYS) do
            SetBinding(prefix .. key)
        end
    end
    MoveBinding("TOGGLECHARACTER0", ",")
    MoveBinding("FRIENDNAMEPLATES", "[")
    MoveBinding("NAMEPLATES", "]")
    MoveBinding("TOGGLEAUTORUN", "\\")
    MoveBinding("STRAFELEFT", "A")
    MoveBinding("STRAFERIGHT", "D")
end

function ns.SaveCharacterBindings()
    SaveBindings(Enum.BindingSet.Character)
end

local CharacterBinds = { variablesLoaded = false, done = false }
ns.CharacterBinds = CharacterBinds

function CharacterBinds:Start(loadStartingBinds)
    StaticPopup_Hide("KEYBAR_START_BINDS")
    loadStartingBinds()
    ns.SaveCharacterBindings()
    ns.db.setUpCharacters[UnitGUID("player")] = true
end

-- Runs once per session, after keybinds have loaded (VARIABLES_LOADED) and outside combat.
function CharacterBinds:TryRun()
    if self.done or not (self.variablesLoaded and ns.db) then return end
    self.done = true
    ns.RunOutOfCombat(function()
        if ns.db.setUpCharacters[UnitGUID("player")] then return end
        StaticPopup_Show("KEYBAR_START_BINDS", UnitName("player"))
    end)
end

-- A choice is required: Escape doesn't close it, and in combat a click keeps it open.
local function StartWith(loadStartingBinds)
    return function()
        if ns.BlockedInCombat() then return true end
        CharacterBinds:Start(loadStartingBinds)
    end
end

StaticPopupDialogs.KEYBAR_START_BINDS = {
    text = START_DIALOG_TEXT,
    button1 = "Keep current binds",
    button2 = "KeyBar defaults",
    selectCallbackByIndex = true,
    OnButton1 = StartWith(KeepCurrentBinds),
    OnButton2 = StartWith(LoadKeyBarDefaults),
    timeout = 0,
    whileDead = true,
    hideOnEscape = false,
}

CharacterBinds.RESET_OPTIONS = {
    { name = "KeyBar defaults", load = LoadKeyBarDefaults },
    { name = "WoW defaults", load = LoadWoWDefaults },
}

StaticPopupDialogs.KEYBAR_RESET_BINDS = {
    text = "Reset %s's keybinds to %s?\n\nThis replaces every keybind on this character and can't be undone.",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, option)
        if ns.BlockedInCombat() then return end
        CharacterBinds:Start(option.load)
    end,
    showAlert = true,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function CharacterBinds:ConfirmReset(option)
    StaticPopup_Show("KEYBAR_RESET_BINDS", UnitName("player"), option.name, option)
end

EventUtil.RegisterOnceFrameEventAndCallback("VARIABLES_LOADED", function()
    CharacterBinds.variablesLoaded = true
    CharacterBinds:TryRun()
end)
