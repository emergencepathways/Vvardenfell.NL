-- Vvardenfell.NL: reader panel (SPEC §F2/F3). Phase 0 placeholder: shows plain text only.
-- Phase 1: clickable words (flex rows of Text widgets), English column toggle, hold-Alt English,
--          scroll-to-end detection and the [Quiz] button for books (F4).
local ui = require('openmw.ui')
local util = require('openmw.util')
local I = require('openmw.interfaces')

local M = {}
local window = nil

local function render(title, body)
    if window then window:destroy() end
    window = ui.create({
        layer = 'Windows',
        template = I.MWUI.templates.boxSolid,
        props = {
            relativePosition = util.vector2(0.98, 0.5),
            anchor = util.vector2(1, 0.5),
        },
        content = ui.content({
            {
                type = ui.TYPE.Flex,
                props = { size = util.vector2(420, 0) },
                content = ui.content({
                    { type = ui.TYPE.Text, template = I.MWUI.templates.textHeader,
                      props = { text = title } },
                    { type = ui.TYPE.Text, template = I.MWUI.templates.textParagraph,
                      props = { text = body, size = util.vector2(400, 0), autoSize = true,
                                multiline = true, wordWrap = true } },
                }),
            },
        }),
    })
end

function M.showDialogue(entry)
    render('Gesprek', entry.nl)
end

function M.showBook(bookId, band)
    -- TODO(phase1): local books = require('scripts.vvnl.data.books'); cefr.pickText(books[bookId].text, band)
    render('Boek', '(' .. bookId .. ' — niveau ' .. band .. ')')
end

function M.hideBook()
    if window then window:destroy(); window = nil end
end

function M.toggle(history)
    if window then
        window:destroy(); window = nil
    elseif history and #history > 0 then
        M.showDialogue(history[#history])
    end
end

return M
