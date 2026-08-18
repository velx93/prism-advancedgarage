local isImpoundMenuOpen = false
local isImpounding = false

local impoundEnabled = Config.Impound and Config.Impound.enabled
local impoundCommand = impoundEnabled and (Config.Impound.command or 'impound')
local impoundLocations = impoundEnabled and Config.Impound.Locations or {}
local interactionMethod = Config.InteractionMethod
local useTarget = interactionMethod == 'target'
local useTextUI = interactionMethod == 'textui'
local useDrawText = interactionMethod == 'drawtext'
local openGarageKey = Config.Keys.OpenGarage or 38

local impoundLocationCache = {}
if impoundEnabled then
    for i = 1, #impoundLocations do
        local loc = impoundLocations[i]
        impoundLocationCache[loc.key] = loc
    end
end

local function GetVehicleGarageType(vehicle)
    local modelHash = GetEntityModel(vehicle)
    if IsThisModelAPlane(modelHash) or IsThisModelAHeli(modelHash) then
        return 'air'
    elseif IsThisModelABoat(modelHash) then
        return 'boat'
    end
    return 'car'
end

local function PlayImpoundAnimation(callback, isInWater)
    if isImpounding then return end
    isImpounding = true

    local success

    if isInWater then
        success = lib.progressBar({
            duration = 3000,
            label = Locales.notify.impoundingVehicle or 'Impounding vehicle...',
            useWhileDead = false,
            canCancel = true,
            disable = { car = true, combat = true },
        })
    else
        local animDict = 'anim@gangops@facility@servers@bodysearch@'
        local animName = 'player_search'

        RequestAnimDict(animDict)
        while not HasAnimDictLoaded(animDict) do Wait(10) end

        success = lib.progressBar({
            duration = 3000,
            label = Locales.notify.impoundingVehicle or 'Impounding vehicle...',
            useWhileDead = false,
            canCancel = true,
            disable = { car = true, move = true, combat = true },
            anim = { dict = animDict, clip = animName, flag = 49 },
        })

        RemoveAnimDict(animDict)

        if not success then
            ClearPedTasks(PlayerPedId())
        end
    end

    isImpounding = false

    if callback then callback(success) end
end

local function GetNearestVehicle(coords, maxDistance)
    coords = coords or GetEntityCoords(PlayerPedId())
    maxDistance = maxDistance or 5.0

    local vehicles = GetGamePool('CVehicle')
    local closestVehicle, closestDistance = nil, maxDistance

    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        local distance = #(coords - GetEntityCoords(vehicle))
        if distance < closestDistance then
            closestDistance = distance
            closestVehicle = vehicle
        end
    end

    return closestVehicle
end

local function OpenImpoundMenu(vehicleNetId, vehicleGarageType)
    if isImpoundMenuOpen then return end

    local impoundData = lib.callback.await('prism-advancedgarage:server:getImpoundData', false, vehicleNetId, vehicleGarageType)

    if not impoundData then
        lib.notify({
            title = Locales.notify.garageTitle or 'Garage',
            description = Locales.notify.notAuthorizedImpound or 'You are not authorized to impound vehicles',
            type = 'error'
        })
        return
    end

    impoundData.themeSettings = Config.ThemeSettings
    impoundData.locale = Locales.ui

    isImpoundMenuOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({ action = 'openImpound', data = impoundData })
end

local function CloseImpoundMenu()
    isImpoundMenuOpen = false
    SetNuiFocus(false, false)
end

RegisterNUICallback('closeImpound', function(_, cb)
    CloseImpoundMenu()
    cb('ok')
end)

RegisterNUICallback('impoundVehicle', function(data, cb)
    CloseImpoundMenu()

    local ped = PlayerPedId()
    local vehicleGarageType = data.vehicleGarageType or 'car'
    local isInWater = IsPedSwimming(ped) or IsPedSwimmingUnderWater(ped) or vehicleGarageType == 'boat'

    PlayImpoundAnimation(function(completed)
        if not completed then
            lib.notify({
                title = Locales.notify.garageTitle or 'Impound',
                description = Locales.notify.impoundCancelled or 'Impound cancelled',
                type = 'error'
            })
            cb('ok')
            return
        end

        local success = lib.callback.await('prism-advancedgarage:server:impoundVehicle', false, data)

        lib.notify({
            title = Locales.notify.garageTitle or 'Impound',
            description = success and (Locales.notify.vehicleImpounded or 'Vehicle has been impounded') or (Locales.notify['impound_error'] or 'Failed to impound vehicle'),
            type = success and 'success' or 'error'
        })

        cb('ok')
    end, isInWater)
end)

if impoundEnabled then
    RegisterCommand(impoundCommand, function()
        local ped = PlayerPedId()
        local vehicle = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or GetNearestVehicle()

        if not vehicle or vehicle == 0 then
            lib.notify({
                title = Locales.notify.garageTitle or 'Impound',
                description = Locales.notify.noVehicleNearby or 'You must be near a vehicle to impound it',
                type = 'error'
            })
            return
        end

        local vehicleNetId = NetworkGetNetworkIdFromEntity(vehicle)
        local plate = GetVehicleNumberPlateText(vehicle)
        local vehicleGarageType = GetVehicleGarageType(vehicle)
        local isInWater = IsPedSwimming(ped) or IsPedSwimmingUnderWater(ped) or vehicleGarageType == 'boat'
        local isOwned = lib.callback.await('prism-advancedgarage:server:checkVehicleOwnership', false, plate)

        if not isOwned then
            PlayImpoundAnimation(function(completed)
                if not completed then
                    lib.notify({
                        title = Locales.notify.garageTitle or 'Impound',
                        description = Locales.notify.impoundCancelled or 'Impound cancelled',
                        type = 'error'
                    })
                    return
                end

                local success = lib.callback.await('prism-advancedgarage:server:deleteUnownedVehicle', false, vehicleNetId)
                lib.notify({
                    title = Locales.notify.garageTitle or 'Impound',
                    description = success and (Locales.notify.unownedVehicleDeleted or 'Unowned vehicle has been removed') or (Locales.notify.deleteFailed or 'Failed to remove vehicle'),
                    type = success and 'success' or 'error'
                })
            end, isInWater)
            return
        end

        OpenImpoundMenu(vehicleNetId, vehicleGarageType)
    end, false)
end

local impoundBlips = {}
local impoundZones = {}

local function SetupImpoundLocations()
    if not impoundEnabled then return end


    if Config.StackBlips then
        AddTextEntry('BLIP_CAT_16', 'Impound')
    end

    for i = 1, #impoundLocations do
        local location = impoundLocations[i]

        if location.showBlip then
            local blip = AddBlipForCoord(location.coords.x, location.coords.y, location.coords.z)
            SetBlipSprite(blip, location.blipSprite or 68)
            SetBlipScale(blip, 0.7)
            SetBlipColour(blip, location.blipColor or 1)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(location.label)
            EndTextCommandSetBlipName(blip)
            if Config.StackBlips then
                SetBlipCategory(blip, 16)
            end
            impoundBlips[#impoundBlips + 1] = blip
        end

        local locationKey = location.key
        if useTarget then
            exports.ox_target:addSphereZone({
                coords = location.coords,
                radius = location.interactionDistance or 2.0,
                options = {{
                    name = 'impound_retrieve_' .. locationKey,
                    icon = 'fas fa-car',
                    label = Locales.impound.openImpound or 'Open Impound',
                    onSelect = function()
                        OpenImpoundGarage(locationKey)
                    end
                }}
            })
        else
            local openImpoundText = Locales.impound.pressToOpenImpound or '[E] - Open Impound'
            local zone = lib.zones.sphere({
                coords = location.coords,
                radius = location.interactionDistance or 2.0,
                onEnter = function()
                    if useTextUI then lib.showTextUI(openImpoundText) end
                end,
                onExit = function()
                    if useTextUI then lib.hideTextUI() end
                end,
                inside = function()
                    if useDrawText then
                        Draw3DText(location.coords, openImpoundText)
                    end
                    if IsControlJustReleased(0, openGarageKey) then
                        OpenImpoundGarage(locationKey)
                    end
                end
            })
            impoundZones[#impoundZones + 1] = zone
        end
    end
end

function OpenImpoundGarage(locationKey)
    local vehicles = lib.callback.await('prism-advancedgarage:server:getImpoundedVehicles', false, locationKey)

    if not vehicles or #vehicles == 0 then
        lib.notify({
            title = Locales.notify.garageTitle or 'Impound',
            description = Locales.notify.noImpoundedVehicles or 'You have no impounded vehicles here',
            type = 'info'
        })
        return
    end


    if ProcessVehicleLabels then
        ProcessVehicleLabels(vehicles)
    end

    local locationData = impoundLocationCache[locationKey]
    if not locationData then return end

    local isPolice = lib.callback.await('prism-advancedgarage:server:isPlayerAllowedToImpound', false)

    IsUiOpened = true
    SetNuiFocus(true, true)

    SendNUIMessage({
        action = 'openGarage',
        data = {
            vehicles = vehicles,
            currentGarage = {
                key = locationKey,
                label = locationData.label,
                garageType = locationData.garageType or 'car',
            },
            vehicleImageLocation = Config.VehicleImageLocation,
            isImpoundGarage = true,
            isPolice = isPolice,
            fees = { retrieveVehicle = 0, returnVehicle = 0, transferVehicle = 0 },
            themeSettings = Config.ThemeSettings,
            locale = Locales.ui
        }
    })
end

RegisterNUICallback('returnImpoundedToGarage', function(data, cb)
    if not data or not data.plate then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:returnImpoundedToGarage', false, data.plate)

    lib.notify({
        title = Locales.notify.garageTitle or 'Impound',
        description = success and (Locales.notify.vehicleReturnedToGarage or 'Vehicle returned to owner\'s garage') or (Locales.notify['impound_' .. (result or 'error')] or 'Failed to return vehicle'),
        type = success and 'success' or 'error'
    })

    cb({ success = success })
end)

CreateThread(function()
    Wait(1000)
    SetupImpoundLocations()
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for i = 1, #impoundBlips do
        if DoesBlipExist(impoundBlips[i]) then
            RemoveBlip(impoundBlips[i])
        end
    end

    for i = 1, #impoundZones do
        local zone = impoundZones[i]
        if zone and zone.remove then zone:remove() end
    end
end)
