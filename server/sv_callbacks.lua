local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end

local plateCompare = "UPPER(REPLACE(`plate`, ' ', ''))"

local activeVehicles = {}

local function DespawnSingleVehicle(entry, source)
    if not entry then return end
    if entry.entity and entry.entity ~= 0 and DoesEntityExist(entry.entity) then
        DeleteEntity(entry.entity)
    end
    if entry.plate and source then
        TriggerClientEvent('prism-advancedgarage:client:removeKeys', source, entry.plate)
    end
end

local function GetGarageMaxVehicles(garageKey)
    local parts = {}
    for part in string.gmatch(garageKey, "[^_]+") do
        parts[#parts + 1] = part
    end

    local garageType = parts[1]
    local name = parts[2]
    local index = tonumber(parts[3])

    if garageType == 'job' and Config.JobGarages and Config.JobGarages.Locations then
        local jobData = Config.JobGarages.Locations[name]
        if jobData and jobData.garages and index and jobData.garages[index] then
            return jobData.garages[index].maxActiveVehicles or 1
        end
    elseif garageType == 'gang' and Config.GangGarages and Config.GangGarages.Locations then
        local gangData = Config.GangGarages.Locations[name]
        if gangData and gangData.garages and index and gangData.garages[index] then
            return gangData.garages[index].maxActiveVehicles or 1
        end
    end

    return 1
end

local function EnforceVehicleLimit(source, garageKey)
    local key = source .. '_' .. garageKey
    if not activeVehicles[key] then activeVehicles[key] = {} end
    local list = activeVehicles[key]
    for i = #list, 1, -1 do
        if not list[i].entity or list[i].entity == 0 or not DoesEntityExist(list[i].entity) then
            DespawnSingleVehicle(list[i], source)
            table.remove(list, i)
        end
    end
    local maxAllowed = GetGarageMaxVehicles(garageKey)
    while #list >= maxAllowed do
        DespawnSingleVehicle(table.remove(list, 1), source)
    end
end

local function TrackVehicle(source, garageKey, data)
    local key = source .. '_' .. garageKey
    if not activeVehicles[key] then activeVehicles[key] = {} end
    activeVehicles[key][#activeVehicles[key] + 1] = data
end

local function RemoveTrackedVehicle(source, plate)
    local normalizedPlate = NormalizePlate(plate)
    local prefix = tostring(source) .. '_'
    for key, list in pairs(activeVehicles) do
        if string.find(key, prefix, 1, true) == 1 then
            for i = #list, 1, -1 do
                if NormalizePlate(list[i].plate) == normalizedPlate then
                    table.remove(list, i)
                    return
                end
            end
        end
    end
end

AddEventHandler('playerDropped', function()
    local source = source
    local prefix = tostring(source) .. '_'
    local toRemove = {}
    for key, list in pairs(activeVehicles) do
        if string.find(key, prefix, 1, true) == 1 then
            for i = #list, 1, -1 do
                DespawnSingleVehicle(list[i], nil)
            end
            toRemove[#toRemove + 1] = key
        end
    end
    for i = 1, #toRemove do
        activeVehicles[toRemove[i]] = nil
    end
end)

local playerTransferEnabled = Config.PlayerTransfer and Config.PlayerTransfer.enabled
local blacklistedPlates = {}
local blacklistedModels = {}

if playerTransferEnabled then
    for _, plate in ipairs(Config.PlayerTransfer.blacklistedPlates or {}) do
        blacklistedPlates[string.upper(string.gsub(plate, '%s+', ''))] = true
    end
    for _, model in ipairs(Config.PlayerTransfer.blacklistedModels or {}) do
        blacklistedModels[string.lower(model)] = true
    end
end

lib.callback.register('prism-advancedgarage:client:getGarageData', function(source, garageid)
    local garageData = GetGarageData(garageid)
    if not garageData then return nil end

    local vehicles = GetAllVehicleDatas(source, garageData.garageType)
    local Player = GetPlayer(source)

    local insuranceTiers = {}
    if Config.Insurance and Config.Insurance.enabled and Config.Insurance.tiers then
        for name, tier in pairs(Config.Insurance.tiers) do
            insuranceTiers[#insuranceTiers + 1] = {
                name = name,
                label = tier.label,
                price = tier.price,
                impoundCoverage = tier.impoundCoverage,
                color = tier.color
            }
        end
        table.sort(insuranceTiers, function(a, b) return a.price < b.price end)
    end

    return {
        vehicles = vehicles,
        currentGarage = garageData,
        name = GetPlayerName(Player),
        vehicleImageLocation = Config.VehicleImageLocation,
        garages = GetGarages(),
        uniqueGarages = Config.UniqueGarages,
        fees = Config.Fees,
        playerTransferEnabled = playerTransferEnabled,
        insuranceEnabled = Config.Insurance and Config.Insurance.enabled or false,
        insuranceTiers = insuranceTiers,
        useVehicleImages = Config.UseVehicleImages ~= false,
    }
end)

lib.callback.register('prism-advancedgarage:server:saveVehicleInGarage', function(source, garageid, vehicleNetId, vehProps, vehicleGarageType)
    local Player = GetPlayer(source)
    local garageData = GetGarageData(garageid)

    if not garageData then return false end

    local entity = NetworkGetEntityFromNetworkId(vehicleNetId)
    if not entity or entity == 0 then return false end

    local success, message = SaveVehicleInGarage(Player, garageData, entity, vehProps, vehicleGarageType)
    return success, message, vehicleNetId
end)

lib.callback.register('prism-advancedgarage:server:renameVehicle', function(source, newName, vehicle)
    local Player = GetPlayer(source)
    if not Player then return false, 'unknown_error' end

    return RenameVehicle(Player, newName, vehicle)
end)

lib.callback.register('prism-advancedgarage:server:toggleFavorite', function(source, vehicle)
    local Player = GetPlayer(source)
    if not Player then return false, nil end

    return ToggleFavorite(Player, vehicle)
end)

lib.callback.register('prism-advancedgarage:server:spawnVehicle', function(source, vehicle, garageId)
    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    local garageData = GetGarageData(garageId)
    if not garageData then return false, 'invalid_garage' end

    if Config.UniqueGarages and vehicle.garageName ~= garageId then
        return false, 'wrong_garage'
    end

    local isHouseVehicle = vehicle.garageName and string.sub(vehicle.garageName, 1, 6) == 'house_'
    if isHouseVehicle then
        return false, 'wrong_garage'
    end

    local mods, isStored = GetVehicleMods(Player, vehicle.plate)
    if not isStored or isStored == 0 or isStored == false then
        return false, 'not_stored'
    end

    local spawnCoords = garageData.vehicleSpawnCoords
    if not spawnCoords then return false, 'no_spawn_point' end

    local availableSpawnPoint = lib.callback.await('prism-advancedgarage:client:getAvailableSpawnPoint', source, spawnCoords)
    if not availableSpawnPoint then return false, 'no_spawn_point' end

    local markedAsOut = SetVehicleStored(Player, vehicle.plate, false)
    if not markedAsOut then
        return false, 'not_stored'
    end

    local vehicleType = 'automobile'
    if garageData.garageType == 'boat' then
        vehicleType = 'boat'
    elseif garageData.garageType == 'air' then
        vehicleType = 'heli'
    end

    local spawnedVehicle, netId = SpawnVehicleServer(vehicle.model, vector3(availableSpawnPoint.x, availableSpawnPoint.y, availableSpawnPoint.z), availableSpawnPoint.w or 0.0, vehicleType, source)

    if spawnedVehicle and netId then
        SetVehicleNumberPlateText(spawnedVehicle, vehicle.plate)

        if GiveTemporaryKeys then
            GiveTemporaryKeys(source, vehicle.plate)
        end

        return true, { netId = netId, mods = mods, plate = vehicle.plate }
    end

    SetVehicleStored(Player, vehicle.plate, true)
    return false, 'spawn_failed'
end)

lib.callback.register('prism-advancedgarage:server:transferVehicleToGarage', function(source, vehicle, targetGarageId)
    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    local targetGarageData = GetGarageData(targetGarageId)
    if not targetGarageData then return false, 'invalid_garage' end

    local fee = Config.Fees.transferVehicle or 0
    if fee > 0 then
        if not HasMoney(Player, fee) then
            return false, 'not_enough_money'
        end
        RemoveMoney(Player, fee)
    end

    if TransferVehicle(Player, vehicle.plate, targetGarageId) then
        return true, 'transferred'
    end
    return false, 'not_owner'
end)

lib.callback.register('prism-advancedgarage:server:returnVehicle', function(source, vehicle)
    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    local fee = Config.Fees.returnVehicle or 0
    if fee > 0 then
        if not HasMoney(Player, fee) then
            return false, 'not_enough_money'
        end
        RemoveMoney(Player, fee)
    end

    if ReturnVehicleToGarage(Player, vehicle.plate) then
        return true, 'returned'
    end
    return false, 'not_owner'
end)

lib.callback.register('prism-advancedgarage:server:checkIdentifierAccess', function(source, allowedIdentifiers)
    if not allowedIdentifiers then return false end

    local playerIdentifiers = GetPlayerIdentifiers(source)
    local Player = GetPlayer(source)

    for _, allowedId in ipairs(allowedIdentifiers) do
        for _, playerId in ipairs(playerIdentifiers) do
            if string.find(playerId, allowedId, 1, true) then
                return true
            end
        end

        if isQB and Player and Player.PlayerData then
            if Player.PlayerData.citizenid == allowedId or Player.PlayerData.license == allowedId then
                return true
            end
        elseif isESX and Player and Player.identifier == allowedId then
            return true
        end
    end

    return false
end)

lib.callback.register('prism-advancedgarage:server:getJobGarageData', function(source, jobName, garageIndex, garageType)
    if not Config.JobGarages.enabled then return nil end

    local Player = GetPlayer(source)
    if not Player then return nil end

    local playerJob, playerGrade = GetPlayerJobServer(Player)
    if playerJob ~= jobName then return nil end

    local jobData = Config.JobGarages.Locations[jobName]
    if not jobData or not jobData.garages then return nil end

    local locationData = jobData.garages[garageIndex]
    if not locationData then return nil end

    local jobTagColor = jobData.uiTagColor or '#3b82f6'
    local vehicles = {}
    local jobVehicles = Config.JobGarages.Vehicles[jobName] or {}

    for i = 1, #jobVehicles do
        local veh = jobVehicles[i]
        if veh.garageType == garageType and playerGrade >= (veh.minGrade or 0) then
            vehicles[#vehicles + 1] = {
                identifier = 'preset_' .. jobName .. '_' .. i .. '_' .. veh.model,
                model = veh.model,
                vehicleName = veh.model,
                label = veh.label or GetVehicleLabelFromModel(veh.model),
                plate = veh.plate or 'JOB',
                maxUpgrades = veh.maxUpgrades,
                livery = veh.livery,
                extras = veh.extras,
                isJobVehicle = true,
                garageType = garageType,
                garageName = locationData.label or 'Job Garage',
                isStored = true,
                fuel = 100,
                engine = 1000,
                body = 1000,
            }
        end
    end

    return {
        vehicles = vehicles,
        location = locationData,
        jobName = jobName,
        garageIndex = garageIndex,
        vehicleImageLocation = Config.VehicleImageLocation,
        isJobGarage = true,
        jobTagColor = jobTagColor,
        currentGarage = {
            key = 'job_' .. jobName .. '_' .. garageIndex,
            label = locationData.label or 'Job Garage',
            garageType = garageType,
        },
    }
end)

lib.callback.register('prism-advancedgarage:server:spawnJobVehicle', function(source, vehicleData, spawnCoords, garageKey)
    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    if not vehicleData or not vehicleData.model then return false, 'invalid_data' end

    local playerJob, playerGrade = GetPlayerJobServer(Player)
    if not playerJob then return false, 'no_job' end

    local jobVehicles = Config.JobGarages.Vehicles[playerJob]
    if not jobVehicles then return false, 'no_job_vehicles' end

    local isValidVehicle = false
    local validVehicleData = nil
    for _, veh in ipairs(jobVehicles) do
        if veh.model == vehicleData.model and playerGrade >= (veh.minGrade or 0) then
            if not vehicleData.garageType or veh.garageType == vehicleData.garageType then
                isValidVehicle = true
                validVehicleData = veh
                break
            end
        end
    end

    if not isValidVehicle then return false, 'invalid_vehicle' end

    local resolvedGarageKey = garageKey or ('job_' .. playerJob .. '_1')
    EnforceVehicleLimit(source, resolvedGarageKey)

    local platePrefix = validVehicleData.plate or 'JOB'
    local randomNum = math.random(10000, 99999)
    local plate = string.sub(platePrefix .. randomNum, 1, 8)

    local vehicleType = 'automobile'
    if validVehicleData.garageType == 'boat' then
        vehicleType = 'boat'
    elseif validVehicleData.garageType == 'air' then
        vehicleType = 'heli'
    end

    local spawnedVehicle, netId = SpawnVehicleServer(validVehicleData.model, vector3(spawnCoords.x, spawnCoords.y, spawnCoords.z), spawnCoords.w or 0.0, vehicleType, source)

    if spawnedVehicle and netId then
        SetVehicleNumberPlateText(spawnedVehicle, plate)

        TrackVehicle(source, resolvedGarageKey, { entity = spawnedVehicle, netId = netId, plate = plate })

        if GiveTemporaryKeys then
            GiveTemporaryKeys(source, plate)
        end

        return true, {
            netId = netId,
            plate = plate,
            maxUpgrades = validVehicleData.maxUpgrades,
            livery = validVehicleData.livery,
            extras = validVehicleData.extras,
        }
    end

    return false, 'spawn_failed'
end)

local function NormalizeHash(hash)
    if type(hash) ~= 'number' then return 0 end
    if hash < 0 then
        return hash + 0x100000000
    end
    return hash
end

local jobVehicleHashCache = {}
local function BuildJobVehicleHashCache()
    if not Config.JobGarages or not Config.JobGarages.Vehicles then return end
    for jobName, vehicles in pairs(Config.JobGarages.Vehicles) do
        jobVehicleHashCache[jobName] = {}
        for _, veh in ipairs(vehicles) do
            local hash = NormalizeHash(joaat(veh.model))
            local prefix = string.upper(string.gsub(veh.plate or '', '%s+', ''))
            jobVehicleHashCache[jobName][hash] = {
                prefix = prefix,
                garageType = veh.garageType
            }
        end
    end
end
BuildJobVehicleHashCache()

lib.callback.register('prism-advancedgarage:server:storeJobVehicle', function(source, plate, model, jobName, garageType)
    local Player = GetPlayer(source)
    if not Player then return false, 'Player not found' end

    RemoveTrackedVehicle(source, plate)

    local playerJob = GetPlayerJobServer(Player)
    if playerJob ~= jobName then
        return false, 'You do not have access to this garage'
    end

    local jobCache = jobVehicleHashCache[jobName]
    if not jobCache then
        return false, 'No vehicles configured for this job'
    end

    local normalizedModel = NormalizeHash(model)
    local vehData = jobCache[normalizedModel]
    if not vehData then
        return false, 'This is not a job vehicle'
    end

    if vehData.prefix ~= '' then
        local normalizedPlate = string.upper(string.gsub(plate, '%s+', ''))
        if string.sub(normalizedPlate, 1, #vehData.prefix) ~= vehData.prefix then
            return false, 'This is not a job vehicle'
        end
    end

    if vehData.garageType and vehData.garageType ~= garageType then
        local garageTypeLabels = { car = 'car garage', air = 'air garage', boat = 'boat garage' }
        return false, 'This vehicle must be stored in a ' .. (garageTypeLabels[vehData.garageType] or vehData.garageType)
    end

    return true
end)

lib.callback.register('prism-advancedgarage:server:getGangGarageData', function(source, gangName, garageIndex, garageType, useOwnedVehicles)
    if not Config.GangGarages or not Config.GangGarages.enabled then return nil end

    local Player = GetPlayer(source)
    if not Player then return nil end

    local playerGang, gangGrade = GetPlayerGangServer(Player, source)
    if playerGang ~= gangName then return nil end

    local gangData = Config.GangGarages.Locations[gangName]
    if not gangData or not gangData.garages then return nil end

    local locationData = gangData.garages[garageIndex]
    if not locationData then return nil end

    local gangTagColor = gangData.uiTagColor or '#9333ea'
    local vehicles = {}

    if useOwnedVehicles or gangData.useOwnedVehicles then

        local garageKey = 'gang_' .. gangName .. '_' .. garageIndex
        vehicles = GetVehiclesForGarage(Player, garageKey, garageType)
        vehicles = ProcessVehicleData(vehicles)

        return {
            vehicles = vehicles,
            location = locationData,
            gangName = gangName,
            garageIndex = garageIndex,
            vehicleImageLocation = Config.VehicleImageLocation,
            useVehicleImages = Config.UseVehicleImages ~= false,
            isGangGarage = true,
            useOwnedVehicles = true,
            gangTagColor = gangTagColor,
            currentGarage = {
                key = garageKey,
                label = locationData.label or 'Gang Garage',
                garageType = garageType,
            },
        }
    else

        local gangVehicles = Config.GangGarages.Vehicles[gangName] or {}

        for i = 1, #gangVehicles do
            local veh = gangVehicles[i]
            if veh.garageType == garageType and gangGrade >= (veh.minGrade or 0) then
                vehicles[#vehicles + 1] = {
                    identifier = 'preset_gang_' .. gangName .. '_' .. i .. '_' .. veh.model,
                    model = veh.model,
                    vehicleName = veh.model,
                    label = veh.label or GetVehicleLabelFromModel(veh.model),
                    plate = veh.plate or 'GANG',
                    maxUpgrades = veh.maxUpgrades,
                    livery = veh.livery,
                    extras = veh.extras,
                    isGangVehicle = true,
                    garageType = garageType,
                    garageName = locationData.label or 'Gang Garage',
                    isStored = true,
                    fuel = 100,
                    engine = 1000,
                    body = 1000,
                }
            end
        end

        return {
            vehicles = vehicles,
            location = locationData,
            gangName = gangName,
            garageIndex = garageIndex,
            vehicleImageLocation = Config.VehicleImageLocation,
            useVehicleImages = Config.UseVehicleImages ~= false,
            isGangGarage = true,
            useOwnedVehicles = false,
            gangTagColor = gangTagColor,
            currentGarage = {
                key = 'gang_' .. gangName .. '_' .. garageIndex,
                label = locationData.label or 'Gang Garage',
                garageType = garageType,
            },
        }
    end
end)

lib.callback.register('prism-advancedgarage:server:spawnGangVehicle', function(source, vehicleData, spawnCoords, garageKey)
    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    if not vehicleData or not vehicleData.model then return false, 'invalid_data' end

    local playerGang, gangGrade = GetPlayerGangServer(Player, source)
    if not playerGang then return false, 'no_gang' end

    local gangVehicles = Config.GangGarages.Vehicles[playerGang]
    if not gangVehicles then return false, 'no_gang_vehicles' end

    local isValidVehicle = false
    local validVehicleData = nil
    for _, veh in ipairs(gangVehicles) do
        if veh.model == vehicleData.model and gangGrade >= (veh.minGrade or 0) then
            if not vehicleData.garageType or veh.garageType == vehicleData.garageType then
                isValidVehicle = true
                validVehicleData = veh
                break
            end
        end
    end

    if not isValidVehicle then return false, 'invalid_vehicle' end

    local resolvedGarageKey = garageKey or ('gang_' .. playerGang .. '_1')
    EnforceVehicleLimit(source, resolvedGarageKey)

    local platePrefix = validVehicleData.plate or 'GANG'
    local randomNum = math.random(10000, 99999)
    local plate = string.sub(platePrefix .. randomNum, 1, 8)

    local vehicleType = 'automobile'
    if validVehicleData.garageType == 'boat' then
        vehicleType = 'boat'
    elseif validVehicleData.garageType == 'air' then
        vehicleType = 'heli'
    end

    local spawnedVehicle, netId = SpawnVehicleServer(validVehicleData.model, vector3(spawnCoords.x, spawnCoords.y, spawnCoords.z), spawnCoords.w or 0.0, vehicleType, source)

    if spawnedVehicle and netId then
        SetVehicleNumberPlateText(spawnedVehicle, plate)

        TrackVehicle(source, resolvedGarageKey, { entity = spawnedVehicle, netId = netId, plate = plate })

        if GiveTemporaryKeys then
            GiveTemporaryKeys(source, plate)
        end

        return true, {
            netId = netId,
            plate = plate,
            maxUpgrades = validVehicleData.maxUpgrades,
            livery = validVehicleData.livery,
            extras = validVehicleData.extras,
        }
    end

    return false, 'spawn_failed'
end)

local gangVehicleHashCache = {}
local function BuildGangVehicleHashCache()
    if not Config.GangGarages or not Config.GangGarages.Vehicles then return end
    for gangName, vehicles in pairs(Config.GangGarages.Vehicles) do
        gangVehicleHashCache[gangName] = {}
        for _, veh in ipairs(vehicles) do
            local hash = NormalizeHash(joaat(veh.model))
            local prefix = string.upper(string.gsub(veh.plate or '', '%s+', ''))
            gangVehicleHashCache[gangName][hash] = {
                prefix = prefix,
                garageType = veh.garageType
            }
        end
    end
end
BuildGangVehicleHashCache()

lib.callback.register('prism-advancedgarage:server:storeGangVehicle', function(source, plate, model, gangName, garageType)
    local Player = GetPlayer(source)
    if not Player then return false, 'Player not found' end

    RemoveTrackedVehicle(source, plate)

    local playerGang = GetPlayerGangServer(Player, source)
    if playerGang ~= gangName then
        return false, 'You do not have access to this garage'
    end

    local gangCache = gangVehicleHashCache[gangName]
    if not gangCache then
        return false, 'No vehicles configured for this gang'
    end

    local normalizedModel = NormalizeHash(model)
    local vehData = gangCache[normalizedModel]
    if not vehData then
        return false, 'This is not a gang vehicle'
    end

    if vehData.prefix ~= '' then
        local normalizedPlate = string.upper(string.gsub(plate, '%s+', ''))
        if string.sub(normalizedPlate, 1, #vehData.prefix) ~= vehData.prefix then
            return false, 'This is not a gang vehicle'
        end
    end

    if vehData.garageType and vehData.garageType ~= garageType then
        local garageTypeLabels = { car = 'car garage', air = 'air garage', boat = 'boat garage' }
        return false, 'This vehicle must be stored in a ' .. (garageTypeLabels[vehData.garageType] or vehData.garageType)
    end

    return true
end)

local nearbyPlayerRadius = Config.PlayerTransfer and Config.PlayerTransfer.nearbyRadius or 10.0

lib.callback.register('prism-advancedgarage:server:getNearbyPlayers', function(source)
    if not playerTransferEnabled then return {} end

    local players = {}
    local sourcePlayer = GetPlayer(source)
    if not sourcePlayer then return {} end

    local sourceIdentifier = isQB and sourcePlayer.PlayerData.citizenid or sourcePlayer.identifier
    local sourcePed = GetPlayerPed(source)
    local sourceCoords = GetEntityCoords(sourcePed)

    if isQB then
        local qbPlayers = exports['qb-core']:GetCoreObject().Functions.GetQBPlayers()
        for _, player in pairs(qbPlayers) do
            if player.PlayerData.citizenid ~= sourceIdentifier then
                local targetPed = GetPlayerPed(player.PlayerData.source)
                local targetCoords = GetEntityCoords(targetPed)
                local distance = #(sourceCoords - targetCoords)

                if distance <= nearbyPlayerRadius then
                    local name = player.PlayerData.charinfo.firstname .. ' ' .. player.PlayerData.charinfo.lastname
                    players[#players + 1] = {
                        id = player.PlayerData.source,
                        name = name,
                        identifier = player.PlayerData.citizenid,
                        distance = math.floor(distance * 10) / 10,
                    }
                end
            end
        end
    elseif isESX then
        local esxPlayers = ESX.GetExtendedPlayers()
        for _, player in ipairs(esxPlayers) do
            if player.identifier ~= sourceIdentifier then
                local targetPed = GetPlayerPed(player.source)
                local targetCoords = GetEntityCoords(targetPed)
                local distance = #(sourceCoords - targetCoords)

                if distance <= nearbyPlayerRadius then
                    players[#players + 1] = {
                        id = player.source,
                        name = player.getName(),
                        identifier = player.identifier,
                        distance = math.floor(distance * 10) / 10,
                    }
                end
            end
        end
    end

    table.sort(players, function(a, b) return a.distance < b.distance end)

    return players
end)

local function FindAndDeleteVehicleByPlate(plate)
    local normalizedPlate = string.upper(string.gsub(plate, '%s+', ''))
    local vehicles = GetAllVehicles()

    for i = 1, #vehicles do
        local vehicle = vehicles[i]
        if DoesEntityExist(vehicle) then
            local vehPlate = GetVehicleNumberPlateText(vehicle)
            if vehPlate then
                local normalizedVehPlate = string.upper(string.gsub(vehPlate, '%s+', ''))
                if normalizedVehPlate == normalizedPlate then
                    DeleteEntity(vehicle)
                    return true
                end
            end
        end
    end

    return false
end

lib.callback.register('prism-advancedgarage:server:transferVehicleToPlayer', function(source, plate, targetPlayerId, model)
    if not playerTransferEnabled then return false, 'disabled' end

    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    local targetPlayer = GetPlayer(tonumber(targetPlayerId))
    if not targetPlayer then return false, 'target_offline' end

    local normalizedPlate = string.upper(string.gsub(plate, '%s+', ''))
    if blacklistedPlates[normalizedPlate] then
        return false, 'blacklisted'
    end

    if model and blacklistedModels[string.lower(model)] then
        return false, 'blacklisted'
    end

    local sourceIdentifier = isQB and Player.PlayerData.citizenid or Player.identifier
    local targetIdentifier = isQB and targetPlayer.PlayerData.citizenid or targetPlayer.identifier
    local normalizedPlate = NormalizePlate(plate)

    local checkQuery = 'SELECT `plate` FROM `' .. tableName .. '` WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ? LIMIT 1'
    local checkResult = exports.oxmysql:scalarSync(checkQuery, { sourceIdentifier, normalizedPlate })

    if not checkResult then
        return false, 'not_owner'
    end

    local fee = Config.Fees.transferToPlayer or 0
    if fee > 0 then
        if not HasMoney(Player, fee) then
            return false, 'not_enough_money'
        end
        RemoveMoney(Player, fee)
    end

    FindAndDeleteVehicleByPlate(plate)

    local updateQuery = 'UPDATE `' .. tableName .. '` SET `' .. ownerColumn .. '` = ?, `stored` = 1 WHERE ' .. plateCompare .. ' = ?'
    local affectedRows = exports.oxmysql:updateSync(updateQuery, { targetIdentifier, normalizedPlate })

    if affectedRows > 0 then
        InvalidateVehicleCache(sourceIdentifier)
        InvalidateVehicleCache(targetIdentifier)

        local targetName = isQB
            and (targetPlayer.PlayerData.charinfo.firstname .. ' ' .. targetPlayer.PlayerData.charinfo.lastname)
            or targetPlayer.getName()

        TriggerClientEvent('ox_lib:notify', targetPlayerId, {
            title = 'Garage',
            description = 'You received a vehicle: ' .. plate,
            type = 'success'
        })

        return true, targetName
    end

    return false, 'transfer_failed'
end)

lib.callback.register('prism-advancedgarage:server:canTransferVehicle', function(source, plate, model)
    if not playerTransferEnabled then return false, 'disabled' end

    local normalizedPlate = string.upper(string.gsub(plate, '%s+', ''))
    if blacklistedPlates[normalizedPlate] then
        return false, 'blacklisted'
    end

    if model and blacklistedModels[string.lower(model)] then
        return false, 'blacklisted'
    end

    return true
end)

lib.callback.register('prism-advancedgarage:server:getVehicleModsForShell', function(source, plates)
    local Player = GetPlayer(source)
    if not Player or not plates or #plates == 0 then return {} end

    local identifier = isQB and Player.PlayerData.citizenid or Player.identifier
    local result = {}

    local placeholders = {}
    local params = { identifier }
    for i = 1, #plates do
        placeholders[i] = '?'
        params[i + 1] = NormalizePlate(plates[i])
    end

    local query
    local modsField
    if isESX then
        query = 'SELECT `plate`, `vehicle` FROM `owned_vehicles` WHERE `owner` = ? AND ' .. plateCompare .. ' IN (' .. table.concat(placeholders, ',') .. ')'
        modsField = 'vehicle'
    else
        query = 'SELECT `plate`, `mods` FROM `player_vehicles` WHERE `citizenid` = ? AND ' .. plateCompare .. ' IN (' .. table.concat(placeholders, ',') .. ')'
        modsField = 'mods'
    end

    local rows = exports.oxmysql:executeSync(query, params)
    if rows then
        for i = 1, #rows do
            local row = rows[i]
            local mods = type(row[modsField]) == 'string' and json.decode(row[modsField]) or row[modsField]
            if mods then
                result[row.plate] = mods
            end
        end
    end

    return result
end)

local playerOriginalBuckets = {}
local playerShellData = {}

local function GetPlayerIdentifierForShell(source)
    local Player = GetPlayer(source)
    if not Player then return nil end
    return isQB and Player.PlayerData.citizenid or Player.identifier
end

local function SaveShellDataToDb(identifier, data)
    if not identifier then return end
    exports.oxmysql:execute([[
        INSERT INTO `garage_shell_recovery` (`identifier`, `x`, `y`, `z`, `bucket`)
        VALUES (?, ?, ?, ?, ?)
        ON DUPLICATE KEY UPDATE `x` = ?, `y` = ?, `z` = ?, `bucket` = ?, `created_at` = CURRENT_TIMESTAMP
    ]], { identifier, data.x, data.y, data.z, data.bucket, data.x, data.y, data.z, data.bucket })
end

local function DeleteShellDataFromDb(identifier)
    if not identifier then return end
    exports.oxmysql:execute('DELETE FROM `garage_shell_recovery` WHERE `identifier` = ?', { identifier })
end

local function GetShellDataFromDb(identifier)
    if not identifier then return nil end
    local result = exports.oxmysql:singleSync('SELECT `x`, `y`, `z`, `bucket` FROM `garage_shell_recovery` WHERE `identifier` = ? LIMIT 1', { identifier })
    return result
end

lib.callback.register('prism-advancedgarage:server:enterShellBucket', function(source)
    local currentBucket = GetPlayerRoutingBucket(source)
    playerOriginalBuckets[source] = currentBucket

    local ped = GetPlayerPed(source)
    local coords = GetEntityCoords(ped)
    local shellData = {
        x = coords.x,
        y = coords.y,
        z = coords.z,
        bucket = currentBucket,
    }
    playerShellData[source] = shellData

    local identifier = GetPlayerIdentifierForShell(source)
    SaveShellDataToDb(identifier, shellData)

    local shellBucket = source + 1000

    SetPlayerRoutingBucket(source, shellBucket)
    SetRoutingBucketPopulationEnabled(shellBucket, false)

    if Config.Debug then
        print('[prism-advancedgarage] Player ' .. source .. ' entered shell bucket: ' .. shellBucket)
    end

    return shellBucket
end)

lib.callback.register('prism-advancedgarage:server:exitShellBucket', function(source)
    local originalBucket = playerOriginalBuckets[source] or 0
    playerOriginalBuckets[source] = nil
    playerShellData[source] = nil

    local identifier = GetPlayerIdentifierForShell(source)
    DeleteShellDataFromDb(identifier)

    SetPlayerRoutingBucket(source, originalBucket)

    if Config.Debug then
        print('[prism-advancedgarage] Player ' .. source .. ' exited to bucket: ' .. originalBucket)
    end

    return originalBucket
end)

lib.callback.register('prism-advancedgarage:server:checkShellRecovery', function(source)
    local identifier = GetPlayerIdentifierForShell(source)

    local shellData = playerShellData[source]
    if not shellData and identifier then
        shellData = GetShellDataFromDb(identifier)
    end

    if shellData then
        local originalBucket = shellData.bucket or 0
        SetPlayerRoutingBucket(source, originalBucket)

        playerOriginalBuckets[source] = nil
        playerShellData[source] = nil
        DeleteShellDataFromDb(identifier)

        if Config.Debug then
            print('[prism-advancedgarage] Player ' .. source .. ' recovered from shell (crash/restart), teleporting to: ' .. shellData.x .. ', ' .. shellData.y .. ', ' .. shellData.z)
        end

        return shellData
    end
    return nil
end)

lib.callback.register('prism-advancedgarage:server:setEntityBucket', function(source, netId)
    local entity = NetworkGetEntityFromNetworkId(netId)
    if not entity or entity == 0 then return false end

    if GetEntityType(entity) ~= 2 then return false end

    local currentBucket = GetPlayerRoutingBucket(source)
    local shellBucket = source + 1000
    if currentBucket ~= shellBucket then return false end

    SetEntityRoutingBucket(entity, shellBucket)

    return true
end)

lib.callback.register('prism-advancedgarage:server:spawnShellVehicle', function(source, data)
    if not data or not data.model or not data.coords then return nil end

    local shellBucket = source + 1000
    local coords = data.coords

    local model = data.model
    local hash
    if type(model) == 'string' then
        local numModel = tonumber(model)
        hash = numModel or joaat(model)
    else
        hash = model
    end

    local vehicle = CreateVehicleServerSetter(hash, 'automobile', coords.x, coords.y, coords.z, coords.w or 0.0)

    if not vehicle or vehicle == 0 then
        vehicle = Citizen.InvokeNative(`CREATE_AUTOMOBILE`, hash, coords.x, coords.y, coords.z, coords.w or 0.0)
    end

    local timeout = 50
    while (not vehicle or not DoesEntityExist(vehicle)) and timeout > 0 do
        Wait(10)
        timeout = timeout - 1
    end

    if vehicle and DoesEntityExist(vehicle) then
        SetEntityRoutingBucket(vehicle, shellBucket)

        if data.plate then
            SetVehicleNumberPlateText(vehicle, data.plate)

            if GiveTemporaryKeys then
                GiveTemporaryKeys(source, data.plate)
            end
        end

        local netId = NetworkGetNetworkIdFromEntity(vehicle)

        if Config.Debug then
            print('[prism-advancedgarage] Spawned shell vehicle with netId: ' .. netId .. ' in bucket: ' .. shellBucket)
        end

        return { netId = netId, entity = vehicle }
    end

    return nil
end)

AddEventHandler('playerDropped', function()
    local source = source
    playerOriginalBuckets[source] = nil
    playerShellData[source] = nil
end)
