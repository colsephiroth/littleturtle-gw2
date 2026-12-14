"""Loads the addon under Lua 5.1 against a mocked game and checks its behaviour.

    pip install lupa
    python3 tests/harness.py .

The mock keeps a "world": what is saved between sessions (this addon's saved variables, GW2 UI's
settings and each character's own, Spoken's). login(name) starts a new session on a character:
the saved variables go through a plain-data copy, GW2 UI and Spoken are made as their source
describes them (GW2 UI decides about its welcome in its PLAYER_LOGIN handler, which runs before
this addon's; Spoken when the world has loaded), and the addon is loaded again from the .toc.
`shown` counts the windows the player was shown.

It prints LOAD OK, FIRST OK, LATER OK, RESTORE OK and ADDONS OK (last). It is a mock: it proves
logic and syntax, not that the real client, GW2 UI or Spoken behave the same.
"""
import sys, lupa.lua51 as l
root = sys.argv[1]; lua = l.LuaRuntime()
toc = open(f"{root}/LittleTurtleGW2.toc", encoding="utf-8").read()
files = [line.strip().replace("\\", "/") for line in toc.splitlines() if line.strip() and not line.startswith("#")]
lua.globals().tocFiles = lua.table_from([f"{root}/{f}" for f in files])
lua.globals().toc = toc
lua.globals().pkgmeta = open(f"{root}/.pkgmeta", encoding="utf-8").read()
lua.globals().readme = open(f"{root}/README.md", encoding="utf-8").read()

lua.execute(r'''
local realPrint = print
function say(...) realPrint(...) end

function copy(v)
  if type(v) ~= "table" then return v end
  local out = {}
  for k, x in pairs(v) do
    assert(type(x) ~= "function" and type(x) ~= "userdata", "saved data holds a "..type(x))
    out[k] = copy(x)
  end
  return out
end
function equal(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not equal(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

world = nil
function newWorld()
  world = { saved = nil, gw = { spokenSync = true, version = "8.1.0" }, gwChars = {}, spoken = { global = {}, profiles = {} }, voiceover = {},
            installed = { GW2 = true, Spoken = true, Places = true, Readables = true } }
end

-- a frame that takes any method call
local function newFrame(kind, name)
  local f = { kind = kind, name = name, events = {}, scripts = {}, shown = true }
  local methods = {}
  function methods:RegisterEvent(e) self.events[e] = true end
  function methods:UnregisterEvent(e) self.events[e] = nil end
  function methods:SetScript(s, fn) self.scripts[s] = fn end
  function methods:GetScript(s) return self.scripts[s] end
  function methods:Show() self.shown = true end
  function methods:Hide() self.shown = false end
  function methods:IsShown() return self.shown end
  function methods:SetText(t) self.text = t end
  function methods:GetText() return self.text end
  function methods:GetStringHeight() local _, n = tostring(self.text or ""):gsub("\n", "") return 14 * (n + 1) end
  function methods:GetHeight() return self.height or 0 end
  function methods:GetWidth() return self.width or 0 end
  function methods:SetHeight(h) self.height = h end
  function methods:SetWidth(w) self.width = w end
  function methods:SetSize(w, h) self.width, self.height = w, h end
  function methods:CreateFontString() return newFrame("FontString") end
  function methods:CreateTexture() return newFrame("Texture") end
  function methods:SetEnabled(on) self.enabled = on end
  function methods:Click() if self.scripts.OnClick then self.scripts.OnClick(self, "LeftButton") end end
  return setmetatable(f, { __index = function(_, key)
    if methods[key] then return methods[key] end
    if type(key) ~= "string" then return nil end
    for _, verb in ipairs({ "Set", "Get", "Is", "Has", "Clear", "Enable", "Disable", "Register", "Unregister", "Create", "Hook", "Raise", "Lower", "Start", "Stop", "Add", "Remove" }) do
      if key:sub(1, #verb) == verb then return function() end end
    end
  end })
end

local frames, timers, now
shown, chat = {}, {}
panel = {}

function fire(event, ...)
  for _, f in ipairs(frames) do
    if f.events[event] and f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
  end
end
function runTimers()
  local guard = 0
  while #timers > 0 do
    guard = guard + 1; assert(guard < 1000, "timers never end")
    table.sort(timers, function(a, b) return a.at < b.at end)
    local t = table.remove(timers, 1)
    now = t.at
    t.fn()
  end
end

-- the game, GW2 UI and Spoken at the start of a session; then the addon's files
function login(name, o)
  o = o or {}
  frames, timers, now, shown, chat, panel = {}, {}, 0, {}, {}, {}
  inCombat = false
  local loggedIn = false
  print = function(...) local parts = {} for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end chat[#chat + 1] = table.concat(parts, " ") end
  CreateFrame = function(kind, frameName) local f = newFrame(kind, frameName) frames[#frames + 1] = f if frameName then _G[frameName] = f end return f end
  UIParent, UISpecialFrames = newFrame("Frame"), {}
  C_Timer = { After = function(delay, fn) timers[#timers + 1] = { at = now + delay, fn = fn } end }
  C_AddOns = { GetAddOnMetadata = function() return "@project-version@" end, IsAddOnLoaded = function() return true end }
  InCombatLockdown = function() return inCombat end
  UnitName = function() return name end
  GetRealmName = function() return "Twin Peaks" end
  -- (the game has no normalised realm name before PLAYER_LOGIN)
  GetNormalizedRealmName = function() if loggedIn then return "TwinPeaks" end end
  SlashCmdList = {}
  local nextId = 6
  local function category(label) nextId = nextId + 1 local id = nextId return { label = label, GetID = function() return id end } end
  Settings = {
    VarType = { Boolean = "boolean", String = "string" },
    RegisterVerticalLayoutCategory = function(label) local c = category(label) return c, { AddInitializer = function(_, row) panel[#panel + 1] = row end } end,
    RegisterAddOnSetting = function(_, variable, key, tbl, _, label, default)
      local s = { variable = variable, label = label }
      function s:SetValueChangedCallback(fn) self.changed = fn end
      function s:GetValue() return tbl[key] end
      function s:SetValue(v) tbl[key] = v if self.changed then self.changed(self, v) end end
      return s
    end,
    CreateCheckbox = function(_, setting, tooltip) local row = { kind = "checkbox", setting = setting, variable = setting.variable, name = setting.label, tooltip = tooltip } panel[#panel + 1] = row return row end,
    RegisterAddOnCategory = function() end,
    OpenToCategory = function(id) shown.options = id end,
  }
  CreateSettingsButtonInitializer = function(label, text, fn) return { kind = "button", name = label, text = text, click = fn } end
  CreateSettingsListSectionHeaderInitializer = function(label) return { kind = "header", name = label } end

  -- GW2 UI: its settings are made at its own ADDON_LOADED, the welcome is decided at PLAYER_LOGIN
  GW2_ADDON, SpokenEnv, VoiceOver = nil, nil, nil
  if world.installed.GW2 then
    world.gwChars[name] = world.gwChars[name] or { GW2_UI_VERSION = "WELCOME" }
    local version = world.gw.version
    GW2_ADDON = { private = world.gwChars[name], settings = { immersiveQuesting = world.gw }, GetVersionString = function() return version end }
    if o.oldGW2 then GW2_ADDON.GetVersionString = nil end
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_LOGIN")
    f:SetScript("OnEvent", function()
      local private = GW2_ADDON.private
      if private.GW2_UI_VERSION == "WELCOME" then shown.gwWelcome = (shown.gwWelcome or 0) + 1
      elseif private.GW2_UI_VERSION ~= version then shown.gwChangelog = (shown.gwChangelog or 0) + 1 end
      private.GW2_UI_VERSION = version
    end)
  end
  -- Spoken: the welcome is decided when the world has loaded
  if world.installed.Spoken then
    local profiles = world.spoken.profiles
    if not profiles[name] then
      profiles[name] = { Contribute = { HideFeedback = false }, Frame = { LockFrame = false }, Modules = {} }
    end
    local profile = profiles[name]
    if world.installed.Places and not profile.Modules.Places then profile.Modules.Places = { showMapPanel = true, autoplayExplored = true } end
    if world.installed.Readables and not profile.Modules.Readables then profile.Modules.Readables = { stopOnClose = false } end
    local modules = profile.Modules
    if not world.installed.Places or not world.installed.Readables then
      -- (a module's table is only there while the module is loaded)
      modules = { Places = world.installed.Places and modules.Places or nil, Readables = world.installed.Readables and modules.Readables or nil }
      profile = setmetatable({ Modules = modules }, { __index = profiles[name], __newindex = profiles[name] })
    end
    setters = {}
    SpokenEnv = { Addon = { db = { global = world.spoken.global, profile = profile } },
      Subtitle = { frame = {}, Place = function() setters.place = (setters.place or 0) + 1 end },
      SpokenPlaces = { SetMapPanelShown = function(_, value) setters.map = value end } }
    VoiceOver = { Addon = { db = { global = world.voiceover }, SetSkipsHeardQuestLines = function(_, value) setters.skip = value end } }
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
    f:SetScript("OnEvent", function()
      if not world.spoken.global.Welcomed then shown.spokenWelcome = (shown.spokenWelcome or 0) + 1 end
      C_Timer.After(10, function() if not SpokenEnv.Addon.db.profile.Contribute.HideFeedback then shown.spokenFeedback = (shown.spokenFeedback or 0) + 1 end end)
    end)
  end

  LittleTurtleGW2DB = copy(world.saved)
  LittleTurtleGW2, LittleTurtleGW2IntroFrame, LittleTurtleGW2IntroReload = nil, nil, nil
  ns = {}
  for _, path in ipairs(tocFiles) do
    local chunk = assert(loadfile(path))
    chunk("LittleTurtleGW2", ns)
  end
  if newVersion then newVersion(ns) end
  -- (the setup is off by default. Every block but the first is about a player who has switched
  -- it on: `plain` is a login as the addon comes, `off` one after the player switched it off.)
  if not o.plain then
    LittleTurtleGW2DB = LittleTurtleGW2DB or {}
    LittleTurtleGW2DB.enabled = LittleTurtleGW2DB.enabled or {}
    if o.off then LittleTurtleGW2DB.enabled.Addons = false
    elseif LittleTurtleGW2DB.enabled.Addons == nil then LittleTurtleGW2DB.enabled.Addons = true end
  end
  fire("ADDON_LOADED", "LittleTurtleGW2")
  loggedIn = true
  fire("PLAYER_LOGIN")
  fire("PLAYER_ENTERING_WORLD")
  runTimers()
end
function logout() world.saved = copy(LittleTurtleGW2DB) end
function slash(text) SlashCmdList["LITTLETURTLEGW2"](text) end
function said(pattern) for _, line in ipairs(chat) do if line:find(pattern, 1, true) then return true end end return false end
function state() return ns:FeatureState("addons") end
function page() ns:ShowIntro() return ns.features.addons.describe(state()) end
''')

# ---------------------------------------------------------------------------------------------
# Load: the files, the manifest and what the CurseForge app installs
lua.execute(r'''
do
  newWorld(); login("Aly")
  assert(LittleTurtleGW2 == ns and ns.version == "dev")
  assert(toc:find("## Interface: 16001", 1, true) and toc:find("## Dependencies: GW2_UI, SpokenAll", 1, true), "the manifest names GW2 UI and Spoken")
  assert(toc:find("## SavedVariables: LittleTurtleGW2DB", 1, true))
  assert(pkgmeta:find("  - gw2-ui\n", 1, true) and pkgmeta:find("  - spoken-english\n", 1, true), "the CurseForge app installs GW2 UI and Spoken")
  assert(SLASH_LITTLETURTLEGW21 == "/ltg" and SLASH_LITTLETURTLEGW22 == "/littleturtlegw2", "its own commands, not LittleTurtle's")
  assert(SLASH_LITTLETURTLE1 == nil and LittleTurtleDB == nil and LittleTurtle == nil, "nothing of LittleTurtle's is touched")
  -- the options page: the help button, a header, the one switch
  local rows = {}
  for i, e in ipairs(panel) do rows[i] = e.kind == "header" and ("# "..e.name) or e.kind == "button" and ("["..e.text.."] "..e.name) or (e.variable.."="..e.name) end
  assert(equal(rows, { "[Show] What LittleTurtle GW2 set up", "# Set up for you", "LittleTurtleGW2_Addons_enabled=GW2 UI and Spoken setup" }), table.concat(rows, " | "))
  slash(""); assert(shown.options == 7, "/ltg opens the options")
  slash("nonsense"); assert(said("/ltg help"), "an unknown command lists the commands")
  assert(readme:find("/ltg help", 1, true) and readme:find("GW2 UI", 1, true))
  logout()

  -- as it comes, nothing is applied: the setup is off until the player switches it on
  newWorld(); login("Aly", { plain = true })
  assert(LittleTurtleGW2DB.enabled.Addons == false and panel[3].setting:GetValue() == false, "the switch is off by default")
  assert(shown.gwWelcome == 1 and shown.spokenWelcome == 1 and shown.spokenFeedback == 1, "GW2 UI and Spoken show their own welcomes")
  assert(world.gwChars.Aly.GW2_UI_VERSION == "8.1.0" and world.spoken.global.Welcomed == nil and world.voiceover.SkipHeardQuestLines == nil)
  assert(equal(world.spoken.profiles.Aly, { Contribute = { HideFeedback = false }, Frame = { LockFrame = false },
    Modules = { Places = { showMapPanel = true, autoplayExplored = true }, Readables = { stopOnClose = false } } }), "nothing of Spoken's is touched")
  assert(state() == nil and #chat == 0 and not (LittleTurtleGW2IntroFrame and LittleTurtleGW2IntroFrame:IsShown()), "nothing is said or shown: "..table.concat(chat, " | "))
  logout(); login("Aly", { plain = true })
  assert(state() == nil and #chat == 0 and world.spoken.profiles.Aly.Frame.LockFrame == false, "and nothing at the next login")
  -- the player switches it on, on the options page: applied now, and from then on
  panel[3].setting:SetValue(true)
  assert(world.spoken.profiles.Aly.Frame.LockFrame == true and world.spoken.global.Welcomed == true and state().status == "applied")
  logout(); world.gwChars.Bo = nil; login("Bo", { plain = true })
  assert(not shown.gwWelcome and world.spoken.profiles.Bo.Frame.LockFrame == true, "on for the account: the next character is set up at its login")
  say("LOAD OK")
end
''')

# ---------------------------------------------------------------------------------------------
# The first run: no welcome windows, the settings set, what was there saved first
lua.execute(r'''
do
  newWorld(); login("Aly")
  assert(not shown.gwWelcome and not shown.gwChangelog, "GW2 UI's welcome and changelog are not shown")
  assert(not shown.spokenWelcome and not shown.spokenFeedback, "Spoken's welcome and invitation are not shown")
  assert(world.gwChars.Aly.GW2_UI_VERSION == "8.1.0")
  local p = world.spoken.profiles.Aly
  assert(world.spoken.global.Welcomed == true and p.Contribute.HideFeedback == true and p.Frame.LockFrame == true)
  assert(p.Modules.Places.showMapPanel == false and p.Modules.Places.autoplayExplored == false and p.Modules.Readables.stopOnClose == true)
  assert(world.voiceover.SkipHeardQuestLines == true and setters.skip == true and setters.map == false, "Spoken's own setters are called")
  assert(world.spoken.global.Layout == nil and not setters.place, "the subtitles are left where Spoken has them")
  assert(world.gw.spokenSync == true)
  assert(state().status == "applied", tostring(state().status).." "..tostring(state().reason))
  assert(said("set up for you: GW2 UI and Spoken."), table.concat(chat, " | "))
  -- saved first: the character's in its record, the account's in the account
  assert(equal(state().backup["gw2.welcomed"], { was = false }), "the welcome was unseen")
  assert(equal(state().backup["spoken.LockFrame"], { was = false }) and equal(state().backup["spoken.showMapPanel"], { was = true }))
  assert(equal(LittleTurtleGW2DB.account.addons["spoken.Welcomed"], {}), "nothing was saved for Spoken's welcome flag")
  assert(LittleTurtleGW2DB.account.addons["gw2.spokenSync"] == nil, "a setting that had the value already has no backup")
  -- one record for the character, under the name the game gives after login
  local n = 0 for key in pairs(LittleTurtleGW2DB.chars) do n = n + 1 assert(key == "Aly-TwinPeaks", key) end
  assert(n == 1)
  local text = page()
  assert(text and text:find("- GW2 UI: welcome skipped, quest window follows Spoken's voice", 1, true), tostring(text))
  assert(text:find("- Spoken: welcome skipped, feedback invitation hidden", 1, true), text)
  logout()

  -- a second character of the account: its own welcome and its own Spoken profile
  login("Bo")
  assert(not shown.gwWelcome and not shown.spokenWelcome and not shown.spokenFeedback)
  assert(world.gwChars.Bo.GW2_UI_VERSION == "8.1.0" and world.spoken.profiles.Bo.Frame.LockFrame == true)
  assert(equal(state().backup["gw2.welcomed"], { was = false }))
  logout()

  -- a player who had GW2 UI and Spoken before: the welcome they saw is no backup, a setting they had is
  newWorld()
  world.gwChars.Cy = { GW2_UI_VERSION = "8.0.0" }
  world.gw.spokenSync = false
  world.spoken.global.Welcomed = true
  login("Cy")
  assert(shown.gwChangelog == 1 and not shown.gwWelcome, "GW2 UI's changelog after its update is GW2 UI's to show")
  assert(state().backup["gw2.welcomed"] == nil and world.gw.spokenSync == true)
  assert(equal(LittleTurtleGW2DB.account.addons["gw2.spokenSync"], { was = false }), "the first run takes over what the player had, saved first")
  say("FIRST OK")
end
''')

# ---------------------------------------------------------------------------------------------
# Later logins: nothing again, GW2 UI's updates, hand changes left, a new version of the data
lua.execute(r'''
do
  newWorld(); login("Aly"); logout()
  local before = copy(world.saved)
  login("Aly")
  assert(#chat == 0, "nothing is said at a later login: "..table.concat(chat, " | "))
  logout()
  assert(equal(world.saved, before), "and nothing is recorded")

  -- GW2 UI updates: it shows its changelog and writes its version. That is no hand change.
  world.gw.version = "8.2.0"
  login("Aly")
  assert(shown.gwChangelog == 1 and world.gwChars.Aly.GW2_UI_VERSION == "8.2.0")
  local text = page()
  assert(text:find("- GW2 UI: welcome skipped", 1, true) and not text:find("Left as you have it", 1, true), text)
  logout()

  -- the player unlocks the narrator and switches the sync off: both stay
  world.spoken.profiles.Aly.Frame.LockFrame = false
  world.gw.spokenSync = false
  login("Aly"); logout(); login("Aly")
  assert(world.spoken.profiles.Aly.Frame.LockFrame == false and world.gw.spokenSync == false, "hand changes are left")
  assert(page():find("Left as you have it:\n- Your changes in GW2 UI and Spoken.", 1, true), page())
  -- /ltg addons sets the settings again
  slash("addons")
  assert(world.spoken.profiles.Aly.Frame.LockFrame == true and world.gw.spokenSync == true, "/ltg addons sets them again")
  logout()

  -- a later version with a place for the subtitles, and without the map panel line
  newVersion = function(ns)
    ns.addonsData.spokenPlayback.Subtitle = { top = 400, x = 0 }
    ns.addonsData.spokenPlayback.showMapPanel = nil
  end
  login("Aly")
  assert(equal(world.spoken.global.Layout, { Subtitle = { top = 400, x = 0 } }) and setters.place == 1, "the new line is set by itself")
  assert(world.spoken.profiles.Aly.Modules.Places.showMapPanel == true, "what is no longer set goes back")
  newVersion = nil
  logout()

  -- Spoken's modules that are not loaded, and a GW2 UI without what the welcome needs: nothing breaks
  newWorld(); world.installed.Places, world.installed.Readables = false, false
  login("Aly", { oldGW2 = true })
  assert(shown.gwWelcome == 1, "its welcome shows itself")
  assert(state().status == "applied" and world.spoken.profiles.Aly.Frame.LockFrame == true)
  assert(page():find("Not set:\n- GW2 UI's welcome: not in this version of it.", 1, true), page())
  logout()
  -- the modules come: their settings follow at the next login
  world.installed.Places, world.installed.Readables = true, true
  login("Aly")
  assert(world.spoken.profiles.Aly.Modules.Readables.stopOnClose == true and world.spoken.profiles.Aly.Modules.Places.showMapPanel == false)

  -- without GW2 UI's and Spoken's tables at all
  newWorld(); world.installed.GW2, world.installed.Spoken = false, false
  login("Aly")
  assert(state().status == "applied" and page():find("- Nothing was waiting to be set.", 1, true))
  say("LATER OK")
end
''')

# ---------------------------------------------------------------------------------------------
# Switched off: everything back as it was, but for what the player changed since
lua.execute(r'''
do
  newWorld()
  world.gw.spokenSync = false
  login("Aly"); logout(); login("Aly")
  world.spoken.profiles.Aly.Modules.Readables.stopOnClose = false -- by hand, back to Spoken's default
  logout(); login("Aly")
  slash("restore addons")
  local p = world.spoken.profiles.Aly
  assert(world.gwChars.Aly.GW2_UI_VERSION == "WELCOME", "GW2 UI's welcome is unseen again")
  assert(world.gw.spokenSync == false and world.spoken.global.Welcomed == nil and world.voiceover.SkipHeardQuestLines == nil)
  assert(p.Modules.Readables.stopOnClose == false and p.Contribute.HideFeedback == false and p.Frame.LockFrame == false and p.Modules.Places.showMapPanel == true and p.Modules.Places.autoplayExplored == true)
  assert(LittleTurtleGW2DB.enabled.Addons == false and LittleTurtleGW2DB.account.addons == nil, "switched off, the backup dropped")
  logout()
  login("Aly")
  assert(shown.gwWelcome == 1 and shown.spokenWelcome == 1, "switched off: the welcomes show themselves again")
  logout()

  -- off from the start: nothing is touched
  newWorld(); login("Aly", { off = true })
  assert(shown.gwWelcome == 1 and shown.spokenWelcome == 1 and shown.spokenFeedback == 1)
  assert(world.spoken.profiles.Aly.Frame.LockFrame == false and state() == nil)
  -- and on in the middle of a session: what is still open is answered
  slash("enable addons")
  assert(world.spoken.profiles.Aly.Frame.LockFrame == true and world.spoken.global.Welcomed == true and state().status == "applied")
  say("RESTORE OK")
end
''')
lua.execute('say("ADDONS OK")')  # through Lua, like the other lines: Python's own print is buffered apart from them
