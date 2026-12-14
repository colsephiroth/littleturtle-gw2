-- LittleTurtle GW2: shared namespace and small helpers.
-- Every file receives the same (addonName, ns) pair from the client.
local addonName, ns = ...

ns.name = addonName
ns.version = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")) or "dev"
-- Released builds have the real version filled in by the packager; a copy straight from the
-- repository still has the placeholder.
if ns.version:find("^@") then ns.version = "dev" end

local PREFIX = "|cff4fc37aLittleTurtle GW2|r: "

function ns:Print(...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring((select(i, ...)))
    end
    print(PREFIX .. table.concat(parts, " "))
end

function ns:Debug(...)
    if self.db and self.db.debug then
        self:Print("|cff888888[debug]|r", ...)
    end
end

-- Deep-copies any keys from `defaults` that are missing in `target`.
-- Existing user values are never overwritten.
function ns.ApplyDefaults(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then
                target[key] = {}
            end
            ns.ApplyDefaults(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

-- Exposed for /run and for other addons; not required internally.
_G.LittleTurtleGW2 = ns
