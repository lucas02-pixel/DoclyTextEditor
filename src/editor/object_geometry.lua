local TextLayout = require("src.editor.text_layout")

local ObjectGeometry = {}

ObjectGeometry.HANDLE_CURSORS = {
    nw = "sizenwse", se = "sizenwse",
    ne = "sizenesw", sw = "sizenesw",
    n = "sizens", s = "sizens",
    e = "sizewe", w = "sizewe"
}

ObjectGeometry.BOX_PADDING = 8
ObjectGeometry.HANDLE_RADIUS = 9

function ObjectGeometry.isBox(target)
    return target and target.type == "textbox"
end

function ObjectGeometry.bounds(obj)
    if ObjectGeometry.isBox(obj) then
        local _, _, height = TextLayout.get(
            obj,
            obj.w - ObjectGeometry.BOX_PADDING * 2
        )
        return obj.x, obj.y, obj.w,
            math.max(height, 30) + ObjectGeometry.BOX_PADDING * 2
    end
    return obj.x, obj.y, obj.w, obj.h
end

function ObjectGeometry.hitObject(page, px, py)
    local objects = page.objects
    if not objects then
        return nil
    end

    local tolerance = 4
    for i = #objects, 1, -1 do
        local obj = objects[i]
        local x, y, w, h = ObjectGeometry.bounds(obj)
        if px >= x - tolerance and px <= x + w + tolerance
        and py >= y - tolerance and py <= y + h + tolerance then
            return obj
        end
    end
    return nil
end

function ObjectGeometry.handles(obj)
    if not obj or obj.type == "attachment" then
        return {}
    end

    local x, y, w, h = ObjectGeometry.bounds(obj)
    local points = {
        nw = { x, y },
        ne = { x + w, y },
        sw = { x, y + h },
        se = { x + w, y + h },
        n = { x + w / 2, y },
        s = { x + w / 2, y + h },
        w = { x, y + h / 2 },
        e = { x + w, y + h / 2 }
    }

    local order = { "nw", "ne", "sw", "se", "n", "s", "w", "e" }
    if ObjectGeometry.isBox(obj) then
        order = { "w", "e" }
    end

    local handles = {}
    for _, id in ipairs(order) do
        handles[#handles + 1] = {
            id = id,
            x = points[id][1],
            y = points[id][2]
        }
    end
    return handles
end

function ObjectGeometry.handleAt(obj, px, py)
    if not obj then
        return nil
    end

    local radius = ObjectGeometry.HANDLE_RADIUS
    for _, handle in ipairs(ObjectGeometry.handles(obj)) do
        local dx = px - handle.x
        local dy = py - handle.y
        if dx * dx + dy * dy <= radius * radius then
            return handle.id
        end
    end
    return nil
end

function ObjectGeometry.isInsideBoxText(box, px, py)
    local x, y, w, h = ObjectGeometry.bounds(box)
    local padding = ObjectGeometry.BOX_PADDING
    return px >= x + padding and px <= x + w - padding
        and py >= y + padding and py <= y + h - padding
end

return ObjectGeometry
