-- LittleTurtle GW2: builds the pages under Options > AddOns from the module list.
--
-- Two pages (the owner, 2026-12-01, of the one long page there was: "ugly / not user friendly",
-- and of this arrangement: "i like the sub page model"):
--   LittleTurtle GW2                the main page: the help button, then nothing but on/off switches
--                               under four headers. /ltg and the turtle's right-click open it.
--   LittleTurtle GW2 > Keybindings  a sub-page with the four modifier dropdowns. The game folds it
--                               away in the AddOns list until the player opens the arrow, so the
--                               main page has a "Modifier keys [Change]" button under the
--                               Keybindings switch that opens it.
-- A row that only means something while another is on sits under it, indented, and is grey while
-- that one is off (the game's own parent and child rows).
--
-- What is on the main page, and in which order, is PAGE below. The texts are the modules': a
-- switch reads as the module's `label` (or its title) with its `desc` as the tooltip, an option
-- as its `name` and `tooltip`. A module that PAGE does not list comes last, under a header of
-- its own (see the template in Modules.lua).
--
-- Everything beyond the checkboxes is the game's own too, and is left out or replaced on a
-- client that lacks it:
--   no sub-page function (or no button to open it with)  the dropdowns sit under the Keybindings
--                                                        switch on the main page
--   no parent and child rows   the same rows, flat; a row whose label leans on the one above
--                              it gets a label that stands by itself
--   no headers                 one flat list in the same order
--   no dropdowns, no button    those rows are left out; /ltg keybinds and /ltg help still work
local _, ns = ...

-- A row is a module's on/off switch ({ module = name }) or one of its options ({ module = name,
-- option = key }). `children` are the rows under it. `flat` is a child's label where the client
-- can't indent it. `modifiers = true` stands for the modifier keys: the button that opens their
-- page, or the dropdowns themselves.
local PAGE = {
    { header = "Set up for you", tooltip = "Each part is set up once per character. Switch one off to get back what you had." },
    { module = "Addons" },
}

local HELP = { "What LittleTurtle GW2 set up", "Show", "Opens the help window: what was set up on this character, one page per part. Also /ltg help." }

-- The sub-page, and the button on the main page that opens it.
local MODIFIERS = {
    module = "Keybinds",
    page = "Keybindings",
    button = { "Modifier keys", "Change", "Pick the key you hold for each action bar: none, Ctrl, Shift or Alt." },
    header = "Key held for each bar",
    tooltip = "Every bar uses the same keys. Hold this bar's key to use it.",
}

local dropdowns = {}    -- { setting = ..., get = ... } for each dropdown on the pages
local switches = {}     -- switches[module name] = the setting behind that module's on/off checkbox
local fromPanel = false -- true while a checkbox on the page is telling its module
local telling = false   -- true while a checkbox is told to show the saved value (RefreshSwitch)

local function VariableName(...)
    return "LittleTurtleGW2_" .. table.concat({ ... }, "_")
end

-- Returns the setting and the row (the game's "initializer"; nil on a client that returns none).
local function AddCheckbox(category, variable, key, tbl, label, tooltip, default, onChanged)
    local setting = Settings.RegisterAddOnSetting(
        category, variable, key, tbl, Settings.VarType.Boolean, label, default and true or false)
    if onChanged then
        setting:SetValueChangedCallback(function(_, value)
            -- The game also runs this when the checkbox is only told to look again
            -- (RefreshSwitch). Nothing has changed then.
            if telling then return end
            fromPanel = true
            local ok, problem = pcall(onChanged, value)
            fromPanel = false
            if not ok then error(problem, 0) end
        end)
    end
    return setting, Settings.CreateCheckbox(category, setting, tooltip)
end

-- The game's dropdown needs all of these.
local function HasDropdowns()
    return type(Settings.CreateDropdown) == "function" and type(Settings.RegisterProxySetting) == "function"
        and type(Settings.CreateControlTextContainer) == "function" and Settings.VarType.String ~= nil
end

-- A dropdown of the option's `choices`. Its value is read and written through get and set, so
-- the module decides what a change does.
local function AddDropdown(category, variable, option, label, get, set)
    local setting = Settings.RegisterProxySetting(
        category, variable, Settings.VarType.String, label, option.default, get, set)
    local function Choices()
        local container = Settings.CreateControlTextContainer()
        for _, choice in ipairs(option.choices) do
            container:Add(choice[1], choice[2])
        end
        return container:GetData()
    end
    local row = Settings.CreateDropdown(category, setting, Choices, option.tooltip)
    dropdowns[#dropdowns + 1] = { setting = setting, get = get }
    return setting, row
end

local function Option(module, key)
    for _, option in ipairs(module.options) do
        if option.key == key then return option end
    end
end

-- True when the game can put a row under this one.
local function CanNest(row)
    return type(row) == "table" and type(row.SetParentInitializer) == "function"
end

-- Puts `row` under `parent`: indented, and grey while `allowed` says no. The game looks again
-- whenever the parent's setting says it changed. On another page than its parent the row is not
-- indented, and follows it all the same.
local function Nest(row, parent, allowed)
    if CanNest(parent) and CanNest(row) then
        row:SetParentInitializer(parent, allowed)
    end
end

function ns:InitSettings()
    -- The modern Settings API is expected on Forever; without it, /ltg still works.
    if not (Settings and Settings.RegisterVerticalLayoutCategory and Settings.RegisterAddOnSetting) then
        self:Debug("Settings API not available; options panel skipped")
        return
    end

    local category, layout = Settings.RegisterVerticalLayoutCategory("LittleTurtle GW2")
    local canAdd = layout ~= nil and layout.AddInitializer ~= nil
    local canButton = canAdd and type(CreateSettingsButtonInitializer) == "function"
    local canHeader = type(CreateSettingsListSectionHeaderInitializer) == "function"
    local withDropdowns = HasDropdowns()
    dropdowns, switches = {}, {}
    self.settingsCategory, self.settingsSubcategory = nil, nil

    local function AddHeader(to, name, tooltip)
        if canHeader and to ~= nil and to.AddInitializer ~= nil then
            to:AddInitializer(CreateSettingsListSectionHeaderInitializer(name, tooltip))
        end
    end

    -- At the top: the window that explains what has been set up.
    if canButton then
        layout:AddInitializer(CreateSettingsButtonInitializer(HELP[1], HELP[2], function() ns:ShowIntro() end, HELP[3], true))
    end

    -- The sub-page, where the client has all it takes: the function, the dropdowns, and the
    -- button that leads there.
    local subcategory, sublayout
    if ns.modules[MODIFIERS.module] and withDropdowns and canButton and type(Settings.RegisterVerticalLayoutSubcategory) == "function" then
        subcategory, sublayout = Settings.RegisterVerticalLayoutSubcategory(category, MODIFIERS.page)
    end

    local placed = {} -- placed[variable] = true for each row that is on a page

    -- A module's switch or one of its options, on `where` (a category). Under another row when
    -- there is one: `under` is that row and `allowed` says whether it is on. Returns the row,
    -- and what says whether this one is on, for its own children.
    local function AddRow(where, module, option, label, under, allowed)
        local row, on
        if not option then
            placed[VariableName(module.name, "enabled")] = true
            switches[module.name], row = AddCheckbox(where, VariableName(module.name, "enabled"), module.name, self.db.enabled,
                label, module.desc, module.defaultEnabled,
                function(value) ns:SetModuleEnabled(module, value) end)
            on = function() return ns.db.enabled[module.name] == true end
        else
            placed[VariableName(module.name, option.key)] = true
            local function Changed(value)
                if module.OnOptionChanged then
                    module:OnOptionChanged(option.key, value)
                end
            end
            local _
            if option.choices then
                _, row = AddDropdown(where, VariableName(module.name, option.key), option, label,
                    option.get or function() return module.db[option.key] end,
                    option.set or function(value)
                        module.db[option.key] = value
                        Changed(value)
                    end)
            else
                _, row = AddCheckbox(where, VariableName(module.name, option.key), option.key, module.db,
                    label, option.tooltip, option.default, Changed)
                on = function() return module.db[option.key] == true end
            end
        end
        Nest(row, under, allowed)
        return row, on
    end

    -- The modifier keys, under the Keybindings switch: the button to their page, and the
    -- dropdowns there; or, without the page, the dropdowns right here.
    local function AddModifiers(under, allowed)
        local module = ns.modules[MODIFIERS.module]
        if not (module and withDropdowns) then return end
        if subcategory then
            local button = CreateSettingsButtonInitializer(MODIFIERS.button[1], MODIFIERS.button[2],
                function() ns:OpenModifierPage() end, MODIFIERS.button[3], true)
            Nest(button, under, allowed)
            layout:AddInitializer(button)
            AddHeader(sublayout, MODIFIERS.header, MODIFIERS.tooltip)
        end
        for _, option in ipairs(module.options) do
            if option.choices then
                local label = option.name or option.key
                if not subcategory and not CanNest(under) then
                    label = module.title .. ": " .. label -- flat on the main page: it names its switch
                end
                AddRow(subcategory or category, module, option, label, under, allowed)
            end
        end
    end

    local function AddEntry(entry, under, allowed)
        if entry.header then
            AddHeader(layout, entry.header, entry.tooltip)
            return
        end
        if entry.modifiers then
            AddModifiers(under, allowed)
            return
        end
        local module = ns.modules[entry.module]
        local option = module and entry.option and Option(module, entry.option)
        if not module or (entry.option and not option) then return end
        if option and option.choices and not withDropdowns then return end
        local label
        if option then
            label = option.name or option.key
        else
            label = module.label or module.title
        end
        if under ~= nil and not CanNest(under) and entry.flat then label = entry.flat end
        local row, on = AddRow(category, module, option, label, under, allowed)
        for _, child in ipairs(entry.children or {}) do
            AddEntry(child, row or false, on) -- false: a parent the client gave no row for
        end
    end

    for _, entry in ipairs(PAGE) do
        AddEntry(entry)
    end

    -- What PAGE does not list: a module gets a header of its own, where its switch reads
    -- "Enable" and its options sit under it. An option of a listed module follows, named in full.
    for _, module in ipairs(self.moduleOrder) do
        local row, on
        local own = not placed[VariableName(module.name, "enabled")]
        if own then
            AddHeader(layout, module.title)
            row, on = AddRow(category, module, nil, canHeader and canAdd and "Enable" or module.title)
        end
        for _, option in ipairs(module.options) do
            if not placed[VariableName(module.name, option.key)] and (withDropdowns or not option.choices) then
                local label = option.name or option.key
                if not (own and CanNest(row)) then label = module.title .. ": " .. label end
                AddRow(category, module, option, label, row, on)
            end
        end
    end

    Settings.RegisterAddOnCategory(category)
    self.settingsCategory, self.settingsSubcategory = category, subcategory
end

-- Makes the dropdowns show their current values. A module calls this when it changed one from
-- outside the page, or when choosing one changed another.
function ns:RefreshOptions()
    for _, entry in ipairs(dropdowns) do
        local setting = entry.setting
        if setting.NotifyUpdate then
            setting:NotifyUpdate()
        elseif setting.SetValue then
            setting:SetValue(entry.get()) -- the value it already has, so nothing is applied twice
        end
    end
end

-- Makes a module's on/off checkbox show the saved value, after something other than the page
-- has flipped the switch (the question mark's right-click, /ltg enable, /ltg layout). The game
-- then also looks again at the rows under it, so they go grey or come back. ns:SetModuleEnabled
-- calls this. The checkbox reads the same saved value, so a page that is opened later is right
-- anyway; this is for one that is open.
function ns:RefreshSwitch(module)
    if fromPanel or telling then return end -- the page flipped it: the game has told everyone
    local setting = switches[module.name]
    if setting and setting.NotifyUpdate then
        telling = true
        local ok, problem = pcall(setting.NotifyUpdate, setting)
        telling = false
        if not ok then error(problem, 0) end
    end
end

local function Open(category)
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
        return true
    end
    return false
end

-- /ltg, the turtle's right-click and the help window's Options button: the main page.
function ns:OpenSettings()
    if not Open(self.settingsCategory) then
        self:Print("Options panel is not available. /ltg commands lists what you can type instead.")
    end
end

-- The "Change" button under the Keybindings switch: the page with the modifier dropdowns.
function ns:OpenModifierPage()
    if not Open(self.settingsSubcategory) then
        self:OpenSettings()
    end
end
