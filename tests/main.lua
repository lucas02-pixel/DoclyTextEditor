function love.load()
    love.filesystem.setIdentity("DoclyTests")
    local ok, err = pcall(function()
        local text = love.filesystem.read("unit_tests.lua")
        if not text then
            error("Nao foi possivel ler unit_tests.lua")
        end
        local chunk, loadErr = load(text, "@unit_tests.lua")
        if not chunk then
            error(loadErr)
        end
        chunk()
    end)

    if not ok then
        io.stderr:write("FAIL: " .. tostring(err) .. "\n")
        love.event.quit(1)
    end
end
