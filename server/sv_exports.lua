local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end

local plateCompare = "UPPER(REPLACE(`plate`, ' ', ''))"

local function IsVehicleImpounded(plate)
    if not plate then return false, nil end

    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT `impound_location`, `impound_reason`, `impound_cost`, `impound_retrievable`, `impound_release_time`, `impounded_by`, `impounded_at` FROM `' .. tableName .. '` WHERE ' .. plateCompare .. ' = ? AND `impound_location` IS NOT NULL LIMIT 1'

    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    if result and result.impound_location then
        local currentTime = os.time() * 1000
        local releaseTime = result.impound_release_time or 0
        local canRetrieve = result.impound_retrievable ~= 0 and (currentTime >= releaseTime)

        return true, {
            location = result.impound_location,
            reason = result.impound_reason,
            cost = result.impound_cost or 0,
            retrievable = result.impound_retrievable ~= 0,
            releaseTime = releaseTime,
            canRetrieve = canRetrieve,
            impoundedBy = result.impounded_by,
            impoundedAt = result.impounded_at
        }
    end

    return false, nil
end
exports('IsVehicleImpounded', IsVehicleImpounded)

local function IsVehicleInGarage(plate)
    if not plate then return false, nil end

    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT `stored`, `garage_name` FROM `' .. tableName .. '` WHERE ' .. plateCompare .. ' = ? LIMIT 1'

    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    if result then
        local isStored = result.stored == 1 or result.stored == true
        return isStored, result.garage_name
    end

    return false, nil
end
exports('IsVehicleInGarage', IsVehicleInGarage)

local function IsVehicleParkedInSpot(plate)
    if not plate then return false, nil end

    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT * FROM `parking_spots` WHERE `parked_vehicle` = ? LIMIT 1'

    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    if result then
        return true, {
            spotId = result.spot_id,
            locationKey = result.location_key,
            spotType = result.spot_type,
            expiresAt = result.expires_at,
            ownerId = result.owner_id
        }
    end

    return false, nil
end
exports('IsVehicleParkedInSpot', IsVehicleParkedInSpot)

local function GetVehicleStatus(plate)
    if not plate then return { exists = false } end

    local normalizedPlate = NormalizePlate(plate)

    local query = 'SELECT `' .. ownerColumn .. '`, `stored`, `garage_name`, `garage_type`, `impound_location` FROM `' .. tableName .. '` WHERE ' .. plateCompare .. ' = ? LIMIT 1'
    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    if not result then
        return { exists = false }
    end

    local isImpounded, impoundData = IsVehicleImpounded(plate)
    local isParked, parkingData = IsVehicleParkedInSpot(plate)
    local isStored = result.stored == 1 or result.stored == true

    local isSpawned = false
    local vehicles = GetAllVehicles()
    for i = 1, #vehicles do
        local veh = vehicles[i]
        if DoesEntityExist(veh) then
            local vehPlate = GetVehicleNumberPlateText(veh)
            if vehPlate and NormalizePlate(vehPlate) == normalizedPlate then
                isSpawned = true
                break
            end
        end
    end

    return {
        exists = true,
        plate = normalizedPlate,
        owner = result[ownerColumn],
        isStored = isStored,
        isSpawned = isSpawned,
        garageName = result.garage_name,
        garageType = result.garage_type,
        isImpounded = isImpounded,
        impoundData = impoundData,
        isParked = isParked,
        parkingData = parkingData
    }
end
exports('GetVehicleStatus', GetVehicleStatus)

local function GetGarageInfo(garageKey)
    if not garageKey then return nil end
    return GetGarageData(garageKey)
end
exports('GetGarageInfo', GetGarageInfo)

local function GetAllGarages()
    return GetGarages()
end
exports('GetAllGarages', GetAllGarages)

local function GetPlayerVehicles(identifier, garageType)
    if not identifier then return {} end

    local query
    local params

    if garageType then
        query = 'SELECT * FROM `' .. tableName .. '` WHERE `' .. ownerColumn .. '` = ? AND `garage_type` = ?'
        params = { identifier, garageType }
    else
        query = 'SELECT * FROM `' .. tableName .. '` WHERE `' .. ownerColumn .. '` = ?'
        params = { identifier }
    end

    local result = exports.oxmysql:executeSync(query, params)
    return result or {}
end
exports('GetPlayerVehicles', GetPlayerVehicles)

local function GetVehiclesInGarage(garageKey)
    if not garageKey then return {} end

    local query = 'SELECT * FROM `' .. tableName .. '` WHERE `garage_name` = ? AND `stored` = 1'
    local result = exports.oxmysql:executeSync(query, { garageKey })

    return result or {}
end
exports('GetVehiclesInGarage', GetVehiclesInGarage)

local function IsPlayerInsideGarage(source)
    if not source then return false end

    local bucket = GetPlayerRoutingBucket(source)
    return bucket >= 1000
end
exports('IsPlayerInsideGarage', IsPlayerInsideGarage)

local function GetPlayerGarageShellData(source)
    if not source then return nil end

    local bucket = GetPlayerRoutingBucket(source)
    if bucket < 1000 then return nil end

    return {
        bucket = bucket,
        originalBucket = bucket - 1000
    }
end
exports('GetPlayerGarageShellData', GetPlayerGarageShellData)

local function SetVehicleStoredState(plate, garageKey, stored)
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)
    local query
    local params

    if garageKey then
        query = 'UPDATE `' .. tableName .. '` SET `stored` = ?, `garage_name` = ? WHERE ' .. plateCompare .. ' = ?'
        params = { stored and 1 or 0, garageKey, normalizedPlate }
    else
        query = 'UPDATE `' .. tableName .. '` SET `stored` = ? WHERE ' .. plateCompare .. ' = ?'
        params = { stored and 1 or 0, normalizedPlate }
    end

    local affectedRows = exports.oxmysql:updateSync(query, params)
    return affectedRows > 0
end
exports('SetVehicleStoredState', SetVehicleStoredState)

local function TransferVehicleOwnership(plate, newOwnerIdentifier, deleteSpawned)
    if not plate or not newOwnerIdentifier then return false end

    local normalizedPlate = NormalizePlate(plate)

    if deleteSpawned then
        local vehicles = GetAllVehicles()
        for i = 1, #vehicles do
            local veh = vehicles[i]
            if DoesEntityExist(veh) then
                local vehPlate = GetVehicleNumberPlateText(veh)
                if vehPlate and NormalizePlate(vehPlate) == normalizedPlate then
                    DeleteEntity(veh)
                    break
                end
            end
        end
    end

    local query = 'UPDATE `' .. tableName .. '` SET `' .. ownerColumn .. '` = ?, `stored` = 1 WHERE ' .. plateCompare .. ' = ?'
    local affectedRows = exports.oxmysql:updateSync(query, { newOwnerIdentifier, normalizedPlate })

    return affectedRows > 0
end
exports('TransferVehicleOwnership', TransferVehicleOwnership)

local function ImpoundVehicle(plate, locationKey, reason, cost, retrievable, releaseTime, impoundedBy, deleteVehicle)
    if not plate or not locationKey then return false end

    local normalizedPlate = NormalizePlate(plate)

    if deleteVehicle then
        local vehicles = GetAllVehicles()
        for i = 1, #vehicles do
            local veh = vehicles[i]
            if DoesEntityExist(veh) then
                local vehPlate = GetVehicleNumberPlateText(veh)
                if vehPlate and NormalizePlate(vehPlate) == normalizedPlate then
                    DeleteEntity(veh)
                    break
                end
            end
        end
    end

    local query = [[
        UPDATE `]] .. tableName .. [[` SET
            `stored` = 1,
            `impound_location` = ?,
            `impound_reason` = ?,
            `impound_retrievable` = ?,
            `impound_release_time` = ?,
            `impound_cost` = ?,
            `impounded_by` = ?,
            `impounded_at` = CURRENT_TIMESTAMP
        WHERE ]] .. plateCompare .. [[ = ?
    ]]

    local affectedRows = exports.oxmysql:updateSync(query, {
        locationKey,
        reason or '',
        (retrievable == false) and 0 or 1,
        releaseTime,
        cost or 0,
        impoundedBy or '',
        normalizedPlate
    })

    return affectedRows > 0
end
exports('ImpoundVehicle', ImpoundVehicle)

local function ReleaseFromImpound(plate)
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)

    local query = [[
        UPDATE `]] .. tableName .. [[` SET
            `impound_location` = NULL,
            `impound_reason` = NULL,
            `impound_retrievable` = 1,
            `impound_release_time` = NULL,
            `impound_cost` = 0,
            `impounded_by` = NULL,
            `impounded_at` = NULL
        WHERE ]] .. plateCompare .. [[ = ?
    ]]

    local affectedRows = exports.oxmysql:updateSync(query, { normalizedPlate })
    return affectedRows > 0
end
exports('ReleaseFromImpound', ReleaseFromImpound)

local function GetVehicleOwner(plate)
    if not plate then return nil end

    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT `' .. ownerColumn .. '` FROM `' .. tableName .. '` WHERE ' .. plateCompare .. ' = ? LIMIT 1'

    local result = exports.oxmysql:scalarSync(query, { normalizedPlate })
    return result
end
exports('GetVehicleOwner', GetVehicleOwner)

local function DoesPlayerOwnVehicle(identifier, plate)
    if not identifier or not plate then return false end

    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT 1 FROM `' .. tableName .. '` WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ? LIMIT 1'

    local result = exports.oxmysql:scalarSync(query, { identifier, normalizedPlate })
    return result ~= nil
end
exports('DoesPlayerOwnVehicle', DoesPlayerOwnVehicle)

local function GetVehicleData(plate)
    if not plate then return nil end

    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT * FROM `' .. tableName .. '` WHERE ' .. plateCompare .. ' = ? LIMIT 1'

    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    if result then
        local modsField = isESX and 'vehicle' or 'mods'
        local mods = result[modsField]
        if type(mods) == 'string' then
            result.parsedMods = json.decode(mods)
        else
            result.parsedMods = mods
        end
    end

    return result
end
exports('GetVehicleData', GetVehicleData)

local function FindSpawnedVehicle(plate)
    if not plate then return nil end

    local normalizedPlate = NormalizePlate(plate)
    local vehicles = GetAllVehicles()

    for i = 1, #vehicles do
        local veh = vehicles[i]
        if DoesEntityExist(veh) then
            local vehPlate = GetVehicleNumberPlateText(veh)
            if vehPlate and NormalizePlate(vehPlate) == normalizedPlate then
                return veh
            end
        end
    end

    return nil
end
exports('FindSpawnedVehicle', FindSpawnedVehicle)

local function DeleteSpawnedVehicle(plate)
    local vehicle = FindSpawnedVehicle(plate)
    if vehicle then
        DeleteEntity(vehicle)
        return true
    end
    return false
end
exports('DeleteSpawnedVehicle', DeleteSpawnedVehicle)

local function GenerateUniquePlate(prefix)
    prefix = prefix and string.sub(string.upper(prefix), 1, 4) or ''
    local maxAttempts = 100
    local chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'

    for _ = 1, maxAttempts do
        local plate = prefix
        local remainingLength = 8 - #prefix

        for _ = 1, remainingLength do
            local randIndex = math.random(1, #chars)
            plate = plate .. string.sub(chars, randIndex, randIndex)
        end

        local exists = exports.oxmysql:scalarSync(
            'SELECT 1 FROM `' .. tableName .. '` WHERE ' .. plateCompare .. ' = ? LIMIT 1',
            { NormalizePlate(plate) }
        )

        if not exists then
            return plate
        end
    end

    local fallback = prefix .. tostring(os.time()):sub(-8 + #prefix)
    return string.sub(fallback, 1, 8)
end
exports('GenerateUniquePlate', GenerateUniquePlate)

lib.callback.register('prism-advancedgarage:client:isVehicleImpounded', function(source, plate)
    return IsVehicleImpounded(plate)
end)

lib.callback.register('prism-advancedgarage:client:isVehicleInGarage', function(source, plate)
    return IsVehicleInGarage(plate)
end)

lib.callback.register('prism-advancedgarage:client:getVehicleStatus', function(source, plate)
    return GetVehicleStatus(plate)
end)

print('[prism-advancedgarage] Server exports loaded')
