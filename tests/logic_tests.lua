-- Pure-logic tests (no OpenMW APIs). Run via tests/test_lua.py
local function load(p) return dofile(ROOT .. '/' .. p) end

local cefr = load('scripts/vvnl/cefr.lua')
assert(cefr.bandForLevel(1)=='A1' and cefr.bandForLevel(5)=='A1' and cefr.bandForLevel(6)=='A2')
assert(cefr.bandForLevel(20)=='B1' and cefr.bandForLevel(21)=='B2' and cefr.bandForLevel(60)=='B2')
local t, b = cefr.pickText({A2='x', B1='y'}, 'B2'); assert(t=='y' and b=='B1')
t = cefr.pickText({B1='y'}, 'A1'); assert(t=='y')

local bs = load('scripts/vvnl/birthsign_logic.lua')
local r, d = bs.outcome(3,3,false); assert(r=='pass' and d==10)
r, d = bs.outcome(2,3,false); assert(r=='partial' and d==5)
r, d = bs.outcome(1,3,false); assert(r=='fail' and d==0)
r, d = bs.outcome(0,3,false); assert(r=='fail' and d==0)
r, d = bs.outcome(3,3,true); assert(r=='skip' and d==-5)
local st = bs.newState()
assert(bs.deltaToApply(st, 10) == 10)    -- pass  → +10
assert(bs.deltaToApply(st, -5) == -15)   -- skip  → net -5 (replaces, no stacking)
assert(bs.deltaToApply(st, 0) == 5)      -- fail  → back to 0
assert(st.activeDelta == 0)
assert(not bs.tick(st, 2699)); assert(bs.tick(st, 1)); assert(st.elapsed == 0)

local FS = load('scripts/vvnl/flashcard_session.lua')
math.randomseed(7)
local terms = {}
for i = 1, 10 do terms[i] = { nl = 'w'..i, en = 'e'..i } end
local s = FS.new(terms, 2)
local begrepen, steps = 0, 0
while true do
  local term = s:next()
  if not term then break end
  steps = steps + 1
  local ok = math.random() < 0.7
  if ok then begrepen = begrepen + 1 end
  s:mark(ok)
  assert(steps < 1000, 'session never ends')
end
assert(s:isDone() and begrepen == 20, 'needs exactly 2 x Begrepen per term')
for i = 1, 10 do assert(s.understood[i] == 2) end
local s2 = FS.new(terms, 2); s2:next(); s2:mark(true)
local s3 = FS.new(terms, 2); s3:restore(s2:snapshot())
local done, total = s3:progress(); assert(done == 1 and total == 20)

return 'All logic tests passed (flashcard session took ' .. steps .. ' cards)'
