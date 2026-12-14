-- LittleTurtle GW2: the setup features. On by default, always reversible (the owner's rule, 2026-11-30),
-- and kept up to date by themselves (the owner, 2026-12-01: "people also shouldn't have to do
-- anything on new updates, the addon should just take care of that").
--
-- A setup feature is a module that changes something the game keeps: the Edit Mode layout, the
-- keybindings, game settings, OneForAll's profile, who draws the marks on the map. The module's
-- on/off switch is the feature:
--   on   it is applied. On each character that happens by itself shortly after the first login,
--        and what was there before is saved first. After that it is kept up to date: when a new
--        version of LittleTurtle GW2 sets something else, or an addon the feature works with has come
--        or gone, the pass after login brings it in line, without a command.
--   off  what was there before is put back, and that backup is dropped.
-- What the player changes by hand afterwards stays. Nothing is changed in combat: it waits for
-- combat to end.
--
-- A module adds its feature when its file loads:
--   ns:RegisterFeature({
--       key = "layout",                -- also its command: /ltg layout applies it again now
--       order = 1,                     -- features are applied in this order
--       module = M,                    -- the module whose switch this is
--       title = "Interface layout",
--       help = "what /ltg layout does, for the command list",
--       reload = true,                 -- applying it or putting it back wants a /reload
--       apply = function(state, force) return true, "for the chat window", "a short remark" end,
--       restore = function(state) return true, "for the chat window" end,
--       describe = function(state) return "text for its page in the help window" end,
--                                      -- short, with "-" lists; see Core\IntroWindow.lua
--       targets = function() return ns.itsData end,   -- the data its targets come from, see below
--       -- optional:
--       baseline = function(shared) return { id = value } end, -- what the release v2 set, see below
--       revision = 1,                                 -- see below
--       surroundings = function() return "" end,      -- see below
--       ready = function() return true end,           -- false while the game can't take it yet:
--       notReady = "why, and what to do then",        --   the pass after login waits a little for it
--       needs = function() return nil end,            -- words ("needs Questie") while something
--                                                     --   it can't do without is missing, such
--                                                     --   as another addon. Until that is there
--                                                     --   nothing is applied and nothing is
--                                                     --   recorded, so it is applied at the
--                                                     --   first login that has it
--       changed = function() end,                     -- called after every apply and restore,
--                                                     --   also one that failed
--       early = function(moment) end,                 -- called before the pass, see "Early" below
--       arguments = function(text) return true end,   -- /ltg layout <text>; false stops the command
--   })
--
-- `state` is this character's record of the feature, in LittleTurtleGW2DB.chars["Name-Realm"]:
--   state.status   "applied" or "failed"
--   state.reason   why it failed
--   state.note     a remark that goes with "applied"
--   state.backup   what was there before. It belongs to the feature, which writes each thing
--                  into it before changing that thing, and only if it is not in there yet: a
--                  later apply must not replace it with LittleTurtle GW2's own setup.
--   state.sig, state.rev, state.around   what the record was made against, see below
--   state.ours, state.theirs             what LittleTurtle GW2 set on this character, see below
--   state.updateError                    why it could not be brought up to date, if it could not
-- What every character shares is backed up in LittleTurtleGW2DB.account instead, by the features
-- that have such things, so that a second character does not back up the first one's result.
--
-- Keeping up to date. A record is made against three things, and the pass after login looks at a
-- feature again when one of them is no longer what the record has:
--   its signature (state.sig)       a short text worked out from the data `targets` returns. A
--                                   change in a data file changes it; nobody has to remember to
--                                   bump a number.
--   its revision (state.rev)        the feature's `revision`, a number bumped by hand when what
--                                   the feature does changes in a way its data does not show.
--   its surroundings (state.around) the text `surroundings` returns: what the feature works with
--                                   that can come and go, such as another addon or a function of
--                                   the game.
-- A feature that is applied is then brought up to date; one that failed is tried again. Either
-- way it is tried once: the record then holds the new three, whether it worked or not, so a
-- feature that keeps failing is not tried at every login. A feature that is switched off is never
-- touched, and one that has never been applied on this character gets its first apply as before.
--
-- `force` says how apply goes about it. True when the player asked (/ltg layout, or a switch put
-- back on after it could only half be put back): every thing is set, also what the player changed
-- by hand. False for everything LittleTurtle GW2 does by itself, the first apply included: each thing
-- is then judged against what LittleTurtle GW2 set last time, which a ledger remembers:
--   local ledger = ns:Ledger("layout", shared)   -- for the account (true) or this character
--   local how = ledger:How(force)
--   ledger:Manage(how, id, live, target, write, backup, key)
--   ledger:Release(id, live, write, backup, key) -- for a thing the feature no longer manages
-- For each thing (a setting, a key, ...; `id` names it), with `live` what it is now and `target`
-- what LittleTurtle GW2 wants it to be:
--   it has the target already        nothing to do; it counts as LittleTurtle GW2's
--   it is as LittleTurtle GW2 set it     it gets the new target
--   the player changed it since      left alone, and remembered as theirs, until they ask for
--                                    the feature again; said once, not at every login
--   it is new to LittleTurtle GW2        what it was is saved in `backup[key]` (first write wins),
--                                    then it gets the target
--   LittleTurtle GW2 no longer manages   it gets its backup again if it is still as LittleTurtle GW2 set
--   it (Release)                     it; either way the backup and the claim are dropped
-- The ledger is two tables of id -> value: `ours`, what LittleTurtle GW2 set, and `theirs`, the ids
-- the player has taken over. A table or a long text is kept as its signature. They live in
-- LittleTurtleGW2DB.account.ours[key] and .theirs[key] for what the account shares, and in
-- state.ours and state.theirs for the character.
--
-- Records made before there were ledgers (the releases v1 and v2) have no `sig` and no `ours`.
-- Such a feature is not applied again. The first time one is looked at, `How` answers "adopt"
-- for what was applied then, and each thing is judged against what v2 had set it to, which the
-- feature's `baseline` returns (id -> value, for the account's things or the character's; it
-- works that out from ns.baseline, v2's data files kept as they were, Modules\BaselineData.lua):
--   it has the target                counts as LittleTurtle GW2's from now on
--   it is as v2 left it              LittleTurtle GW2's: it gets the target the data files have now
--   v2 did not set it                new to LittleTurtle GW2: saved first, then set
--   it differs from what v2 set      the player's own, and left; nothing is said about it
-- So a setting that a later version adds reaches the players of v1 and v2 by itself, and one
-- they changed by hand stays theirs. What v2 set and a later version no longer does is given
-- back like any other (Release), if it is still as v2 left it. A feature without a `baseline`
-- takes everything that differs as the player's. What was never applied (a part whose addon
-- was missing) is applied as new in that same pass.
--
-- The first run (the owner, 2026-12-02: "on first run of littleturtle we definitely should
-- trample the other addon's settings with our own since the users may have already installed
-- some of the addons we're including"). A thing that is new to LittleTurtle GW2 is saved and set,
-- whatever it holds: the ledger above has always done that. A few places hold back instead when
-- they find something that looks like the player's own choice (a question that was answered, a
-- setting off its addon's default, a profile or layout that already has LittleTurtle GW2's name).
-- Those ask ns:FirstRun(shared), and where it says true they save what is there and set
-- LittleTurtle GW2's, like everything else. It is true
--   for the account's things   on an account whose first setup this version (or a later one)
--                              made: LittleTurtleGW2DB.firstRun.account, decided once, at the
--                              first load that finds no mark: true when LittleTurtle GW2 has no
--                              record of any kind there, false for an account that v1, v2 or a
--                              v3 beta set up
--   for the character's things on such an account, and on any character that was new to
--                              LittleTurtle GW2 at its first login with this version
--                              (LittleTurtleGW2DB.firstRun["Name-Realm"])
--   for both                   while /ltg defaults runs (ns:Defaults, below)
-- It only ever matters for a thing LittleTurtle GW2 has no record of: what the first run set or
-- found in place is in the ledger from then on, and a hand change after it is left as before.
-- So "first run" is the first time LittleTurtle GW2 gets to a thing, on an account or character it
-- set up under this rule: also a thing whose addon was installed later, or that had to wait
-- for a later login, and everything again after the feature was switched off and on (the
-- switch drops the ledger). An account of an earlier version keeps the earlier behaviour for
-- good, until /ltg defaults.
-- ns.keepEarlierNo is the one exception, about sharing and data collection: see where it is set.
--
-- Early. The pass above runs a few seconds after the world has loaded. A feature that has to act
-- before that (another addon decides at login whether to show its first-time window) names an
-- `early` function. Boot calls it twice at every login while the feature's switch is on, whatever
-- its record says:
--   early("loaded")  at LittleTurtle GW2's own ADDON_LOADED. LittleTurtleGW2DB and the switches are
--                    there. The character is not known yet: only what the account shares may be
--                    read or recorded (ns:Ledger(key, true), LittleTurtleGW2DB.account).
--   early("login")   at PLAYER_LOGIN, before the world has loaded. The character is known:
--                    ns:EarlyState(key) is its record, made if there is none.
-- What it sets it records itself, the same way apply does (a backup, the ledger), so that restore
-- can put it back; a record made early has no status and counts as not applied yet, and the pass
-- then applies the feature as on any first login. An error in it is trapped. It is not kept out
-- of combat: it may only write tables, never something the game protects.
--
-- apply and restore return false and a reason when they can't. An error counts the same, and
-- still reaches the game's error handler.
-- A feature made of several parts runs each through ns.Trap(fn, ...), so that one part's error is
-- reported the same way and does not stop the others.
local _, ns = ...

ns.features = {}       -- by key
ns.featureOrder = {}   -- lowest `order` first
ns.reloadNeeded = false -- true once something was applied or put back that wants a /reload

local LOGIN_DELAY = 3  -- seconds after the world has loaded, so the loading screen is gone
local REASON_ROOM = 160 -- how many characters of a reason the help window shows
local READY_TRIES = 10 -- how often, a second apart, the first pass waits for a feature's `ready`

local pending = {}     -- pending[key] = true | "switch" | "again": waiting for combat to end
local defaultsWaiting = false -- /ltg defaults was typed in combat
local reconcileWaiting = false -- and /ltg reconcile
local watcher = {}     -- owns this file's events
local tries = 0

local function InCombat()
    return InCombatLockdown and InCombatLockdown()
end

------------------------------------------------------------------------------------------------
-- Registry and per-character state

function ns:RegisterFeature(feature)
    self.features[feature.key] = feature
    feature.module.feature = feature
    local order = self.featureOrder
    order[#order + 1] = feature
    table.sort(order, function(a, b) return a.order < b.order end)
    self:RegisterCommand(feature.key, function(text) ns:ApplyFeatureNow(feature, text) end, feature.help)
end

-- A feature by its key ("settings") or its module's name ("GameSettings"), in any case.
function ns:FindFeature(name)
    name = (name or ""):lower()
    for _, feature in ipairs(self.featureOrder) do
        if feature.key == name or feature.module.name:lower() == name then return feature end
    end
end

-- Several of the things the features change are kept per character by the game, so the record
-- of what was done is too.
function ns:CharKey()
    local name = (UnitName and UnitName("player")) or "Unknown"
    local realm = (GetNormalizedRealmName and GetNormalizedRealmName()) or (GetRealmName and GetRealmName()) or ""
    return name .. "-" .. realm
end

function ns:CharState()
    local chars = self.db.chars
    local key = self:CharKey()
    if type(chars[key]) ~= "table" then chars[key] = {} end
    local char = chars[key]
    if type(char.features) ~= "table" then char.features = {} end
    return char
end

function ns:FeatureState(key)
    return self:CharState().features[key]
end

------------------------------------------------------------------------------------------------
-- The first run (see the header)

-- THE SHARING EXCEPTION. The assistant's rule, pending the owner's confirmation (open item 17 in
-- docs\notes\open-items.md): the owner's instruction was "trample", and this is a privacy matter.
-- While this is true, neither the first run nor /ltg defaults switches sharing or data collection
-- on over a "no" the player gave before:
--   OpenMap's "Share where you are" (OpenMapDB.worldmap.friendsShare) stays off where OpenMap
--     has asked (shareAsked) and the player is not sharing          Modules\OtherAddons.lua
--   QuestieTrace's consent (QuestieTrace.settings.dataCollectionConsent) is never written once
--     the player has answered; LittleTurtle GW2 only ever writes "no"   Modules\OtherAddons.lua
--   OpenMap's "Send new pins to group" (OpenMapDB.worldmap.pinsShareGroup) is not switched on
--     again by /ltg defaults where LittleTurtle GW2 had set it and the player switched it off
--                                                                   Modules\MapMarks.lua
-- To take the exception out: set this to false. Each of the three places asks it by this name.
ns.keepEarlierNo = true

local redo = false -- true while /ltg defaults applies a feature

-- True when LittleTurtle GW2 has no record of having set anything on this account: no character
-- with a feature's record, and nothing kept for the account.
local function NoTrace(db)
    if next(db.account) ~= nil then return false end
    for _, char in pairs(db.chars) do
        if type(char) == "table" and type(char.features) == "table" and next(char.features) ~= nil then return false end
    end
    return true
end

-- Decides, once, whether the account (at LittleTurtle GW2's ADDON_LOADED) and the character (at
-- PLAYER_LOGIN, `character` true) are set up under the first-run rule. Called from Boot.lua
-- before anything is applied.
function ns:NoteFirstRun(character)
    local db = self.db
    if type(db.firstRun) ~= "table" then db.firstRun = {} end
    local marks = db.firstRun
    if marks.account == nil then marks.account = NoTrace(db) end
    if character then
        local key = self:CharKey()
        if marks[key] == nil then
            marks[key] = marks.account == true or next(self:CharState().features) == nil
        end
    end
end

-- True while a thing LittleTurtle GW2 has no record of is to be saved and set whatever it holds:
-- for what the account shares (`shared`) or for this character's things. See the header.
function ns:FirstRun(shared)
    if redo then return true end
    local marks = self.db and self.db.firstRun
    if type(marks) ~= "table" then return false end
    if marks.account == true then return true end
    if shared then return false end
    return marks[self:CharKey()] == true
end

-- True while /ltg defaults is applying: also what the player changed after LittleTurtle GW2 is set.
function ns:Redoing()
    return redo
end

------------------------------------------------------------------------------------------------
-- Signatures: a short text that changes when the value it was worked out from does

-- Writes a value out so that the same value always gives the same text: a table with its keys
-- in order, whatever order the game walks them in.
local function Canon(value, out)
    local kind = type(value)
    if kind == "table" then
        local keys = {}
        for key in pairs(value) do keys[#keys + 1] = key end
        table.sort(keys, function(a, b)
            local ka, kb = type(a), type(b)
            if ka ~= kb then return ka < kb end
            if ka == "number" or ka == "string" then return a < b end
            return tostring(a) < tostring(b)
        end)
        out[#out + 1] = "{"
        for _, key in ipairs(keys) do
            Canon(key, out)
            out[#out + 1] = "="
            Canon(value[key], out)
            out[#out + 1] = ";"
        end
        out[#out + 1] = "}"
    elseif kind == "string" then
        out[#out + 1] = #value .. ":" .. value
    elseif kind == "number" then
        out[#out + 1] = ("n%.14g"):format(value)
    elseif kind == "boolean" then
        out[#out + 1] = value and "T" or "F"
    else
        out[#out + 1] = kind -- nil, or something that is not data: only that it is there
    end
end

-- Twelve hex digits from two sums over the text. Each stays below 2^24, so the arithmetic is
-- exact in the game's numbers and the result is the same on every client.
local function Hash(text)
    local a, b = 5381, 0
    for i = 1, #text do
        local byte = text:byte(i)
        a = (a * 33 + byte) % 16777213
        b = (b * 131 + byte + i) % 16777199
    end
    return ("%06x%06x"):format(a, b)
end

function ns.Signature(...)
    local out = {}
    for i = 1, select("#", ...) do
        Canon((select(i, ...)), out)
        out[#out + 1] = "|"
    end
    return Hash(table.concat(out))
end

-- A value as a ledger keeps it and compares it: a switch, a number or a short text as it is, a
-- table or a long text as its signature, so that the saved data stays small.
function ns.Fingerprint(value)
    local kind = type(value)
    if kind == "table" or (kind == "string" and (#value > 40 or value:sub(1, 1) == "#")) then
        return "#" .. ns.Signature(value)
    end
    if kind == "nil" or kind == "boolean" or kind == "number" or kind == "string" then return value end
    return "#" .. kind
end

local function Revision(feature)
    return feature.revision or 1
end

-- The signature of the feature's targets, as its data files have them now.
local function Sig(feature)
    if not feature.targets then return "" end
    local ok, sig = pcall(function() return ns.Signature(feature.targets()) end)
    return ok and sig or ""
end

-- What the feature works with that can come and go, as the feature says it.
local function Around(feature)
    if not feature.surroundings then return "" end
    local ok, text = pcall(feature.surroundings)
    return ok and tostring(text or "") or ""
end

-- Writes down what a record was made against. After every try, also one that failed: that is
-- what keeps a feature from being tried at every login.
local function Stamp(feature, state)
    state.sig, state.rev, state.around = Sig(feature), Revision(feature), Around(feature)
end

-- True when the record was made against another signature, revision or surroundings than there
-- are now. One that gave up waiting for the game (`unready`) is looked at again when the game is
-- ready at that moment, and not waited for a second time.
local function Stale(feature, state)
    if state.unready then
        return not feature.ready or (feature.ready() and true or false)
    end
    return state.sig ~= Sig(feature) or state.rev ~= Revision(feature) or state.around ~= Around(feature)
end

------------------------------------------------------------------------------------------------
-- Ledgers: what LittleTurtle GW2 set, and what the player has taken over since (see the header)

local reconciling = false -- true while /ltg reconcile applies a feature
local open  -- while a feature's apply runs: the ledgers it asked for, by "key/scope"
local tally -- and what they did: { changed = things set or given back, kept = things newly found to be the player's }

-- The table kept under `name` in `home` (under `key` in it, for the account), or nil.
local function Slot(home, name, key)
    local kept = home[name]
    if key ~= nil then kept = type(kept) == "table" and kept[key] or nil end
    return type(kept) == "table" and kept or nil
end

-- Puts it there; nil takes it away, and the table around it when that is empty.
local function Put(home, name, key, value)
    if key == nil then
        home[name] = value
    elseif value ~= nil then
        if type(home[name]) ~= "table" then home[name] = {} end
        home[name][key] = value
    elseif type(home[name]) == "table" then
        home[name][key] = nil
        if next(home[name]) == nil then home[name] = nil end
    end
end

-- True when some character has this feature applied by a version that kept no ledger.
local function AppliedBefore(key)
    for _, char in pairs(ns.db.chars) do
        local state = type(char) == "table" and type(char.features) == "table" and char.features[key]
        if type(state) == "table" and state.status == "applied" and state.sig == nil then return true end
    end
    return false
end

local Ledger = {}
Ledger.__index = Ledger

-- The feature's ledger for the account (`shared`) or for this character.
-- A scope that has no ledger yet is `legacy`: either nothing was ever applied there, or it was
-- applied by a version that kept none (`was`). Its ledger is kept aside while the feature's
-- apply runs and saved when that has gone through, so that an apply that stops half-way does not
-- leave half a ledger, which the next try would read as "the rest is new to LittleTurtle GW2". For
-- the same reason a ledger asked for outside an apply is not saved at all while `was` is true.
function ns:Ledger(key, shared)
    local id = key .. (shared and "/account" or "/character")
    if open and open[id] then return open[id] end

    -- (the account's ledger does not look at the character: it is asked for before the
    -- character is known, by a feature's `early`)
    local state = not shared and self:FeatureState(key) or nil
    local home, slot = state or {}, nil
    if shared then home, slot = self.db.account, key end
    local ledger = setmetatable({ home = home, slot = slot, feature = key, shared = shared and true or false }, Ledger)
    ledger.ours = Slot(home, "ours", slot)
    ledger.theirs = Slot(home, "theirs", slot) or {}
    ledger.seen = Slot(home, "seen", slot) or {}     -- see "Updates that were missed" below
    ledger.missed = Slot(home, "missed", slot) or {}
    if not ledger.ours then
        ledger.legacy, ledger.ours, ledger.theirs, ledger.seen, ledger.missed = true, {}, {}, {}, {}
        if shared then
            ledger.was = AppliedBefore(key)
        else
            ledger.was = state ~= nil and state.status == "applied" and state.sig == nil
        end
    end
    if open then
        open[id] = ledger
    elseif ledger.legacy and not ledger.was then
        ledger:Commit() -- asked for outside an apply (a part that finishes later): nothing to wait for
    end
    return ledger
end

-- Saves a ledger that was kept aside.
function Ledger:Commit()
    if not self.legacy then return end
    self.legacy = nil
    Put(self.home, "ours", self.slot, self.ours)
    Put(self.home, "theirs", self.slot, next(self.theirs) ~= nil and self.theirs or nil)
    Put(self.home, "seen", self.slot, next(self.seen) ~= nil and self.seen or nil)
    Put(self.home, "missed", self.slot, next(self.missed) ~= nil and self.missed or nil)
end

-- What the release v2 had set a thing to, as a ledger keeps values; nil when v2 did not set it.
-- Only for a scope that has no ledger yet and that a version without ledgers applied (v1 or v2):
-- anywhere else there is nothing to take over, and the answer is nil. The feature's `baseline`
-- is asked once.
function Ledger:Before(id)
    if not (self.legacy and self.was) then return nil end
    if self.base == nil then
        self.base = false
        local feature = ns.features[self.feature]
        if feature and feature.baseline then
            local ok, values = pcall(feature.baseline, self.shared)
            if ok and type(values) == "table" then
                self.base = {}
                for key, value in pairs(values) do self.base[key] = ns.Fingerprint(value) end
            end
        end
    end
    return self.base and self.base[id]
end

-- How the things of this ledger are to be judged: true when the player asked for the feature
-- (`force`); "adopt" when they were applied by a version that kept no ledger, and are taken as
-- they are; false otherwise. `was` says whether these things were applied before, for a feature
-- that knows that better than "this feature was" (a part of it that has a backup of its own).
function Ledger:How(force, was)
    if force then return true end
    if was == nil then was = self.was end
    if self.legacy and was then return "adopt" end
    return false
end

-- True when the thing is in the ledger: LittleTurtle GW2's, or the player's by now.
function Ledger:Known(id)
    return self.ours[id] ~= nil or self.theirs[id] ~= nil
end

-- What LittleTurtle GW2 set the thing to, as the ledger keeps it; nil when it has no claim on it.
function Ledger:Value(id)
    return self.ours[id]
end

-- Every thing in the ledger, sorted. While a record of v1 or v2 is being taken over, also every
-- thing v2 set: one that the data files no longer have is then found, and given back (Release).
function Ledger:Ids()
    local ids, seen = {}, {}
    for id in pairs(self.ours) do ids[#ids + 1] = id; seen[id] = true end
    for id in pairs(self.theirs) do
        if not seen[id] then ids[#ids + 1] = id; seen[id] = true end
    end
    self:Before("")
    for id in pairs(self.base or {}) do
        if not seen[id] then ids[#ids + 1] = id end
    end
    table.sort(ids)
    return ids
end

-- What is to be done with one thing. `live` is what it is now; `target` what LittleTurtle GW2 wants
-- it to be, or nil when LittleTurtle GW2 no longer manages it.
--   "same"    it has the target
--   "set"     write the target: it is as LittleTurtle GW2 set it, or new to LittleTurtle GW2, or the
--             player asked
--   "keep"    the player changed it since: leave it
--   "theirs"  taken as the player's from a record without a ledger (it is not as v2 left
--             it): leave it
--   "back"    no longer managed, and still as LittleTurtle GW2 set it: give it its backup again
--   "drop"    no longer managed, and the player's by now: leave it
-- Nothing is written down by this; Settle does that, once the game has taken the change.
function Ledger:Judge(how, id, live, target)
    local mine = self.ours[id]
    live = ns.Fingerprint(live)
    if target == nil then
        if mine == nil then mine = self:Before(id) end -- what v2 set, in a record that is being taken over
        if mine ~= nil and mine == live then return "back" end
        return "drop"
    end
    if live == ns.Fingerprint(target) then return "same" end
    if how == true then return "set" end
    if how == "adopt" then
        -- Applied by a version that kept no ledger. Where it is known what v2 had set, that
        -- tells LittleTurtle GW2's from the player's: a thing v2 did not set is new, and a thing
        -- that is as v2 left it has only fallen behind the data files. Anything else was
        -- changed by the player. Where it is not known, everything that differs is theirs.
        self:Before(id)
        if self.base then
            local before = self.base[id]
            if before == nil or before == live then return "set" end
        end
        return "theirs"
    end
    if self.theirs[id] or (mine ~= nil and mine ~= live) then
        -- /ltg reconcile: a thing the player changed, for which an update is waiting, is set
        if reconciling and self.missed[id] ~= nil then return "set" end
        return "keep"
    end
    return "set"
end

-- Writes down how a thing was left. `value` is what it holds now, for "same" and "set"; for
-- "keep" and "theirs" it is the target the thing was judged against, where the caller has one.
--
-- Updates that were missed (the owner, 2026-12-02: "user has manually changed a setting which
-- is both a part of what we manage with littleturtle and that section has been updated ... tell
-- the user that this is the case and prompt them to reconcile"). For a thing that is the
-- player's, `seen` remembers the newest value of LittleTurtle GW2's that it was judged against.
-- When that is another value than last time, an update has come for something the player
-- changed, and could not be delivered: the thing is written into `missed` ("new" until the
-- chat line has said so, see Report; then "told"), and stays there until it is LittleTurtle GW2's
-- again (/ltg reconcile, /ltg defaults, /ltg <feature>, the switch, or the player setting it
-- back). The first time a thing is found to be the player's, the value it is compared with is
-- what LittleTurtle GW2 had set it to (its place in `ours`), so a hand change and a new value that
-- meet at the same login count; for a record of v1 or v2 it is what v2 had set (the baseline),
-- so only a value that really moved on since v2 counts; where neither is known (a ledger of a
-- beta, which kept no such note), nothing is claimed.
-- `bundle`: for a thing that can only be told as a whole (the installed layout, a character on
-- a profile of the player's own), the signature of what LittleTurtle GW2 bundles for it now, in
-- place of a value. It is remembered while the thing is LittleTurtle GW2's too, so that a bundle
-- that changes after the player took the thing over is noticed. `basis`: the bundle the thing
-- came from, where the feature knows it and `seen` has nothing yet (the layout).
function Ledger:Settle(id, verdict, value, bundle, basis)
    local theirs = self.theirs
    if verdict == "same" or verdict == "set" then
        self.ours[id], theirs[id] = ns.Fingerprint(value), nil
        self.seen[id], self.missed[id] = nil, nil
        if bundle ~= nil then self.seen[id] = ns.Fingerprint(bundle) end
        if verdict == "set" and tally then tally.changed = tally.changed + 1 end
    elseif verdict == "keep" or verdict == "theirs" then
        if verdict == "keep" and not theirs[id] and tally then tally.kept = tally.kept + 1 end
        local newer = bundle
        if newer == nil then newer = value end
        if newer ~= nil then
            newer = ns.Fingerprint(newer)
            local seen = self.seen[id]
            if seen == nil then
                if basis ~= nil then
                    seen = ns.Fingerprint(basis)
                elseif bundle == nil and verdict == "keep" then
                    seen = self.ours[id]
                elseif bundle == nil then
                    seen = self.base and self.base[id] or nil
                end
                if seen == nil then seen = newer end
            end
            if seen ~= newer then self.missed[id] = "new" end
            self.seen[id] = newer
        end
        self.ours[id], theirs[id] = nil, true
    else
        self.ours[id], theirs[id] = nil, nil
        self.seen[id], self.missed[id] = nil, nil
        if verdict == "back" and tally then tally.changed = tally.changed + 1 end
    end
    if not self.legacy then
        Put(self.home, "theirs", self.slot, next(theirs) ~= nil and theirs or nil)
        Put(self.home, "seen", self.slot, next(self.seen) ~= nil and self.seen or nil)
        Put(self.home, "missed", self.slot, next(self.missed) ~= nil and self.missed or nil)
    end
end

-- Judges one thing and acts on it. `write(value)` sets it and returns false when the game would
-- not take it. Before the first change, what the thing was is saved in backup[key], and only if
-- nothing is saved there yet. Returns the verdict, or "failed".
function Ledger:Manage(how, id, live, target, write, backup, key)
    local verdict = self:Judge(how, id, live, target)
    if verdict == "set" then
        local first = backup ~= nil and backup[key] == nil
        if first then backup[key] = live end
        if write(target) == false then
            if first then backup[key] = nil end
            return "failed"
        end
    end
    self:Settle(id, verdict, target)
    return verdict
end

-- For a thing LittleTurtle GW2 no longer manages: it gets its backup again when it is still as
-- LittleTurtle GW2 set it, and is left alone when the player changed it. Either way the backup and
-- the claim go. Returns "back" when it was written, "drop" when not, or "failed".
function Ledger:Release(id, live, write, backup, key)
    local verdict = self:Judge(false, id, live, nil)
    if verdict == "back" and backup ~= nil and backup[key] ~= nil then
        if write(backup[key]) == false then return "failed" end
    else
        verdict = "drop"
    end
    if backup ~= nil then backup[key] = nil end
    self:Settle(id, verdict)
    return verdict
end

-- Forgets everything, before a full apply writes down what it set.
function Ledger:Reset()
    for id in pairs(self.ours) do self.ours[id] = nil end
    for id in pairs(self.theirs) do self.theirs[id] = nil end
    for id in pairs(self.seen) do self.seen[id] = nil end
    for id in pairs(self.missed) do self.missed[id] = nil end
    if not self.legacy then
        Put(self.home, "theirs", self.slot, nil)
        Put(self.home, "seen", self.slot, nil)
        Put(self.home, "missed", self.slot, nil)
    end
end

-- Drops the account's ledger of a feature. A feature calls this when it has put the account's
-- things back; the character's ledger goes with its record.
function ns:Forget(key)
    Put(self.db.account, "ours", key, nil)
    Put(self.db.account, "theirs", key, nil)
    Put(self.db.account, "seen", key, nil)
    Put(self.db.account, "missed", key, nil)
end

-- The things of a feature for which an update is waiting (see Ledger:Settle): a set of ids, for
-- the account and this character together, or for one of them (`shared` true or false).
function ns:Missed(key, shared)
    local missed = {}
    if shared ~= false then
        for id in pairs(Slot(self.db.account, "missed", key) or {}) do missed[id] = true end
    end
    if shared ~= true then
        local state = self:FeatureState(key)
        for id in pairs(state and Slot(state, "missed") or {}) do missed[id] = true end
    end
    return missed
end

-- True when a thing that is the player's was last judged against another value of LittleTurtle GW2's
-- than `target`: an update has come for it since. For a feature that judges its things itself
-- and only then asks for the ledger (Other addons' setup).
function ns:Passed(key, shared, id, target)
    local home = self.db.account
    if not shared then
        home = self:FeatureState(key)
        if not home then return false end
        key = nil
    end
    local seen = Slot(home, "seen", key)
    -- (nothing remembered yet, for a ledger of an earlier version: looked at once, which writes it down)
    return seen == nil or seen[id] == nil or seen[id] ~= ns.Fingerprint(target)
end

-- True while /ltg reconcile is applying a feature: a thing in ns:Missed is to be set.
function ns:Reconciling()
    return reconciling
end

-- The things of a feature that are kept as the player has them: a set of ids. For the account
-- and this character together, or for one of them (`shared` true or false). For the help window.
function ns:Kept(key, shared)
    local kept = {}
    if shared ~= false then
        for id in pairs(Slot(self.db.account, "theirs", key) or {}) do kept[id] = true end
    end
    if shared ~= true then
        local state = self:FeatureState(key)
        for id in pairs(state and Slot(state, "theirs") or {}) do kept[id] = true end
    end
    return kept
end

-- A block for a page of the help window: a line, then the items as a "-" list. A long list is
-- cut short, because the pages have to fit their window: the first `most` (three unless given)
-- and "- and 4 more". Nil when there is nothing to list.
function ns.Listed(title, items, most)
    if #items == 0 then return nil end
    most = most or 3
    if #items == most + 1 then most = #items end -- "and 1 more" would take the line that names it
    local lines = { title }
    for i = 1, math.min(#items, most) do lines[#lines + 1] = "- " .. items[i] end
    if #items > most then lines[#lines + 1] = ("- and %d more"):format(#items - most) end
    return table.concat(lines, "\n")
end

-- A text cut to `room` characters at most, at a word, with "..." where something was left out.
-- For a reason in the help window: it was said in full in chat when it happened, and a page
-- with a long one still has to fit the window.
function ns.Cut(text, room)
    text = tostring(text)
    if #text <= room then return text end
    local cut = text:sub(1, room - 3)
    return (cut:match("^(.*%S)%s+%S*$") or cut) .. "..."
end

-- As many of the words as fit in `room` characters, then "and 3 more": "a, b, c and 3 more".
-- At least one word is named. For the help window, whose pages have to fit their window.
function ns.Some(words, room)
    local shown, used = {}, 0
    for i, word in ipairs(words) do
        if i > 1 and used + #word + 2 > room then break end
        shown[#shown + 1] = word
        used = used + #word + 2
    end
    local text = table.concat(shown, ", ")
    if #shown < #words then text = ("%s and %d more"):format(text, #words - #shown) end
    return text
end

-- What LittleTurtle GW2 set of a feature, for the account or on this character: id -> value as the
-- ledger keeps it. Read only.
function ns:Ours(key, shared)
    if shared then return Slot(self.db.account, "ours", key) or {} end
    local state = self:FeatureState(key)
    return state and Slot(state, "ours") or {}
end

local function Begin()
    local outer = { open, tally }
    open, tally = {}, { changed = 0, kept = 0 }
    return outer
end

-- Ends what Begin started for the feature `key`. Ledgers that were kept aside are saved when the
-- apply went through. Another feature's ledger (Map marks' landmarks, set again from the
-- OneForAll feature) is only saved here when nothing of it was applied by an earlier version:
-- otherwise it waits for its own feature to take things as they are. Returns what the ledgers did.
local function End(outer, success, key)
    local ledgers, did = open, tally
    open, tally = outer[1], outer[2]
    if success then
        for _, ledger in pairs(ledgers) do
            if ledger.feature == key or not ledger.was then ledger:Commit() end
        end
    end
    return did
end

------------------------------------------------------------------------------------------------
-- Apply, update and restore, with errors trapped

-- Runs fn so that an error in one feature stops neither the others nor the login. The error
-- still goes to the game's error handler, where the player sees it like any other.
local function Trap(fn, ...)
    local args, count = { ... }, select("#", ...)
    return xpcall(function() return fn(unpack(args, 1, count)) end, function(err)
        err = tostring(err)
        local report = geterrorhandler and geterrorhandler()
        if report then pcall(report, err) end
        return (err:gsub("^.-:%d+: ", "")) -- the reason, without the file and line
    end)
end
ns.Trap = Trap -- true and what fn returned, or false and the reason

local function Finish(feature)
    if feature.changed then Trap(feature.changed) end
    ns:RefreshIntro()
end

-- This character's record of the feature, made if there is none, with what the last try left in
-- it cleared.
local function Record(feature)
    local features = ns:CharState().features
    local state = features[feature.key]
    if not state then
        state = {}
        features[feature.key] = state
    end
    if type(state.backup) ~= "table" then state.backup = {} end
    state.status, state.reason, state.note, state.restoreError = nil, nil, nil, nil
    state.updateError, state.unready = nil, nil
    return state
end

-- Recorded, so that it is shown in the help window and not tried again at every login.
local function Fail(feature, state, reason, quiet)
    state.status, state.reason = "failed", tostring(reason or "no reason given")
    Stamp(feature, state)
    if not quiet then feature.module:Print("couldn't apply: " .. state.reason) end
    Finish(feature)
    return false, state.reason
end

-- The first apply on a character, a try again after one that failed, or one the player asked
-- for (`force`). A switch that could only half be put back counts as asked for: the feature is
-- applied in full again. `quiet` (/ltg defaults): nothing is said here; returns whether it went
-- through, and why not.
local function Apply(feature, force, quiet)
    local before = ns:FeatureState(feature.key)
    force = force or (before ~= nil and before.restoreError ~= nil)
    local state = Record(feature)
    local outer = Begin()
    local ok, done, message, note = Trap(feature.apply, state, force and true or false)
    End(outer, ok and done, feature.key)
    if not (ok and done) then
        return Fail(feature, state, (ok and message) or (not ok and done), quiet)
    end
    state.status, state.note = "applied", note
    Stamp(feature, state)
    if feature.reload then ns.reloadNeeded = true end
    if message and not quiet then feature.module:Print(message) end
    Finish(feature)
    return true
end

-- Brings a feature that is applied up to date. Quietly: what happened goes into `summary`, for
-- one line in chat (Report), and the help window does not open for it.
local function Update(feature, summary)
    local state = ns:FeatureState(feature.key)
    -- True when LittleTurtle GW2's own setup is what changed, and not only what is around it.
    local newer = state.sig ~= Sig(feature) or state.rev ~= Revision(feature)
    local outer = Begin()
    local ok, done, message, note = Trap(feature.apply, state, false)
    local did = End(outer, ok and done, feature.key)
    Stamp(feature, state)
    state.unready = nil
    if ok and done then
        state.updateError, state.note = nil, note
        if did.changed > 0 then
            summary.updated[#summary.updated + 1] = feature.title
            if feature.reload then ns.reloadNeeded = true end
        end
        -- What was found to be the player's own is said when LittleTurtle GW2 had something new
        -- for it. When only the surroundings changed and nothing was done, it is the player who
        -- changed things, and there is nothing to tell them; the help window still shows it.
        if newer or did.changed > 0 then summary.kept = summary.kept + did.kept end
    else
        -- It stays applied, as far as it got. Not tried again until something changes once more,
        -- or the player asks for it.
        state.updateError = tostring((ok and message) or (not ok and done) or "no reason given")
        summary.failed[#summary.failed + 1] = { feature.title, state.updateError }
    end
    Finish(feature)
end

local function Restore(feature)
    local features = ns:CharState().features
    local state = features[feature.key]
    if not state then return end

    local ok, done, message = Trap(feature.restore, state)
    if ok and done then
        features[feature.key] = nil -- the backup has done its job
        if feature.reload then ns.reloadNeeded = true end
        if message then feature.module:Print(message) end
    else
        -- The backup stays, for another try with /ltg restore.
        state.restoreError = tostring((ok and message) or (not ok and done) or "no reason given")
        feature.module:Print("couldn't put back what was there before: " .. state.restoreError)
    end
    Finish(feature)
end

local function NewSummary()
    return { updated = {}, failed = {}, kept = 0 }
end

-- "a", "a and b", "a, b and c"
local function Join(words)
    if #words < 2 then return words[1] or "" end
    return table.concat(words, ", ", 1, #words - 1) .. " and " .. words[#words]
end

-- The features with an update that is waiting for something the player changed and that the
-- chat line has not said yet (`missed` entries that are "new", for the account or this
-- character): their titles, in order. With `told`, they count as said from here on.
local function Untold(told)
    local titles = {}
    for _, feature in ipairs(ns.featureOrder) do
        local state = ns:FeatureState(feature.key)
        local found = false
        for _, missed in ipairs({ Slot(ns.db.account, "missed", feature.key) or {}, state and Slot(state, "missed") or {} }) do
            for id, mark in pairs(missed) do
                if mark == "new" then
                    found = true
                    if told then missed[id] = "told" end
                end
            end
        end
        -- (a feature that is switched off is not looked at, and nothing is said of it)
        if found and feature.module.enabled then titles[#titles + 1] = feature.title end
    end
    return titles
end

-- What a pass brought up to date, in one line. Nothing when it did nothing. An update that
-- could not be delivered because the player had changed the thing is said once, with the way
-- to take it: /ltg reconcile.
local function Report(summary)
    local said = {}
    if #summary.updated > 0 then
        said[#said + 1] = ("brought up to date: %s."):format(Join(summary.updated))
    end
    for _, failed in ipairs(summary.failed) do
        said[#said + 1] = ("%s couldn't be brought up to date (%s)."):format(failed[1], failed[2])
    end
    local waiting = Untold(true)
    if #waiting > 0 then
        local shown = waiting
        if #waiting > 3 then shown = { waiting[1], waiting[2], ("%d more"):format(#waiting - 2) } end
        said[#said + 1] = ("%s %s waiting for what you changed. /ltg reconcile takes LittleTurtle GW2's version."):format(
            Join(shown), #waiting == 1 and "has an update" or "have updates")
        ns:Print(table.concat(said, " "))
        return true
    end
    if summary.kept > 0 then
        said[#said + 1] = (#said > 0 and "What you had changed by hand was left as you have it."
            or "LittleTurtle GW2's setup has changed. What you had changed by hand was left as you have it.")
    end
    if #said == 0 then return end
    ns:Print(table.concat(said, " ") .. " /ltg help shows the details.")
end

-- Says the line about updates that are waiting, when there is one that has not been said. For a
-- look at a feature that comes after the pass (Other addons' setup, once Questie has started).
-- True when it said something.
function ns:TellWaiting()
    return Report(NewSummary()) == true
end

------------------------------------------------------------------------------------------------
-- Keeping a feature in line with its switch

-- What the feature can't do without and does not have (its `needs`), in words; nil when nothing
-- is missing.
local function Missing(feature)
    if not feature.needs then return nil end
    local ok, missing = pcall(feature.needs)
    return ok and missing or nil
end

-- What a feature needs right now: "apply", "update", "restore" or nothing. `how` is nil when
-- LittleTurtle GW2 is checking by itself, "switch" when the player flipped the switch, "again" when
-- they asked for it to be applied again. When it would be applied but something it can't do
-- without is missing, that is nothing, and the second value says what is missing.
local function Needs(feature, how)
    local state = ns:FeatureState(feature.key)
    if feature.module.enabled then
        local need
        if not state or how == "again" or state.restoreError then
            -- Never applied here; or the player wants it again; or it was only half put back.
            need = "apply"
        elseif Stale(feature, state) then
            -- Applied, and something it was made against has changed: brought up to date. Or
            -- failed, and tried again now that something has changed.
            need = state.status == "applied" and "update" or "apply"
        end
        -- Otherwise: applied and current, and left as it is whatever the player has changed
        -- since; or failed, and not tried again.
        if need then
            local missing = Missing(feature)
            if missing then return nil, missing end
            return need
        end
    elseif state and (how or not state.restoreError) then
        return "restore"
    end
end

-- Returns what was done: "apply", "update", "restore", "wait" (in combat; it runs when combat
-- ends) or nil. An update goes into `summary`; without one it is said at once.
function ns:SyncFeature(feature, how, summary)
    local need, missing = Needs(feature, how)
    if not need then
        pending[feature.key] = nil
        if missing and how then
            -- The player asked for it. By itself LittleTurtle GW2 says nothing and waits for a login
            -- that has what is missing.
            feature.module:Print(missing .. ". Nothing was changed; it is applied at the first login that has what it needs.")
            self:RefreshIntro()
        end
        return nil
    end
    if InCombat() then
        pending[feature.key] = how or true
        self:RegisterEvent(watcher, "PLAYER_REGEN_ENABLED", function() ns:RunSetup() end)
        if how then
            feature.module:Print(need == "restore" and "you're in combat. What was there before will be put back when combat ends."
                or "you're in combat. It will be applied when combat ends.")
        end
        self:RefreshIntro()
        return "wait"
    end
    pending[feature.key] = nil
    if need == "apply" then
        Apply(feature, how == "again")
    elseif need == "update" then
        local own = summary or NewSummary()
        Update(feature, own)
        if not summary then Report(own) end
    else
        Restore(feature)
    end
    return need
end

-- Every feature, in order. Runs shortly after login and whenever combat ends with something
-- waiting. The first time it applies anything on a character, the help window opens; it does not
-- open for a feature that is brought up to date.
function ns:RunSetup()
    local order = self.featureOrder
    if InCombat() then
        local waiting, loud = false, false
        for _, feature in ipairs(order) do
            local need = Needs(feature)
            if pending[feature.key] or need then
                -- Something that is only brought up to date waits without a word.
                if pending[feature.key] or need ~= "update" then loud = true end
                pending[feature.key] = pending[feature.key] or true
                waiting = true
            end
        end
        if waiting then
            self:RegisterEvent(watcher, "PLAYER_REGEN_ENABLED", function() ns:RunSetup() end)
            if loud then self:Print("you're in combat. Setting up continues when it ends.") end
            self:RefreshIntro()
        end
        return
    end
    self:UnregisterEvent(watcher, "PLAYER_REGEN_ENABLED")
    if defaultsWaiting then
        -- /ltg defaults was typed in combat: it runs now, after what else was waiting.
        defaultsWaiting = false
        if C_Timer and C_Timer.After then C_Timer.After(0, function() ns:Defaults() end) else self:Defaults() end
    end
    if reconcileWaiting then
        reconcileWaiting = false
        if C_Timer and C_Timer.After then C_Timer.After(0, function() ns:Reconcile() end) else self:Reconcile() end
    end

    -- A feature that LittleTurtle GW2 is about to apply or bring up to date by itself may have to
    -- wait for the game (Edit Mode's layouts arrive during login). The others wait with it, to
    -- keep the order, but not for long: after that it counts as failed, and the player can still
    -- ask for it.
    local function NotReady(feature)
        if not feature.ready or pending[feature.key] == "again" or pending[feature.key] == "switch" then return false end
        local need = Needs(feature)
        return (need == "apply" or need == "update") and not feature.ready()
    end
    if tries < READY_TRIES and C_Timer and C_Timer.After then
        for _, feature in ipairs(order) do
            if NotReady(feature) then
                tries = tries + 1
                C_Timer.After(1, function() ns:RunSetup() end)
                return
            end
        end
    end

    local applied = 0
    local summary = NewSummary()
    for _, feature in ipairs(order) do
        local how = pending[feature.key]
        if NotReady(feature) then
            pending[feature.key] = nil
            local reason = feature.notReady or "the game was not ready for it"
            local state = self:FeatureState(feature.key)
            if state and state.status == "applied" then
                -- Applied, and it could not be brought up to date. It is, at the first login
                -- that finds the game ready when the pass runs.
                state.updateError, state.unready = reason, true
                summary.failed[#summary.failed + 1] = { feature.title, reason }
                self:RefreshIntro()
            else
                state = Record(feature)
                Fail(feature, state, reason)
                state.unready = true
                applied = applied + 1
            end
        elseif self:SyncFeature(feature, how ~= true and how or nil, summary) == "apply" then
            applied = applied + 1
        end
    end
    Report(summary)

    local char = self:CharState()
    if applied > 0 and not char.introShown then
        char.introShown = true
        self:Print("this character is set up. /ltg help shows what changed.")
        self:ShowIntro()
    end
end

-- The early phase (see the header): every feature that has an `early` and is switched on, in
-- order. `moment` is "loaded" (LittleTurtle GW2's ADDON_LOADED) or "login" (PLAYER_LOGIN). The
-- switch is read from the saved data: the modules themselves are only enabled at PLAYER_LOGIN.
function ns:RunEarly(moment)
    for _, feature in ipairs(self.featureOrder) do
        if feature.early and self.db.enabled[feature.module.name] then
            Trap(feature.early, moment)
        end
    end
end

-- This character's record of a feature, made if there is none: for what a feature's `early`
-- sets for the character before the pass has applied it. Only from PLAYER_LOGIN on, when the
-- character is known. A record made here has no status: it counts as not applied yet, the pass
-- applies the feature as usual, and switching the feature off before that still puts back what
-- the record holds.
function ns:EarlyState(key)
    local features = self:CharState().features
    if type(features[key]) ~= "table" then features[key] = {} end
    local state = features[key]
    if type(state.backup) ~= "table" then state.backup = {} end
    return state
end

-- Called at PLAYER_LOGIN. The first pass waits until the world has loaded.
function ns:StartSetup()
    self:RegisterEvent(watcher, "PLAYER_ENTERING_WORLD", function()
        ns:UnregisterEvent(watcher, "PLAYER_ENTERING_WORLD")
        if C_Timer and C_Timer.After then
            C_Timer.After(LOGIN_DELAY, function() ns:RunSetup() end)
        else
            ns:RunSetup()
        end
    end)
end

------------------------------------------------------------------------------------------------
-- Commands and status

-- /ltg <feature>: apply it again now, switching it on first if it was off.
function ns:ApplyFeatureNow(feature, text)
    if feature.arguments and text and text ~= "" and not feature.arguments(text) then return end
    local module = feature.module
    if not module.enabled then
        self.db.enabled[module.name] = true
        self:EnableModule(module)
        self:RefreshSwitch(module) -- an open options page follows
    end
    self:SyncFeature(feature, "again")
end

-- /ltg defaults: everything that is switched on is set up again as on a first run (the owner,
-- 2026-12-02: "one of our commands should apply everything as if it were a first run"). Each
-- feature is applied in full, as /ltg <feature> does, and with the first-run rule on top
-- (ns:FirstRun is true for as long): the other addons' questions are answered again and a
-- profile or layout of LittleTurtle GW2's name is replaced. What the player changed by hand since is
-- set again, the "left as you have it" marks go, and the ledgers are written anew. A backup
-- that exists is never written over, so switching a feature off afterwards still gives back
-- what was there before LittleTurtle GW2. A feature that is switched off stays off and untouched.
-- The sharing exception holds here too (ns.keepEarlierNo). In combat it waits for the fight to
-- end, like /ltg <feature>. One line in chat.
function ns:Defaults()
    if InCombat() then
        defaultsWaiting = true
        self:RegisterEvent(watcher, "PLAYER_REGEN_ENABLED", function() ns:RunSetup() end)
        self:Print("you're in combat. LittleTurtle GW2's setup is put back when combat ends.")
        return
    end
    local done, failed = {}, {}
    for _, feature in ipairs(self.featureOrder) do
        if feature.module.enabled then
            local missing = Missing(feature)
            if missing then
                failed[#failed + 1] = ("%s (%s)"):format(feature.title, missing)
            else
                pending[feature.key] = nil
                redo = true
                local ok, went, reason = pcall(Apply, feature, true, true)
                redo = false
                if ok and went then
                    done[#done + 1] = feature.title
                else
                    failed[#failed + 1] = ("%s (%s)"):format(feature.title, tostring(ok and reason or went))
                end
            end
        end
    end
    if #done + #failed == 0 then
        self:Print("every part is switched off, so there is nothing to set up. Switch them on in the options.")
        return
    end
    local said = {}
    if #done > 0 then said[#said + 1] = ("back on LittleTurtle GW2's setup: %s."):format(Join(done)) end
    if #failed > 0 then said[#said + 1] = ("Not done: %s."):format(table.concat(failed, ", ")) end
    if #done > 0 then
        said[#said + 1] = self.reloadNeeded and "Type /reload to finish." or "No reload is needed."
    end
    self:Print(table.concat(said, " "))
end
ns:RegisterCommand("defaults", function() ns:Defaults() end, "set everything back to LittleTurtle GW2's setup")

-- /ltg reconcile: takes LittleTurtle GW2's version of the things for which an update is waiting,
-- and of nothing else (the owner, 2026-12-02: "a different command called reconcile which only
-- applies littleturtles settings for the part that both the user changed and we've updated").
-- Each feature that has such things (ns:Missed) is looked over as a pass after login does it,
-- but for those things, which are set: what they held is saved first where nothing is saved
-- yet, and they are LittleTurtle GW2's again from then on. Every other hand change stays. Where
-- only the whole can be told (an edited layout, a character on a profile of the player's own)
-- the whole is replaced, as /ltg <feature> would: the help window says so before. In combat it
-- waits for the fight to end. One line in chat.
function ns:Reconcile()
    if InCombat() then
        reconcileWaiting = true
        self:RegisterEvent(watcher, "PLAYER_REGEN_ENABLED", function() ns:RunSetup() end)
        self:Print("you're in combat. The waiting updates are taken when combat ends.")
        return
    end
    local done, failed = {}, {}
    for _, feature in ipairs(self.featureOrder) do
        local state = self:FeatureState(feature.key)
        if feature.module.enabled and state and state.status == "applied" and next(self:Missed(feature.key)) ~= nil and not Missing(feature) then
            local summary = NewSummary()
            reconciling = true
            local ok, err = pcall(Update, feature, summary)
            reconciling = false
            if not ok then
                failed[#failed + 1] = ("%s (%s)"):format(feature.title, tostring(err))
            elseif #summary.failed > 0 then
                failed[#failed + 1] = ("%s (%s)"):format(feature.title, summary.failed[1][2])
            elseif next(self:Missed(feature.key)) ~= nil then
                failed[#failed + 1] = ("%s (part of it could not be set; /ltg %s sets all of it)"):format(feature.title, feature.key)
            else
                done[#done + 1] = feature.title
            end
        end
    end
    Untold(true) -- (what is still waiting has been said by now)
    if #done + #failed == 0 then
        self:Print("nothing to reconcile: no update is waiting for something you changed.")
        return
    end
    local said = {}
    if #done > 0 then said[#said + 1] = ("took LittleTurtle GW2's version: %s."):format(Join(done)) end
    if #failed > 0 then said[#said + 1] = ("Not done: %s."):format(table.concat(failed, ", ")) end
    if #done > 0 and self.reloadNeeded then said[#said + 1] = "Type /reload to finish." end
    self:Print(table.concat(said, " "))
end
ns:RegisterCommand("reconcile", function() ns:Reconcile() end, "take LittleTurtle GW2's update for what you changed, and nothing else")

-- /ltg restore <feature|all>: the command form of switching a feature off.
ns:RegisterCommand("restore", function(text)
    local name = (text or ""):lower()
    local list = name == "all" and ns.featureOrder or { ns:FindFeature(name) }
    if #list == 0 then
        local keys = {}
        for _, feature in ipairs(ns.featureOrder) do keys[#keys + 1] = feature.key end
        ns:Print("usage: /ltg restore <" .. table.concat(keys, "|") .. "|all>")
        return
    end
    for _, feature in ipairs(list) do
        if feature.module.enabled or ns:FeatureState(feature.key) then
            ns:SetModuleEnabled(feature.module, false)
        else
            feature.module:Print("is already switched off.")
        end
    end
end, "<feature|all>: switch a part off and get back what you had")

-- Where a feature stands on this character, for the help window:
--   a kind    "applied", "update", "stale", "off", "waiting", "failed", "needs" or "notyet"
--   a word or two for it, for the list on the first page ("Applied", "Off", "Failed")
--   the lines that say more on the feature's own page, the first a sentence and the rest a "-"
--   list; nil when it is simply applied. What goes with "applied" (a setting this client lacks,
--   an addon that is not loaded: state.note) is said by the feature itself, in its `describe`.
function ns:FeatureStatus(feature)
    local state = self:FeatureState(feature.key)
    -- "Couldn't apply: the reason." and, unless the reason says what to type already, how to try
    -- again. A long reason is cut short (REASON_ROOM): the page has to fit the window.
    local function Why(lead, reason, command)
        reason = ns.Cut(reason, REASON_ROOM)
        local lines = { lead .. (reason:find("%.%.%.$") and reason or (reason:gsub("%.$", "") .. ".")) }
        if not reason:find("/ltg ", 1, true) then lines[2] = ("- /ltg %s tries again."):format(command) end
        return lines
    end
    if pending[feature.key] then
        return "waiting", "Waiting for combat", { "Waiting for combat to end." }
    end
    if not feature.module.enabled then
        if state and state.restoreError then
            return "failed", "Off, not put back", Why("Off, but what you had couldn't be put back: ", state.restoreError, "restore " .. feature.key)
        end
        return "off", "Off", { "Off. Switch it on in the options." }
    end
    if not state or state.status == nil then
        -- (no record, or one that only holds what the feature's `early` set before the pass)
        local missing = Missing(feature)
        if missing then
            local words = missing:gsub("^%l", string.upper)
            return "needs", words, { words .. ".", "- Nothing is changed until then." }
        end
        return "notyet", "Not applied yet", { "Not applied yet." }
    end
    if state.status ~= "applied" then
        return "failed", "Failed", Why("Couldn't apply: ", state.reason, feature.key)
    end
    if state.updateError then
        return "stale", "Applied, not up to date", Why("Couldn't be brought up to date: ", state.updateError, feature.key)
    end
    local missed = self:Missed(feature.key)
    if next(missed) ~= nil then
        -- An update is waiting for something the player changed. What /ltg reconcile does about
        -- it is the feature's to say (`reconciles`), where it is more than setting a value.
        local does = feature.reconciles and select(2, pcall(feature.reconciles, missed))
        if type(does) ~= "string" then does = "sets what you changed to LittleTurtle GW2's new value" end
        return "update", "Update waiting", { "An update is waiting for something you changed.", ("- /ltg reconcile %s."):format(does) }
    end
    return "applied", "Applied"
end
