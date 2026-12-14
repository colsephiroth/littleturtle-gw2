-- LittleTurtle GW2: one hidden frame dispatches game events to any number of owners.
local _, ns = ...

local frame = CreateFrame("Frame")
local handlers = {} -- handlers[event][owner] = function

-- Runs a handler so that one module's error cannot break the others.
local function SafeCall(fn, ...)
    if securecallfunction then
        return securecallfunction(fn, ...)
    end
    return fn(...)
end

frame:SetScript("OnEvent", function(_, event, ...)
    local byOwner = handlers[event]
    if not byOwner then return end
    -- Copy first: a handler may unregister itself while we iterate.
    local snapshot = {}
    for owner, fn in pairs(byOwner) do
        snapshot[#snapshot + 1] = { owner, fn }
    end
    for i = 1, #snapshot do
        local owner, fn = snapshot[i][1], snapshot[i][2]
        if byOwner[owner] == fn then
            SafeCall(fn, owner, event, ...)
        end
    end
end)

-- handler may be a function or the name of a method on `owner`.
-- With no handler, a method named after the event is used.
function ns:RegisterEvent(owner, event, handler)
    handler = handler or event
    local fn = handler
    if type(handler) == "string" then
        fn = function(self, ...) return self[handler](self, ...) end
    end
    if not handlers[event] then
        handlers[event] = {}
        frame:RegisterEvent(event)
    end
    handlers[event][owner] = fn
end

function ns:UnregisterEvent(owner, event)
    local byOwner = handlers[event]
    if not byOwner then return end
    byOwner[owner] = nil
    if next(byOwner) == nil then
        handlers[event] = nil
        frame:UnregisterEvent(event)
    end
end

function ns:UnregisterAllEvents(owner)
    local events = {}
    for event, byOwner in pairs(handlers) do
        if byOwner[owner] then
            events[#events + 1] = event
        end
    end
    for i = 1, #events do
        self:UnregisterEvent(owner, events[i])
    end
end
