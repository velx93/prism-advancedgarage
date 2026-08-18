local PlayerPedId = PlayerPedId
local GetEntityCoords = GetEntityCoords
local GetVehiclePedIsIn = GetVehiclePedIsIn
local GetVehicleNumberPlateText = GetVehicleNumberPlateText
local DoesEntityExist = DoesEntityExist

local function IsPlayerInsideGarageShell()
    if IsInsideShell then
        return IsInsideShell()
    end
    return false
end
exports('IsPlayerInsideGarageShell', IsPlayerInsideGarageShell)

local function IsGarageUIOpen()
    return IsUiOpened or false
end
exports('IsGarageUIOpen', IsGarageUIOpen)

local function GetCurrentGarage()
    return CurrentGarage
end
exports('GetCurrentGarage', GetCurrentGarage)

local function GetPlayerCurrentVehicle()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
        local plate = GetVehicleNumberPlateText(vehicle)
        return vehicle, plate
    end

    return nil, nil
end
exports('GetPlayerCurrentVehicle', GetPlayerCurrentVehicle)

local function GetClosestVehicle(maxDistance)
    maxDistance = maxDistance or 5.0

    local ped = PlayerPedId()
    local playerCoords = GetEntityCoords(ped)

    local closestVehicle = nil
    local closestDistance = maxDistance
    local closestPlate = nil

    local vehicles = GetGamePool('CVehicle')
    for _, vehicle in ipairs(vehicles) do
        if DoesEntityExist(vehicle) then
            local vehCoords = GetEntityCoords(vehicle)
            local distance = #(playerCoords - vehCoords)

            if distance < closestDistance then
                closestDistance = distance
                closestVehicle = vehicle
                closestPlate = GetVehicleNumberPlateText(vehicle)
            end
        end
    end

    if closestVehicle then
        return closestVehicle, closestPlate, closestDistance
    end

    return nil, nil, nil
end
exports('GetClosestVehicle', GetClosestVehicle)

local function FindVehicleByPlate(plate)
    if not plate then return nil, nil end

    local normalizedPlate = string.upper(string.gsub(plate, '%s+', ''))
    local vehicles = GetGamePool('CVehicle')

    for _, vehicle in ipairs(vehicles) do
        if DoesEntityExist(vehicle) then
            local vehPlate = GetVehicleNumberPlateText(vehicle)
            if vehPlate then
                local normalizedVehPlate = string.upper(string.gsub(vehPlate, '%s+', ''))
                if normalizedVehPlate == normalizedPlate then
                    return vehicle, GetEntityCoords(vehicle)
                end
            end
        end
    end

    return nil, nil
end
exports('FindVehicleByPlate', FindVehicleByPlate)

local function OpenGarage(garageKey)
    if not garageKey then return false end

    local garageData = nil
    for _, garage in pairs(Garages or {}) do
        if garage.key == garageKey then
            garageData = garage
            break
        end
    end

    if not garageData then return false end

    if OpenGarageUI then
        OpenGarageUI(garageKey, garageData)
        return true
    end

    return false
end
exports('OpenGarage', OpenGarage)

local function CloseGarage()
    if CloseGarageUI then
        CloseGarageUI()
        return true
    end

    SetNuiFocus(false, false)
    SendNUIMessage({ action = 'closeGarage' })
    IsUiOpened = false
    return true
end
exports('CloseGarage', CloseGarage)

local function IsVehicleImpounded(plate, callback)
    if not plate or not callback then return end

    CreateThread(function()
        local isImpounded, impoundData = lib.callback.await('prism-advancedgarage:client:isVehicleImpounded', false, plate)
        callback(isImpounded, impoundData)
    end)
end
exports('IsVehicleImpounded', IsVehicleImpounded)

local function IsVehicleInGarage(plate, callback)
    if not plate or not callback then return end

    CreateThread(function()
        local isStored, garageName = lib.callback.await('prism-advancedgarage:client:isVehicleInGarage', false, plate)
        callback(isStored, garageName)
    end)
end
exports('IsVehicleInGarage', IsVehicleInGarage)

local function GetVehicleStatus(plate, callback)
    if not plate or not callback then return end

    CreateThread(function()
        local status = lib.callback.await('prism-advancedgarage:client:getVehicleStatus', false, plate)
        callback(status)
    end)
end
exports('GetVehicleStatus', GetVehicleStatus)

local function GetAllGarages()
    return Garages or {}
end
exports('GetAllGarages', GetAllGarages)

local function GetGarageByKey(garageKey)
    if not garageKey or not Garages then return nil end

    for _, garage in pairs(Garages) do
        if garage.key == garageKey then
            return garage
        end
    end

    return nil
end
exports('GetGarageByKey', GetGarageByKey)

local function HasGarageAccess(garageKey)
    local garage = GetGarageByKey(garageKey)
    if not garage then return false end
    return true
end
exports('HasGarageAccess', HasGarageAccess)

local function GetVehicleType(vehicle)
    if not vehicle or not DoesEntityExist(vehicle) then return 'car' end

    local vehicleClass = GetVehicleClass(vehicle)

    if vehicleClass == 14 then
        return 'boat'
    end

    if vehicleClass == 15 or vehicleClass == 16 then
        return 'air'
    end

    return 'car'
end
exports('GetVehicleType', GetVehicleType)

local function SetWaypointToGarage(garageKey)
    local garage = GetGarageByKey(garageKey)
    if not garage or not garage.garageCoords then return false end

    SetNewWaypoint(garage.garageCoords.x, garage.garageCoords.y)
    return true
end
exports('SetWaypointToGarage', SetWaypointToGarage)

local function SetWaypointToVehicle(plate)
    local vehicle, coords = FindVehicleByPlate(plate)
    if vehicle and coords then
        SetNewWaypoint(coords.x, coords.y)
        return true
    end
    return false
end
exports('SetWaypointToVehicle', SetWaypointToVehicle)

lib.callback.register('prism-advancedgarage:client:getVehicleProperties', function(netId)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return nil
    end

    local props = lib.getVehicleProperties(vehicle)
    return props
end)

lib.callback.register('prism-advancedgarage:client:getAdminVehicleData', function()
    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return nil
    end

    local modelHash = GetEntityModel(vehicle)
    local modelName = GetDisplayNameFromVehicleModel(modelHash) or tostring(modelHash)
    local vehicleClass = GetVehicleClass(vehicle)
    local netId = NetworkGetNetworkIdFromEntity(vehicle)

    local garageType = 'car'
    if vehicleClass == 14 then
        garageType = 'boat'
    elseif vehicleClass == 15 or vehicleClass == 16 then
        garageType = 'air'
    end

    local props = lib.getVehicleProperties(vehicle)

    return {
        netId = netId,
        modelHash = modelHash,
        modelName = modelName,
        garageType = garageType,
        vehicleClass = vehicleClass,
        props = props
    }
end)

RegisterNetEvent('prism-advancedgarage:client:setVehiclePlate', function(netId, plate)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
        SetVehicleNumberPlateText(vehicle, plate)
    end
end)

print('[prism-advancedgarage] Client exports loaded')
