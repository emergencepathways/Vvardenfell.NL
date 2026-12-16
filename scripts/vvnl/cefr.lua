-- Vvardenfell.NL: character level → CEFR band (see docs/SPEC.md §F3)
local M = {}

M.BANDS = { 'A1', 'A2', 'B1', 'B2' }

-- Upper level bound (inclusive) for each band; 21+ is B2.
M.DEFAULT_THRESHOLDS = { A1 = 5, A2 = 12, B1 = 20 }

function M.bandForLevel(level, thresholds)
    local t = thresholds or M.DEFAULT_THRESHOLDS
    if level <= t.A1 then return 'A1' end
    if level <= t.A2 then return 'A2' end
    if level <= t.B1 then return 'B1' end
    return 'B2'
end

-- Pick the best available text for a band, falling back downwards, then upwards.
function M.pickText(texts, band)
    if texts[band] then return texts[band], band end
    local order = { B2 = { 'B1', 'A2', 'A1' }, B1 = { 'A2', 'A1', 'B2' },
                    A2 = { 'A1', 'B1', 'B2' }, A1 = { 'A2', 'B1', 'B2' } }
    for _, b in ipairs(order[band] or {}) do
        if texts[b] then return texts[b], b end
    end
    return nil, nil
end

return M
