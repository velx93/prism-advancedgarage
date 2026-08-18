local parkingEnabled = Config.ParkingGarage and Config.ParkingGarage.enabled
if not parkingEnabled then return end

local parkingLocations = Config.ParkingGarage.Locations or {}
local interactionMethod = Config.InteractionMethod
local useTarget = interactionMethod == 'target'
local useTextUI = interactionMethod == 'textui'
local useDrawText = interactionMethod == 'drawtext'
local openGarageKey = Config.Keys.OpenGarage or 38

local parkingBlips = {}
local parkingZones = {}
local spotZones = {}
local parkedVehicles = {}
local protectedVehicles = {}
local currentParkingLocation = nil
local showSpotMarkers = false
local nearbyParkingLocation = nil
local cachedSpotData = {}
local currentParkingVehicle = nil

local PlayerPedId = PlayerPedId
local GetEntityCoords = GetEntityCoords
local Wait = Wait

local function DrawParkingSpotText(coords, text, scale, color)
    scale = scale or 0.35
    color = color or { r = 190, g = 238, b = 17, a = 255 }

    local onScreen, _x, _y = World3dToScreen2d(coords.x, coords.y, coords.z + 1.5)
    if onScreen then
        SetTextScale(scale, scale)
        SetTextFont(4)
        SetTextProportional(1)
        SetTextColour(color.r, color.g, color.b, color.a)
        SetTextDropshadow(0, 0, 0, 0, 255)
        SetTextEdge(2, 0, 0, 0, 150)
        SetTextDropShadow()
        SetTextOutline()
        SetTextEntry("STRING")
        SetTextCentre(1)
        AddTextComponentString(text)
        DrawText(_x, _y)
    end
end

local function DrawParkingArrowMarker(coords, heading, spotType, isAvailable)
    local r, g, b, a = 190, 238, 17, 180
    if spotType == 'public' then
        r, g, b = 59, 130, 246
    elseif spotType == 'reserved' then
        r, g, b = 234, 179, 8
    elseif spotType == 'vip' then
        r, g, b = 168, 85, 247
    end

    if not isAvailable then
        r, g, b, a = 221, 48, 51, 100
    end

    if isAvailable then
        DrawMarker(27, coords.x, coords.y, coords.z - 0.97, 0.0, 0.0, 0.0, 0.0, 0.0, heading - 180.0, 1.5, 1.5, 1.5, r, g, b, 200, false, false, 2, false, nil, nil, false)
    end
end

local locationCache = {}
for i = 1, #parkingLocations do
    local loc = parkingLocations[i]
    locationCache[loc.key] = loc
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

local function GetNearestVehicle(coords, maxDistance, excludeParked)
    coords = coords or GetEntityCoords(PlayerPedId())
    maxDistance = maxDistance or 5.0
    excludeParked = excludeParked ~= false

    local vehicles = GetGamePool('CVehicle')
    local closestVehicle, closestDistance = nil, maxDistance

    for i = 1, #vehicles do
        local vehicle = vehicles[i]

        if excludeParked and protectedVehicles[vehicle] then
            goto continue
        end

        local distance = #(coords - GetEntityCoords(vehicle))
        if distance < closestDistance then
            closestDistance = distance
            closestVehicle = vehicle
        end

        ::continue::
    end

    return closestVehicle
end

local function IsVehicleInSpot(spotCoords, radius)
    radius = radius or 3.0
    local vehicles = GetGamePool('CVehicle')
    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        local vehCoords = GetEntityCoords(vehicle)
        if #(vec3(spotCoords.x, spotCoords.y, spotCoords.z) - vehCoords) < radius then
            return vehicle
        end
    end
    return nil
end

local function ApplyVehicleProtection(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end

    FreezeEntityPosition(vehicle, true)

    SetEntityInvincible(vehicle, true)

    SetVehicleDoorsLocked(vehicle, 2)
    SetVehicleDoorsLockedForAllPlayers(vehicle, true)

    SetVehicleUndriveable(vehicle, true)

    SetEntityHealth(vehicle, GetEntityMaxHealth(vehicle))
    SetVehicleEngineHealth(vehicle, 1000.0)
    SetVehicleBodyHealth(vehicle, 1000.0)
    SetVehiclePetrolTankHealth(vehicle, 1000.0)

    SetVehicleEngineOn(vehicle, false, true, true)

    for i = 0, 5 do
        SetVehicleDoorCanBreak(vehicle, i, false)
    end
end

local function RemoveVehicleProtection(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end

    FreezeEntityPosition(vehicle, false)
    SetEntityInvincible(vehicle, false)
    SetVehicleDoorsLocked(vehicle, 1)
    SetVehicleDoorsLockedForAllPlayers(vehicle, false)
    SetVehicleUndriveable(vehicle, false)

    for i = 0, 5 do
        SetVehicleDoorCanBreak(vehicle, i, true)
    end
end

local function SpawnParkedVehicle(plate, data)
    if not data or not data.model or not data.coords then
        return nil
    end

    local model = data.model
    local coords = data.coords

    local modelHash
    if type(model) == 'number' then
        modelHash = model
    elseif type(model) == 'string' then
        local numericModel = tonumber(model)
        if numericModel then
            modelHash = numericModel
        else
            modelHash = joaat(model)
        end
    else
        return nil
    end

    if not IsModelInCdimage(modelHash) or not IsModelAVehicle(modelHash) then
        return nil
    end

    RequestModel(modelHash)
    local timeout = 100
    while not HasModelLoaded(modelHash) and timeout > 0 do
        Wait(10)
        timeout = timeout - 1
    end

    if not HasModelLoaded(modelHash) then
        return nil
    end

    RequestCollisionAtCoord(coords.x, coords.y, coords.z)

    local collisionTimeout = 100
    while collisionTimeout > 0 do
        if HasCollisionLoadedAroundEntity(PlayerPedId()) then
            break
        end
        Wait(10)
        collisionTimeout = collisionTimeout - 1
    end

    Wait(100)

    local groundZ = coords.z
    local _, groundCheckZ = GetGroundZFor_3dCoord(coords.x, coords.y, coords.z + 1.0, false)
    if groundCheckZ and groundCheckZ ~= 0.0 then
        groundZ = groundCheckZ + 0.5
    end

    local vehicle = CreateVehicle(modelHash, coords.x, coords.y, groundZ, coords.w or 0.0, false, false)

    if not vehicle or vehicle == 0 then
        SetModelAsNoLongerNeeded(modelHash)
        return nil
    end

    timeout = 50
    while not DoesEntityExist(vehicle) and timeout > 0 do
        Wait(10)
        timeout = timeout - 1
    end

    if not DoesEntityExist(vehicle) then
        SetModelAsNoLongerNeeded(modelHash)
        return nil
    end

    SetVehicleNumberPlateText(vehicle, plate)

    Wait(150)

    for i = 1, 5 do
        SetVehicleOnGroundProperly(vehicle)
        Wait(50)
    end

    if data.mods and SetVehicleProperties then
        SetVehicleModKit(vehicle, 0)
        SetVehicleProperties(vehicle, data.mods)
    end

    ApplyVehicleProtection(vehicle)

    SetModelAsNoLongerNeeded(modelHash)

    return vehicle
end

local function OpenParkingMenu(locationKey)
    local locationData = locationCache[locationKey]
    if not locationData then return end

    local spotData = lib.callback.await('prism-advancedgarage:server:getParkingSpotData', false, locationKey)
    if not spotData then return end

    local ped = PlayerPedId()
    local vehicle = nil

    local function isParkedVehicle(veh)
        if not veh or veh == 0 then return false end
        return protectedVehicles[veh] == true
    end

    if IsPedInAnyVehicle(ped, false) then
        local currentVeh = GetVehiclePedIsIn(ped, false)

        if not isParkedVehicle(currentVeh) then
            vehicle = currentVeh
        end
    end

    if not vehicle or vehicle == 0 then
        local lastVehicle = GetVehiclePedIsIn(ped, true)
        if lastVehicle and lastVehicle ~= 0 and DoesEntityExist(lastVehicle) and not isParkedVehicle(lastVehicle) then
            local vehCoords = GetEntityCoords(lastVehicle)
            local playerCoords = GetEntityCoords(ped)
            if #(playerCoords - vehCoords) < 15.0 then
                vehicle = lastVehicle
            end
        end
    end

    if not vehicle or vehicle == 0 then
        vehicle = GetNearestVehicle(nil, 15.0, true)
    end

    local vehicleData = nil
    currentParkingVehicle = nil

    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then

        currentParkingVehicle = vehicle

        vehicleData = {
            netId = NetworkGetNetworkIdFromEntity(vehicle),
            plate = GetVehicleNumberPlateText(vehicle),
            model = GetEntityModel(vehicle),
            garageType = GetVehicleGarageType(vehicle),
        }
    end

    currentParkingLocation = {
        key = locationKey,
        data = locationData,
        spots = spotData.spots
    }
    showSpotMarkers = true

    IsUiOpened = true
    SetNuiFocus(true, true)

    SendNUIMessage({
        action = 'openParkingGarage',
        data = {
            locationKey = locationKey,
            locationLabel = locationData.label,
            spots = spotData.spots,
            pricing = Config.ParkingGarage.pricing,
            currentVehicle = vehicleData,
            mySpots = spotData.mySpots,
            myParkedVehicles = spotData.myParkedVehicles,
            themeSettings = Config.ThemeSettings,
            locale = Locales.ui
        }
    })
end

local currentSpotMarker = nil

RegisterNUICallback('closeParkingGarage', function(_, cb)
    SetNuiFocus(false, false)
    IsUiOpened = false
    showSpotMarkers = false
    currentParkingLocation = nil
    currentParkingVehicle = nil
    if currentSpotMarker then
        RemoveBlip(currentSpotMarker)
        currentSpotMarker = nil
    end
    cb({})
end)

RegisterNUICallback('showParkingSpotMarker', function(data, cb)
    if currentSpotMarker then
        RemoveBlip(currentSpotMarker)
        currentSpotMarker = nil
    end

    if data and data.coords then
        currentSpotMarker = AddBlipForCoord(data.coords.x, data.coords.y, data.coords.z)
        SetBlipSprite(currentSpotMarker, 1)
        SetBlipDisplay(currentSpotMarker, 4)
        SetBlipScale(currentSpotMarker, 1.0)
        SetBlipColour(currentSpotMarker, 5)
        SetBlipAsShortRange(currentSpotMarker, false)
        SetBlipRoute(currentSpotMarker, true)
        SetBlipRouteColour(currentSpotMarker, 5)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString('Parking Spot')
        EndTextCommandSetBlipName(currentSpotMarker)
    end

    cb({})
end)

RegisterNUICallback('getVehicleAtSpot', function(data, cb)
    if not data or not data.coords then
        cb({ vehicle = nil })
        return
    end

    local spotCoords = vector3(data.coords.x, data.coords.y, data.coords.z)
    local searchRadius = 5.0

    local vehicle, distance
    if lib and lib.getClosestVehicle then
        vehicle, distance = lib.getClosestVehicle(spotCoords, searchRadius, false)
    else

        local vehicles = GetGamePool('CVehicle')
        local closestDistance = searchRadius

        for i = 1, #vehicles do
            local veh = vehicles[i]
            local vehCoords = GetEntityCoords(veh)
            local dist = #(spotCoords - vehCoords)
            if dist < closestDistance then

                if not protectedVehicles[veh] then
                    closestDistance = dist
                    vehicle = veh
                    distance = dist
                end
            end
        end
    end

    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then

        if protectedVehicles[vehicle] then
            cb({ vehicle = nil })
            return
        end

        currentParkingVehicle = vehicle

        cb({
            vehicle = {
                plate = GetVehicleNumberPlateText(vehicle),
                model = GetEntityModel(vehicle),
                garageType = GetVehicleGarageType(vehicle),
            }
        })
    else
        cb({ vehicle = nil })
    end
end)

RegisterNUICallback('parkVehicle', function(data, cb)
    if not data or not data.spotId or not data.locationKey then
        cb({ success = false })
        return
    end

    local vehicle = currentParkingVehicle

    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        local ped = PlayerPedId()
        vehicle = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or GetNearestVehicle()
    end

    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        TriggerNotify(Locales.notify.garageTitle, 'error', Locales.notify.noVehicleNearby or 'No vehicle nearby')
        cb({ success = false })
        return
    end

    local plate = GetVehicleNumberPlateText(vehicle)
    local model = GetEntityModel(vehicle)
    local mods = GetVehicleProperties and GetVehicleProperties(vehicle) or nil
    local netId = NetworkGetNetworkIdFromEntity(vehicle)

    local success, result = lib.callback.await('prism-advancedgarage:server:parkVehicle', false, {
        locationKey = data.locationKey,
        spotId = data.spotId,
        plate = plate,
        model = model,
        mods = mods,
        duration = data.duration,
        netId = netId,
    })

    if success then
        ExternalKeysHelper.RemoveKeys(plate, vehicle, 'parking')
        local ped = PlayerPedId()

        if IsPedInAnyVehicle(ped, false) then
            TaskLeaveVehicle(ped, vehicle, 0)
            while IsPedInVehicle(ped, vehicle, false) do Wait(100) end
            ClearPedTasksImmediately(ped)
            Wait(100)
        end

        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.parking.vehicleParked or 'Vehicle parked successfully')
        SetNuiFocus(false, false)
        IsUiOpened = false
        showSpotMarkers = false
        currentParkingLocation = nil
        currentParkingVehicle = nil
        cb({ success = true })
    else
        local errorMessage = Locales.parking.parkFailed or 'Failed to park vehicle'
        if result == 'not_owner' then
            errorMessage = Locales.notify.notOwner or 'You do not own this vehicle'
        elseif result == 'spot_occupied' then
            errorMessage = Locales.parking.spotOccupied or 'This spot is already occupied'
        elseif result == 'spot_reserved' then
            errorMessage = Locales.parking.spotReserved or 'This spot is reserved for another player'
        elseif result == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        elseif result == 'vehicle_already_parked' then
            errorMessage = Locales.parking.vehicleAlreadyParked or 'This vehicle is already parked'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNUICallback('retrieveParkedVehicle', function(data, cb)
    if not data or not data.plate or not data.locationKey then
        cb({ success = false })
        return
    end

    local success, result, fineAmount = lib.callback.await('prism-advancedgarage:server:retrieveParkedVehicle', false, {
        locationKey = data.locationKey,
        plate = data.plate,
    })

    if success then

        if type(result) == 'table' and result.netId then
            local netId = result.netId
            local vehicle = nil

            for i = 1, 100 do
                vehicle = NetworkGetEntityFromNetworkId(netId)
                if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                    break
                end
                Wait(0)
            end

            if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                local modelHash = GetEntityModel(vehicle)
                for j = 1, 50 do
                    if HasModelLoaded(modelHash) then break end
                    Wait(10)
                end

                Wait(100)

                SetVehicleOnGroundProperly(vehicle)

                if result.mods and SetVehicleProperties then
                    SetVehicleModKit(vehicle, 0)
                    SetVehicleProperties(vehicle, result.mods)
                end

                ExternalKeysHelper.GiveKeys(data.plate, vehicle, 'parking')

                TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)
            end
        end

        local message = Locales.parking.vehicleRetrieved or 'Vehicle retrieved'
        if type(result) == 'table' and result.finePaid and result.finePaid > 0 then
            message = (Locales.parking.vehicleRetrievedWithFine or 'Vehicle retrieved. Overstay fine paid: $%s'):format(result.finePaid)
        end
        TriggerNotify(Locales.notify.garageTitle, 'success', message)
        SetNuiFocus(false, false)
        IsUiOpened = false
        showSpotMarkers = false
        currentParkingLocation = nil
        cb({ success = true })
    else
        local errorMessage = Locales.parking.retrieveFailed or 'Failed to retrieve vehicle'
        if result == 'not_found' then
            errorMessage = Locales.parking.vehicleNotFound or 'Vehicle not found'
        elseif result == 'not_owner' then
            errorMessage = Locales.notify.notOwner or 'You do not own this vehicle'
        elseif result == 'not_enough_money_fine' then
            errorMessage = (Locales.parking.notEnoughMoneyFine or 'Not enough money to pay overstay fine: $%s'):format(fineAmount or 0)
        elseif result == 'spawn_failed' then
            errorMessage = Locales.parking.spawnFailed or 'Failed to spawn vehicle'
        elseif result == 'network_failed' then
            errorMessage = Locales.parking.networkFailed or 'Failed to network vehicle'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNUICallback('rentSpot', function(data, cb)
    if not data or not data.spotId or not data.locationKey or not data.duration then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:rentParkingSpot', false, {
        locationKey = data.locationKey,
        spotId = data.spotId,
        duration = data.duration,
    })

    if success then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.parking.spotRented or 'Spot rented successfully')
        cb({ success = true })
    else
        local errorMessage = Locales.parking.rentFailed or 'Failed to rent spot'
        if result == 'spot_taken' then
            errorMessage = Locales.parking.spotTaken or 'This spot is already rented'
        elseif result == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNUICallback('purchaseVipSpot', function(data, cb)
    if not data or not data.spotId or not data.locationKey then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:purchaseVipSpot', false, {
        locationKey = data.locationKey,
        spotId = data.spotId,
    })

    if success then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.parking.vipPurchased or 'VIP spot purchased!')
        cb({ success = true })
    else
        local errorMessage = Locales.parking.purchaseFailed or 'Failed to purchase spot'
        if result == 'spot_owned' then
            errorMessage = Locales.parking.spotAlreadyOwned or 'This spot is already owned'
        elseif result == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNUICallback('getNearbyPlayers', function(data, cb)
    local coords = GetEntityCoords(PlayerPedId())
    local players = lib.callback.await('prism-advancedgarage:server:getNearbyPlayers', false, {
        x = coords.x,
        y = coords.y,
        z = coords.z,
    })

    cb({ players = players or {} })
end)

RegisterNUICallback('transferVipSpot', function(data, cb)
    if not data or not data.spotId or not data.locationKey or not data.targetId then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:transferVipSpot', false, {
        locationKey = data.locationKey,
        spotId = data.spotId,
        targetId = data.targetId,
        price = data.price or 0,
    })

    if success then
        cb({ success = true })
    else
        local errorMessage = 'Failed to transfer spot'
        if result == 'not_owner' then
            errorMessage = 'You do not own this spot'
        elseif result == 'target_not_found' then
            errorMessage = 'Player not found'
        elseif result == 'target_not_enough_money' then
            errorMessage = 'Buyer does not have enough money'
        elseif result == 'vehicle_parked' then
            errorMessage = 'Remove your vehicle before transferring'
        elseif result == 'cannot_transfer_self' then
            errorMessage = 'Cannot transfer to yourself'
        elseif result == 'spot_busy' then
            errorMessage = 'Spot is busy, try again'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNUICallback('transferReservedSpot', function(data, cb)
    if not data or not data.spotId or not data.locationKey or not data.targetId then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:transferReservedSpot', false, {
        locationKey = data.locationKey,
        spotId = data.spotId,
        targetId = data.targetId,
    })

    if success then
        cb({ success = true })
    else
        local errorMessage = 'Failed to transfer spot'
        if result == 'not_owner' then
            errorMessage = 'You do not own this rental'
        elseif result == 'target_not_found' then
            errorMessage = 'Player not found'
        elseif result == 'vehicle_parked' then
            errorMessage = 'Remove your vehicle before transferring'
        elseif result == 'cannot_transfer_self' then
            errorMessage = 'Cannot transfer to yourself'
        elseif result == 'spot_busy' then
            errorMessage = 'Spot is busy, try again'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNetEvent('prism-advancedgarage:client:spotTransferred', function(data)
    local message = ''

    if data.type == 'sold' then
        if data.price > 0 then
            message = string.format('Sold %s spot "%s" at %s to %s for $%s', data.spotType:upper(), data.spotLabel, data.location, data.targetName, data.price)
        else
            message = string.format('Gifted %s spot "%s" at %s to %s', data.spotType:upper(), data.spotLabel, data.location, data.targetName)
        end
        TriggerNotify(Locales.notify.garageTitle, 'success', message)
    elseif data.type == 'gifted' then
        message = string.format('Gifted %s spot "%s" at %s to %s', data.spotType:upper(), data.spotLabel, data.location, data.targetName)
        TriggerNotify(Locales.notify.garageTitle, 'success', message)
    elseif data.type == 'received' then
        if data.price and data.price > 0 then
            message = string.format('Purchased %s spot "%s" at %s from %s for $%s', data.spotType:upper(), data.spotLabel, data.location, data.fromName, data.price)
        else
            message = string.format('Received %s spot "%s" at %s from %s', data.spotType:upper(), data.spotLabel, data.location, data.fromName)
        end
        TriggerNotify(Locales.notify.garageTitle, 'success', message)
    end
end)

local lastAlertTime = {}

local function OnVehicleDamageAttempt(vehicle, attacker)
    if not protectedVehicles[vehicle] then return end

    SetEntityHealth(vehicle, GetEntityMaxHealth(vehicle))
    SetVehicleEngineHealth(vehicle, 1000.0)
    SetVehicleBodyHealth(vehicle, 1000.0)
    SetVehiclePetrolTankHealth(vehicle, 1000.0)
    SetVehicleFixed(vehicle)
    SetVehicleDeformationFixed(vehicle)
    SetVehicleUndriveable(vehicle, true)

    local currentTime = GetGameTimer()
    local cooldown = (Config.ParkingGarage.alertCooldown or 60) * 1000

    if not lastAlertTime[vehicle] or (currentTime - lastAlertTime[vehicle]) > cooldown then
        lastAlertTime[vehicle] = currentTime
        local plate = GetVehicleNumberPlateText(vehicle)
        local coords = GetEntityCoords(vehicle)
        TriggerServerEvent('prism-advancedgarage:server:alertPoliceVehicleTamper', plate, coords)

        TriggerNotify(Locales.notify.garageTitle, 'error', Locales.parking.vehicleProtected or 'This vehicle is protected!')
    end
end

local function OnVehicleTheftAttempt(vehicle)
    if not protectedVehicles[vehicle] then return end

    local ped = PlayerPedId()
    TaskLeaveVehicle(ped, vehicle, 16)

    SetVehicleDoorsLocked(vehicle, 2)
    SetVehicleDoorsLockedForAllPlayers(vehicle, true)

    local currentTime = GetGameTimer()
    local cooldown = (Config.ParkingGarage.alertCooldown or 60) * 1000

    if not lastAlertTime[vehicle] or (currentTime - lastAlertTime[vehicle]) > cooldown then
        lastAlertTime[vehicle] = currentTime
        local plate = GetVehicleNumberPlateText(vehicle)
        local coords = GetEntityCoords(vehicle)
        TriggerServerEvent('prism-advancedgarage:server:alertPoliceVehicleTamper', plate, coords)
    end

    TriggerNotify(Locales.notify.garageTitle, 'error', Locales.parking.cannotSteal or 'This vehicle cannot be stolen!')
end

local function DeleteParkedVehicle(plate)
    local data = parkedVehicles[plate]
    if not data or not data.vehicle then return end

    local vehicle = data.vehicle
    if vehicle and DoesEntityExist(vehicle) then
        SetEntityAsMissionEntity(vehicle, true, true)
        DeleteVehicle(vehicle)
    end
end

RegisterNetEvent('prism-advancedgarage:client:syncParkedVehicles', function(vehicles)

    for plate, data in pairs(parkedVehicles) do
        if data.vehicle and DoesEntityExist(data.vehicle) then
            SetEntityAsMissionEntity(data.vehicle, true, true)
            DeleteVehicle(data.vehicle)
        end
    end

    parkedVehicles = {}
    protectedVehicles = {}

    for plate, data in pairs(vehicles) do
        CreateThread(function()
            local vehicle = SpawnParkedVehicle(plate, data)
            if vehicle then
                parkedVehicles[plate] = {
                    vehicle = vehicle,
                    locationKey = data.locationKey,
                    spotId = data.spotId,
                    mods = data.mods,
                    coords = data.coords,
                }
                protectedVehicles[vehicle] = true
            end
        end)
        Wait(200)
    end
end)

RegisterNetEvent('prism-advancedgarage:client:vehicleParked', function(plate, data)

    if parkedVehicles[plate] and parkedVehicles[plate].vehicle then
        local existingVehicle = parkedVehicles[plate].vehicle
        if DoesEntityExist(existingVehicle) then
            protectedVehicles[existingVehicle] = nil
            SetEntityAsMissionEntity(existingVehicle, true, true)
            DeleteVehicle(existingVehicle)
        end
    end

    CreateThread(function()

        Wait(200)

        local vehicle = SpawnParkedVehicle(plate, data)
        if vehicle then
            parkedVehicles[plate] = {
                vehicle = vehicle,
                locationKey = data.locationKey,
                spotId = data.spotId,
                mods = data.mods,
                coords = data.coords,
            }
            protectedVehicles[vehicle] = true
        end
    end)

    if data.locationKey and cachedSpotData[data.locationKey] then
        for i, spot in ipairs(cachedSpotData[data.locationKey]) do
            if spot.id == data.spotId then
                cachedSpotData[data.locationKey][i].parkedVehicle = { plate = plate, isMine = true }
                cachedSpotData[data.locationKey][i].isAvailable = false
                break
            end
        end
    end
end)

RegisterNetEvent('prism-advancedgarage:client:vehicleUnparked', function(plate, locationKey, spotId)
    local data = parkedVehicles[plate]
    if data then
        if data.vehicle then
            protectedVehicles[data.vehicle] = nil

            if DoesEntityExist(data.vehicle) then
                SetEntityAsMissionEntity(data.vehicle, true, true)
                DeleteVehicle(data.vehicle)
            end
        end
        parkedVehicles[plate] = nil
    end

    if locationKey and spotId and cachedSpotData[locationKey] then
        for i, spot in ipairs(cachedSpotData[locationKey]) do
            if spot.id == spotId then
                cachedSpotData[locationKey][i].parkedVehicle = nil
                cachedSpotData[locationKey][i].isAvailable = true
                break
            end
        end
    end
end)

local isNearParkingLocation = false

CreateThread(function()
    while true do
        local playerCoords = GetEntityCoords(PlayerPedId())
        local near = false
        for i = 1, #parkingLocations do
            local loc = parkingLocations[i]
            if #(playerCoords - vec3(loc.coords.x, loc.coords.y, loc.coords.z)) < 100.0 then
                near = true
                break
            end
        end
        isNearParkingLocation = near
        Wait(2000)
    end
end)

CreateThread(function()
    while true do
        if isNearParkingLocation and next(protectedVehicles) then
            Wait(100)

            local ped = PlayerPedId()
            local playerCoords = GetEntityCoords(ped)
            local invalidVehicles = {}

            for vehicle in pairs(protectedVehicles) do
                if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
                    invalidVehicles[#invalidVehicles + 1] = vehicle
                else
                    local vehCoords = GetEntityCoords(vehicle)
                    local distance = #(playerCoords - vehCoords)

                    if distance < 50.0 then

                        FreezeEntityPosition(vehicle, true)
                        SetEntityInvincible(vehicle, true)
                        SetVehicleDoorsLocked(vehicle, 2)
                        SetVehicleDoorsLockedForAllPlayers(vehicle, true)
                        SetVehicleUndriveable(vehicle, true)
                        SetVehicleEngineOn(vehicle, false, true, true)

                        for seat = -1, GetVehicleMaxNumberOfPassengers(vehicle) - 1 do
                            local seatPed = GetPedInVehicleSeat(vehicle, seat)
                            if seatPed and seatPed ~= 0 and DoesEntityExist(seatPed) and IsPedAPlayer(seatPed) then
                                TaskLeaveVehicle(seatPed, vehicle, 16)
                                ClearPedTasksImmediately(seatPed)

                                if seatPed == ped then
                                    OnVehicleTheftAttempt(vehicle)
                                end
                            end
                        end
                    end
                end
            end

            for i = 1, #invalidVehicles do
                protectedVehicles[invalidVehicles[i]] = nil
            end
        else
            Wait(1000)
        end
    end
end)

CreateThread(function()
    while true do
        if isNearParkingLocation and next(protectedVehicles) then
            Wait(0)

            local ped = PlayerPedId()

            if IsPedInAnyVehicle(ped, false) then
                local vehicle = GetVehiclePedIsIn(ped, false)
                if vehicle and vehicle ~= 0 then
                    if protectedVehicles[vehicle] then
                        TaskLeaveVehicle(ped, vehicle, 16)
                        ClearPedTasksImmediately(ped)
                        OnVehicleTheftAttempt(vehicle)
                    end
                end
            end

            if GetIsTaskActive(ped, 160) then
                local targetVehicle = GetVehiclePedIsTryingToEnter(ped)
                if targetVehicle and targetVehicle ~= 0 then
                    if protectedVehicles[targetVehicle] then
                        ClearPedTasks(ped)
                        TriggerNotify(Locales.notify.garageTitle, 'error', Locales.parking.vehicleProtected or 'This vehicle is protected!')
                    end
                end
            end
        else
            Wait(500)
        end
    end
end)

local function SetupParkingLocations()

    if Config.StackBlips then
        AddTextEntry('BLIP_CAT_15', 'Parking')
    end

    for i = 1, #parkingLocations do
        local location = parkingLocations[i]

        if location.showBlip then
            local blip = AddBlipForCoord(location.coords.x, location.coords.y, location.coords.z)
            SetBlipSprite(blip, location.blipSprite or 357)
            SetBlipScale(blip, 0.7)
            SetBlipColour(blip, location.blipColor or 5)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(location.label)
            EndTextCommandSetBlipName(blip)
            if Config.StackBlips then
                SetBlipCategory(blip, 15)
            end
            parkingBlips[#parkingBlips + 1] = blip
        end

        local locationKey = location.key
        if useTarget then
            exports.ox_target:addSphereZone({
                coords = location.coords,
                radius = location.interactionDistance or 3.0,
                options = {{
                    name = 'parking_' .. locationKey,
                    icon = 'fas fa-parking',
                    label = Locales.parking.openParking or 'Open Parking',
                    onSelect = function()
                        OpenParkingMenu(locationKey)
                    end
                }}
            })
        else
            local openParkingText = Locales.parking.pressToOpenParking or '[E] - Open Parking'
            local zone = lib.zones.sphere({
                coords = location.coords,
                radius = location.interactionDistance or 3.0,
                onEnter = function()
                    if useTextUI then lib.showTextUI(openParkingText) end
                end,
                onExit = function()
                    if useTextUI then lib.hideTextUI() end
                end,
                inside = function()
                    if useDrawText then
                        Draw3DText(location.coords, openParkingText)
                    end
                    if IsControlJustReleased(0, openGarageKey) then
                        OpenParkingMenu(locationKey)
                    end
                end
            })
            parkingZones[#parkingZones + 1] = zone
        end
    end
end

CreateThread(function()
    Wait(1000)
    SetupParkingLocations()

    TriggerServerEvent('prism-advancedgarage:server:requestParkedVehicles')
end)

RegisterNetEvent('prism-advancedgarage:client:policeAlert', function(alertData)
    lib.notify({
        title = alertData.title or 'Alert',
        description = alertData.message,
        type = 'error',
        duration = 10000,
    })

    if alertData.coords then
        local blip = AddBlipForCoord(alertData.coords.x, alertData.coords.y, alertData.coords.z)
        SetBlipSprite(blip, 161)
        SetBlipDisplay(blip, 4)
        SetBlipScale(blip, 1.2)
        SetBlipColour(blip, 1)
        SetBlipAsShortRange(blip, false)
        SetBlipRoute(blip, true)
        SetBlipRouteColour(blip, 1)
        BeginTextCommandSetBlipName('STRING')
        AddTextComponentString('Vehicle Tamper Alert')
        EndTextCommandSetBlipName(blip)

        SetTimeout(60000, function()
            if DoesBlipExist(blip) then
                RemoveBlip(blip)
            end
        end)
    end

    PlaySoundFrontend(-1, 'TIMER_STOP', 'HUD_MINI_GAME_SOUNDSET', true)
end)

CreateThread(function()
    while true do
        local playerCoords = GetEntityCoords(PlayerPedId())
        local nearestLocation = nil
        local nearestDistance = 100.0

        for _, location in ipairs(parkingLocations) do
            local distance = #(playerCoords - vec3(location.coords.x, location.coords.y, location.coords.z))
            if distance < nearestDistance then
                nearestDistance = distance
                nearestLocation = location
            end
        end

        if nearestLocation and nearestDistance < 50.0 then
            if not nearbyParkingLocation or nearbyParkingLocation.key ~= nearestLocation.key then

                nearbyParkingLocation = nearestLocation
                local spotData = lib.callback.await('prism-advancedgarage:server:getParkingSpotData', false, nearestLocation.key)
                if spotData then
                    cachedSpotData[nearestLocation.key] = spotData.spots
                end
            end
        else
            nearbyParkingLocation = nil
        end

        Wait(1000)
    end
end)

local function IsVehicleOnSpot(vehicle, spotCoords, spotHeading)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return false
    end

    local vehCoords = GetEntityCoords(vehicle)
    local vehHeading = GetEntityHeading(vehicle)

    local distance = #(vec3(vehCoords.x, vehCoords.y, vehCoords.z) - vec3(spotCoords.x, spotCoords.y, spotCoords.z))
    if distance > 2.5 then
        return false
    end

    local headingDiff = math.abs(vehHeading - spotHeading)
    if headingDiff > 180 then
        headingDiff = 360 - headingDiff
    end

    return headingDiff < 20
end

CreateThread(function()
    while true do
        if nearbyParkingLocation and cachedSpotData[nearbyParkingLocation.key] then
            local ped = PlayerPedId()
            local playerCoords = GetEntityCoords(ped)
            local spots = cachedSpotData[nearbyParkingLocation.key]

            local playerVehicle = nil
            if IsPedInAnyVehicle(ped, false) then
                playerVehicle = GetVehiclePedIsIn(ped, false)
            end

            for _, spot in ipairs(spots) do
                local spotCoords = vec3(spot.coords.x, spot.coords.y, spot.coords.z)
                local distance = #(playerCoords - spotCoords)

                if distance < 15.0 then
                    local isAvailable = not spot.parkedVehicle and (spot.isAvailable or spot.isMine or not spot.isOwned)

                    local vehicleOnSpot = false
                    if playerVehicle and isAvailable then
                        vehicleOnSpot = IsVehicleOnSpot(playerVehicle, spot.coords, spot.coords.w or 0.0)
                    end

                    local statusText = spot.label
                    local textColor = { r = 190, g = 238, b = 17, a = 255 }

                    if vehicleOnSpot then

                        statusText = spot.label .. "\n~g~READY TO PARK"
                        textColor = { r = 190, g = 238, b = 17, a = 255 }
                    elseif spot.parkedVehicle then
                        if spot.parkedVehicle.isMine then
                            statusText = spot.label .. "\n~g~YOUR VEHICLE"
                            textColor = { r = 190, g = 238, b = 17, a = 255 }
                        else
                            statusText = spot.label .. "\n~r~OCCUPIED"
                            textColor = { r = 221, g = 48, b = 51, a = 255 }
                        end
                    elseif spot.isMine then
                        statusText = spot.label .. "\n~g~YOUR SPOT"
                        textColor = { r = 190, g = 238, b = 17, a = 255 }
                    elseif spot.isOwned then
                        statusText = spot.label .. "\n~y~RENTED"
                        textColor = { r = 234, g = 179, b = 8, a = 255 }
                    else

                        if spot.type == 'public' then
                            statusText = spot.label .. "\n~b~AVAILABLE"
                            textColor = { r = 59, g = 130, b = 246, a = 255 }
                        elseif spot.type == 'reserved' then
                            statusText = spot.label .. "\n~y~RESERVED"
                            textColor = { r = 234, g = 179, b = 8, a = 255 }
                        elseif spot.type == 'vip' then
                            statusText = spot.label .. "\n~p~VIP"
                            textColor = { r = 168, g = 85, b = 247, a = 255 }
                        end
                    end

                    DrawParkingSpotText(spotCoords, statusText, 0.35, textColor)

                    if vehicleOnSpot then

                        DrawMarker(
                            1,
                            spot.coords.x, spot.coords.y, spot.coords.z - 0.97,
                            0.0, 0.0, 0.0,
                            0.0, 0.0, 0.0,
                            4.0, 4.0, 0.5,
                            0, 255, 0, 150,
                            false, false, 2, false, nil, nil, false
                        )

                        DrawMarker(
                            27,
                            spot.coords.x, spot.coords.y, spot.coords.z + 0.5,
                            180.0, 0.0, 0.0,
                            0.0, 0.0, 0.0,
                            1.0, 1.0, 1.0,
                            0, 255, 0, 200,
                            false, false, 2, false, nil, nil, false
                        )
                    else

                        DrawParkingArrowMarker(spotCoords, spot.coords.w or 0.0, spot.type, isAvailable)
                    end
                end
            end

            Wait(0)
        else
            Wait(500)
        end
    end
end)

RegisterNUICallback('refreshParkingSpots', function(data, cb)
    if data and data.locationKey then
        local spotData = lib.callback.await('prism-advancedgarage:server:getParkingSpotData', false, data.locationKey)
        if spotData then
            cachedSpotData[data.locationKey] = spotData.spots
        end
    end
    cb({})
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for plate, data in pairs(parkedVehicles) do
        if data.vehicle and DoesEntityExist(data.vehicle) then
            SetEntityAsMissionEntity(data.vehicle, true, true)
            DeleteVehicle(data.vehicle)
        end
    end

    for i = 1, #parkingBlips do
        if DoesBlipExist(parkingBlips[i]) then
            RemoveBlip(parkingBlips[i])
        end
    end

    for i = 1, #parkingZones do
        local zone = parkingZones[i]
        if zone and zone.remove then zone:remove() end
    end

    for i = 1, #spotZones do
        local zone = spotZones[i]
        if zone and zone.remove then zone:remove() end
    end
end)
