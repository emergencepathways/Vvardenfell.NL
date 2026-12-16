-- Vvardenfell.NL: birthsign "De Lezer" rules (pure Lua, unit-testable). SPEC §F7.
local M = {}

M.BIRTHSIGN_ID = 'vvnl_de_lezer'
M.INTERVAL_SECONDS = 45 * 60   -- unpaused play time between checks
M.SKIP_PENALTY = -5
-- Bonus by number of correct answers out of 3 (owner's rule, 2026-12-16):
--   3/3 → +10, 2/3 → +5, 0–1/3 → 0, skip → −5. No cap: stats may exceed 100.
M.TIERS = { [3] = 10, [2] = 5 }

-- correct: number of correct answers, total: number of questions (normally 3),
-- skipped: true if the player pressed [Overslaan]
function M.outcome(correct, total, skipped)
    if skipped then return 'skip', M.SKIP_PENALTY end
    -- Scale to a 3-question basis so a different question count still maps sensibly.
    local scaled = (total and total > 0) and math.floor(correct * 3 / total + 1e-9) or 0
    local bonus = M.TIERS[scaled] or 0
    if bonus == 10 then return 'pass', bonus end
    if bonus > 0 then return 'partial', bonus end
    return 'fail', 0
end

-- Timer bookkeeping. state = { elapsed = seconds, excerptIndex = n, activeDelta = number }
function M.newState()
    return { elapsed = 0, excerptIndex = 1, activeDelta = 0 }
end

-- Returns true when a check is due (and resets the timer).
function M.tick(state, dt)
    state.elapsed = state.elapsed + dt
    if state.elapsed >= M.INTERVAL_SECONDS then
        state.elapsed = 0
        return true
    end
    return false
end

-- Change from the old modifier to the new one, so effects are replaced, never stacked.
function M.deltaToApply(state, newDelta)
    local change = newDelta - (state.activeDelta or 0)
    state.activeDelta = newDelta
    return change
end

return M
