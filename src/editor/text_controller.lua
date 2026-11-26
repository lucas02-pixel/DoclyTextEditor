local TextEdit = require("src.editor.text_edit")
local TextLayout = require("src.editor.text_layout")

local TextController = {}

local function isWordCharacter(character)
    return character ~= nil
        and character ~= " "
        and character ~= "\n"
        and character ~= "\t"
end

TextController.isWordCharacter = isWordCharacter

function TextController.cursorAt(target, mx, my, originX, originY, width)
    local lines = TextLayout.get(target, width)
    local relativeY = my - originY
    local index = #lines

    for i, line in ipairs(lines) do
        if relativeY < line.y + line.height then
            index = i
            break
        end
    end

    return TextLayout.cursorFromX(
        lines[index],
        mx - originX
    )
end

function TextController.selectWord(target, position)
    local _, characters = TextLayout.get(
        target,
        target.__layoutWidth or math.huge
    )

    local c = position

    if not isWordCharacter(characters[c])
    and isWordCharacter(characters[c - 1]) then
        c = c - 1
    end

    if not isWordCharacter(characters[c]) then
        target.cursor = position
        target.anchor = nil
        return
    end

    local first = c

    while first > 1 and isWordCharacter(characters[first - 1]) do
        first = first - 1
    end

    local last = c

    while isWordCharacter(characters[last]) do
        last = last + 1
    end

    target.anchor = first
    target.cursor = last
end

function TextController.pointAt(
    target,
    mx,
    my,
    originX,
    originY,
    width,
    isDouble,
    shift
)
    TextEdit.ensure(target)

    local position = TextController.cursorAt(
        target,
        mx,
        my,
        originX,
        originY,
        width
    )

    if isDouble then
        target.__layoutWidth = width
        TextController.selectWord(target, position)
        target.__layoutWidth = nil
        return "word"
    elseif shift then
        target.anchor = target.anchor or TextEdit.cursor(target)
        target.cursor = position
    else
        target.cursor = position
        target.anchor = position
    end

    return "cursor"
end

return TextController
