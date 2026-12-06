local addonName, ns = ...

function ns.Print(message)
    print(("|cff33ccff%s|r: %s"):format(addonName, message))
end

function ns.ShowError(message)
    UIErrorsFrame:AddMessage(message, RED_FONT_COLOR:GetRGB())
end

-- The keys are secure buttons, so the keyboard and its binds can't change in combat.
function ns.BlockedInCombat()
    if not InCombatLockdown() then return false end
    ns.ShowError(ERR_NOT_IN_COMBAT)
    return true
end

function ns.RunOutOfCombat(fn)
    if not InCombatLockdown() then return fn() end
    EventUtil.RegisterOnceFrameEventAndCallback("PLAYER_REGEN_ENABLED", fn)
end
