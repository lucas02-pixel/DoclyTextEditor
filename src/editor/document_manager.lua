
local Json = require("src.core.json")

local Documents = {}

local documents = {}
local nextId = 1
local APP_FILE = "documents.docly"
local dirty = false
local revision = 0


local function plainDocument(document)
    local copy = {
        id = document.id,
        title = document.title,
        currentPage = document.currentPage,
        pages = {}
    }

    for _, page in ipairs(document.pages) do
        local pageCopy = {
            content = page.content,
            cursor = page.cursor,
            anchor = page.anchor,
            sizes = page.sizes,
            marks = page.marks,
            typeSize = page.typeSize,
            typeMark = page.typeMark,
            drawings = page.drawings,
            objects = {}
        }

        if page.objects then
            for _, obj in ipairs(page.objects) do
                local objCopy = {}

                for key, value in pairs(obj) do
                    if key ~= "image" and key ~= "imageData" then
                        objCopy[key] = value
                    end
                end

                if obj.type == "image" and obj.imageData then
                    objCopy.imageData = obj.imageData
                    objCopy.imageName = obj.imageName or "imagem.png"
                end

                pageCopy.objects[#pageCopy.objects + 1] = objCopy
            end
        end

        copy.pages[#copy.pages + 1] = pageCopy
    end

    return copy
end

local function restoreImageObjects(page)
    if not page.objects then
        return
    end

    for _, obj in ipairs(page.objects) do
        if obj.type == "image" and obj.imageData then
            local ok, bytes = pcall(love.data.decode, "string", "base64", obj.imageData)

            if ok and bytes and #bytes <= 25 * 1024 * 1024 then
                local fileOk, fileData = pcall(
                    love.filesystem.newFileData,
                    bytes,
                    obj.imageName or "imagem.png"
                )

                if fileOk then
                    local imageOk, image = pcall(love.image.newImageData, fileData)

                    if imageOk then
                        local iw, ih = image:getDimensions()
                        if iw > 4096 or ih > 4096 then
                            return
                        end
                        local finalOk, loaded = pcall(love.graphics.newImage, image)

                        if finalOk then
                            obj.image = loaded
                        end
                    end
                end
            end

        end
    end
end

local function utf8Length(text)
    local ok, length = pcall(function()
        return require("utf8").len(text)
    end)
    return ok and length or #text
end

local function restoreDocument(saved)
    if type(saved) ~= "table" or type(saved.pages) ~= "table"
    or #saved.pages == 0 then
        return nil
    end

    local document = {
        id = saved.id or nextId,
        title = saved.title or "Documento sem título",
        pages = {},
        currentPage = math.max(1, math.min(saved.currentPage or 1, #saved.pages))
    }

    nextId = math.max(nextId, tonumber(document.id) or 0)

    for _, savedPage in ipairs(saved.pages) do
        if type(savedPage) ~= "table" then
            return nil
        end

        local content = type(savedPage.content) == "string" and savedPage.content or ""
        local page = {
            content = content,
            cursor = math.max(1, tonumber(savedPage.cursor) or 1),
            anchor = tonumber(savedPage.anchor),
            sizes = type(savedPage.sizes) == "table" and savedPage.sizes or {},
            marks = type(savedPage.marks) == "table" and savedPage.marks or {},
            drawings = type(savedPage.drawings) == "table" and savedPage.drawings or nil,
            objects = type(savedPage.objects) == "table" and savedPage.objects or nil,
            typeSize = tonumber(savedPage.typeSize),
            typeMark = savedPage.typeMark
        }

        if type(page.typeMark) ~= "boolean" and type(page.typeMark) ~= "number" then
            page.typeMark = nil
        end

        local length = utf8Length(content)
        page.cursor = math.max(1, math.min(page.cursor, length + 1))

        document.pages[#document.pages + 1] = page
        restoreImageObjects(page)
    end

    nextId = nextId + 1
    return document
end

local function getSaveText()
    local state = {}

    for _, document in ipairs(documents) do
        state[#state + 1] = plainDocument(document)
    end

    return Json.encode({
        format = "docly",
        version = 1,
        documents = state
    })
end

function Documents.create()
    local document = {
        id = nextId,
        title = "Documento sem título",

        pages = {
            {
                content = "",
                cursor = 1
            }
        },

        currentPage = 1
    }

    nextId = nextId + 1
    table.insert(documents, document)
    Documents.markDirty()

    return document
end

function Documents.getAll()
    return documents
end

function Documents.getRevision()
    return revision
end

function Documents.rename(document, title)
    title = (title or ""):match("^%s*(.-)%s*$")

    if title == "" then
        return nil, "empty_title"
    end

    document.title = title
    Documents.markDirty()
    return true
end

function Documents.remove(document)
    for i, other in ipairs(documents) do
        if other == document then
            table.remove(documents, i)
            Documents.markDirty()
            return true
        end
    end
    return false
end

function Documents.getCurrentPage(document)
    return document.pages[document.currentPage]
end

function Documents.addPage(document)
    local newPage = {
        content = "",
        cursor = 1
    }

    local insertPosition = document.currentPage + 1

    table.insert(document.pages, insertPosition, newPage)
    Documents.markDirty()

    return insertPosition
end

function Documents.markDirty()
    dirty = true
    revision = revision + 1
end

function Documents.saveAppData()
    if not dirty then
        return true
    end

    local text = getSaveText()
    local tempFile = APP_FILE .. ".tmp"
    local ok, err = love.filesystem.write(tempFile, text)

    if not ok then
        return false, err
    end

    local backupFile = APP_FILE .. ".backup"

    if love.filesystem.getInfo(APP_FILE) then
        local oldOk, oldText = pcall(love.filesystem.read, APP_FILE)
        if oldOk and oldText then
            love.filesystem.write(backupFile, oldText)
        end
    end

    love.filesystem.remove(APP_FILE)
    ok, err = love.filesystem.write(APP_FILE, text)
    love.filesystem.remove(tempFile)

    if ok then
        dirty = false
    end

    return ok, err
end

function Documents.loadAppData()
    if not love.filesystem.getInfo(APP_FILE) then
        return
    end

    local ok, text = pcall(love.filesystem.read, APP_FILE)

    if not ok or not text then
        return
    end

    local decodeOk, state = pcall(Json.decode, text)

    if not decodeOk or type(state) ~= "table" or state.format ~= "docly"
    or type(state.documents) ~= "table" then
        return
    end

    documents = {}
    nextId = 1
    revision = revision + 1

    for _, saved in ipairs(state.documents) do
        local document = restoreDocument(saved)

        if document then
            table.insert(documents, document)
        end
    end

    dirty = false
end

local function safeName(name)
    name = name:gsub('[<>:"/\\|?*%c]', "_")
    name = name:gsub("%s+$", "")

    if name == "" then
        return "Documento"
    end

    return name
end

function Documents.exportDocly(document, path)
    if not path then
        return false
    end

    local text = Json.encode({
        format = "docly",
        version = 1,
        documents = { plainDocument(document) }
    })

    local handle = io.open(path, "wb")

    if not handle then
        return false
    end

    local ok = handle:write(text)
    local closeOk = handle:close()

    return ok ~= nil and closeOk ~= nil
end

function Documents.exportTxt(document, path)
    if not path then
        return false
    end

    local lines = { document.title }

    for i, page in ipairs(document.pages) do
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Pagina " .. i
        lines[#lines + 1] = page.content or ""

        if page.objects then
            for _, obj in ipairs(page.objects) do
                if obj.type == "textbox" and obj.content ~= "" then
                    lines[#lines + 1] = obj.content
                elseif obj.type == "attachment" then
                    lines[#lines + 1] = "[Anexo: " .. (obj.label or obj.path or "") .. "]"
                end
            end
        end
    end

    local handle = io.open(path, "wb")

    if not handle then
        return false
    end

    local ok = handle:write(table.concat(lines, "\n"))
    local closeOk = handle:close()

    return ok ~= nil and closeOk ~= nil
end

function Documents.defaultName(document)
    return safeName(document.title)
end

function Documents.openDocly(path)
    local handle = io.open(path, "rb")

    if not handle then
        return nil, "unavailable"
    end

    local text = handle:read("*a")
    handle:close()

    local decodeOk, state = pcall(Json.decode, text)

    if not decodeOk or type(state) ~= "table" or state.format ~= "docly" then
        return nil, "invalid"
    end

    local savedDocuments = state.documents

    if savedDocuments == nil and type(state.pages) == "table" then
        savedDocuments = { state }
    end

    if type(savedDocuments) ~= "table" then
        return nil, "invalid"
    end

    for _, saved in ipairs(savedDocuments) do
        local document = restoreDocument(saved)

        if document then
            table.insert(documents, document)
            Documents.markDirty()
            return document
        end
    end

    return nil, "invalid"
end

return Documents
