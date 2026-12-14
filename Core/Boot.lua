-- LittleTurtle GW2: startup sequence. Listed last in the .toc so every module is registered.
--   ADDON_LOADED  the saved data, the modules, the early phase ("loaded"), the options panel
--   PLAYER_LOGIN  the modules switch on, the early phase ("login"), the setup pass is started
local addonName, ns = ...

local boot = {}

-- SavedVariables exist once ADDON_LOADED fires for this addon.
ns:RegisterEvent(boot, "ADDON_LOADED", function(_, _, loadedName)
    if loadedName ~= addonName then return end
    ns:UnregisterEvent(boot, "ADDON_LOADED")
    ns:InitDatabase()
    ns:InitModules()
    ns:NoteFirstRun() -- is this an account LittleTurtle GW2 has never set up? (Core\Setup.lua)
    -- What a setup feature has to do before the other addons decide what to show at login
    -- (Core\Setup.lua, "Early"). The saved data and the switches are there from here on.
    ns:RunEarly("loaded")
    ns:InitSettings()
end)

-- Game data is ready at PLAYER_LOGIN, so modules switch on here. The setup features are applied
-- a little later, once the world has loaded, and only where that has not been done yet; one that
-- is applied is brought up to date then, when LittleTurtle GW2's setup or what is around it changed.
ns:RegisterEvent(boot, "PLAYER_LOGIN", function()
    ns:UnregisterEvent(boot, "PLAYER_LOGIN")
    ns:EnableSavedModules()
    ns:NoteFirstRun(true) -- and the character
    ns:RunEarly("login")
    ns:StartSetup()
    ns:Debug("loaded version", ns.version)
end)
