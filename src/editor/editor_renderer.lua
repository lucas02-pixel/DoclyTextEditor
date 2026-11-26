local Fonts = require("src.core.fonts")
local TextEdit = require("src.editor.text_edit")
local TextLayout = require("src.editor.text_layout")
local ObjectGeometry = require("src.editor.object_geometry")
local Draw = require("src.tools.draw")

local Renderer = {}

Renderer.PALETTE = {
    { 0.05, 0.05, 0.05 },
    { 0.86, 0.20, 0.20 },
    { 0.20, 0.40, 0.90 },
    { 0.15, 0.65, 0.35 },
    { 0.95, 0.55, 0.10 }
}

Renderer.HIGHLIGHTS = {
    { 1.00, 0.90, 0.30, 0.75 },
    { 0.55, 0.90, 0.50, 0.70 },
    { 1.00, 0.60, 0.75, 0.70 },
    { 0.55, 0.80, 1.00, 0.70 }
}

local function drawSelection(lines, a, b, originX, originY)
    love.graphics.setColor(0.25, 0.5, 1, 0.28)

    for i, line in ipairs(lines) do
        local first = line.startIndex
        local n = #line.characters
        local last = first + n - 1
        local s = math.max(a, first)
        local e = math.min(b - 1, last)
        local x1, x2

        if s <= e then
            x1 = line.xs[s - first + 1]
            x2 = line.xs[e - first + 2]
        end

        if i < #lines and line.hardBreak
        and a <= last + 1 and b - 1 >= last + 1 then
            x1 = x1 or line.xs[n + 1]
            x2 = line.xs[n + 1] + 6
        end

        if x1 then
            love.graphics.rectangle(
                "fill",
                originX + x1,
                originY + line.y + 2,
                x2 - x1,
                line.height - 4
            )
        end
    end
end

function Renderer.drawTextBlock(target, originX, originY, width, caret, placeholder)
    local lines = TextLayout.get(target, width)

    for _, line in ipairs(lines) do
        for _, run in ipairs(line.runs) do
            if run.hl then
                local color = Renderer.HIGHLIGHTS[run.hl]
                    or Renderer.HIGHLIGHTS[1]
                love.graphics.setColor(
                    color[1], color[2], color[3], color[4]
                )
                love.graphics.rectangle(
                    "fill",
                    originX + run.x,
                    originY + line.y + 2,
                    run.width,
                    line.height - 4,
                    3,
                    3
                )
            end
        end
    end

    local a, b = nil, nil
    if caret then
        a, b = TextEdit.selection(target)
    end
    if a then
        drawSelection(lines, a, b, originX, originY)
    end

    if target.content == "" then
        if placeholder then
            love.graphics.setFont(Fonts.ui)
            love.graphics.setColor(0.65, 0.65, 0.65)
            love.graphics.print(placeholder, originX, originY)
        end
    else
        love.graphics.setColor(0.05, 0.05, 0.05)
        for _, line in ipairs(lines) do
            local textY = originY + line.y + line.pad
            for _, run in ipairs(line.runs) do
                love.graphics.setFont(run.font)
                love.graphics.print(
                    run.text,
                    originX + run.x,
                    textY + line.ascent - run.font:getBaseline()
                )
            end
        end
    end

    if caret and not a then
        local cursor = TextEdit.cursor(target)
        local line = lines[TextLayout.findLine(lines, cursor)]
        local cursorX = originX + line.xs[cursor - line.startIndex + 1]
        local cursorY = originY + line.y + line.pad

        love.graphics.setColor(0.05, 0.05, 0.05)
        love.graphics.setLineWidth(2)
        love.graphics.line(
            cursorX,
            cursorY,
            cursorX,
            cursorY + line.ascent + line.descent
        )
    end
end

local function drawShape(obj, sx, sy)
    local color = Renderer.PALETTE[obj.color]
        or Renderer.PALETTE[1]
    local w, h = obj.w, obj.h

    love.graphics.setLineWidth(3)
    love.graphics.setLineStyle("smooth")

    if obj.kind == "rect" then
        if obj.fill then
            love.graphics.setColor(color[1], color[2], color[3], 0.25)
            love.graphics.rectangle("fill", sx, sy, w, h, 4, 4)
        end
        love.graphics.setColor(color[1], color[2], color[3])
        love.graphics.rectangle("line", sx, sy, w, h, 4, 4)
    elseif obj.kind == "ellipse" then
        if w > 0 and h > 0 then
            if obj.fill then
                love.graphics.setColor(color[1], color[2], color[3], 0.25)
                love.graphics.ellipse("fill", sx + w / 2, sy + h / 2, w / 2, h / 2)
            end
            love.graphics.setColor(color[1], color[2], color[3])
            love.graphics.ellipse("line", sx + w / 2, sy + h / 2, w / 2, h / 2)
        end
    else
        love.graphics.setColor(color[1], color[2], color[3])
        if obj.flip then
            love.graphics.line(sx, sy + h, sx + w, sy)
        else
            love.graphics.line(sx, sy, sx + w, sy + h)
        end
    end
end

local function drawAttachment(obj, sx, sy)
    love.graphics.setColor(0.97, 0.97, 0.97)
    love.graphics.rectangle("fill", sx, sy, obj.w, obj.h, 10, 10)
    love.graphics.setColor(0.85, 0.85, 0.85)
    love.graphics.setLineWidth(1)
    love.graphics.rectangle("line", sx, sy, obj.w, obj.h, 10, 10)

    love.graphics.setColor(0.25, 0.25, 0.25)
    love.graphics.setLineWidth(2)
    love.graphics.rectangle("line", sx + 14, sy + 11, 18, 26, 3, 3)
    love.graphics.line(sx + 18, sy + 19, sx + 28, sy + 19)
    love.graphics.line(sx + 18, sy + 25, sx + 28, sy + 25)
    love.graphics.line(sx + 18, sy + 31, sx + 28, sy + 31)

    love.graphics.setFont(Fonts.small)
    love.graphics.setColor(0.08, 0.08, 0.08)
    love.graphics.print(obj.label, sx + 44, sy + 8)
    love.graphics.setColor(0.5, 0.5, 0.5)
    love.graphics.print(obj.sizeText, sx + 44, sy + 27)
end

function Renderer.drawObjects(page, x, isCurrent, activeTool, context)
    if not page.objects then
        return
    end

    local chrome = isCurrent
        and not context.animationActive
        and (activeTool == nil or activeTool == "text")
    local canType = isCurrent
        and not context.animationActive
        and context.typingAllowed(activeTool)

    for _, obj in ipairs(page.objects) do
        local bx, by, bw, bh = ObjectGeometry.bounds(obj)
        local sx, sy = x + bx, context.pageY + by

        if obj.type == "image" then
            if obj.image then
                love.graphics.setColor(1, 1, 1)
                love.graphics.draw(
                    obj.image,
                    sx,
                    sy,
                    0,
                    obj.w / obj.image:getWidth(),
                    obj.h / obj.image:getHeight()
                )
            else
                love.graphics.setColor(0.94, 0.94, 0.94)
                love.graphics.rectangle("fill", sx, sy, obj.w, obj.h, 6, 6)
                love.graphics.setColor(0.5, 0.2, 0.2)
                love.graphics.printf(
                    "Imagem indisponivel",
                    sx + 8,
                    sy + 8,
                    math.max(1, obj.w - 16),
                    "center"
                )
            end
        elseif obj.type == "shape" then
            drawShape(obj, sx, sy)
        elseif obj.type == "attachment" then
            drawAttachment(obj, sx, sy)
        elseif obj.type == "textbox" then
            love.graphics.setColor(1, 1, 1, 0.92)
            love.graphics.rectangle("fill", sx, sy, bw, bh, 6, 6)

            local isFocused = canType and context.focus == obj
            Renderer.drawTextBlock(
                obj,
                sx + context.boxPadding,
                sy + context.boxPadding,
                bw - context.boxPadding * 2,
                isFocused,
                isFocused and "Digite aqui" or nil
            )
        end

        if chrome and obj == context.selected then
            love.graphics.setColor(0.25, 0.5, 1)
            love.graphics.setLineWidth(1.5)
            love.graphics.rectangle("line", sx, sy, bw, bh)

            for _, handle in ipairs(ObjectGeometry.handles(obj)) do
                love.graphics.setColor(1, 1, 1)
                love.graphics.rectangle(
                    "fill",
                    x + handle.x - 4.5,
                    context.pageY + handle.y - 4.5,
                    9,
                    9
                )
                love.graphics.setColor(0.25, 0.5, 1)
                love.graphics.setLineWidth(1.5)
                love.graphics.rectangle(
                    "line",
                    x + handle.x - 4.5,
                    context.pageY + handle.y - 4.5,
                    9,
                    9
                )
            end
        end
    end
end

function Renderer.drawPage(page, x, isCurrent, showContent, activeTool, context)
    love.graphics.setColor(1, 1, 1)
    love.graphics.rectangle(
        "fill",
        x,
        context.pageY,
        context.pageWidth,
        context.pageHeight(),
        8,
        8
    )

    if not showContent then
        return
    end

    Draw.drawStrokes(page, x, context.pageY)

    local caret = isCurrent
        and not context.animationActive
        and context.typingAllowed(activeTool)
        and context.focus == nil

    Renderer.drawTextBlock(
        page,
        x + context.textPaddingX,
        context.pageY + context.textPaddingTop,
        context.textWidth,
        caret,
        "Comece a escrever..."
    )
    Renderer.drawObjects(page, x, isCurrent, activeTool, context)
end

function Renderer.drawCircleButton(button, enabled)
    local cx, cy = button.x, button.y

    love.graphics.setColor(enabled and 1 or 0.90,
        enabled and 1 or 0.90, enabled and 1 or 0.90)
    love.graphics.circle("fill", cx, cy, 21)

    local tone = enabled and 0.08 or 0.55
    love.graphics.setColor(tone, tone, tone)
    love.graphics.setLineWidth(2.5)
    love.graphics.setLineStyle("smooth")

    if button.id == "prev" then
        love.graphics.line(cx + 3, cy - 7, cx - 4, cy, cx + 3, cy + 7)
    elseif button.id == "next" then
        love.graphics.line(cx - 3, cy - 7, cx + 4, cy, cx - 3, cy + 7)
    else
        love.graphics.line(cx - 8, cy, cx + 8, cy)
        love.graphics.line(cx, cy - 8, cx, cy + 8)
    end
end

function Renderer.drawBar(items)
    local font = Fonts.small
    love.graphics.setFont(font)

    for _, item in ipairs(items) do
        if item.kind == "swatch" then
            local cx = item.x + item.w / 2
            local cy = item.y + item.h / 2
            love.graphics.setColor(item.color[1], item.color[2], item.color[3])
            love.graphics.circle("fill", cx, cy, 9)
            if item.active then
                love.graphics.setColor(0.1, 0.1, 0.1)
                love.graphics.setLineWidth(2)
                love.graphics.circle("line", cx, cy, 12)
            end
        elseif item.kind == "label" then
            local tone = item.dark and 0.08 or 0.4
            love.graphics.setColor(tone, tone, tone)
            love.graphics.printf(
                item.label,
                item.x,
                item.y + (item.h - font:getHeight()) / 2,
                item.w,
                "center"
            )
        else
            if item.active and item.id == "mark" then
                local color = Renderer.HIGHLIGHTS[1]
                love.graphics.setColor(color[1], color[2], color[3])
            elseif item.active then
                love.graphics.setColor(0.82, 0.88, 1)
            else
                love.graphics.setColor(1, 1, 1)
            end
            love.graphics.rectangle("fill", item.x, item.y, item.w, item.h, 8, 8)
            love.graphics.setColor(0.08, 0.08, 0.08)
            love.graphics.printf(
                item.label,
                item.x,
                item.y + (item.h - font:getHeight()) / 2,
                item.w,
                "center"
            )
        end
    end
end

return Renderer
