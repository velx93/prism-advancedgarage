local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'
local impoundEnabled = Config.Impound and Config.Impound.enabled

local impoundLocationCache = {}
local impoundLocationList = {}

local function BuildImpoundCache()
    if not impoundEnabled then return end
    impoundLocationCache = {}
    impoundLocationList = {}
    for _, loc in ipairs(Config.Impound.Locations or {}) do
        impoundLocationCache[loc.key] = loc
        impoundLocationList[#impoundLocationList + 1] = {
            key = loc.key,
            label = loc.label
        }
    end
end

local allowedJobsSet = {}
local function BuildAllowedJobsCache()
    if not impoundEnabled then return end
    for _, job in ipairs(Config.Impound.allowedJobs or {}) do
        allowedJobsSet[job] = true
    end
end

BuildImpoundCache()
BuildAllowedJobsCache()

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end


local function GetPlateWhereClause()
    return "UPPER(REPLACE(`plate`, ' ', '')) = ?"
end

local function IsPlayerAllowedToImpound(source)
    if not impoundEnabled then return false end

    local player = GetPlayer(source)
    if not player then return false end

    local playerJob = GetPlayerJobServer(player)
    return allowedJobsSet[playerJob] or false
end

local function InitializeImpoundColumns()
    local columns = {
        { name = 'impound_location', definition = 'VARCHAR(100) DEFAULT NULL' },
        { name = 'impound_reason', definition = 'TEXT DEFAULT NULL' },
        { name = 'impound_retrievable', definition = 'TINYINT(1) DEFAULT 1' },
        { name = 'impound_release_time', definition = 'BIGINT DEFAULT NULL' },
        { name = 'impound_cost', definition = 'INT DEFAULT 0' },
        { name = 'impounded_by', definition = 'VARCHAR(100) DEFAULT NULL' },
        { name = 'impounded_at', definition = 'TIMESTAMP NULL DEFAULT NULL' },
    }

    for _, col in ipairs(columns) do
        exports.oxmysql:execute(
            string.format('ALTER TABLE `%s` ADD COLUMN IF NOT EXISTS `%s` %s', tableName, col.name, col.definition)
        )
    end

    print('[prism-advancedgarage] Impound columns initialized on ' .. tableName)
end

AddEventHandler('onResourceStart', function(resource)
    if resource == GetCurrentResourceName() and impoundEnabled then
        InitializeImpoundColumns()
    end
end)

lib.callback.register('prism-advancedgarage:server:getImpoundData', function(source, vehicleNetId, vehicleGarageType)
    if not IsPlayerAllowedToImpound(source) then return nil end

    local plate = ''
    if vehicleNetId then
        local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
        if vehicle and DoesEntityExist(vehicle) then
            plate = GetVehicleNumberPlateText(vehicle)
        end
    end


    local filteredLocations = {}
    local targetType = vehicleGarageType or 'car'

    for _, loc in ipairs(Config.Impound.Locations or {}) do
        local locType = loc.garageType or 'car'
        if locType == targetType then
            filteredLocations[#filteredLocations + 1] = {
                key = loc.key,
                label = loc.label
            }
        end
    end

    return {
        plate = NormalizePlate(plate),
        vehicleNetId = vehicleNetId,
        locations = filteredLocations,
        defaultCost = Config.Impound.defaultCost or 250,
        vehicleGarageType = targetType
    }
end)

lib.callback.register('prism-advancedgarage:server:impoundVehicle', function(source, data)
    if not IsPlayerAllowedToImpound(source) then
        return false, 'not_authorized'
    end

    if not data or not data.plate or not data.location then
        return false, 'invalid_data'
    end

    local impoundLocation = impoundLocationCache[data.location]
    if not impoundLocation then
        return false, 'invalid_location'
    end

    local normalizedPlate = NormalizePlate(data.plate)
    local player = GetPlayer(source)
    local impoundedBy = ''
    if player then
        impoundedBy = isESX and player.identifier or player.PlayerData.citizenid
    end

    if data.vehicleNetId then
        local vehicle = NetworkGetEntityFromNetworkId(data.vehicleNetId)
        if vehicle and DoesEntityExist(vehicle) then
            DeleteEntity(vehicle)
        end
    end

    exports.oxmysql:execute([[
        UPDATE `]] .. tableName .. [[` SET
            `stored` = 1,
            `impound_location` = ?,
            `impound_reason` = ?,
            `impound_retrievable` = ?,
            `impound_release_time` = ?,
            `impound_cost` = ?,
            `impounded_by` = ?,
            `impounded_at` = CURRENT_TIMESTAMP
        WHERE UPPER(REPLACE(`plate`, ' ', '')) = ?
    ]], {
        data.location,
        data.reason or '',
        (data.retrievable == false) and 0 or 1,
        data.releaseTime,
        data.cost or 0,
        impoundedBy,
        normalizedPlate
    })

    return true, 'success'
end)

local impoundedVehiclesQuery = [[
    SELECT * FROM `]] .. tableName .. [[`
    WHERE `impound_location` = ?
    AND `impound_location` IS NOT NULL
    AND `]] .. ownerColumn .. [[` = ?
]]

lib.callback.register('prism-advancedgarage:server:getImpoundedVehicles', function(source, locationKey)
    local location = impoundLocationCache[locationKey]
    if not location then return {} end

    local player = GetPlayer(source)
    if not player then return {} end

    local identifier = isESX and player.identifier or player.PlayerData.citizenid
    local impoundedVehicles = exports.oxmysql:executeSync(impoundedVehiclesQuery, { locationKey, identifier })

    if not impoundedVehicles then return {} end

    local vehicles = {}
    local currentTime = os.time() * 1000

    for i = 1, #impoundedVehicles do
        local row = impoundedVehicles[i]
        local releaseTime = row.impound_release_time or 0
        local isRetrievable = row.impound_retrievable ~= 0
        local canRetrieve = isRetrievable and (currentTime >= releaseTime)

        local vehicleData = {}
        local model = nil
        local vehicleName = nil

        if isESX then

            if row.vehicle then
                local decoded = json.decode(row.vehicle)
                if decoded and type(decoded) == 'table' then
                    vehicleData = decoded
                    model = vehicleData.model
                    vehicleName = vehicleData.model
                end
            end
        else

            model = row.hash
            vehicleName = row.vehicle or row.hash
            if row.mods then
                local decoded = json.decode(row.mods)
                if decoded and type(decoded) == 'table' then
                    vehicleData = decoded
                end
            end
        end

        model = model or 'unknown'
        vehicleName = vehicleName or model

        vehicles[#vehicles + 1] = {
            plate = row.plate,
            model = model,
            vehicleName = vehicleName,
            label = GetVehicleLabelFromModel(vehicleName),
            impoundReason = row.impound_reason,
            impoundCost = row.impound_cost or 0,
            impoundLocation = row.impound_location,
            impoundLocationLabel = location.label,
            releaseTime = releaseTime,
            canRetrieve = canRetrieve,
            retrievable = isRetrievable,
            isImpounded = true,
            garageName = location.label,
            garageType = location.garageType or 'car',
            isStored = true,
            fuel = vehicleData.fuelLevel or row.fuel or 100,
            engine = vehicleData.engineHealth or row.engine or 1000,
            body = vehicleData.bodyHealth or row.body or 1000,
        }
    end

    return vehicles
end)

local retrieveQuery = [[
    SELECT * FROM `]] .. tableName .. [[`
    WHERE UPPER(REPLACE(`plate`, ' ', '')) = ?
    AND `impound_location` IS NOT NULL
    AND `]] .. ownerColumn .. [[` = ?
    LIMIT 1
]]

local clearImpoundQuery = [[
    UPDATE `]] .. tableName .. [[` SET
        `stored` = 0,
        `impound_location` = NULL,
        `impound_reason` = NULL,
        `impound_retrievable` = 1,
        `impound_release_time` = NULL,
        `impound_cost` = 0,
        `impounded_by` = NULL,
        `impounded_at` = NULL
    WHERE UPPER(REPLACE(`plate`, ' ', '')) = ?
]]

lib.callback.register('prism-advancedgarage:server:retrieveImpoundedVehicle', function(source, plate, locationKey)
    local player = GetPlayer(source)
    if not player then return false, 'no_player' end

    local normalizedPlate = NormalizePlate(plate)
    local identifier = isESX and player.identifier or player.PlayerData.citizenid

    local result = exports.oxmysql:executeSync(retrieveQuery, { normalizedPlate, identifier })

    if not result or #result == 0 then
        return false, 'not_found'
    end

    local vehicleRow = result[1]
    local currentTime = os.time() * 1000
    local releaseTime = vehicleRow.impound_release_time or 0
    local playerIsPolice = IsPlayerAllowedToImpound(source)

    if not playerIsPolice then
        if vehicleRow.impound_retrievable == 0 then
            return false, 'not_retrievable'
        end
        if currentTime < releaseTime then
            return false, 'time_not_passed'
        end
    end

    local location = impoundLocationCache[locationKey]
    if not location or not location.spawnCoords then
        return false, 'no_spawn_point'
    end

    local vehicleData = {}
    local mods = {}
    local model = nil

    if vehicleRow.vehicle then
        local decoded = json.decode(vehicleRow.vehicle)
        if decoded and type(decoded) == 'table' then
            vehicleData = decoded
            model = vehicleData.model
        else
            model = vehicleRow.vehicle
        end
    end

    if not model and isQB then
        model = vehicleRow.hash
    end

    if vehicleRow.mods then
        mods = json.decode(vehicleRow.mods) or {}
    end

    if not model then
        return false, 'invalid_vehicle'
    end

    local originalCost = vehicleRow.impound_cost or 0
    local cost = originalCost
    local insuranceClaim = nil

    if cost > 0 and not playerIsPolice and IsInsuranceEnabled and IsInsuranceEnabled() then
        local hasInsurance, claimInfo, reducedCost = lib.callback.await('prism-advancedgarage:server:getInsuranceCoverage', false, normalizedPlate, 'impound', cost)
        if hasInsurance and claimInfo then
            cost = reducedCost
            insuranceClaim = claimInfo
        end
    end

    if cost > 0 and not playerIsPolice then
        if not HasMoney(player, cost) then
            return false, 'not_enough_money'
        end
    end

    local spawnCoords = location.spawnCoords


    local vehicleType = 'automobile'
    if location.garageType == 'boat' then
        vehicleType = 'boat'
    elseif location.garageType == 'air' then
        vehicleType = 'heli'
    end

    local spawnedVehicle, netId = SpawnVehicleServer(model, vector3(spawnCoords.x, spawnCoords.y, spawnCoords.z), spawnCoords.w or 0.0, vehicleType, source)

    if not spawnedVehicle or not netId then
        return false, 'spawn_failed'
    end

    if cost > 0 and not playerIsPolice then
        RemoveMoney(player, cost)
    end

    if insuranceClaim and FileInsuranceClaim then
        FileInsuranceClaim(source, normalizedPlate, 'impound', originalCost)
    end

    exports.oxmysql:execute(clearImpoundQuery, { normalizedPlate })

    SetVehicleNumberPlateText(spawnedVehicle, normalizedPlate)

    if GiveTemporaryKeys then
        GiveTemporaryKeys(source, normalizedPlate)
    end

    return true, {
        netId = netId,
        mods = mods,
        cost = cost,
        originalCost = originalCost,
        insuranceUsed = insuranceClaim ~= nil,
        insuranceClaim = insuranceClaim
    }
end)

lib.callback.register('prism-advancedgarage:server:isPlayerAllowedToImpound', function(source)
    return IsPlayerAllowedToImpound(source)
end)

local returnToGarageQuery = 'SELECT `plate`, `garage_name` FROM `' .. tableName .. '` WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ? AND `impound_location` IS NOT NULL LIMIT 1'

lib.callback.register('prism-advancedgarage:server:returnImpoundedToGarage', function(source, plate)
    if not IsPlayerAllowedToImpound(source) then
        return false, 'not_authorized'
    end

    local normalizedPlate = NormalizePlate(plate)
    local result = exports.oxmysql:singleSync(returnToGarageQuery, { normalizedPlate })

    if not result then
        return false, 'not_found'
    end

    exports.oxmysql:execute(clearImpoundQuery:gsub('`stored` = 0', '`stored` = 1'), { normalizedPlate })

    return true, { garageName = result.garage_name }
end)

local ownershipQuery = 'SELECT `' .. ownerColumn .. '`, `plate` FROM `' .. tableName .. '` WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ? LIMIT 1'

lib.callback.register('prism-advancedgarage:server:checkVehicleOwnership', function(source, plate)
    if not IsPlayerAllowedToImpound(source) then
        return false, nil
    end

    local normalizedPlate = NormalizePlate(plate)
    local result = exports.oxmysql:singleSync(ownershipQuery, { normalizedPlate })

    if result then

        return true, { owner = result[ownerColumn], dbPlate = result.plate }
    end

    return false, nil
end)

lib.callback.register('prism-advancedgarage:server:deleteUnownedVehicle', function(source, vehicleNetId)
    if not IsPlayerAllowedToImpound(source) then
        return false
    end

    if not vehicleNetId then return false end

    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if vehicle and DoesEntityExist(vehicle) then
        DeleteEntity(vehicle)
        return true
    end

    return false
end)

if impoundEnabled then
    for i, location in ipairs(Config.Impound.Locations) do
        if location.showBlip then
            CreateThread(function()
                Wait(1000)
            end)
        end
    end
end

exports('IsPlayerAllowedToImpound', IsPlayerAllowedToImpound)
exports('GetImpoundLocations', function() return impoundLocationList end)
