-- LittleTurtle GW2 setup feature: GW2 UI and Spoken are set up for the player. GW2 UI's welcome
-- window is skipped, its quest window follows Spoken's voice, Spoken's welcome and its invitation
-- in chat are answered, and a few of Spoken's settings are set. What the answers are is in
-- AddonsData.lua.
--
-- The engine is this addon's "Other addons" feature (Modules\OtherAddons.lua there), with the
-- prompts of this addon. Nothing of GW2 UI's or Spoken's code or art is in here: their saved
-- settings are read and written, and where one has a setter of its own it is called.
--
-- Every question or setting is a "prompt" below. Each names the moment it has to be answered at:
--   "loaded"  LittleTurtle GW2's ADDON_LOADED: the addon decides in its PLAYER_LOGIN handler
--             (GW2 UI's welcome)
--   "login"   PLAYER_LOGIN: it decides later than that (Spoken when the world has loaded)
--   "pass"    the normal pass after login (Core\Setup.lua)
-- The first two are the feature's `early` (Core\Setup.lua); the pass runs every prompt again, so
-- that switching the feature on in the middle of a session answers what is still open.
--
-- The rules, for every thing a prompt writes:
--   On a first run (ns:FirstRun, Core\Setup.lua: an account or a character new to this addon,
--   and /ltg defaults), a thing there is no record of is saved and set whatever it holds. One
--   that holds the target already is written down as this addon's, so that a hand change after
--   the first run is told apart and left.
--   Otherwise, only while it is open. A question is open while the addon's own flag says it was
--   not answered; a setting while this addon has not set it and it is on the addon's default.
--   Recorded first. What the thing held goes into the backup (first write wins, nil included):
--   LittleTurtleGW2DB.account.addons[id] = { was = ... } for what the account shares, the
--   character's record (backup[id]) for what Spoken keeps per profile. What was written goes
--   into the feature's ledger.
--   Changed by the player since: left, and remembered as theirs.
--   Switched off: a thing gets back what it held, but only where it still holds what was
--   written. The keys of one answer go back together or not at all.
--   /ltg addons sets the settings again, also over the player's own. A question the player
--   answered is never answered again.
--
-- Nothing here may break another addon, or raise an error because one changed: every table is
-- looked at before it is used, every prompt runs in an error trap, and a prompt whose addon,
-- table or function is not there does nothing and says so on the help page.
local _, ns = ...

local KEY = "addons"

local M = ns:NewModule("Addons", {
    title = "GW2 UI and Spoken setup",
    desc = "Skips the welcome windows of GW2 UI and Spoken and sets a few of their settings. Off: they are as you had them before.",
    -- Off until the player switches it on (the owner, 2026-12-14: "i don't want to auto apply
    -- settings right now"). Nothing is read or written in GW2 UI or Spoken while it is off.
    defaultEnabled = false,
})

-- What the data file says for one addon, read each time: a later version says something else.
local function Data(group)
    local data = ns.addonsData
    local lines = type(data) == "table" and data[group]
    return type(lines) == "table" and lines or {}
end

-- A line of the data file as a thing's target: whether there is such a line, and its value.
local function Line(group, name)
    local value = Data(group)[name]
    return value ~= nil, value
end

------------------------------------------------------------------------------------------------
-- GW2 UI: its welcome window, and its quest window that follows Spoken
--
-- Read in GW2 UI's source (github.com/Mortalknight/GW2_UI, the commit of 2026-12-03; read only,
-- nothing copied or run; not seen in game):
--   Its namespace is the global GW2_ADDON. At its own ADDON_LOADED it makes its settings:
--   GW2_ADDON.settings (the profile in use, AceDB "GW2UI_DATABASE", one "Default" profile for
--   every character unless the player makes another) and GW2_ADDON.private (the character's
--   own, "GW2UI_PRIVATE_DB").
--   The welcome: in its PLAYER_LOGIN handler (Core\GW2_ui.lua), while
--   private.GW2_UI_VERSION is "WELCOME" (the default) the setup window opens; while it is
--   another version than the installed one, its settings window opens on the changelog. Then it
--   writes the installed version (GW2_ADDON.GetVersionString()). So the installed version,
--   written at this addon's ADDON_LOADED (GW2 UI is a dependency and has loaded by then), skips
--   both for this login. Later updates show their changelog as GW2 UI means them to.
--   The quest window: settings.immersiveQuesting.spokenSync (default true), "Follow Spoken
--   Voice" in its HUD settings.

local WELCOME = "WELCOME"

local function GW2()
    local gw = GW2_ADDON
    if type(gw) ~= "table" then return nil, "absent" end
    return gw
end

-- The character's own settings of GW2 UI, with what it takes to mark the welcome as seen.
local function GW2Private()
    local gw, why = GW2()
    if not gw then return nil, why end
    if type(gw.private) ~= "table" or type(gw.GetVersionString) ~= "function" then return nil, "unknown" end
    local ok, version = pcall(gw.GetVersionString)
    if not ok or type(version) ~= "string" or version == "" or version == WELCOME then return nil, "unknown" end
    if type(gw.private.GW2_UI_VERSION) ~= "string" then return nil, "unknown" end
    return { private = gw.private, version = version }
end

-- GW2 UI decides about its welcome in its PLAYER_LOGIN handler, which runs before this addon's.
-- So the welcome is marked as seen at this addon's ADDON_LOADED. The character's record can
-- only be made from PLAYER_LOGIN on (Core\Setup.lua, ns:EarlyState), so until the prompt has
-- run then, `marked` stands for "it was still to be seen": the prompt reads it as unseen, saves
-- that, and writes the same value again.
local marked = false

local function MarkWelcome()
    if Data("gw2").welcomed ~= true then return end
    local found = GW2Private()
    if found and found.private.GW2_UI_VERSION == WELCOME then
        found.private.GW2_UI_VERSION = found.version
        marked = true
    end
end

local function GW2Questing()
    local gw, why = GW2()
    if not gw then return nil, why end
    local settings = type(gw.settings) == "table" and gw.settings.immersiveQuesting
    if type(settings) ~= "table" or type(settings.spokenSync) ~= "boolean" then return nil, "unknown" end
    return settings
end

------------------------------------------------------------------------------------------------
-- Spoken: its welcome, and its invitation in chat
--
-- Spoken's settings are reached through the environment its files run in (the global
-- SpokenEnv): SpokenEnv.Addon.db, an AceDB object made at its own ADDON_LOADED. The welcome is
-- decided at the first PLAYER_ENTERING_WORLD (global.Welcomed, one for the account); the
-- invitation is read 10 seconds after that (profile.Contribute.HideFeedback, in the profile in
-- use, which is the character's own unless the player chose a shared one).

local function SpokenSaved()
    local env = SpokenEnv
    if type(env) ~= "table" then return nil, "absent" end
    local addon = rawget(env, "Addon")
    local db = type(addon) == "table" and addon.db
    if type(db) ~= "table" or type(db.global) ~= "table" or type(db.profile) ~= "table" then return nil, "unknown" end
    return db
end

-- Spoken's settings from the owner's list of 2026-12-02 (spokenPlayback in the data file):
--   quest lines read once per account    Spoken Quests' own settings object (the global
--                                        VoiceOver, its Addon.db.global): the account's
--   the story panel beside the map, places found before, books that stop when closed
--                                        its modules' tables in Spoken's profile
--                                        (profile.Modules.Places and .Readables), which are
--                                        only there while those modules are loaded
--   the narrator's lock                  profile.Frame.LockFrame
--   where the subtitles sit              global.Layout.Subtitle = { top, x }: the account's
-- The profile is the character's own unless the player chose a shared one, so those are set per
-- character, like the invitation. All are written at PLAYER_LOGIN: Spoken and its modules made
-- their tables when they loaded, and its frames are built later. Where Spoken has a setter of
-- its own it is called as well (not public functions: in an error trap, and a setter that
-- fails leaves the setting as it was).

-- One of its modules' tables in the profile in use; nil and why when it is not there.
local function SpokenModule(name)
    local db, why = SpokenSaved()
    if not db then return nil, why end
    local modules = db.profile.Modules
    local settings = type(modules) == "table" and modules[name]
    if type(settings) == "table" then return settings end
    return nil, "absent"
end

-- One of those settings. `default` is Spoken's own; it is this addon's to set while it is
-- on that (or nothing is saved for it) and LittleTurtle GW2 has not set it before. `apply(value)`
-- is Spoken's own setter for it, where it has one.
local function SpokenSetting(name, default, apply)
    return { id = "spoken." .. name,
        read = function(settings) return settings[name] end,
        write = function(settings, value)
            if apply and apply(value) == false then return false end
            settings[name] = value
        end,
        target = function() return Line("spokenPlayback", name) end,
        open = function(_, live, claimed) return not claimed and (live == nil or live == default) end }
end


------------------------------------------------------------------------------------------------
-- The prompts
--
-- A prompt:
--   key, addon, label, said   its name in the surroundings, the addon as players are told of
--                             it, what the help page calls it, and how the page says it was
--                             answered
--   at                        "loaded", "login" or "pass", see the header
--   shared                    true for what the account shares, false for the character's
--   find()                    the addon's table, or nil and "absent" (not installed) or
--                             "unknown" (installed, but what the prompt needs is not there)
--   open(found)               true while the question is unanswered
--   things                    what is written (a list, or a function that returns one):
--       id                    its name in the ledger and in the backup
--       read(found)           what it holds now
--       write(found, value)   sets it; false when that failed
--       target(found)         whether the data file has a line for it, and the value it gets
--                             (nil when that can't be worked out right now)
--       open(found, live, claimed)  for a setting: true while it is this addon's to set
--       hold(found, live)     true while it is not to be written although this is a first run
--                             or /ltg defaults (see the rules above)
--   setting                   not a question: /ltg addons sets it again over the player's own
--   together                  its things are one answer: put back together or not at all
--   quiet                     housekeeping at every load: not said in chat
--   can(found, moment, plan)  false while it can't be written now: it waits for the next login
--   check(found)              false when the addon did not take the answer: the write is undone
--   after(found, moment)      tells the addon (moment "restore": the values were put back)
--   shown(where)              the state the help page shows for it (see StateOf)


local PROMPTS = {
    {
        -- (marked at this addon's ADDON_LOADED, see MarkWelcome, and written down here at
        -- PLAYER_LOGIN, when the character's record can be made)
        key = "gw2.welcome", addon = "GW2 UI", label = "GW2 UI's welcome", said = "welcome skipped",
        at = "login", shared = false,
        find = GW2Private,
        open = function(found) return marked or found.private.GW2_UI_VERSION == WELCOME end,
        things = {
            -- (true: the welcome has been seen. What GW2 UI keeps is a version; any version
            -- stands for "seen", so that its own writing of a newer one is no hand change.)
            { id = "gw2.welcomed",
              read = function(found)
                  if marked then return false end
                  return found.private.GW2_UI_VERSION ~= WELCOME
              end,
              write = function(found, value)
                  marked = false
                  found.private.GW2_UI_VERSION = value and found.version or WELCOME
              end,
              target = function() return Line("gw2", "welcomed") end },
        },
    },
    {
        key = "gw2.spokenSync", addon = "GW2 UI", label = "GW2 UI's quest window", said = "quest window follows Spoken's voice",
        at = "login", shared = true, setting = true,
        find = GW2Questing,
        things = {
            { id = "gw2.spokenSync",
              read = function(settings) return settings.spokenSync end,
              write = function(settings, value) settings.spokenSync = value end,
              target = function() return Line("gw2", "spokenSync") end,
              open = function(_, live, claimed) return not claimed and live == true end },
        },
    },
    {
        key = "spoken.welcome", addon = "Spoken", label = "Spoken's welcome", said = "welcome skipped",
        at = "login", shared = true,
        find = SpokenSaved,
        open = function(db) return not db.global.Welcomed end,
        things = {
            { id = "spoken.Welcomed",
              read = function(db) return db.global.Welcomed end,
              write = function(db, value) db.global.Welcomed = value end,
              target = function() return Line("spoken", "welcomed") end },
        },
    },
    {
        key = "spoken.feedback", addon = "Spoken", label = "Spoken's feedback invitation", said = "feedback invitation hidden",
        at = "login", shared = false, setting = true,
        find = function()
            local db, why = SpokenSaved()
            if not db then return nil, why end
            if type(db.profile.Contribute) ~= "table" then return nil, "unknown" end
            return db.profile.Contribute
        end,
        things = {
            { id = "spoken.HideFeedback",
              read = function(contribute) return contribute.HideFeedback and true or false end,
              write = function(contribute, value) contribute.HideFeedback = value end,
              target = function() return Line("spoken", "hideFeedback") end,
              open = function(_, live, claimed) return not claimed and live == false end },
        },
    },
    {
        key = "spoken.questPlayback", addon = "Spoken", label = "Spoken quest playback",
        at = "login", setting = true, shared = true,
        find = function()
            local addon = type(VoiceOver) == "table" and VoiceOver.Addon
            local db = type(addon) == "table" and addon.db
            if type(db) == "table" and type(db.global) == "table" then return db.global end
            return nil, "absent"
        end,
        things = { SpokenSetting("SkipHeardQuestLines", nil, function(value)
            local addon = VoiceOver.Addon
            if type(addon.SetSkipsHeardQuestLines) == "function" then
                return pcall(addon.SetSkipsHeardQuestLines, addon, value == true)
            end
        end) },
    },
    {
        key = "spoken.places", addon = "Spoken", label = "Spoken places",
        at = "login", setting = true,
        find = function() return SpokenModule("Places") end,
        things = {
            SpokenSetting("showMapPanel", true, function(value)
                local places = type(SpokenEnv) == "table" and rawget(SpokenEnv, "SpokenPlaces") or SpokenPlaces
                if type(places) == "table" and type(places.SetMapPanelShown) == "function" then
                    return pcall(places.SetMapPanelShown, places, value)
                end
            end),
            SpokenSetting("autoplayExplored", true),
        },
    },
    {
        key = "spoken.readables", addon = "Spoken", label = "Spoken book playback",
        at = "login", setting = true,
        find = function() return SpokenModule("Readables") end,
        things = { SpokenSetting("stopOnClose", false) },
    },
    {
        key = "spoken.lock", addon = "Spoken", label = "Spoken narrator lock",
        at = "login", setting = true,
        find = function()
            local db, why = SpokenSaved()
            if db and type(db.profile.Frame) == "table" then return db.profile.Frame end
            return nil, why or "absent"
        end,
        things = { SpokenSetting("LockFrame", false) },
    },
    {
        key = "spoken.subtitle", addon = "Spoken", label = "Spoken subtitles", said = "subtitles just above the cast bar",
        at = "login", shared = true,
        find = function()
            local db, why = SpokenSaved()
            if db and type(SpokenEnv.Subtitle) == "table" then return db.global end
            return nil, why or "absent"
        end,
        things = {
            { id = "spoken.Subtitle",
              read = function(global) return type(global.Layout) == "table" and global.Layout.Subtitle or nil end,
              write = function(global, value)
                  if type(global.Layout) ~= "table" then global.Layout = {} end
                  global.Layout.Subtitle = value and { top = value.top, x = value.x } or nil
              end,
              target = function() return Line("spokenPlayback", "Subtitle") end,
              open = function(_, live, claimed) return live == nil and not claimed end },
        },
        after = function()
            local subtitle = SpokenEnv and SpokenEnv.Subtitle
            if subtitle and subtitle.frame and type(subtitle.Place) == "function" then pcall(subtitle.Place, subtitle) end
        end,
    },
}

local ADDONS = { "GW2 UI", "Spoken" } -- the order of the help page

------------------------------------------------------------------------------------------------
-- Judging and answering

local fresh = {}  -- fresh[prompt key] = { ids = { [id] = value }, early = true }: answered in this session
local broken = {} -- broken[prompt key] = true: it raised an error, or its addon did not take the answer

local function Things(prompt)
    if type(prompt.things) == "function" then return prompt.things() end
    return prompt.things
end

-- Two values of a setting are the same; numbers within half a thousandth (a sound level that
-- went through the game's variables and came back).
local function Same(a, b)
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.0005 end
    if type(a) == "table" and type(b) == "table" then return ns.Fingerprint(a) == ns.Fingerprint(b) end
    return a == b
end

-- What LittleTurtle GW2 set and what the player has taken over, for the account or the character,
-- to read. (The account's are read before the character is known.)
local function View(shared)
    return ns:Ours(KEY, shared), ns:Kept(KEY, shared)
end

-- The backup: for the account, or in this character's record. `create` makes it (for the
-- character, the record too: see ns:EarlyState).
local function Store(shared, create, state)
    if shared then
        local account = ns.db.account
        if create and type(account.addons) ~= "table" then account.addons = {} end
        return type(account.addons) == "table" and account.addons or nil
    end
    state = state or ns:FeatureState(KEY) or (create and ns:EarlyState(KEY)) or nil
    if not state then return nil end
    if type(state.backup) ~= "table" then
        if not create then return nil end
        state.backup = {}
    end
    return state.backup
end

local function Tidy()
    local account = ns.db.account
    if type(account.addons) == "table" and next(account.addons) == nil then account.addons = nil end
end

-- The feature's ledger (Core\Setup.lua). The character's needs its record, which the pass has
-- not made yet at PLAYER_LOGIN.
local function Ledger(shared)
    if not shared and not ns:FeatureState(KEY) then ns:EarlyState(KEY) end
    return ns:Ledger(KEY, shared)
end

-- What is to be done with each thing of a prompt. Nothing is written by this. Returns a list of
-- { thing, live, target, verdict }:
--   "set"      write the target: the question is open, or the setting is this addon's to
--              set, or it still holds what LittleTurtle GW2 wrote and the data file says another
--              value by now, or the player asked for the settings again (`force`)
--   "same"     it holds the target, and LittleTurtle GW2 has written it before
--   "keep"     LittleTurtle GW2 wrote it and the player changed it since: left
--   "own"      answered or set before LittleTurtle GW2 got to it: left, and nothing recorded
--   "wait"     what to write can't be worked out right now
--   "release"  the data file no longer has a line for it, and LittleTurtle GW2 had written it
--   "none"     the data file has no line for it
local function Judge(prompt, found, ours, theirs, store, force)
    local plan = {}
    local open = prompt.open ~= nil and prompt.open(found) and true or false
    -- The first run (Core\Setup.lua): a thing LittleTurtle GW2 has no record of is set whatever it
    -- holds, and one that has the answer already is written down as this addon's, so that a
    -- later hand change is told apart. /ltg defaults (`redo`) also sets what the player changed
    -- after LittleTurtle GW2. Not where the thing holds back (`hold`: the sharing exception, and
    -- what is no choice of the player's).
    local first = ns:FirstRun(prompt.shared and true or false)
    local redo = force and ns:Redoing()
    local waiting = ns:Reconciling() and ns:Missed(KEY, prompt.shared and true or false) or {}
    for _, thing in ipairs(Things(prompt)) do
        local id = thing.id
        local live = thing.read(found)
        local wanted, target = thing.target(found)
        local mine = ours[id]
        local claimed = mine ~= nil or theirs[id] ~= nil or store[id] ~= nil
        local held = thing.hold ~= nil and thing.hold(found, live) and true or false
        -- (a value of another kind than the one LittleTurtle GW2 writes is a later version of the
        -- addon: never written over just because this is a first run)
        local alike = live == nil or type(live) == type(target)
        local verdict
        if not wanted then
            verdict = claimed and "release" or "none"
        elseif target == nil then
            verdict = "wait"
        elseif Same(live, target) then
            verdict = (claimed or first) and "same" or "own"
        elseif held then
            verdict = claimed and "keep" or "own"
        elseif open or (thing.open ~= nil and thing.open(found, live, claimed)) or (force and prompt.setting) or (redo and alike) then
            verdict = "set"
        elseif mine ~= nil and Same(ns.Fingerprint(live), mine) then
            verdict = "set"
        elseif claimed then
            -- (/ltg reconcile takes this addon's value where an update is waiting for it)
            verdict = (waiting[id] and alike) and "set" or "keep"
        elseif first and alike then
            verdict = "set"
        else
            verdict = "own"
        end
        plan[#plan + 1] = { thing = thing, live = live, target = target, verdict = verdict, held = held }
    end
    return plan
end

-- Answers one prompt: judges its things, writes what is to be written (what it held saved
-- first), and writes down in the ledger how each was left. Returns "answered" when something
-- was written, "later" when it has to wait for the next login, "failed" when the addon did not
-- take it (everything this call wrote is then undone), the reason when the addon is not there,
-- and nil when there was nothing to do.
local function Answer(prompt, moment, force, state)
    local found, why = prompt.find()
    if not found then return why or "absent" end
    local shared = prompt.shared
    local ours, theirs = View(shared)
    local plan = Judge(prompt, found, ours, theirs, Store(shared, false, state) or {}, force)

    local writes, notes = false, false
    for _, step in ipairs(plan) do
        local verdict, mine = step.verdict, ours[step.thing.id]
        if verdict == "set" or verdict == "release" then
            writes = true
        elseif verdict == "keep" and (mine ~= nil or (not step.thing.derived and ns:Passed(KEY, shared, step.thing.id, step.target))) then
            notes = true -- newly the player's, or LittleTurtle GW2 has another value for it than last time
        elseif verdict == "same" and (mine == nil or not Same(mine, ns.Fingerprint(step.target))) then
            notes = true -- this addon's again
        end
    end
    if not (writes or notes) then return nil end
    if writes and prompt.can and not prompt.can(found, moment, plan) then return "later" end

    local ledger = Ledger(shared)
    local store = Store(shared, true, state)
    local done, made, failed = {}, {}, false
    for _, step in ipairs(plan) do
        if step.verdict == "set" then
            local id = step.thing.id
            if store[id] == nil then
                store[id] = { was = step.live } -- first write wins
                made[id] = true
            end
            done[#done + 1] = step
            if step.thing.write(found, step.target) == false then failed = true break end
        end
    end
    if not failed and #done > 0 and prompt.check and not prompt.check(found) then failed = true end
    if failed then
        for _, step in ipairs(done) do step.thing.write(found, step.live) end
        for id in pairs(made) do store[id] = nil end
        Tidy()
        return "failed"
    end

    -- What the data file no longer names goes back to what it was, if it is still as
    -- LittleTurtle GW2 left it; the things of one answer together or not at all.
    local function Untouched(step)
        local mine = ours[step.thing.id]
        return store[step.thing.id] ~= nil and mine ~= nil and Same(ns.Fingerprint(step.live), mine)
    end
    local together = true
    for _, step in ipairs(plan) do
        if step.verdict == "release" and prompt.together and not Untouched(step) then together = false end
    end

    local changed = #done > 0
    for _, step in ipairs(plan) do
        local id, verdict = step.thing.id, step.verdict
        if verdict == "set" or verdict == "same" then
            ledger:Settle(id, verdict, step.target)
        elseif verdict == "keep" then
            -- (with the value it was judged against, so that an update that is waiting for it
            -- is noticed; not for a value that is worked out from the player's own, the
            -- fishing levels)
            if step.thing.derived then ledger:Settle(id, "keep") else ledger:Settle(id, "keep", step.target) end
        elseif verdict == "release" then
            if together and Untouched(step) then
                step.thing.write(found, store[id].was)
                ledger:Settle(id, "back")
                changed = true
            else
                ledger:Settle(id, "drop")
            end
            store[id] = nil
        end
    end
    Tidy()
    if changed and prompt.after then prompt.after(found, moment) end
    if #done == 0 then return nil end

    if not prompt.quiet then
        local told = fresh[prompt.key]
        if not told or told.told then
            told = { ids = {}, early = moment ~= "pass" }
            fresh[prompt.key] = told
        end
        for _, step in ipairs(done) do told.ids[step.thing.id] = step.target end
    end
    return "answered"
end

-- Answers a prompt with its errors trapped: an addon that has changed makes its prompt do
-- nothing, and never raises an error at login.
local function Run(prompt, moment, force, state)
    local ok, result = pcall(Answer, prompt, moment, force, state)
    if not ok then
        broken[prompt.key] = true
        ns:Debug("Addons:", prompt.key, tostring(result))
        return "failed"
    end
    if result == "failed" then broken[prompt.key] = true end
    return result
end

-- Where a prompt stands, without writing anything; the second value is what `find` gave.
--   "absent"   its addon is not installed
--   "unknown"  the addon is there, but not what the prompt needs
--   "open"     it would be answered now
--   "later"    it waits: what to write can't be worked out right now
--   "ours"     answered by LittleTurtle GW2, and still so
--   "theirs"   answered by LittleTurtle GW2 and changed by the player since
--   "own"      answered before LittleTurtle GW2 got to it
local function StateOf(prompt, state)
    local ok, where, found = pcall(function()
        local found, why = prompt.find()
        if not found then return why or "absent" end
        if broken[prompt.key] then return "unknown", found end
        local ours, theirs = View(prompt.shared)
        local plan = Judge(prompt, found, ours, theirs, Store(prompt.shared, false, state) or {}, false)
        local has = {}
        for _, step in ipairs(plan) do
            has[step.verdict] = true
            -- (a thing that was held back, the sharing exception say, is not "answered by
            -- LittleTurtle GW2" because the flag beside it holds this addon's value)
            if step.held and step.verdict == "own" then has.spared = true end
        end
        local where = has.keep and "theirs" or has.set and "open" or has.wait and "later" or (has.same and not has.spared) and "ours" or "own"
        if prompt.shown then where = prompt.shown(where) end
        return where, found
    end)
    if not ok then return "unknown" end
    return where, found
end

------------------------------------------------------------------------------------------------
-- The feature

-- The early phase (Core\Setup.lua): before the other addons decide what to show.
function M:Early(moment)
    if moment == "loaded" then pcall(MarkWelcome) end
    for _, prompt in ipairs(PROMPTS) do
        if prompt.at == moment then Run(prompt, moment) end
    end
    if moment == "login" then
        -- What is set for the account is put back by the character's record being there when
        -- the feature is switched off, so there has to be one from now on.
        if Store(true) then ns:EarlyState(KEY) end
        marked = false -- written down by now, or its prompt failed: what GW2 UI holds counts
    end
end

-- "a", "a and b", "a, b and c"
local function Join(words)
    if #words < 2 then return words[1] or "nothing" end
    return table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

function M:Apply(state, force)
    for _, prompt in ipairs(PROMPTS) do Run(prompt, "pass", force, state) end

    -- What this session answered and has not said yet, by addon. What was answered before the
    -- pass is counted for it here, so that a pass that brings the feature up to date says so.
    local names, seen = {}, {}
    for _, prompt in ipairs(PROMPTS) do
        local told = fresh[prompt.key]
        if told and not told.told then
            told.told = true
            if not seen[prompt.addon] then
                seen[prompt.addon] = true
                names[#names + 1] = prompt.addon
            end
            if told.early then
                local ledger = Ledger(prompt.shared)
                for id, value in pairs(told.ids) do
                    if ledger:Value(id) == ns.Fingerprint(value) then ledger:Settle(id, "set", value) end
                end
            end
        end
    end
    if #names == 0 then return true end
    return true, ("set up for you: %s."):format(Join(names))
end

-- Puts back what the feature wrote, where the thing still holds it. Returns false and why when
-- an addon whose things are waiting to go back is not loaded: its backup then stays.
function M:Restore(state)
    local stuck = {}
    for _, prompt in ipairs(PROMPTS) do
        local ok, why = pcall(function()
            local shared = prompt.shared
            local store = Store(shared, false, state)
            if not store then return end
            local things, any = Things(prompt), false
            for _, thing in ipairs(things) do
                if store[thing.id] ~= nil then any = true end
            end
            if not any then return end
            local found = prompt.find()
            if not found then return "it is not loaded" end

            local ours, theirs = View(shared)
            local steps, all = {}, true
            for _, thing in ipairs(things) do
                local entry = store[thing.id]
                if entry ~= nil then
                    local live, mine = thing.read(found), ours[thing.id]
                    local _, target = thing.target(found)
                    -- still what was written: as the ledger has it, or, for a thing the player
                    -- had changed and has changed back, the value the data file names
                    local still = (mine ~= nil and Same(ns.Fingerprint(live), mine))
                        or (mine == nil and theirs[thing.id] and target ~= nil and Same(live, target))
                    if not still then all = false end
                    steps[#steps + 1] = { thing = thing, entry = entry, still = still and true or false }
                end
            end
            local ledger, changed = Ledger(shared), false
            for _, step in ipairs(steps) do
                if step.still and (all or not prompt.together) then
                    if step.thing.write(found, step.entry.was) == false then return "the game did not take it" end
                    changed = true
                end
                store[step.thing.id] = nil
                ledger:Settle(step.thing.id, "drop")
            end
            if changed and prompt.after then prompt.after(found, "restore") end
        end)
        if not ok or why then
            stuck[#stuck + 1] = ("%s (%s)"):format(prompt.label, ok and why or "an error")
        end
    end
    fresh, broken = {}, {}
    Tidy()
    if #stuck > 0 then
        return false, "these could not be set back: " .. table.concat(stuck, ", ")
    end
    ns:Forget(KEY) -- the account's answers are no longer this addon's
    return true, "GW2 UI and Spoken have back what LittleTurtle GW2 had set for you."
end

-- What the feature works with that can come and go: which prompts find their addon. The pass
-- after login looks at the feature again when this is not what it was.
function M:Surroundings()
    local around = {}
    for _, prompt in ipairs(PROMPTS) do
        local ok, found = pcall(prompt.find)
        if ok and found then around[#around + 1] = prompt.key end
    end
    return table.concat(around, " ")
end

-- Its page in the help window (how the pages are written: Core\IntroWindow.lua): what was set,
-- addon by addon; then what could not be set, what waits, and what the player has changed since.
function M:Describe(state)
    local applied = state ~= nil and state.status == "applied" and self.enabled
    local phrases, unset, later, own, ownSeen = {}, {}, {}, {}, {}
    for _, prompt in ipairs(PROMPTS) do
        local where, found = StateOf(prompt, state)
        local waits = where == "later" or (where == "open" and applied)
        if where == "ours" or ((where == "open" or where == "later") and not applied) then
            local said = prompt.said
            if type(said) == "function" then
                local ok, words = pcall(said, found)
                said = ok and words or nil
            end
            if said then
                phrases[prompt.addon] = phrases[prompt.addon] or {}
                table.insert(phrases[prompt.addon], said)
            end
        elseif waits then
            later[#later + 1] = prompt.label
        elseif where == "unknown" then
            unset[#unset + 1] = prompt.label .. ": not in this version of it."
        elseif where == "theirs" and not ownSeen[prompt.addon] then
            ownSeen[prompt.addon] = true
            own[#own + 1] = prompt.addon
        end
    end
    local lines = { applied and "Set for you in GW2 UI and Spoken:" or "Sets these in GW2 UI and Spoken:" }
    for _, addon in ipairs(ADDONS) do
        if phrases[addon] then lines[#lines + 1] = ("- %s: %s"):format(addon, table.concat(phrases[addon], ", ")) end
    end
    if #lines == 1 then
        lines[2] = applied and "- Nothing was waiting to be set." or "- Nothing is waiting to be set."
    end
    local blocks = { table.concat(lines, "\n") }
    blocks[#blocks + 1] = ns.Listed("Not set:", unset)
    blocks[#blocks + 1] = ns.Listed("Follows at your next login:", later)
    blocks[#blocks + 1] = ns.Listed("Left as you have it:", #own > 0 and { "Your changes in " .. Join(own) .. "." } or {})
    return table.concat(blocks, "\n\n")
end

ns:RegisterFeature({
    key = KEY, order = 1,
    module = M,
    title = M.title,
    help = "set up GW2 UI and Spoken again: what is still open, and the settings",
    revision = 1,
    targets = function() return ns.addonsData end,
    surroundings = function() return M:Surroundings() end,
    early = function(moment) M:Early(moment) end,
    apply = function(state, force) return M:Apply(state, force) end,
    restore = function(state) return M:Restore(state) end,
    describe = function(state) return M:Describe(state) end,
})
