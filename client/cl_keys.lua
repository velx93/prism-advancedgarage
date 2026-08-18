local externalKeySystem = Config.VehicleKeys.externalKeySystem or 'builtin'
local isBuiltinKeys = externalKeySystem == 'builtin'

if not isBuiltinKeys and Config.VehicleKeys.ENABLE then
    function HasVehicleKeysLocal(plate) return true end
    function HasVehicleKeys(plate) return true end
    function ToggleVehicleLock(vehicle) end
    function IsVehicleLocked(vehicle)
        if not vehicle or not DoesEntityExist(vehicle) then return false end
        local lockStatus = GetVehicleDoorLockStatus(vehicle)
        return lockStatus == 2 or lockStatus == 3
    end
    function StartHotwire(vehicle) return true end
    function StartLockpick(vehicle) return true end

    exports('HasVehicleKeys', HasVehicleKeys)
    exports('HasVehicleKeysLocal', HasVehicleKeysLocal)
    exports('StartHotwire', StartHotwire)
    exports('StartLockpick', StartLockpick)
    exports('ToggleVehicleLock', ToggleVehicleLock)
    exports('IsVehicleLocked', IsVehicleLocked)

    _G.HasVehicleKeys = HasVehicleKeys
    _G.HasVehicleKeysLocal = HasVehicleKeysLocal
    _G.StartHotwire = StartHotwire
    _G.StartLockpick = StartLockpick
    _G.ToggleVehicleLock = ToggleVehicleLock
    _G.IsVehicleLocked = IsVehicleLocked

    return
end

local PlayerKeys = {}
local VehicleLockStates = {}
local IsHotwiring = false
local IsLockpicking = false
local HotwiredVehicles = {}

local OpenKeyOptionsMenu
local OpenGiveKeysMenu
local OpenKeyHoldersMenu
local OpenKeysMenu

local function GetPedSeatInVehicle(ped, vehicle)
    if not DoesEntityExist(vehicle) then return -2 end

    for i = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
        if GetPedInVehicleSeat(vehicle, i) == ped then
            return i
        end
    end
    return -2
end

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(plate, '%s+', ''))
end

local function PlayVehicleLockSound(vehicle, isLocking)
    if not DoesEntityExist(vehicle) then return end

    local soundConfig = Config.VehicleKeys.Lock.sound or {}
    local volume = soundConfig.volume or 0.5
    local soundFile = isLocking and (soundConfig.lockSound or 'lock.ogg') or (soundConfig.unlockSound or 'unlock.ogg')

    SendNUIMessage({
        action = 'playSound',
        data = {
            sound = soundFile,
            volume = volume
        }
    })
end

function HasVehicleKeysLocal(plate)
    if not Config.VehicleKeys.ENABLE then return true end
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)

    if HotwiredVehicles[normalizedPlate] then return true end
    if PlayerKeys[normalizedPlate] then return true end
    if PlayerKeys[plate] then return true end

    local trimmedPlate = string.gsub(plate, '%s+', '')
    if PlayerKeys[trimmedPlate] then return true end

    return false
end

function HasVehicleKeys(plate)
    if not Config.VehicleKeys.ENABLE then return true end
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)

    if HasVehicleKeysLocal(plate) then return true end

    local hasKeys = lib.callback.await('prism-advancedgarage:server:hasVehicleKeys', false, normalizedPlate)
    if hasKeys then
        PlayerKeys[normalizedPlate] = true
    end
    return hasKeys
end

RegisterNetEvent('prism-advancedgarage:client:syncKeys', function(keys)
    PlayerKeys = keys or {}
end)

RegisterNetEvent('prism-advancedgarage:client:syncLockState', function(netId, locked, skipEffects)
    VehicleLockStates[netId] = locked

    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if DoesEntityExist(vehicle) then
        SetVehicleDoorsLocked(vehicle, locked and 2 or 1)
        if locked then
            SetVehicleDoorsLockedForAllPlayers(vehicle, true)
        end

        if not skipEffects then
            local playerCoords = GetEntityCoords(PlayerPedId())
            local vehicleCoords = GetEntityCoords(vehicle)
            local distance = #(playerCoords - vehicleCoords)


            if distance < 50.0 then
                CreateThread(function()
                    PlayVehicleLockSound(vehicle, locked)
                end)

                CreateThread(function()
                    SetVehicleLights(vehicle, 2)
                    Wait(150)
                    SetVehicleLights(vehicle, 0)
                    if not locked then
                        Wait(150)
                        SetVehicleLights(vehicle, 2)
                        Wait(150)
                        SetVehicleLights(vehicle, 0)
                    end
                end)
            end
        end
    end
end)

function IsVehicleLocked(vehicle)
    if not DoesEntityExist(vehicle) then return false end

    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    if VehicleLockStates[netId] ~= nil then
        return VehicleLockStates[netId]
    end

    local lockStatus = GetVehicleDoorLockStatus(vehicle)
    return lockStatus == 2 or lockStatus == 3
end

local HotwireResult = nil

RegisterNUICallback('hotwireResult', function(data, cb)
    HotwireResult = data.success
    cb('ok')
end)

function StartHotwire(vehicle)
    if not Config.VehicleKeys.ENABLE or not Config.VehicleKeys.Hotwire.ENABLE then
        return true
    end

    if IsHotwiring then return false end

    local plate = GetVehicleNumberPlateText(vehicle)
    if HasVehicleKeysLocal(plate) then return true end

    IsHotwiring = true
    HotwireResult = nil

    local ped = PlayerPedId()
    local animDict = 'veh@std@ds@base'
    local animName = 'hotwire'

    RequestAnimDict(animDict)
    while not HasAnimDictLoaded(animDict) do
        Wait(10)
    end

    TaskPlayAnim(ped, animDict, animName, 8.0, -8.0, -1, 49, 0, false, false, false)

    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openHotwire',
        data = {
            stages = Config.VehicleKeys.Hotwire.ActionBar,
            themeSettings = Config.ThemeSettings
        }
    })

    while HotwireResult == nil do
        Wait(100)
    end

    SetNuiFocus(false, false)
    ClearPedTasks(ped)
    IsHotwiring = false

    local success = HotwireResult
    HotwireResult = nil

    if success then
        HotwiredVehicles[NormalizePlate(plate)] = true
        TriggerNotify(Locales.notify.garageTitle, 'success', 'Vehicle hotwired successfully!')
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', 'Failed to hotwire vehicle')
    end

    return success
end

function ToggleVehicleLock(vehicle)
    if not Config.VehicleKeys.Lock.ENABLE then return end
    if not DoesEntityExist(vehicle) then return end

    local plate = GetVehicleNumberPlateText(vehicle)
    local hasKeys = HasVehicleKeysLocal(plate)

    if not hasKeys then
        hasKeys = lib.callback.await('prism-advancedgarage:server:hasVehicleKeys', false, plate)
        if hasKeys then
            PlayerKeys[NormalizePlate(plate)] = true
        end
    end

    if not hasKeys then
        TriggerNotify(Locales.notify.garageTitle, 'error', 'You don\'t have keys for this vehicle')
        return
    end

    local ped = PlayerPedId()
    local vehCoords = GetEntityCoords(vehicle)

    if not IsPedInAnyVehicle(ped, false) then
        TaskTurnPedToFaceCoord(ped, vehCoords.x, vehCoords.y, vehCoords.z, 500)
        Wait(300)

        local animDict = 'anim@mp_player_intmenu@key_fob@'
        RequestAnimDict(animDict)
        while not HasAnimDictLoaded(animDict) do
            Wait(10)
        end
        TaskPlayAnim(ped, animDict, 'fob_click', 8.0, -8.0, 1000, 48, 0, false, false, false)
    end

    local netId = NetworkGetNetworkIdFromEntity(vehicle)
    local success, newState = lib.callback.await('prism-advancedgarage:server:toggleVehicleLock', false, netId)

    if success then
        if newState then
            PlayVehicleLockSound(vehicle, true)

            SetVehicleDoorsLocked(vehicle, 2)
            SetVehicleDoorsLockedForAllPlayers(vehicle, true)

            TriggerNotify(Locales.notify.garageTitle, 'info', 'Vehicle locked')
        else
            PlayVehicleLockSound(vehicle, false)

            SetVehicleDoorsLocked(vehicle, 1)
            SetVehicleDoorsLockedForAllPlayers(vehicle, false)

            TriggerNotify(Locales.notify.garageTitle, 'info', 'Vehicle unlocked')
        end

        CreateThread(function()
            SetVehicleLights(vehicle, 2)
            Wait(150)
            SetVehicleLights(vehicle, 0)
            if not newState then
                Wait(150)
                SetVehicleLights(vehicle, 2)
                Wait(150)
                SetVehicleLights(vehicle, 0)
            end
        end)
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', 'You don\'t have keys for this vehicle')
    end
end

local function GetNearestVehicle(coords, maxDistance)
    local vehicles = GetGamePool('CVehicle')
    local closestVehicle = nil
    local closestDistance = maxDistance or 10.0

    for _, vehicle in ipairs(vehicles) do
        local vehCoords = GetEntityCoords(vehicle)
        local distance = #(coords - vehCoords)

        if distance < closestDistance then
            closestDistance = distance
            closestVehicle = vehicle
        end
    end

    return closestVehicle
end

if Config.VehicleKeys.Lock.ENABLE then
    RegisterCommand('+toggleVehicleLock', function()
        local ped = PlayerPedId()
        local vehicle = nil

        if IsPedInAnyVehicle(ped, false) then
            vehicle = GetVehiclePedIsIn(ped, false)
        else
            vehicle = GetNearestVehicle(GetEntityCoords(ped), 10.0)
        end

        if vehicle and DoesEntityExist(vehicle) then
            ToggleVehicleLock(vehicle)
        end
    end, false)

    RegisterCommand('-toggleVehicleLock', function() end, false)

    RegisterKeyMapping('+toggleVehicleLock', 'Toggle Vehicle Lock', 'keyboard', Config.VehicleKeys.Lock.key)
end

if Config.VehicleKeys.Lock.ENABLE and Config.VehicleKeys.Lock.command then
    RegisterCommand(Config.VehicleKeys.Lock.command, function()
        local ped = PlayerPedId()
        local vehicle = nil

        if IsPedInAnyVehicle(ped, false) then
            vehicle = GetVehiclePedIsIn(ped, false)
        else
            vehicle = GetNearestVehicle(GetEntityCoords(ped), 10.0)
        end

        if vehicle and DoesEntityExist(vehicle) then
            ToggleVehicleLock(vehicle)
        else
            TriggerNotify(Locales.notify.garageTitle, 'error', 'No vehicle nearby')
        end
    end, false)
end

local LockpickResult = nil

RegisterNUICallback('lockpickResult', function(data, cb)
    LockpickResult = data.success
    cb('ok')
end)

function StartLockpick(vehicle)
    if not Config.VehicleKeys.Lockpick.ENABLE then return false end
    if IsLockpicking then return false end
    if not DoesEntityExist(vehicle) then return false end

    if not IsVehicleLocked(vehicle) then
        TriggerNotify(Locales.notify.garageTitle, 'info', 'Vehicle is not locked')
        return false
    end

    IsLockpicking = true
    LockpickResult = nil

    local ped = PlayerPedId()
    local animDict = 'veh@break_in@0h@p_m_one@'
    local animName = 'low_force_entry_ds'

    RequestAnimDict(animDict)
    while not HasAnimDictLoaded(animDict) do
        Wait(10)
    end

    TaskPlayAnim(ped, animDict, animName, 8.0, -8.0, -1, 49, 0, false, false, false)

    local lockpickConfig = Config.VehicleKeys.Lockpick
    local pins = lockpickConfig.pins or 4
    local difficulty = lockpickConfig.difficulty or 3
    local chances = lockpickConfig.chances or 3

    SetNuiFocus(true, true)
    SendNUIMessage({
        action = 'openLockpick',
        data = {
            pins = pins,
            difficulty = difficulty,
            chances = chances
        }
    })

    while LockpickResult == nil do
        Wait(100)
    end

    SetNuiFocus(false, false)
    ClearPedTasks(ped)
    IsLockpicking = false

    local success = LockpickResult
    LockpickResult = nil

    if success then
        local netId = NetworkGetNetworkIdFromEntity(vehicle)
        local unlockSuccess = lib.callback.await('prism-advancedgarage:server:forceLockState', false, netId, false)

        if unlockSuccess then
            SetVehicleDoorsLocked(vehicle, 1)
            SetVehicleDoorsLockedForAllPlayers(vehicle, false)
            PlayVehicleLockSound(vehicle, false)
            TriggerNotify(Locales.notify.garageTitle, 'success', 'Lock picked! Now hotwire the vehicle to start it.')
        else
            TriggerNotify(Locales.notify.garageTitle, 'error', 'Failed to unlock vehicle')
        end
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', 'Failed to pick lock')
    end

    return success
end

if Config.VehicleKeys.Lockpick.ENABLE and Config.VehicleKeys.Lockpick.command.ENABLE then
    RegisterCommand(Config.VehicleKeys.Lockpick.command.chat_command, function()
        local ped = PlayerPedId()
        local coords = GetEntityCoords(ped)
        local vehicle = GetClosestVehicle(coords, 3.0, 0, 70)

        if vehicle and DoesEntityExist(vehicle) then
            StartLockpick(vehicle)
        else
            TriggerNotify(Locales.notify.garageTitle, 'error', 'No vehicle nearby')
        end
    end, false)
end

CreateThread(function()
    if not Config.VehicleKeys.ENABLE then return end

    local lastNotify = 0

    while true do
        local sleep = 200
        local ped = PlayerPedId()

        if not IsPedInAnyVehicle(ped, false) then
            local vehicle = GetVehiclePedIsTryingToEnter(ped)

            if vehicle and DoesEntityExist(vehicle) then
                sleep = 0
                local plate = GetVehicleNumberPlateText(vehicle)

                if not HasVehicleKeysLocal(plate) then
                    local isLocked = IsVehicleLocked(vehicle)

                    if isLocked then
                        local currentTime = GetGameTimer()
                        if currentTime - lastNotify > 2000 then
                            TriggerNotify(Locales.notify.garageTitle, 'error', 'Vehicle is locked')
                            lastNotify = currentTime
                        end
                    end
                end
            end
        end

        Wait(sleep)
    end
end)

local hotwireKeyPressed = false

if Config.VehicleKeys.ENABLE and Config.VehicleKeys.Hotwire.ENABLE then
    RegisterCommand('+startHotwire', function()
        hotwireKeyPressed = true
    end, false)

    RegisterCommand('-startHotwire', function()
        hotwireKeyPressed = false
    end, false)

    RegisterKeyMapping('+startHotwire', 'Hotwire Vehicle', 'keyboard', Config.VehicleKeys.Hotwire.key or 'X')
end

CreateThread(function()
    if not Config.VehicleKeys.ENABLE or not Config.VehicleKeys.Hotwire.ENABLE then return end

    local wasInVehicle = false
    local needsHotwire = false
    local currentVehicle = nil
    local hotwireKey = string.upper(Config.VehicleKeys.Hotwire.key or 'X')

    while true do
        local sleep = 200
        local ped = PlayerPedId()
        local isInVehicle = IsPedInAnyVehicle(ped, false)

        if isInVehicle then
            local vehicle = GetVehiclePedIsIn(ped, false)
            local seat = GetPedSeatInVehicle(ped, vehicle)

            if seat == -1 then
                local plate = GetVehicleNumberPlateText(vehicle)

                if not wasInVehicle or currentVehicle ~= vehicle then
                    currentVehicle = vehicle
                    if not HasVehicleKeysLocal(plate) then
                        needsHotwire = true
                    else
                        needsHotwire = false
                    end
                end

                if needsHotwire then
                    sleep = 0
                    SetVehicleEngineOn(vehicle, false, true, true)

                    if hotwireKeyPressed then
                        hotwireKeyPressed = false
                        local success = StartHotwire(vehicle)
                        if success then
                            needsHotwire = false
                            SetVehicleEngineOn(vehicle, true, true, true)
                        end
                    else
                        SetTextFont(4)
                        SetTextScale(0.4, 0.4)
                        SetTextColour(255, 200, 50, 255)
                        SetTextCentre(true)
                        SetTextEntry('STRING')
                        AddTextComponentSubstringPlayerName('Press ~g~' .. hotwireKey .. '~w~ to hotwire the vehicle')
                        DrawText(0.5, 0.9)
                    end
                end
            end

            wasInVehicle = true
        else
            wasInVehicle = false
            needsHotwire = false
            currentVehicle = nil
        end

        Wait(sleep)
    end
end)

CreateThread(function()
    if not Config.VehicleKeys.Lock.ENABLE or not Config.VehicleKeys.Lock.lock_from_inside then return end

    while true do
        local sleep = 200
        local ped = PlayerPedId()

        if IsPedInAnyVehicle(ped, false) then
            local vehicle = GetVehiclePedIsIn(ped, false)

            if IsVehicleLocked(vehicle) then
                sleep = 0
                if IsControlPressed(0, 75) then
                    local plate = GetVehicleNumberPlateText(vehicle)
                    if not HasVehicleKeysLocal(plate) then
                        DisableControlAction(0, 75, true)
                    end
                end
            end
        end

        Wait(sleep)
    end
end)

exports('HasVehicleKeys', HasVehicleKeys)
exports('HasVehicleKeysLocal', HasVehicleKeysLocal)
exports('StartHotwire', StartHotwire)
exports('StartLockpick', StartLockpick)
exports('ToggleVehicleLock', ToggleVehicleLock)
exports('IsVehicleLocked', IsVehicleLocked)

_G.HasVehicleKeys = HasVehicleKeys
_G.HasVehicleKeysLocal = HasVehicleKeysLocal
_G.StartHotwire = StartHotwire
_G.StartLockpick = StartLockpick
_G.ToggleVehicleLock = ToggleVehicleLock
_G.IsVehicleLocked = IsVehicleLocked

RegisterNetEvent('prism-advancedgarage:client:giveKeys', function(plate)
    if not plate then return end
    local normalizedPlate = NormalizePlate(plate)
    PlayerKeys[normalizedPlate] = true
end)

RegisterNetEvent('prism-advancedgarage:client:removeKeys', function(plate)
    if not plate then return end
    local normalizedPlate = NormalizePlate(plate)
    PlayerKeys[normalizedPlate] = nil
    HotwiredVehicles[normalizedPlate] = nil
end)

OpenKeysMenu = function()
    local keys = lib.callback.await('prism-advancedgarage:server:getPlayerKeys', false)

    if not keys or next(keys) == nil then
        TriggerNotify(Locales.notify.garageTitle, 'info', 'You don\'t have any vehicle keys')
        return
    end

    local options = {}

    for plate, data in pairs(keys) do
        local statusText = data.isOwner and '~g~Owner~s~' or '~o~Shared~s~'

        table.insert(options, {
            title = plate,
            description = statusText,
            icon = 'key',
            onSelect = function()
                OpenKeyOptionsMenu(plate, data)
            end
        })
    end

    table.insert(options, {
        title = 'Close',
        icon = 'times',
        onSelect = function() end
    })

    lib.registerContext({
        id = 'prism_keys_menu',
        title = 'Vehicle Keys',
        options = options
    })

    lib.showContext('prism_keys_menu')
end

OpenKeyOptionsMenu = function(plate, data)
    local options = {}

    table.insert(options, {
        title = 'Locate Vehicle',
        description = 'Set waypoint to vehicle if spawned',
        icon = 'map-marker-alt',
        onSelect = function()
            local vehicles = GetGamePool('CVehicle')
            local found = false

            for _, vehicle in ipairs(vehicles) do
                local vehPlate = GetVehicleNumberPlateText(vehicle)
                if vehPlate and string.gsub(vehPlate, '%s+', '') == string.gsub(plate, '%s+', '') then
                    local coords = GetEntityCoords(vehicle)
                    SetNewWaypoint(coords.x, coords.y)
                    TriggerNotify(Locales.notify.garageTitle, 'success', 'Waypoint set!')
                    found = true
                    break
                end
            end

            if not found then
                TriggerNotify(Locales.notify.garageTitle, 'info', 'Vehicle is not spawned')
            end
        end
    })

    if data.isOwner then
        if Config.VehicleKeys.allow_shared_keys then
            table.insert(options, {
                title = 'Give Keys',
                description = 'Share keys with nearby players',
                icon = 'hand-holding',
                onSelect = function()
                    OpenGiveKeysMenu(plate)
                end
            })

            table.insert(options, {
                title = 'Manage Key Holders',
                description = 'View and remove key holders',
                icon = 'users',
                onSelect = function()
                    OpenKeyHoldersMenu(plate)
                end
            })
        end
    end

    if not data.isOwner then
        table.insert(options, {
            title = 'Drop Keys',
            description = 'Remove these keys from your possession',
            icon = 'trash',
            onSelect = function()
                lib.callback.await('prism-advancedgarage:server:removeKeys', false, plate, nil)
                TriggerNotify(Locales.notify.garageTitle, 'success', 'Keys dropped')
            end
        })
    end

    table.insert(options, {
        title = 'Back',
        icon = 'arrow-left',
        onSelect = function()
            OpenKeysMenu()
        end
    })

    lib.registerContext({
        id = 'prism_key_options_menu',
        title = 'Keys: ' .. plate,
        options = options
    })

    lib.showContext('prism_key_options_menu')
end

OpenGiveKeysMenu = function(plate)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local nearbyPlayers = {}

    local players = GetActivePlayers()
    for _, playerId in ipairs(players) do
        if playerId ~= PlayerId() then
            local targetPed = GetPlayerPed(playerId)
            local targetCoords = GetEntityCoords(targetPed)
            local distance = #(coords - targetCoords)

            if distance < 10.0 then
                local serverId = GetPlayerServerId(playerId)
                table.insert(nearbyPlayers, {
                    id = serverId,
                    distance = distance
                })
            end
        end
    end

    if #nearbyPlayers == 0 then
        TriggerNotify(Locales.notify.garageTitle, 'info', 'No players nearby')
        return
    end

    local options = {}

    for _, player in ipairs(nearbyPlayers) do
        table.insert(options, {
            title = 'Player ID: ' .. player.id,
            description = string.format('%.1fm away', player.distance),
            icon = 'user',
            onSelect = function()
                local success = lib.callback.await('prism-advancedgarage:server:giveKeys', false, plate, player.id, false)

                if success then
                    TriggerNotify(Locales.notify.garageTitle, 'success', 'Keys given to player!')
                else
                    TriggerNotify(Locales.notify.garageTitle, 'error', 'Failed to give keys')
                end
            end
        })
    end

    table.insert(options, {
        title = 'Back',
        icon = 'arrow-left',
        onSelect = function()
            OpenKeyOptionsMenu(plate, { isOwner = true })
        end
    })

    lib.registerContext({
        id = 'prism_give_keys_menu',
        title = 'Give Keys: ' .. plate,
        options = options
    })

    lib.showContext('prism_give_keys_menu')
end

OpenKeyHoldersMenu = function(plate)
    local holders = lib.callback.await('prism-advancedgarage:server:getKeyHolders', false, plate)

    if not holders or #holders == 0 then
        TriggerNotify(Locales.notify.garageTitle, 'info', 'No other key holders')
        return
    end

    local options = {}

    for _, holder in ipairs(holders) do
        if not holder.isOwner then
            table.insert(options, {
                title = holder.name or 'Unknown',
                description = '~o~Shared Keys~s~',
                icon = 'user-tag',
                onSelect = function()
                    local confirm = lib.alertDialog({
                        header = 'Remove Keys',
                        content = 'Remove keys from ' .. (holder.name or 'this player') .. '?',
                        centered = true,
                        cancel = true
                    })

                    if confirm == 'confirm' then
                        local success = lib.callback.await('prism-advancedgarage:server:removeKeys', false, plate, holder.identifier)
                        if success then
                            TriggerNotify(Locales.notify.garageTitle, 'success', 'Keys removed')
                            OpenKeyHoldersMenu(plate)
                        else
                            TriggerNotify(Locales.notify.garageTitle, 'error', 'Failed to remove keys')
                        end
                    end
                end
            })
        end
    end

    if #options == 0 then
        TriggerNotify(Locales.notify.garageTitle, 'info', 'No other key holders')
        return
    end

    table.insert(options, {
        title = 'Back',
        icon = 'arrow-left',
        onSelect = function()
            OpenKeyOptionsMenu(plate, { isOwner = true })
        end
    })

    lib.registerContext({
        id = 'prism_key_holders_menu',
        title = 'Key Holders: ' .. plate,
        options = options
    })

    lib.showContext('prism_key_holders_menu')
end

if Config.VehicleKeys.ENABLE and Config.VehicleKeys.command then
    RegisterCommand(Config.VehicleKeys.command, function()
        OpenKeysMenu()
    end, false)

    TriggerEvent('chat:addSuggestion', '/' .. Config.VehicleKeys.command, 'Open vehicle keys menu')
end

RegisterNetEvent('prism-advancedgarage:client:useLockpick', function()
    if not Config.VehicleKeys.Lockpick.ENABLE then return end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local vehicle = GetClosestVehicle(coords, 3.0, 0, 70)

    if vehicle and DoesEntityExist(vehicle) then
        StartLockpick(vehicle)
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', 'No vehicle nearby')
    end
end)
