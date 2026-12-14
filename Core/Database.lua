-- LittleTurtle GW2: saved settings (account-wide, stored in LittleTurtleGW2DB).
local _, ns = ...

local DB_VERSION = 1

local defaults = {
    version = DB_VERSION,
    debug = false,
    enabled = {}, -- enabled[moduleName] = boolean
    modules = {}, -- modules[moduleName] = that module's own settings, and what it keeps for itself (Keybinds: the game's default keys, once looked up)
    chars = {},   -- chars["Name-Realm"] = what the setup features did on that character (Core\Setup.lua)
    account = {}, -- for the things every character shares (bindings, settings, other addons' settings): what was there
                  -- before, and in `ours` and `theirs` what LittleTurtle GW2 set and what the player has changed since
}

-- migrations[n] brings a database saved by version n - 1 up to version n.
local migrations = {}

-- Called once from Boot.lua after SavedVariables are available.
function ns:InitDatabase()
    if type(LittleTurtleGW2DB) ~= "table" then
        LittleTurtleGW2DB = {}
    end
    local db = LittleTurtleGW2DB

    for version = (tonumber(db.version) or 0) + 1, DB_VERSION do
        if migrations[version] then
            migrations[version](db)
        end
    end
    ns.ApplyDefaults(db, defaults)
    db.version = DB_VERSION

    self.db = db
end
