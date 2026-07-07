-- hg-multicharacter client: keyboard-driven character selection over a
-- scenic camera. Left/Right cycles slots, E selects or creates, X (twice)
-- deletes. Closes itself when the framework confirms the character loaded.

local selecting = false
local characters = {}
local slot = 1
local deleteArmedAt = 0

local cam = nil

local function drawText(x, y, scale, text, center)
    SetTextScale(scale, scale)
    SetTextFont(4)
    SetTextDropShadow()
    SetTextCentre(center or false)
    SetTextColour(255, 255, 255, 230)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(text)
    EndTextCommandDisplayText(x, y)
end

local function keyboardInput(label)
    AddTextEntry('HG_MC_INPUT', label)
    DisplayOnscreenKeyboard(1, 'HG_MC_INPUT', '', '', '', '', '', Config.nameMaxLength)
    while UpdateOnscreenKeyboard() == 0 do Wait(0) end
    if UpdateOnscreenKeyboard() == 1 then
        local result = GetOnscreenKeyboardResult()
        return result ~= '' and result or nil
    end
    return nil
end

local function hidePlayer(hidden)
    local ped = PlayerPedId()
    SetEntityVisible(ped, not hidden, false)
    FreezeEntityPosition(ped, hidden)
    SetEntityInvincible(ped, hidden)
    SetEntityCollision(ped, not hidden, not hidden)
end

local function openCamera()
    cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, Config.camera.coords.x, Config.camera.coords.y, Config.camera.coords.z)
    PointCamAtCoord(cam, Config.camera.lookAt.x, Config.camera.lookAt.y, Config.camera.lookAt.z)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, true)
end

local function closeCamera()
    RenderScriptCams(false, false, 500, true, true)
    if cam then
        DestroyCam(cam, false)
        cam = nil
    end
end

local function refresh()
    characters = lib.callback.await('hg-multicharacter:getCharacters') or {}
end

local function closeSelection()
    selecting = false
    closeCamera()
    hidePlayer(false)
end

local function drawSelection()
    local entry = characters[slot]
    drawText(0.5, 0.10, 0.9, 'HIROGI GAMES', true)
    drawText(0.5, 0.17, 0.5, ('Character slot %d / %d'):format(slot, Config.maxCharacters), true)

    if entry then
        drawText(0.5, 0.24, 0.65, entry.name, true)
        drawText(0.5, 0.30, 0.42, ('Job: %s   Cash: $%d   Bank: $%d'):format(entry.job, entry.money, entry.bank), true)
        local deleteHint = (GetGameTimer() - deleteArmedAt) < 4000
            and '~r~Press X again to DELETE this character~s~'
            or 'X: delete'
        drawText(0.5, 0.86, 0.42, ('LEFT/RIGHT: change slot   E: play   %s'):format(deleteHint), true)
    else
        drawText(0.5, 0.24, 0.65, '~c~Empty slot~s~', true)
        drawText(0.5, 0.86, 0.42, 'LEFT/RIGHT: change slot   E: create character', true)
    end
end

local function handleInput()
    if IsControlJustPressed(0, 174) then -- LEFT
        slot = slot > 1 and slot - 1 or Config.maxCharacters
        deleteArmedAt = 0
    elseif IsControlJustPressed(0, 175) then -- RIGHT
        slot = slot < Config.maxCharacters and slot + 1 or 1
        deleteArmedAt = 0
    elseif IsControlJustPressed(0, 38) then -- E
        local entry = characters[slot]
        if entry then
            local ok, err = lib.callback.await('hg-multicharacter:selectCharacter', slot)
            if not ok then lib.notify(err or 'Failed to load character') end
        else
            local first = keyboardInput('First name')
            local last = first and keyboardInput('Last name') or nil
            if first and last then
                local ok, err = lib.callback.await('hg-multicharacter:createCharacter', slot, first, last)
                if not ok then lib.notify(err or 'Failed to create character') end
            end
        end
    elseif IsControlJustPressed(0, 73) and characters[slot] then -- X
        if (GetGameTimer() - deleteArmedAt) < 4000 then
            deleteArmedAt = 0
            local ok, message = lib.callback.await('hg-multicharacter:deleteCharacter', slot)
            lib.notify(message)
            if ok then refresh() end
        else
            deleteArmedAt = GetGameTimer()
        end
    end
end

local function openSelection()
    if selecting then return end
    selecting = true
    slot = 1
    deleteArmedAt = 0

    DoScreenFadeOut(300)
    while not IsScreenFadedOut() do Wait(50) end
    hidePlayer(true)
    openCamera()
    refresh()
    DoScreenFadeIn(500)

    CreateThread(function()
        while selecting do
            Wait(0)
            DisableAllControlActions(0)
            EnableControlAction(0, 174, true)
            EnableControlAction(0, 175, true)
            EnableControlAction(0, 38, true)
            EnableControlAction(0, 73, true)
            drawSelection()
            handleInput()
        end
    end)
end

-- Framework confirms the character loaded -> leave the selection screen.
RegisterNetEvent('hg-framework:client:setPlayerData', function()
    if selecting then
        closeSelection()
    end
end)

RegisterNetEvent('hg-multicharacter:client:openSelection', function()
    openSelection()
end)

CreateThread(function()
    while not NetworkIsPlayerActive(PlayerId()) do Wait(100) end
    Wait(500)
    openSelection()

    TriggerEvent('chat:addSuggestion', '/' .. Config.switchCommand, 'Save and return to character selection')
end)
