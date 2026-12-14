-- LittleTurtle GW2: /ltg and /littleturtlegw2.
local _, ns = ...

local function ListModules()
    ns:Print("modules:")
    for _, module in ipairs(ns.moduleOrder) do
        local state = module.enabled and "|cff40ff40on|r" or "|cffff4040off|r"
        print(("   %s [%s] - %s: %s"):format(module.name, state, module.title, module.desc))
    end
end

-- /ltg commands, and anything /ltg doesn't know.
local function Commands()
    ns:Print("version", ns.version)
    print("   /ltg - open options")
    print("   /ltg help - what LittleTurtle GW2 set up on this character")
    print("   /ltg list - show modules")
    print("   /ltg enable <module> | disable <module> | toggle <module>")
    print("   /ltg debug - toggle debug messages")
    local names = {}
    for name in pairs(ns.commands) do
        names[#names + 1] = name
    end
    table.sort(names)
    for _, name in ipairs(names) do
        print(("   /ltg %s - %s"):format(name, ns.commands[name].help or ""))
    end
end

-- Modules add their own subcommands here, usually in OnEnable, and remove them in OnDisable.
-- The setup features' commands are added once and stay (Core\Setup.lua): /ltg layout also
-- switches the feature on.
ns.commands = {}

function ns:RegisterCommand(name, fn, help)
    self.commands[name:lower()] = { fn = fn, help = help }
end

function ns:UnregisterCommand(name)
    self.commands[name:lower()] = nil
end

-- By module name ("GameSettings") or, for a setup feature, its command ("settings").
local function SetByName(name, value)
    local module = ns:GetModule(name)
    if not module then
        local feature = ns:FindFeature(name)
        module = feature and feature.module
    end
    if not module then
        ns:Print("no module named '" .. tostring(name) .. "'. Try /ltg list.")
        return
    end
    if value == nil then value = not module.enabled end
    ns:SetModuleEnabled(module, value)
    ns:Print(module.title, value and "switched on." or "switched off.")
end

SLASH_LITTLETURTLEGW21 = "/ltg"
SLASH_LITTLETURTLEGW22 = "/littleturtlegw2"
SlashCmdList["LITTLETURTLEGW2"] = function(message)
    local command, rest = (message or ""):match("^%s*(%S*)%s*(.-)%s*$")
    command = command:lower()

    if command == "" or command == "options" or command == "config" then
        ns:OpenSettings()
    elseif command == "list" then
        ListModules()
    elseif command == "enable" then
        SetByName(rest, true)
    elseif command == "disable" then
        SetByName(rest, false)
    elseif command == "toggle" then
        SetByName(rest, nil)
    elseif command == "debug" then
        ns.db.debug = not ns.db.debug
        ns:Print("debug messages", ns.db.debug and "on." or "off.")
    elseif command == "help" then
        ns:ShowIntro()
    elseif ns.commands[command] then
        ns.commands[command].fn(rest)
    else
        Commands()
    end
end
