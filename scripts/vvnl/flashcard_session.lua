-- Vvardenfell.NL: flashcard session logic (pure Lua, no OpenMW APIs, so it can be unit-tested)
-- Rule (SPEC §F6): every term must be marked "Begrepen" at least `required` times (not necessarily in a row).
local M = {}
M.__index = M

-- terms: array of { nl = ..., en = ..., zin = ... }
-- rng: optional function(n) -> integer in [1, n] (defaults to math.random)
function M.new(terms, required, rng)
    local s = setmetatable({}, M)
    s.terms = terms
    s.required = required or 2
    s.rng = rng or math.random
    s.understood = {}   -- index -> count
    s.queue = {}
    for i = 1, #terms do
        s.understood[i] = 0
        s.queue[#s.queue + 1] = i
    end
    s:_shuffle()
    s.current = nil
    return s
end

function M:_shuffle()
    for i = #self.queue, 2, -1 do
        local j = self.rng(i)
        self.queue[i], self.queue[j] = self.queue[j], self.queue[i]
    end
end

function M:isDone()
    for i = 1, #self.terms do
        if self.understood[i] < self.required then return false end
    end
    return true
end

-- Returns the next term (table) and its index, or nil when the session is finished.
function M:next()
    if self:isDone() then self.current = nil; return nil end
    if #self.queue == 0 then
        for i = 1, #self.terms do
            if self.understood[i] < self.required then self.queue[#self.queue + 1] = i end
        end
        self:_shuffle()
    end
    self.current = table.remove(self.queue, 1)
    return self.terms[self.current], self.current
end

-- understood: true for [Begrepen], false for [Nog niet]
function M:mark(understood)
    local i = self.current
    if not i then return end
    if understood then
        self.understood[i] = self.understood[i] + 1
    end
    if self.understood[i] < self.required then
        -- Re-queue: a missed card comes back sooner (position 3), an understood one goes to the back.
        local pos = understood and (#self.queue + 1) or math.min(3, #self.queue + 1)
        table.insert(self.queue, pos, i)
    end
    self.current = nil
end

function M:progress()
    local done, total = 0, #self.terms * self.required
    for i = 1, #self.terms do done = done + math.min(self.understood[i], self.required) end
    return done, total
end

-- Serialise for save data / resume (SPEC: quitting midway keeps progress).
function M:snapshot()
    local u = {}
    for i = 1, #self.terms do u[i] = self.understood[i] end
    return { understood = u, required = self.required }
end

function M:restore(snap)
    if not snap or not snap.understood then return end
    for i = 1, #self.terms do self.understood[i] = snap.understood[i] or 0 end
    self.queue = {}
    for i = 1, #self.terms do
        if self.understood[i] < self.required then self.queue[#self.queue + 1] = i end
    end
    self:_shuffle()
end

return M
