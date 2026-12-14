-- LittleTurtle GW2: the help window. It says what has been set up on this character, and changes
-- nothing itself. A standard Blizzard-style frame with a page per topic.
-- It opens by itself once per character, right after the first automatic setup (Core\Setup.lua),
-- and again with /ltg help or from the options page. It does not open when a feature is brought
-- up to date later: that is one line in chat, and its page here says what was left as it was.
--
-- How the pages are written (the owner, 2026-12-01: "it's a little dense/claudish atm", and
-- "lists should be actual bullet point lists or - lists rather than paragraph style"): short
-- sentences, plain words, and a real "-" list wherever there is more than one thing to say.
-- How to undo is said once, on the first page. Mechanics are in the README, not here. What a
-- page adds to its plain text is a status that carries real information, as a short line and a
-- list: why a step failed, what this client or an addon lacks, what was left as the player has
-- it. A list that can get long is cut short ("- and 4 more", ns.Listed), because every page has
-- to fit the window; the harness checks that with the worst statuses.
--
-- The pages: the first lists every part with a word for where it stands; then one per setup
-- feature (the lines of ns:FeatureStatus when it is not simply applied, then the text from its
-- `describe`); then any that a module adds with:
--   ns:RegisterIntroPage({
--       key = "party", order = 50,
--       title = "Party quest sharing",
--       status = function() return "applied", "On" end, -- a kind (its colour) and a word for the first page
--       text = function() return "- What it does." end,
--       icon = "Interface\\...",                         -- optional: the art beside its title
--       iconAtlas = "...",                               -- optional: used instead where the client has that atlas
--   })
-- The art beside a page's title is LittleTurtle GW2's turtle, unless the page names its own (the
-- owner, 2026-12-01, of the Party quest sharing page: "our icon in the box for the quest
-- sharing's title should be something about quest sharing not littleturtle").
local _, ns = ...

ns.introPages = {} -- by key

function ns:RegisterIntroPage(page)
    self.introPages[page.key] = page
end

local LOGO = "Interface\\AddOns\\LittleTurtleGW2\\Media\\Logo"
local WIDTH, MIN_HEIGHT = 480, 360
local CHROME = 176 -- the height of everything above and below the page's text
local COLOURS = { applied = "|cff40ff40", failed = "|cffff4040", waiting = "|cffffd100", needs = "|cffffd100", stale = "|cffffd100", update = "|cffffd100", off = "|cff999999", notyet = "|cff999999" }

local frame      -- built on first use
local pages      -- { { title = "...", text = function() return "..." end }, ... }
local pageIndex = 1

local function InCombat()
    return InCombatLockdown and InCombatLockdown()
end

local function Coloured(kind, words)
    return (COLOURS[kind] or "") .. words .. "|r"
end

local function ExtraPages()
    local extra = {}
    for _, page in pairs(ns.introPages) do
        extra[#extra + 1] = page
    end
    table.sort(extra, function(a, b) return (a.order or 99) < (b.order or 99) end)
    return extra
end

-- The first page: every part with a word for where it stands. How to undo is said here, once.
local function Overview()
    local applied = false
    for _, feature in ipairs(ns.featureOrder) do
        local state = ns:FeatureState(feature.key)
        if state and state.status == "applied" then applied = true end
    end
    local lines = {
        applied and "LittleTurtle GW2 set up this character. Switch any part off in Options > AddOns > LittleTurtle GW2 to get back what you had."
            or "LittleTurtle GW2 has set up nothing on this character. Switch its parts on or off in Options > AddOns > LittleTurtle GW2.",
    }
    for _, feature in ipairs(ns.featureOrder) do
        local kind, words = ns:FeatureStatus(feature)
        lines[#lines + 1] = ("- %s: %s"):format(feature.title, Coloured(kind, words))
    end
    for _, page in ipairs(ExtraPages()) do
        lines[#lines + 1] = ("- %s: %s"):format(page.title, Coloured(page.status()))
    end
    return table.concat(lines, "\n")
end

-- A feature's page: what it does, from its `describe`. Above that, when it is not simply
-- applied, where it stands: a sentence in the status's colour, then what to do about it.
local function FeaturePage(feature)
    local text = feature.describe(ns:FeatureState(feature.key))
    local kind, _, more = ns:FeatureStatus(feature)
    if more then
        local lines = { Coloured(kind, more[1]) }
        for i = 2, #more do lines[i] = more[i] end
        text = table.concat(lines, "\n") .. "\n\n" .. text
    end
    return text
end

local function BuildPages()
    pages = { { title = "LittleTurtle GW2", text = Overview } }
    for _, feature in ipairs(ns.featureOrder) do
        pages[#pages + 1] = { title = feature.title, text = function() return FeaturePage(feature) end }
    end
    for _, page in ipairs(ExtraPages()) do
        pages[#pages + 1] = { title = page.title, text = page.text, icon = page.icon, iconAtlas = page.iconAtlas }
    end
end

local function MakeButton(parent, width, text)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, 24)
    button:SetText(text)
    return button
end

local function CreateWindow()
    -- Standard Blizzard window with a title bar, close button and inset.
    local ok, f = pcall(CreateFrame, "Frame", "LittleTurtleGW2IntroFrame", UIParent, "BasicFrameTemplateWithInset")
    if not ok or not f then
        f = CreateFrame("Frame", "LittleTurtleGW2IntroFrame", UIParent, "BackdropTemplate")
        if f.SetBackdrop then
            f:SetBackdrop({
                bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
                edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
                tile = true, tileSize = 32, edgeSize = 32,
                insets = { left = 11, right = 12, top = 12, bottom = 11 },
            })
        end
    end
    f:SetSize(WIDTH, MIN_HEIGHT)
    f:SetPoint("CENTER", 0, 40)
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:Hide()

    local titleText = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
    if not titleText then
        titleText = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        titleText:SetPoint("TOP", 0, -6)
    end
    titleText:SetText("LittleTurtle GW2")

    -- Escape closes it, like other Blizzard windows.
    if UISpecialFrames then
        table.insert(UISpecialFrames, "LittleTurtleGW2IntroFrame")
    end

    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetSize(40, 40)
    f.icon:SetPoint("TOPLEFT", 22, -40)
    f.icon:SetTexture(LOGO)

    f.heading = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
    f.heading:SetPoint("TOPLEFT", f.icon, "TOPRIGHT", 12, -2)
    f.heading:SetPoint("RIGHT", f, "RIGHT", -22, 0)
    f.heading:SetJustifyH("LEFT")

    f.progress = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
    f.progress:SetPoint("TOPLEFT", f.heading, "BOTTOMLEFT", 0, -4)

    -- A fixed width, so that the text's height can be measured (see Fit).
    f.body = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    f.body:SetPoint("TOPLEFT", f.icon, "BOTTOMLEFT", 0, -16)
    f.body:SetWidth(WIDTH - 44)
    f.body:SetJustifyH("LEFT")
    f.body:SetJustifyV("TOP")
    f.body:SetSpacing(3)

    f.status = f:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    f.status:SetPoint("BOTTOMLEFT", 22, 48)
    f.status:SetPoint("RIGHT", f, "RIGHT", -22, 0)
    f.status:SetJustifyH("LEFT")

    f.back = MakeButton(f, 70, "Back")
    f.back:SetPoint("BOTTOMLEFT", 16, 14)
    f.next = MakeButton(f, 70, "Next")
    f.next:SetPoint("LEFT", f.back, "RIGHT", 6, 0)

    f.close = MakeButton(f, 80, "Close")
    f.close:SetPoint("BOTTOMRIGHT", -16, 14)
    f.options = MakeButton(f, 100, "Options")
    f.options:SetPoint("RIGHT", f.close, "LEFT", -6, 0)

    return f
end

-- Addons may not reload the interface themselves on Forever, so reloading goes through a secure
-- button that runs /reload. It sits on the frame, left of the Options button (a secure button
-- cannot be anchored to an ordinary one), and is only made when a reload is first wanted: with
-- it on the window, the window itself can't be shown, hidden or resized in combat.
local function ReloadButton()
    local f = frame
    if f.reload or f.noReload or InCombat() then return f.reload end
    local ok, reload = pcall(CreateFrame, "Button", "LittleTurtleGW2IntroReload", f, "UIPanelButtonTemplate, SecureActionButtonTemplate")
    if not ok or not reload then
        f.noReload = true
        return nil
    end
    reload:SetSize(96, 24)
    reload:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -208, 14)
    reload:SetText("Reload UI")
    reload:RegisterForClicks("AnyUp", "AnyDown")
    reload:SetAttribute("type", "macro")
    reload:SetAttribute("macrotext", "/reload")
    reload:Hide()
    f.reload = reload
    return reload
end

-- The art beside the title: the page's own, or the turtle. An atlas is only used where the
-- client says it has it; a file is set either way, so the box is never empty.
local function HasAtlas(name)
    if not (name and C_Texture and C_Texture.GetAtlasInfo) then return false end
    local ok, info = pcall(C_Texture.GetAtlasInfo, name)
    return ok and info ~= nil
end

local function SetIcon(icon, page)
    icon:SetTexture(page.icon or LOGO)
    if icon.SetAtlas and HasAtlas(page.iconAtlas) then
        pcall(icon.SetAtlas, icon, page.iconAtlas)
    end
end

local function Render()
    local f, page = frame, pages[pageIndex]
    SetIcon(f.icon, page)
    f.heading:SetText(page.title)
    f.progress:SetText(("Page %d of %d"):format(pageIndex, #pages))
    f.body:SetText(page.text())
    f.back:SetShown(pageIndex > 1)
    f.next:SetShown(pageIndex < #pages)

    -- The Reload button shows while something applied or put back in this session wants a reload.
    local reload = ns.reloadNeeded and ReloadButton() or f.reload
    if reload and not InCombat() then
        reload:SetShown(ns.reloadNeeded)
    end
    if not ns.reloadNeeded then
        f.status:SetText("")
    elseif reload and reload:IsShown() then
        f.status:SetText("Reload the interface so everything takes effect.")
    else
        f.status:SetText("Type /reload so everything takes effect.")
    end
end

-- Sizes the window to its longest page, so that every page's text fits and the buttons stay put
-- while paging.
local function Fit()
    local tallest = 0
    for _, page in ipairs(pages) do
        frame.body:SetText(page.text())
        tallest = math.max(tallest, frame.body:GetStringHeight() or 0)
    end
    local limit = math.max(MIN_HEIGHT, ((UIParent and UIParent:GetHeight()) or 768) - 120)
    frame:SetHeight(math.min(limit, math.max(MIN_HEIGHT, tallest + CHROME)))
end

local function GoTo(index)
    pageIndex = math.max(1, math.min(index, #pages))
    Render()
end

local function Close()
    if frame.reload and InCombat() then
        -- With the secure Reload button on it, the window can't be hidden in combat.
        frame.status:SetText("You're in combat. This window closes when it ends.")
        ns:RegisterEvent(frame, "PLAYER_REGEN_ENABLED", function()
            ns:UnregisterEvent(frame, "PLAYER_REGEN_ENABLED")
            frame:Hide()
        end)
        return
    end
    frame:Hide()
end

-- Opens the window on its first page. Returns false when it can't be opened right now.
function ns:ShowIntro()
    if frame and frame.reload and InCombat() then
        self:Print("the help window can't be opened in combat. Try again afterwards.")
        return false
    end
    if not frame then
        frame = CreateWindow()
        frame.back:SetScript("OnClick", function() GoTo(pageIndex - 1) end)
        frame.next:SetScript("OnClick", function() GoTo(pageIndex + 1) end)
        frame.close:SetScript("OnClick", Close)
        frame.options:SetScript("OnClick", function()
            Close()
            ns:OpenSettings()
        end)
        -- The title bar's own close button, where the template has one.
        if type(frame.CloseButton) == "table" then
            frame.CloseButton:SetScript("OnClick", Close)
        end
    end
    ns:UnregisterEvent(frame, "PLAYER_REGEN_ENABLED")
    BuildPages()
    pageIndex = 1
    Fit()
    Render()
    frame:Show()
    frame:Raise()
    return true
end

-- Called when a feature's state changes, so an open window shows it.
function ns:RefreshIntro()
    if frame and frame:IsShown() then
        Render()
    end
end
