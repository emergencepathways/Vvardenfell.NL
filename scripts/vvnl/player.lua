-- Vvardenfell.NL: PLAYER script
-- Wires engine events to the reader, flashcards and the birthsign check. See docs/SPEC.md.
local core = require('openmw.core')
local self = require('openmw.self')
local types = require('openmw.types')
local input = require('openmw.input')

local cefr = require('scripts.vvnl.cefr')
local birthsign = require('scripts.vvnl.birthsign_logic')
local reader = require('scripts.vvnl.ui.reader')

local state = {
    birthsign = birthsign.newState(),
    readBooks = {},          -- bookId -> true (quiz passed, reward granted)
    flashcardProgress = {},  -- recordId -> snapshot
    history = {},            -- last 30 dialogue lines { nl = ..., source = ... }
}

------------------------------------------------------------------------
-- Helpers
------------------------------------------------------------------------
local function log(msg) print('[VVNL] ' .. msg) end

local function clean(s) return (tostring(s or ''):gsub('[\t\r\n]', ' ')) end

-- Word → helper app → Anki (SPEC §F8). Tab-separated so anki_sync.py can parse it.
local function logWord(nl, en, sentence, source, band)
    print(table.concat({ '[VVNL-WORD]', clean(nl), clean(en), clean(sentence),
                         clean(source), clean(band) }, '\t'))
end

local function currentBand()
    local level = types.Actor.stats.level(self).current
    return cefr.bandForLevel(level)
end

-- Add `delta` to the MODIFIER of all attributes and skills (never base values).
local function addToAllStats(delta)
    if delta == 0 then return end
    for _, rec in ipairs(core.stats.Attribute.records) do -- TODO(verify) 0.51 API
        local s = types.Actor.stats.attributes[rec.id](self)
        s.modifier = s.modifier + delta
    end
    for _, rec in ipairs(core.stats.Skill.records) do -- TODO(verify) 0.51 API
        local s = types.NPC.stats.skills[rec.id](self)
        s.modifier = s.modifier + delta
    end
end

local function hasReaderBirthsign()
    -- TODO(verify): exact API for the player's birthsign in 0.51
    local ok, id = pcall(function() return types.Player.getBirthSign(self) end)
    return ok and id == birthsign.BIRTHSIGN_ID
end

-- Look up the shown dialogue line (already Dutch via our plugin). TODO(verify) record layout.
local function dialogueText(dtype, recordId, infoId)
    local ok, text = pcall(function()
        local rec = core.dialogue[dtype].records[recordId]
        for _, info in pairs(rec.infos) do
            if info.id == infoId then return info.text end
        end
    end)
    return ok and text or nil
end

local function pushHistory(entry)
    table.insert(state.history, entry)
    if #state.history > 30 then table.remove(state.history, 1) end
end

------------------------------------------------------------------------
-- Birthsign check (SPEC §F7)
------------------------------------------------------------------------
local function startBirthsignCheck()
    core.sendGlobalEvent('VVNL_Pause', {})
    -- TODO(phase1): open ui/check.lua with the next excerpt; it calls finishBirthsignCheck.
    log('birthsign check due, excerpt #' .. state.birthsign.excerptIndex)
end

local function finishBirthsignCheck(correct, total, skipped)
    local result, newDelta = birthsign.outcome(correct, total, skipped)
    addToAllStats(birthsign.deltaToApply(state.birthsign, newDelta))
    state.birthsign.excerptIndex = state.birthsign.excerptIndex + 1
    core.sendGlobalEvent('VVNL_Unpause', {})
    log('birthsign check result: ' .. result .. ' (' .. newDelta .. ')')
end

------------------------------------------------------------------------
-- Engine wiring
------------------------------------------------------------------------
return {
    interfaceName = 'VvardenfellNL',
    interface = {
        version = 1,
        logWord = logWord,
        currentBand = currentBand,
        finishBirthsignCheck = finishBirthsignCheck, -- used by ui/check.lua
    },

    engineHandlers = {
        -- onUpdate only runs while the game is not paused, so menus don't count (SPEC §F7).
        onUpdate = function(dt)
            if hasReaderBirthsign() and birthsign.tick(state.birthsign, dt) then
                startBirthsignCheck()
            end
        end,

        onKeyPress = function(key)
            if key.code == input.KEY.N then reader.toggle(state.history) end
        end,

        onSave = function() return state end,
        onLoad = function(saved)
            if saved then
                for k, v in pairs(saved) do state[k] = v end
            end
        end,
    },

    eventHandlers = {
        -- data = { actor, type, recordId, infoId }
        DialogueResponse = function(data)
            local nl = dialogueText(data.type, data.recordId, data.infoId)
            if nl then
                local entry = { nl = nl, source = data.actor and data.actor.recordId or '?',
                                dtype = data.type, recordId = data.recordId, infoId = data.infoId }
                pushHistory(entry)
                reader.showDialogue(entry)
            end
        end,

        -- data = { oldMode, newMode, arg }; arg = book object in Book/Scroll mode
        UiModeChanged = function(data)
            if (data.newMode == 'Book' or data.newMode == 'Scroll') and data.arg then
                reader.showBook(data.arg.recordId, currentBand())
            elseif data.oldMode == 'Book' or data.oldMode == 'Scroll' then
                reader.hideBook()
            end
        end,

        -- from global.lua (flashcard scroll used from inventory)
        VVNL_OpenFlashcards = function(data)
            core.sendGlobalEvent('VVNL_Pause', {})
            -- TODO(phase1): open ui/flashcards.lua with flashcard_session.lua; on completion:
            --   apply bonus, core.sendGlobalEvent('VVNL_ConsumeItem', { item = data.item }),
            --   core.sendGlobalEvent('VVNL_Unpause', {})
            log('open flashcards for ' .. data.recordId)
        end,
    },
}
