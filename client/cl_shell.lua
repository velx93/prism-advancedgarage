local shellsEnabled = Config.GarageShells and Config.GarageShells.enabled
if not shellsEnabled then return end

local shellTypes = Config.GarageShells.Types or {}
local fadeInTime = Config.GarageShells.fadeInTime or 500
local fadeOutTime = Config.GarageShells.fadeOutTime or 500
local vehicleInteractionDistance = Config.GarageShells.vehicleInteractionDistance or 3.0
local exitInteractionDistance = Config.GarageShells.exitInteractionDistance or 2.0
local debugMode = Config.Debug

local exitMarkerConfig = Config.GarageShells.exitMarker or {
    enabled = true,
    type = 27,
    size = vec3(1.0, 1.0, 1.0),
    color = { r = 50, g = 200, b = 50, a = 180 },
    bobUpAndDown = true,
    rotate = true,
    drawDistance = 15.0,
}

local markerType = exitMarkerConfig.type
local markerSizeX, markerSizeY, markerSizeZ = exitMarkerConfig.size.x, exitMarkerConfig.size.y, exitMarkerConfig.size.z
local markerColorR, markerColorG, markerColorB, markerColorA = exitMarkerConfig.color.r, exitMarkerConfig.color.g, exitMarkerConfig.color.b, exitMarkerConfig.color.a
local markerBob = exitMarkerConfig.bobUpAndDown
local markerRotate = exitMarkerConfig.rotate
local markerDrawDist = exitMarkerConfig.drawDistance
local markerEnabled = exitMarkerConfig.enabled

local interactionMethod = Config.InteractionMethod
local useTextUI = interactionMethod == 'textui'
local useDrawText = interactionMethod == 'drawtext'
local useTarget = interactionMethod == 'target'

local PlayerPedId = PlayerPedId
local GetEntityCoords = GetEntityCoords
local DoesEntityExist = DoesEntityExist
local Wait = Wait

local isInsideShell = false
local currentShellType = nil
local currentGarageData = nil
local currentGarageKey = nil
local originalPlayerCoords = nil
local spawnedDisplayVehicles = {}
local vehicleDataMap = {}
local exitZone = nil
local vehicleZones = {}
local currentBucket = nil
local nearbyVehiclePlate = nil

local SpawnDisplayVehicles, CleanupDisplayVehicles, SetupInteractionZones, CleanupInteractionZones

function HasGarageShell(garageData)
    return garageData.shellType and shellTypes[garageData.shellType] ~= nil
end

local function GetShellData(shellType)
    return shellTypes[shellType]
end

local function DoScreenFade(fadeOut, duration)
    if fadeOut then
        DoScreenFadeOut(duration)
        while not IsScreenFadedOut() do Wait(10) end
    else
        DoScreenFadeIn(duration)
        while not IsScreenFadedIn() do Wait(10) end
    end
end

local function ShowInteractionText(text, coords)
    if useTextUI then
        lib.showTextUI(text)
    elseif useDrawText and coords then
        Draw3DText(coords, text)
    end
end

local function HideInteractionText()
    if useTextUI then
        lib.hideTextUI()
    end
end

function EnterShell(garageKey, garageData, vehicles)
    if debugMode then
        print('[prism-advancedgarage] EnterShell called - garageKey: ' .. tostring(garageKey) .. ', vehicles: ' .. #vehicles)
    end

    if isInsideShell then return false end
    if not HasGarageShell(garageData) then return false end

    if ProcessVehicleLabels then
        ProcessVehicleLabels(vehicles)
    end

    local shellData = GetShellData(garageData.shellType)
    if not shellData then return false end

    local ped = PlayerPedId()
    originalPlayerCoords = GetEntityCoords(ped)

    DoScreenFade(true, fadeInTime)

    isInsideShell = true
    currentShellType = garageData.shellType
    currentGarageData = garageData
    currentGarageKey = garageKey

    currentBucket = lib.callback.await('prism-advancedgarage:server:enterShellBucket', false)

    local shellCoords = shellData.coords
    SetEntityCoords(ped, shellCoords.x, shellCoords.y, shellCoords.z, false, false, false, false)
    SetEntityHeading(ped, shellCoords.w or 0.0)

    FreezeEntityPosition(ped, true)
    Wait(500)

    SpawnDisplayVehicles(vehicles, shellData)
    SetupInteractionZones(shellData)

    FreezeEntityPosition(ped, false)
    DoScreenFade(false, fadeInTime)

    TriggerNotify(Locales.notify.garageTitle or 'Garage', 'success', Locales.shell.enteredGarage or 'Welcome to your garage')

    return true
end

function ExitShell(spawnVehicle, vehiclePlate)
    if not isInsideShell then return false end

    local ped = PlayerPedId()

    DoScreenFade(true, fadeOutTime)

    SendNUIMessage({ action = 'hideShellVehicleInfo' })
    nearbyVehiclePlate = nil
    HideInteractionText()

    CleanupInteractionZones()
    CleanupDisplayVehicles()

    lib.callback.await('prism-advancedgarage:server:exitShellBucket', false)

    if originalPlayerCoords then
        SetEntityCoords(ped, originalPlayerCoords.x, originalPlayerCoords.y, originalPlayerCoords.z, false, false, false, false)
    end

    local garageKey = currentGarageKey

    isInsideShell = false
    currentShellType = nil
    currentGarageData = nil
    currentGarageKey = nil
    originalPlayerCoords = nil
    currentBucket = nil

    DoScreenFade(false, fadeOutTime)

    if spawnVehicle and vehiclePlate and garageKey then
        Wait(500)
        local vehicleData = vehicleDataMap[vehiclePlate]
        if vehicleData then
            local success, result = lib.callback.await('prism-advancedgarage:server:spawnVehicle', false, vehicleData, garageKey)
            if success and type(result) == 'table' then
                local netId = result.netId
                local mods = result.mods
                local timeout = 50
                local vehicle = nil

                while timeout > 0 do
                    vehicle = NetworkGetEntityFromNetworkId(netId)
                    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                        break
                    end
                    Wait(100)
                    timeout = timeout - 1
                end

                if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                    local modelHash = GetEntityModel(vehicle)
                    for j = 1, 50 do
                        if HasModelLoaded(modelHash) then break end
                        Wait(10)
                    end

                    Wait(100)

                    if mods then
                        SetVehicleModKit(vehicle, 0)
                        SetVehicleProperties(vehicle, mods)
                    end

                    ExternalKeysHelper.GiveKeys(vehiclePlate, vehicle, 'shell')

                    TaskWarpPedIntoVehicle(ped, vehicle, -1)
                    TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleSpawned or 'Vehicle spawned')
                end
            else
                local errorMessage = Locales.notify.spawnFailed or 'Spawn failed'
                if result == 'not_stored' then
                    errorMessage = Locales.notify.vehicleNotStored or 'Vehicle is not stored'
                elseif result == 'no_spawn_point' then
                    errorMessage = Locales.notify.noSpawnPoint or 'No spawn point available'
                elseif result == 'wrong_garage' then
                    errorMessage = Locales.notify.wrongGarage or 'Vehicle is stored in a different garage'
                end
                TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
            end
        end
    end

    vehicleDataMap = {}
    return true
end

local function GetModelHash(model, vehicleName)
    if vehicleName and vehicleName ~= '' then
        local nameHash = joaat(vehicleName)
        if IsModelInCdimage(nameHash) and IsModelAVehicle(nameHash) then
            return nameHash, vehicleName
        end
    end

    if type(model) == 'string' then
        local numModel = tonumber(model)
        if numModel then
            if IsModelInCdimage(numModel) and IsModelAVehicle(numModel) then
                return numModel, model
            end
        else
            local nameHash = joaat(model)
            if IsModelInCdimage(nameHash) and IsModelAVehicle(nameHash) then
                return nameHash, model
            end
        end
    elseif type(model) == 'number' then
        if IsModelInCdimage(model) and IsModelAVehicle(model) then
            return model, tostring(model)
        end
    end

    return nil, nil
end

function SpawnDisplayVehicles(vehicles, shellData)
    CleanupDisplayVehicles()

    local slots = shellData.vehicleSlots
    if not slots or #slots == 0 then return end

    local maxVehicles = math.min(#vehicles, shellData.maxVehicles or #slots)

    local plates = {}
    local storedVehicles = {}
    local storedCount = 0
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        if vehicle and vehicle.isStored and not vehicle.isImpounded then
            storedCount = storedCount + 1
            plates[storedCount] = vehicle.plate
            storedVehicles[storedCount] = vehicle
            if storedCount >= maxVehicles then break end
        end
    end

    if storedCount == 0 then return end

    local vehicleMods = lib.callback.await('prism-advancedgarage:server:getVehicleModsForShell', false, plates) or {}

    for i = 1, storedCount do
        local vehicle = storedVehicles[i]
        local slot = slots[i]

        if vehicle and slot then
            local modelHash = GetModelHash(vehicle.model, vehicle.vehicleName)

            if not modelHash then
                vehicleDataMap[vehicle.plate] = vehicle
            else
                RequestModel(modelHash)
                local timeout = 150
                while not HasModelLoaded(modelHash) and timeout > 0 do
                    Wait(10)
                    timeout = timeout - 1
                end

                if HasModelLoaded(modelHash) then
                    local veh = CreateVehicle(modelHash, slot.x, slot.y, slot.z, slot.w or 0.0, false, false)
                    Wait(0)

                    if veh and veh ~= 0 and DoesEntityExist(veh) then
                        SetEntityAsMissionEntity(veh, true, true)
                        SetVehicleOnGroundProperly(veh)
                        SetVehicleDoorsLocked(veh, 2)
                        SetEntityInvincible(veh, true)
                        FreezeEntityPosition(veh, true)
                        SetVehicleNumberPlateText(veh, vehicle.plate)
                        SetEntityCanBeDamaged(veh, false)
                        SetVehicleEngineOn(veh, false, true, true)

                        local mods = vehicleMods[vehicle.plate]
                        if mods then
                            SetVehicleModKit(veh, 0)
                            SetVehicleProperties(veh, mods)
                            vehicle.mods = mods
                        end

                        spawnedDisplayVehicles[#spawnedDisplayVehicles + 1] = {
                            entity = veh,
                            plate = vehicle.plate,
                            slotIndex = i,
                            coords = vec3(slot.x, slot.y, slot.z)
                        }
                        vehicleDataMap[vehicle.plate] = vehicle
                    else
                        vehicleDataMap[vehicle.plate] = vehicle
                    end

                    SetModelAsNoLongerNeeded(modelHash)
                else
                    vehicleDataMap[vehicle.plate] = vehicle
                end
            end
        end
    end
end

function CleanupDisplayVehicles()
    for i = #spawnedDisplayVehicles, 1, -1 do
        local data = spawnedDisplayVehicles[i]
        if data.entity and DoesEntityExist(data.entity) then
            DeleteEntity(data.entity)
        end
    end
    spawnedDisplayVehicles = {}
end

local function ShowVehicleInfoUI(plate)
    if nearbyVehiclePlate == plate then return end
    nearbyVehiclePlate = plate

    local vehicleInfo = vehicleDataMap[plate]
    if not vehicleInfo then return end

    SendNUIMessage({
        action = 'showShellVehicleInfo',
        data = {
            vehicle = vehicleInfo,
            garageKey = currentGarageKey,
            vehicleImageLocation = Config.VehicleImageLocation,
            themeSettings = Config.ThemeSettings,
            locale = Locales.ui
        }
    })
end

local function HideVehicleInfoUI()
    if not nearbyVehiclePlate then return end
    nearbyVehiclePlate = nil

    SendNUIMessage({ action = 'hideShellVehicleInfo' })
end

function SetupInteractionZones(shellData)
    CleanupInteractionZones()

    local exitCoords = shellData.exitMarker
    if exitCoords then
        if useTarget then
            exitZone = exports.ox_target:addSphereZone({
                coords = exitCoords,
                radius = exitInteractionDistance,
                options = {{
                    name = 'garage_shell_exit',
                    icon = 'fas fa-door-open',
                    label = Locales.shell.exitGarage or 'Exit Garage',
                    onSelect = function()
                        ExitShell(false, nil)
                    end
                }}
            })
        else
            exitZone = lib.zones.sphere({
                coords = exitCoords,
                radius = exitInteractionDistance,
                onEnter = function()
                    if useTextUI then
                        lib.showTextUI(Locales.shell.pressToExit or '[E] - Exit Garage')
                    end
                end,
                onExit = function()
                    if useTextUI then
                        lib.hideTextUI()
                    end
                end,
                inside = function()
                    if IsControlJustReleased(0, 38) then
                        HideInteractionText()
                        ExitShell(false, nil)
                    end
                end
            })
        end
    end

    for i, vehData in ipairs(spawnedDisplayVehicles) do
        local veh = vehData.entity
        if veh and DoesEntityExist(veh) then
            local vehCoords = vehData.coords or GetEntityCoords(veh)
            local plate = vehData.plate
            local vehicleInfo = vehicleDataMap[plate]
            local displayName = vehicleInfo and (vehicleInfo.nickName ~= '' and vehicleInfo.nickName or vehicleInfo.vehicleName) or plate

            if useTarget then
                local zoneId = exports.ox_target:addSphereZone({
                    coords = vehCoords,
                    radius = vehicleInteractionDistance,
                    options = {
                        {
                            name = 'garage_shell_drive_' .. plate,
                            icon = 'fas fa-car',
                            label = (Locales.shell.driveVehicle or 'Drive') .. ' ' .. displayName,
                            onSelect = function()
                                HideVehicleInfoUI()
                                ExitShell(true, plate)
                            end
                        }
                    }
                })
                vehicleZones[#vehicleZones + 1] = { id = zoneId, plate = plate, coords = vehCoords }
            else
                local zone = lib.zones.sphere({
                    coords = vehCoords,
                    radius = vehicleInteractionDistance,
                    onEnter = function()
                        ShowVehicleInfoUI(plate)
                        if useTextUI then
                            lib.showTextUI(string.format(Locales.shell.vehiclePrompt or '[E] - Drive %s', displayName))
                        end
                    end,
                    onExit = function()
                        HideVehicleInfoUI()
                        if useTextUI then
                            lib.hideTextUI()
                        end
                    end,
                    inside = function()
                        if IsControlJustReleased(0, 38) then
                            HideInteractionText()
                            HideVehicleInfoUI()
                            ExitShell(true, plate)
                        end
                    end
                })
                vehicleZones[#vehicleZones + 1] = { zone = zone, plate = plate, coords = vehCoords }
            end
        end
    end
end

function CleanupInteractionZones()
    if exitZone then
        if useTarget then
            exports.ox_target:removeZone(exitZone)
        else
            if exitZone.remove then exitZone:remove() end
        end
        exitZone = nil
    end

    for _, zoneData in ipairs(vehicleZones) do
        if useTarget then
            exports.ox_target:removeZone(zoneData.id)
        else
            if zoneData.zone and zoneData.zone.remove then zoneData.zone:remove() end
        end
    end
    vehicleZones = {}

    HideInteractionText()
end

local function ShellInteractionThread()
    CreateThread(function()
        local exitText = Locales.shell.pressToExit or '[E] - Exit Garage'
        local vehiclePrompt = Locales.shell.vehiclePrompt or '[E] - Drive %s'

        while true do
            local sleep = 500

            if isInsideShell and currentShellType then
                local shellData = GetShellData(currentShellType)
                if shellData then
                    local playerCoords = GetEntityCoords(PlayerPedId())
                    local exitCoords = shellData.exitMarker

                    if exitCoords and markerEnabled then
                        local dist = #(playerCoords - exitCoords)

                        if dist < markerDrawDist then
                            sleep = 0

                            DrawMarker(
                                markerType,
                                exitCoords.x, exitCoords.y, exitCoords.z,
                                0.0, 0.0, 0.0,
                                0.0, 0.0, 0.0,
                                markerSizeX, markerSizeY, markerSizeZ,
                                markerColorR, markerColorG, markerColorB, markerColorA,
                                markerBob,
                                false, 2,
                                markerRotate,
                                nil, nil, false
                            )

                            if useDrawText and dist <= exitInteractionDistance then
                                Draw3DText(vec3(exitCoords.x, exitCoords.y, exitCoords.z + 1.0), exitText)
                            end
                        end
                    end

                    if useDrawText and #vehicleZones > 0 then
                        local nearestVehicle = nil
                        local nearestDist = vehicleInteractionDistance + 1

                        for i = 1, #vehicleZones do
                            local vehData = vehicleZones[i]
                            local vehCoords = vehData.coords
                            if vehCoords then
                                local dist = #(playerCoords - vehCoords)
                                if dist < nearestDist then
                                    nearestDist = dist
                                    nearestVehicle = vehData
                                end
                            end
                        end

                        if nearestVehicle and nearestDist <= vehicleInteractionDistance then
                            local vehicleInfo = vehicleDataMap[nearestVehicle.plate]
                            local displayName = vehicleInfo and (vehicleInfo.nickName ~= '' and vehicleInfo.nickName or vehicleInfo.vehicleName) or nearestVehicle.plate
                            local textCoords = vec3(nearestVehicle.coords.x, nearestVehicle.coords.y, nearestVehicle.coords.z + 1.5)
                            Draw3DText(textCoords, string.format(vehiclePrompt, displayName))

                            if nearbyVehiclePlate ~= nearestVehicle.plate then
                                ShowVehicleInfoUI(nearestVehicle.plate)
                            end
                        elseif nearbyVehiclePlate then
                            HideVehicleInfoUI()
                        end
                    end
                end
            end

            Wait(sleep)
        end
    end)
end

RegisterNUICallback('shellDriveVehicle', function(data, cb)
    if not isInsideShell then
        cb({ success = false })
        return
    end

    SetNuiFocus(false, false)
    IsUiOpened = false
    SendNUIMessage({ action = 'closeGarage' })
    HideVehicleInfoUI()

    ExitShell(true, data.plate)
    cb({ success = true })
end)

RegisterNUICallback('shellExitGarage', function(data, cb)
    if not isInsideShell then
        cb({ success = false })
        return
    end

    SetNuiFocus(false, false)
    IsUiOpened = false
    SendNUIMessage({ action = 'closeGarage' })
    HideVehicleInfoUI()

    ExitShell(false, nil)
    cb({ success = true })
end)

RegisterNUICallback('closeVehicleInfo', function(data, cb)
    SetNuiFocus(false, false)
    IsUiOpened = false
    cb({})
end)

EnterGarageShell = EnterShell
ExitGarageShell = ExitShell

exports('IsInsideShell', function() return isInsideShell end)
exports('EnterGarageShell', EnterShell)
exports('ExitGarageShell', ExitShell)
exports('HasGarageShell', HasGarageShell)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    if isInsideShell then
        CleanupInteractionZones()
        CleanupDisplayVehicles()
        HideVehicleInfoUI()

        lib.callback.await('prism-advancedgarage:server:exitShellBucket', false)

        local ped = PlayerPedId()
        if originalPlayerCoords then
            SetEntityCoords(ped, originalPlayerCoords.x, originalPlayerCoords.y, originalPlayerCoords.z, false, false, false, false)
        end
    end
end)

CreateThread(function()
    Wait(1000)
    ShellInteractionThread()
end)

AddEventHandler('playerSpawned', function()
    Wait(2000)
    local savedCoords = lib.callback.await('prism-advancedgarage:server:checkShellRecovery', false)
    if savedCoords then
        local ped = PlayerPedId()
        DoScreenFade(true, 500)
        Wait(500)
        SetEntityCoords(ped, savedCoords.x, savedCoords.y, savedCoords.z, false, false, false, false)
        DoScreenFade(false, 500)
        TriggerNotify(Locales.notify.garageTitle or 'Garage', 'info', 'You have been teleported out of the garage')
    end
end)

RegisterNetEvent('prism-advancedgarage:client:forceExitShell', function()
    if isInsideShell then
        ExitShell(false, nil)
    end
end)
