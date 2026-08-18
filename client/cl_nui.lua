RegisterNuiCallback('closeGarage', function (data, cb)
    SetNuiFocus(false, false)
    IsUiOpened = false
    cb({})
end)

RegisterNuiCallback('enterGarageShell', function (data, cb)
    local garageKey = data.garageKey
    local vehicles = data.vehicles or {}

    SetNuiFocus(false, false)
    IsUiOpened = false
    SendNUIMessage({ action = 'closeGarage' })

    local garageData = nil
    for _, v in pairs(Config.Garages) do
        if v.key == garageKey then
            garageData = v
            break
        end
    end

    if not garageData then
        cb({ success = false, error = 'garage_not_found' })
        return
    end

    if not HasGarageShell or not HasGarageShell(garageData) then
        cb({ success = false, error = 'no_shell' })
        return
    end

    local storedVehicles = {}
    for i = 1, #vehicles do
        local v = vehicles[i]
        if v.isStored and v.garageName == garageKey and not v.isImpounded then
            storedVehicles[#storedVehicles + 1] = v
        end
    end

    local entered = EnterGarageShell and EnterGarageShell(garageKey, garageData, storedVehicles)
    cb({ success = entered })
end)

RegisterNuiCallback('renameVehicle', function (data, cb)
    local success, message = lib.callback.await('prism-advancedgarage:server:renameVehicle', false, data.newName, data.vehicle)

    if success then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleRenamed)
        cb({ success = true, newName = data.newName, plate = data.vehicle.plate })
    else
        local errorMessage = Locales.notify.renameFailed
        if message == 'not_owner' then
            errorMessage = Locales.notify.notOwner
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('toggleFav', function (data, cb)
    local success, newFavStatus = lib.callback.await('prism-advancedgarage:server:toggleFavorite', false, data.vehicle)

    if success then
        cb({ success = true, isFav = newFavStatus, plate = data.vehicle.plate })
    else
        cb({ success = false })
    end
end)

RegisterNuiCallback('driveVehicle', function (data, cb)
    local success, result

    if data.isHouseGarage and data.houseId then
        success, result = lib.callback.await('prism-advancedgarage:server:spawnHouseVehicle', false, data.vehicle, data.houseId, data.spawnCoords)
    else
        success, result = lib.callback.await('prism-advancedgarage:server:spawnVehicle', false, data.vehicle, data.garageId)
    end

    if success and type(result) == 'table' then
        SetNuiFocus(false, false)
        IsUiOpened = false
        SendNUIMessage({ action = 'closeGarage' })

        local netId = result.netId
        local mods = result.mods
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
            for i = 1, 50 do
                if HasModelLoaded(modelHash) then break end
                Wait(10)
            end

            Wait(100)

            SetVehicleOnGroundProperly(vehicle)

            if mods then
                SetVehicleModKit(vehicle, 0)
                SetVehicleProperties(vehicle, mods)
            end

            ExternalKeysHelper.GiveKeys(data.vehicle.plate, vehicle, 'garage')

            TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)
            TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleSpawned)
        end

        cb({ success = true, plate = data.vehicle.plate })
    else
        local errorMessage = Locales.notify.spawnFailed
        if result == 'not_stored' then
            errorMessage = Locales.notify.vehicleNotStored
        elseif result == 'no_spawn_point' then
            errorMessage = Locales.notify.noSpawnPoint
        elseif result == 'wrong_garage' then
            errorMessage = Locales.notify.wrongGarage or 'Vehicle is stored in a different garage'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('transferVehicleToGarage', function (data, cb)
    local success, message = lib.callback.await('prism-advancedgarage:server:transferVehicleToGarage', false, data.vehicle, data.targetGarageId)

    if success then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleTransferred or 'Vehicle transferred successfully')
        cb({ success = true, plate = data.vehicle.plate, newGarageName = data.targetGarageId })
    else
        local errorMessage = Locales.notify.transferFailed or 'Transfer failed'
        if message == 'not_owner' then
            errorMessage = Locales.notify.notOwner
        elseif message == 'invalid_garage' then
            errorMessage = Locales.notify.invalidGarage or 'Invalid garage'
        elseif message == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('getNearbyPlayers', function (data, cb)
    local players = lib.callback.await('prism-advancedgarage:server:getNearbyPlayers', false)
    cb({ players = players or {} })
end)

RegisterNuiCallback('transferVehicleToPlayer', function (data, cb)
    local success, result = lib.callback.await('prism-advancedgarage:server:transferVehicleToPlayer', false, data.plate, data.targetPlayerId, data.model)

    if success then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleTransferredToPlayer or ('Vehicle transferred to ' .. result))
        cb({ success = true, plate = data.plate })
    else
        local errorMessage = Locales.notify.transferFailed or 'Transfer failed'
        if result == 'disabled' then
            errorMessage = 'Player transfer is disabled'
        elseif result == 'target_offline' then
            errorMessage = Locales.notify.playerOffline or 'Player is offline'
        elseif result == 'blacklisted' then
            errorMessage = Locales.notify.vehicleBlacklisted or 'This vehicle cannot be transferred'
        elseif result == 'not_owner' then
            errorMessage = Locales.notify.notOwner
        elseif result == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        elseif result == 'transfer_failed' then
            errorMessage = Locales.notify.transferFailed or 'Transfer failed'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('canTransferVehicle', function (data, cb)
    local canTransfer, reason = lib.callback.await('prism-advancedgarage:server:canTransferVehicle', false, data.plate, data.model)
    cb({ canTransfer = canTransfer, reason = reason })
end)

local function FindVehicleByPlate(plate)
    local vehicles = GetGamePool('CVehicle')
    for _, vehicle in ipairs(vehicles) do
        local vehPlate = GetVehicleNumberPlateText(vehicle)
        if vehPlate and string.gsub(vehPlate, '%s+', '') == string.gsub(plate, '%s+', '') then
            return vehicle
        end
    end
    return nil
end

RegisterNuiCallback('returnVehicle', function (data, cb)
    local plate = data.vehicle.plate
    local foundVehicle = FindVehicleByPlate(plate)

    if foundVehicle and DoesEntityExist(foundVehicle) then
        local vehCoords = GetEntityCoords(foundVehicle)
        SetNewWaypoint(vehCoords.x, vehCoords.y)
        TriggerNotify(Locales.notify.garageTitle, 'info', Locales.notify.vehicleFoundOnMap or 'Vehicle found! Waypoint set to location')
        cb({ success = false, vehicleOnMap = true })
        return
    end

    local success, message = lib.callback.await('prism-advancedgarage:server:returnVehicle', false, data.vehicle)

    if success then
        ExternalKeysHelper.RemoveKeys(plate, nil, 'garage')
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleReturned or 'Vehicle returned successfully')
        cb({ success = true, plate = data.vehicle.plate })
    else
        local errorMessage = Locales.notify.returnFailed or 'Return failed'
        if message == 'not_owner' then
            errorMessage = Locales.notify.notOwner
        elseif message == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('retrieveImpoundedVehicle', function (data, cb)
    if not data or not data.plate or not data.locationKey then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:retrieveImpoundedVehicle', false, data.plate, data.locationKey)

    if success and type(result) == 'table' then
        SetNuiFocus(false, false)
        IsUiOpened = false
        SendNUIMessage({ action = 'closeGarage' })

        local cost = result.cost or 0
        TriggerNotify(Locales.notify.garageTitle, 'success', string.format(Locales.notify.vehicleRetrieved or 'Vehicle retrieved for $%s', cost))

        local netId = result.netId
        local mods = result.mods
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
            for i = 1, 50 do
                if HasModelLoaded(modelHash) then break end
                Wait(10)
            end

            Wait(100)

            SetVehicleOnGroundProperly(vehicle)

            if mods then
                SetVehicleModKit(vehicle, 0)
                SetVehicleProperties(vehicle, mods)
            end

            ExternalKeysHelper.GiveKeys(data.plate, vehicle, 'impound')

            TaskWarpPedIntoVehicle(PlayerPedId(), vehicle, -1)
        end

        cb({ success = true })
    else
        local errorMessage = Locales.notify.retrieveFailed or 'Failed to retrieve vehicle'
        if result == 'not_found' then
            errorMessage = Locales.notify.impound_not_found or 'Vehicle not found in impound'
        elseif result == 'not_retrievable' then
            errorMessage = Locales.notify.impound_not_retrievable or 'This vehicle cannot be retrieved by the owner'
        elseif result == 'time_not_passed' then
            errorMessage = Locales.notify.impound_time_not_passed or 'The impound time has not passed yet'
        elseif result == 'not_enough_money' then
            errorMessage = Locales.notify.impound_not_enough_money or 'Not enough money to retrieve vehicle'
        elseif result == 'spawn_failed' then
            errorMessage = Locales.notify.impound_spawn_failed or 'Failed to spawn vehicle'
        elseif result == 'invalid_vehicle' then
            errorMessage = 'Invalid vehicle data - model not found'
        elseif result == 'no_spawn_point' then
            errorMessage = 'No spawn point configured for this impound'
        elseif result == 'no_player' then
            errorMessage = 'Player data not found'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('spawnJobVehicle', function (data, cb)
    local vehicle = data.vehicle
    local spawnCoords = data.spawnCoords

    if not spawnCoords then
        TriggerNotify(Locales.notify.garageTitle, 'error', 'No spawn point available')
        cb({ success = false })
        return
    end

    local availableSpawnPoint = FindAvailableSpawnPoint(spawnCoords)

    if not availableSpawnPoint then
        TriggerNotify(Locales.notify.garageTitle, 'error', Locales.notify.noSpawnPoint or 'No spawn point available')
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:spawnJobVehicle', false, vehicle, availableSpawnPoint, data.garageKey)

    if success and type(result) == 'table' then
        SetNuiFocus(false, false)
        IsUiOpened = false
        SendNUIMessage({ action = 'closeGarage' })

        local netId = result.netId
        local mods = result.mods
        local maxUpgrades = result.maxUpgrades
        local livery = result.livery
        local extras = result.extras
        local veh = nil

        for i = 1, 100 do
            veh = NetworkGetEntityFromNetworkId(netId)
            if veh and veh ~= 0 and DoesEntityExist(veh) then
                break
            end
            Wait(0)
        end

        if veh and veh ~= 0 and DoesEntityExist(veh) then
            Wait(100)
            SetVehicleOnGroundProperly(veh)

            if mods then
                SetVehicleProperties(veh, mods)
            end

            if maxUpgrades then
                SetVehicleModKit(veh, 0)

                local performanceMods = {11, 12, 13, 15, 16}
                for _, modType in ipairs(performanceMods) do
                    local max = GetNumVehicleMods(veh, modType)
                    if max > 0 then
                        SetVehicleMod(veh, modType, max - 1, false)
                    end
                end

                SetVehicleMod(veh, 14, -1, false)

                ToggleVehicleMod(veh, 18, true)
                ToggleVehicleMod(veh, 20, true)
                ToggleVehicleMod(veh, 22, true)
                SetVehicleTyresCanBurst(veh, false)
            end

            if livery ~= nil then
                SetVehicleLivery(veh, livery)
                SetVehicleModKit(veh, 0)
                SetVehicleMod(veh, 48, livery, false)
            end

            if extras then
                if extras == true then
                    for i = 1, 20 do
                        if DoesExtraExist(veh, i) then
                            SetVehicleExtra(veh, i, false)
                        end
                    end
                elseif type(extras) == 'table' then
                    for i = 1, 20 do
                        if DoesExtraExist(veh, i) then
                            SetVehicleExtra(veh, i, true)
                        end
                    end
                    for _, extraId in ipairs(extras) do
                        if DoesExtraExist(veh, extraId) then
                            SetVehicleExtra(veh, extraId, false)
                        end
                    end
                end
            end

            SetVehicleEngineHealth(veh, 1000.0)
            SetVehicleBodyHealth(veh, 1000.0)
            SetVehicleFixed(veh)
            FuelHelper.SetFuel(veh, 100.0)

            TaskWarpPedIntoVehicle(PlayerPedId(), veh, -1)

            ExternalKeysHelper.GiveKeys(result.plate, veh, 'job_garage')

            TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleSpawned or 'Vehicle spawned')
        end

        cb({ success = true, plate = result.plate })
    else
        local errorMessage = Locales.notify.spawnFailed or 'Spawn failed'
        if result == 'no_spawn_point' then
            errorMessage = Locales.notify.noSpawnPoint or 'No spawn point available'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('spawnGangVehicle', function (data, cb)
    local vehicle = data.vehicle
    local spawnCoords = data.spawnCoords

    if not spawnCoords then
        TriggerNotify(Locales.notify.garageTitle, 'error', 'No spawn point available')
        cb({ success = false })
        return
    end

    local availableSpawnPoint = FindAvailableSpawnPoint(spawnCoords)

    if not availableSpawnPoint then
        TriggerNotify(Locales.notify.garageTitle, 'error', Locales.notify.noSpawnPoint or 'No spawn point available')
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:spawnGangVehicle', false, vehicle, availableSpawnPoint, data.garageKey)

    if success and type(result) == 'table' then
        SetNuiFocus(false, false)
        IsUiOpened = false
        SendNUIMessage({ action = 'closeGarage' })

        local netId = result.netId
        local mods = result.mods
        local maxUpgrades = result.maxUpgrades
        local livery = result.livery
        local extras = result.extras
        local veh = nil

        for i = 1, 100 do
            veh = NetworkGetEntityFromNetworkId(netId)
            if veh and veh ~= 0 and DoesEntityExist(veh) then
                break
            end
            Wait(0)
        end

        if veh and veh ~= 0 and DoesEntityExist(veh) then
            Wait(100)
            SetVehicleOnGroundProperly(veh)

            if mods then
                SetVehicleProperties(veh, mods)
            end

            if maxUpgrades then
                SetVehicleModKit(veh, 0)

                local performanceMods = {11, 12, 13, 15, 16}
                for _, modType in ipairs(performanceMods) do
                    local max = GetNumVehicleMods(veh, modType)
                    if max > 0 then
                        SetVehicleMod(veh, modType, max - 1, false)
                    end
                end

                SetVehicleMod(veh, 14, -1, false)

                ToggleVehicleMod(veh, 18, true)
                ToggleVehicleMod(veh, 20, true)
                ToggleVehicleMod(veh, 22, true)
                SetVehicleTyresCanBurst(veh, false)
            end

            if livery ~= nil then
                SetVehicleLivery(veh, livery)
                SetVehicleModKit(veh, 0)
                SetVehicleMod(veh, 48, livery, false)
            end

            if extras then
                if extras == true then
                    for i = 1, 20 do
                        if DoesExtraExist(veh, i) then
                            SetVehicleExtra(veh, i, false)
                        end
                    end
                elseif type(extras) == 'table' then
                    for i = 1, 20 do
                        if DoesExtraExist(veh, i) then
                            SetVehicleExtra(veh, i, true)
                        end
                    end
                    for _, extraId in ipairs(extras) do
                        if DoesExtraExist(veh, extraId) then
                            SetVehicleExtra(veh, extraId, false)
                        end
                    end
                end
            end

            SetVehicleEngineHealth(veh, 1000.0)
            SetVehicleBodyHealth(veh, 1000.0)
            SetVehicleFixed(veh)
            FuelHelper.SetFuel(veh, 100.0)

            TaskWarpPedIntoVehicle(PlayerPedId(), veh, -1)

            ExternalKeysHelper.GiveKeys(result.plate, veh, 'gang_garage')

            TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleSpawned or 'Vehicle spawned')
        end

        cb({ success = true, plate = result.plate })
    else
        local errorMessage = Locales.notify.spawnFailed or 'Spawn failed'
        if result == 'no_spawn_point' then
            errorMessage = Locales.notify.noSpawnPoint or 'No spawn point available'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('purchaseInsurance', function (data, cb)
    if not Config.Insurance or not Config.Insurance.enabled then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:purchaseInsurance', false, data.plate, data.tier)

    if success and type(result) == 'table' then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.insurancePurchased or 'Insurance purchased successfully')
        cb({ success = true, insurance = result })
    else
        local errorMessage = Locales.notify.insuranceFailed or 'Failed to purchase insurance'
        if result == 'not_owner' then
            errorMessage = Locales.notify.notOwner
        elseif result == 'not_enough_money' then
            errorMessage = Locales.notify.notEnoughMoney or 'Not enough money'
        elseif result == 'already_insured' then
            errorMessage = Locales.notify.alreadyInsured or 'Vehicle already has active insurance'
        elseif result == 'invalid_tier' then
            errorMessage = 'Invalid insurance tier'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)

RegisterNuiCallback('cancelInsurance', function (data, cb)
    if not Config.Insurance or not Config.Insurance.enabled then
        cb({ success = false })
        return
    end

    local success, result = lib.callback.await('prism-advancedgarage:server:cancelInsurance', false, data.plate)

    if success then
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.insuranceCancelled or 'Insurance cancelled')
        cb({ success = true })
    else
        local errorMessage = Locales.notify.insuranceCancelFailed or 'Failed to cancel insurance'
        if result == 'not_owner' then
            errorMessage = Locales.notify.notOwner
        elseif result == 'no_insurance' then
            errorMessage = 'Vehicle has no active insurance'
        end

        TriggerNotify(Locales.notify.garageTitle, 'error', errorMessage)
        cb({ success = false })
    end
end)
