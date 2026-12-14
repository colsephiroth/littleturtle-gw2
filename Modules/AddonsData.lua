-- LittleTurtle GW2: what the "GW2 UI and Spoken setup" feature sets (Modules\Addons.lua).
-- A line taken out is no longer set, and what it had set goes back at the next login. A value
-- changed here reaches every player at their next login (the feature's signature).
local _, ns = ...

ns.addonsData = {
    gw2 = {
        -- GW2 UI's welcome and setup window: marked as seen.
        welcomed = true,
        -- "Follow Spoken Voice" (HUD > Immersive Questing): the quest window turns its pages
        -- along with Spoken's voice. GW2 UI's own default; set again where it was off.
        spokenSync = true,
    },

    spoken = {
        -- "Welcome to Spoken": marked as seen, its settings left on their defaults.
        welcomed = true,
        -- The chat line at every login that invites to rate voices: hidden.
        hideFeedback = true,
    },
    -- Spoken's settings, by Spoken's own names for them (the owner's list for LittleTurtle,
    -- 2026-12-02):
    spokenPlayback = {
        -- "Read Quest Lines Once per Account" (Spoken Quests; one setting for the account)
        SkipHeardQuestLines = true,
        -- "Show Story Beside Map": off, and "Include Places Found Before": off (Spoken Places)
        showMapPanel = false,
        autoplayExplored = false,
        -- "Stop When Book Closes" (Spoken Readables)
        stopOnClose = true,
        -- "Lock Position": the narrator can't be dragged by accident
        LockFrame = true,
        -- Where its subtitles sit is not set yet: LittleTurtle's place ({ top = 452, x = 0 })
        -- was chosen for its own layout. A line `Subtitle = { top = ..., x = ... }` here sets
        -- it, once a place has been picked against GW2 UI's cast bar and party frames in game.
    },
}
