-- Vvardenfell.NL: GLOBAL script
-- Pause/unpause on request, flashcard-scroll interception, item consumption.
local world = require('openmw.world')
local types = require('openmw.types')
local I = require('openmw.interfaces')

local PAUSE_TAG = 'vvnl'
local FLASHCARD_PREFIX = 'vvnl_geheugenrol_'   -- record IDs of flashcard scrolls

-- Flashcard scrolls: use from inventory → open our minigame instead of the book window.
-- Limitation (docs): ItemUsage only covers use from the inventory, not quick keys / MWScript.
I.ItemUsage.addHandlerForType(types.Book, function(object, actor, options)
    if object.recordId:sub(1, #FLASHCARD_PREFIX) ~= FLASHCARD_PREFIX then
        return -- not ours: default behaviour
    end
    if actor.type ~= types.Player then return end
    actor:sendEvent('VVNL_OpenFlashcards', { item = object, recordId = object.recordId })
    return false -- block the default book window
end)

return {
    eventHandlers = {
        VVNL_Pause = function(data)
            world.pause(PAUSE_TAG)
        end,
        VVNL_Unpause = function(data)
            world.unpause(PAUSE_TAG)
        end,
        -- data = { item = GameObject, count = number }
        VVNL_ConsumeItem = function(data)
            if data.item and data.item:isValid() and data.item.count > 0 then
                data.item:remove(data.count or 1)
            end
        end,
    },
}
