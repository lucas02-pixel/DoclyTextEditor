package.path = "./src/?.lua;./src/?/init.lua;"
    .. "../src/?.lua;../src/?/init.lua;"
    .. package.path

local Json = require("core.json")
local TextEdit = require("editor.text_edit")
local TextLayout = require("editor.text_layout")

local passed = 0
local failed = 0

local function assertEqual(actual, expected, label)
    if actual ~= expected then
        failed = failed + 1
        io.stderr:write(
            "FAIL: " .. label .. " (expected " .. tostring(expected)
            .. ", got " .. tostring(actual) .. ")\n"
        )
        return
    end
    passed = passed + 1
end

local function assertTrue(value, label)
    assertEqual(value and true or false, true, label)
end

-- JSON
local encoded = Json.encode({
    format = "docly",
    title = "Olá \"Docly\"",
    pages = { { content = "linha\ntexto", cursor = 3 } }
})
local decoded = Json.decode(encoded)
assertTrue(type(decoded) == "table", "JSON objeto é decodificado")
assertEqual(decoded.format, "docly", "JSON preserva formato")
assertEqual(decoded.title, 'Olá "Docly"', "JSON preserva Unicode e aspas")
assertEqual(decoded.pages[1].content, "linha\ntexto", "JSON preserva quebra de linha")
assertEqual(Json.decode("null"), nil, "JSON decodifica null")
assertEqual(Json.decode("{\"a\":true,\"b\":42}").b, 42, "JSON decodifica números")

-- Texto UTF-8
local page = {
    content = "Olá",
    cursor = 4
}
TextEdit.ensure(page)
assertEqual(TextEdit.length(page), 3, "comprimento UTF-8")
assertEqual(TextEdit.replace(page, 2, 3, "a", 20, false), 3,
    "substituição mantém cursor")
assertEqual(page.content, "Oaá", "substituição UTF-8")

page.cursor = 1
page.anchor = 4
local a, b = TextEdit.selection(page)
assertEqual(a, 1, "inicio da selecao")
assertEqual(b, 4, "fim exclusivo da selecao")

TextEdit.setSize(page, 1, 4, 24)
for i = 1, 3 do
    assertEqual(page.sizes[i], 24, "formatação por caractere")
end

-- Cursor no limite entre linhas quebradas
local wrappedLine = {
    characters = { "a", "b", "c" },
    xs = { 0, 10, 20, 30 },
    startIndex = 5,
    hardBreak = false
}
assertEqual(
    TextLayout.cursorFromX(wrappedLine, 29),
    8,
    "clique no fim usa a posicao inicial da proxima linha"
)

io.stdout:write(
    string.format("Testes concluídos: %d passaram, %d falharam.\n", passed, failed)
)

if failed > 0 then
    os.exit(1)
end
