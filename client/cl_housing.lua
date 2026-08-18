local isSavingVehicle = false

local function GetVehicleGarageType(vehicle)
    local modelHash = GetEntityModel(vehicle)
    if IsThisModelAPlane(modelHash) or IsThisModelAHeli(modelHash) then
        return 'air'
    elseif IsThisModelABoat(modelHash) then
        return 'boat'
    end
    return 'car'
end

local function OpenHouseGarage(houseId, options)
    if not houseId then return end

    options = options or {}
    local garageType = options.garageType or 'car'
    local label = options.label or 'House Garage'
    local spawnCoords = options.spawnCoords

    local Data = lib.callback.await('prism-advancedgarage:server:getHouseGarageData', false, houseId, garageType, label, spawnCoords)
    if not Data then return end

    if Data.vehicles then
        ProcessVehicleLabels(Data.vehicles)
    end

    Data.themeSettings = Config.ThemeSettings
    Data.locale = Locales.ui

    SendNUIMessage({ action = 'openGarage', data = Data })
    SetNuiFocus(true, true)
end

local function StoreVehicleInHouseGarage(houseId, options)
    if not houseId then return end
    if isSavingVehicle then
        TriggerNotify('Garage', 'error', 'Please wait...')
        return
    end

    options = options or {}
    local garageType = options.garageType or 'car'

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle and vehicle ~= 0 then
        isSavingVehicle = true
        local vehicleProps = GetVehicleProperties(vehicle)
        local vehicleGarageType = GetVehicleGarageType(vehicle)
        local plate = GetVehicleNumberPlateText(vehicle)

        local success, message, netId = lib.callback.await('prism-advancedgarage:server:saveVehicleInHouseGarage', false, houseId, VehToNet(vehicle), vehicleProps, vehicleGarageType, garageType)

        if success then
            ExternalKeysHelper.RemoveKeys(plate, vehicle, 'house_garage')
            TaskLeaveVehicle(ped, vehicle, 0)
            while IsPedInVehicle(ped, vehicle, false) do Wait(100) end
            ClearPedTasksImmediately(ped)
            Wait(100)

            local vehToDelete = NetToVeh(netId)
            if vehToDelete and DoesEntityExist(vehToDelete) then
                SetEntityAsMissionEntity(vehToDelete, true, true)
                DeleteVehicle(vehToDelete)
            end

            TriggerNotify('Garage', 'success', 'Vehicle stored successfully')
        else
            local errorMessages = {
                not_owner = 'You do not own this vehicle',
                not_allowed_model = 'This vehicle type cannot be stored here'
            }
            TriggerNotify('Garage', 'error', errorMessages[message] or 'Failed to store vehicle')
        end
        isSavingVehicle = false
    else
        TriggerNotify('Garage', 'error', 'You must be in a vehicle')
    end
end

RegisterNetEvent('prism-advancedgarage:client:openHouseGarage', function(houseId, options)
    OpenHouseGarage(houseId, options)
end)

RegisterNetEvent('prism-advancedgarage:client:storeVehicleInHouseGarage', function(houseId, options)
    StoreVehicleInHouseGarage(houseId, options)
end)

exports('OpenHouseGarage', OpenHouseGarage)
exports('StoreVehicleInHouseGarage', StoreVehicleInHouseGarage)
