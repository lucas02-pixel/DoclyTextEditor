-- Pequeno codec JSON sem dependencias externas.
-- Mantem o formato proprio do Docly compativel com arquivos existentes.

local Json = {}

local function escapeString(value)
    value = value:gsub("\\", "\\\\")
    value = value:gsub('"', '\\"')
    value = value:gsub("\b", "\\b")
    value = value:gsub("\f", "\\f")
    value = value:gsub("\n", "\\n")
    value = value:gsub("\r", "\\r")
    value = value:gsub("\t", "\\t")

    return '"' .. value:gsub("[%z\1-\31]", function(char)
        return string.format("\\u%04X", string.byte(char))
    end) .. '"'
end

local function isArray(value)
    local count = 0

    for key in pairs(value) do
        if type(key) ~= "number" or key % 1 ~= 0 or key < 1 then
            return false
        end
        count = count + 1
    end

    for i = 1, count do
        if value[i] == nil then
            return false
        end
    end

    return true
end

function Json.encode(value)
    local kind = type(value)

    if kind == "nil" then
        return "null"
    elseif kind == "boolean" then
        return value and "true" or "false"
    elseif kind == "number" then
        if value ~= value or value == math.huge or value == -math.huge then
            return "null"
        end
        return tostring(value)
    elseif kind == "string" then
        return escapeString(value)
    elseif kind == "table" then
        local parts = {}

        if isArray(value) then
            for i = 1, #value do
                parts[#parts + 1] = Json.encode(value[i])
            end
            return "[" .. table.concat(parts, ",") .. "]"
        end

        for key, item in pairs(value) do
            if type(key) == "string" then
                parts[#parts + 1] =
                    escapeString(key) .. ":" .. Json.encode(item)
            end
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end

    return "null"
end

local function skipWhitespace(text, index)
    while index <= #text do
        local byte = text:byte(index)
        if byte ~= 32 and byte ~= 9 and byte ~= 10 and byte ~= 13 then
            break
        end
        index = index + 1
    end
    return index
end

local function utf8FromCodepoint(codepoint)
    if codepoint < 0x80 then
        return string.char(codepoint)
    elseif codepoint < 0x800 then
        return string.char(
            0xC0 + math.floor(codepoint / 0x40),
            0x80 + codepoint % 0x40
        )
    elseif codepoint < 0x10000 then
        return string.char(
            0xE0 + math.floor(codepoint / 0x1000),
            0x80 + math.floor(codepoint / 0x40) % 0x40,
            0x80 + codepoint % 0x40
        )
    end

    return string.char(
        0xF0 + math.floor(codepoint / 0x40000),
        0x80 + math.floor(codepoint / 0x1000) % 0x40,
        0x80 + math.floor(codepoint / 0x40) % 0x40,
        0x80 + codepoint % 0x40
    )
end

function Json.decode(text)
    if type(text) ~= "string" then
        return nil
    end

    local index = 1
    local parseValue
    local nullValue = {}

    local function parseString()
        index = index + 1
        local parts = {}

        while index <= #text do
            local char = text:sub(index, index)

            if char == '"' then
                index = index + 1
                return table.concat(parts)
            elseif char == "\\" then
                local nextChar = text:sub(index + 1, index + 1)
                local escapes = {
                    b = "\b", f = "\f", n = "\n", r = "\r", t = "\t",
                    ['"'] = '"', ["\\"] = "\\", ["/"] = "/"
                }

                if nextChar == "u" then
                    local hex = text:sub(index + 2, index + 5)
                    local codepoint = tonumber(hex, 16)
                    if not codepoint then
                        return nil
                    end
                    if codepoint >= 0xD800 and codepoint <= 0xDBFF then
                        local lowHex = text:sub(index + 7, index + 10)
                        local low = tonumber(lowHex, 16)
                        if text:sub(index + 6, index + 6) == "\\"
                        and text:sub(index + 7, index + 7) == "u"
                        and low and low >= 0xDC00 and low <= 0xDFFF then
                            codepoint = 0x10000
                                + (codepoint - 0xD800) * 0x400
                                + (low - 0xDC00)
                            parts[#parts + 1] = utf8FromCodepoint(codepoint)
                            index = index + 12
                        else
                            return nil
                        end
                    elseif codepoint >= 0xDC00 and codepoint <= 0xDFFF then
                        return nil
                    else
                        parts[#parts + 1] = utf8FromCodepoint(codepoint)
                        index = index + 6
                    end
                elseif escapes[nextChar] then
                    parts[#parts + 1] = escapes[nextChar]
                    index = index + 2
                else
                    return nil
                end
            else
                parts[#parts + 1] = char
                index = index + 1
            end
        end
        return nil
    end

    local function parseObject()
        index = index + 1
        local result = {}
        index = skipWhitespace(text, index)

        if text:sub(index, index) == "}" then
            index = index + 1
            return result
        end

        while true do
            index = skipWhitespace(text, index)
            if text:sub(index, index) ~= '"' then
                return nil
            end
            local key = parseString()
            if key == nil then
                return nil
            end
            index = skipWhitespace(text, index)
            if text:sub(index, index) ~= ":" then
                return nil
            end
            index = skipWhitespace(text, index + 1)
            local item = parseValue()
            if item == nil then
                return nil
            end
            result[key] = item == nullValue and nil or item
            index = skipWhitespace(text, index)
            local separator = text:sub(index, index)
            if separator == "}" then
                index = index + 1
                return result
            elseif separator ~= "," then
                return nil
            end
            index = index + 1
        end
    end

    local function parseArray()
        index = index + 1
        local result = {}
        index = skipWhitespace(text, index)

        if text:sub(index, index) == "]" then
            index = index + 1
            return result
        end

        while true do
            local item = parseValue()
            if item == nil then
                return nil
            end
            result[#result + 1] = item == nullValue and nil or item
            index = skipWhitespace(text, index)
            local separator = text:sub(index, index)
            if separator == "]" then
                index = index + 1
                return result
            elseif separator ~= "," then
                return nil
            end
            index = index + 1
        end
    end

    parseValue = function()
        index = skipWhitespace(text, index)
        local char = text:sub(index, index)

        if char == '"' then
            return parseString()
        elseif char == "{" then
            return parseObject()
        elseif char == "[" then
            return parseArray()
        elseif text:sub(index, index + 3) == "true" then
            index = index + 4
            return true
        elseif text:sub(index, index + 4) == "false" then
            index = index + 5
            return false
        elseif text:sub(index, index + 3) == "null" then
            index = index + 4
            return nullValue
        end

        local number = text:match("^-?%d+%.?%d*[eE]?[+-]?%d*", index)
        if number then
            index = index + #number
            return tonumber(number)
        end
        return nil
    end

    index = skipWhitespace(text, index)
    local result = parseValue()
    index = skipWhitespace(text, index)

    if result == nil or index <= #text then
        return nil
    end
    if result == nullValue then
        return nil
    end
    return result
end

return Json
