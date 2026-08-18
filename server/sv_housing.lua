local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'
local plateCompare = "UPPER(REPLACE(`plate`, ' ', ''))"

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end

local function GetHouseGarageKey(houseId)
    return 'house_' .. tostring(houseId)
end

lib.callback.register('prism-advancedgarage:server:getHouseGarageData', function(source, houseId, garageType, label, spawnCoords)
    if not houseId then return nil end

    local Player = GetPlayer(source)
    if not Player then return nil end

    garageType = garageType or 'car'
    local garageKey = GetHouseGarageKey(houseId)

    local identifier = isQB and Player.PlayerData.citizenid or Player.identifier
    local vehicles = {}

    if isESX then
        local query = [[
            SELECT `plate`, `vehicle`, `nickname`, `fav`, `garage_name`
            FROM `owned_vehicles`
            WHERE `owner` = ? AND `stored` = 1 AND `garage_name` = ? AND `garage_type` = ?
        ]]
        local result = exports.oxmysql:executeSync(query, { identifier, garageKey, garageType })
        result = result or {}

        for i = 1, #result do
            local v = result[i]
            local vehData = type(v.vehicle) == 'string' and json.decode(v.vehicle) or v.vehicle or {}
            vehicles[i] = {
                identifier = v.plate,
                plate = v.plate,
                model = vehData.model,
                vehicleName = vehData.model,
                nickname = v.nickname,
                isFavorite = v.fav == 1,
                garageName = v.garage_name,
                garageType = garageType,
                isStored = true,
                fuel = vehData.fuelLevel or 100,
                engine = vehData.engineHealth or 1000,
                body = vehData.bodyHealth or 1000,
            }
        end
    else
        local query = [[
            SELECT `plate`, `hash`, `vehicle`, `mods`, `nickname`, `fav`, `garage_name`, `fuel`, `engine`, `body`
            FROM `player_vehicles`
            WHERE `citizenid` = ? AND `stored` = 1 AND `garage_name` = ? AND `garage_type` = ?
        ]]
        local result = exports.oxmysql:executeSync(query, { identifier, garageKey, garageType })
        result = result or {}

        for i = 1, #result do
            local v = result[i]
            vehicles[i] = {
                identifier = v.plate,
                plate = v.plate,
                model = v.hash,
                vehicleName = v.vehicle,
                nickname = v.nickname,
                isFavorite = v.fav == 1,
                garageName = v.garage_name,
                garageType = garageType,
                isStored = true,
                fuel = v.fuel or 100,
                engine = v.engine or 1000,
                body = v.body or 1000,
            }
        end
    end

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

    local garageLabel = label or 'House Garage'

    return {
        vehicles = vehicles,
        currentGarage = {
            key = garageKey,
            label = garageLabel,
            garageType = garageType,
        },
        houseId = houseId,
        spawnCoords = spawnCoords,
        name = GetPlayerName(Player),
        vehicleImageLocation = Config.VehicleImageLocation,
        garages = {
            { id = garageKey, label = garageLabel, garageType = garageType }
        },
        uniqueGarages = true,
        fees = Config.Fees,
        playerTransferEnabled = false,
        insuranceEnabled = Config.Insurance and Config.Insurance.enabled or false,
        insuranceTiers = insuranceTiers,
        useVehicleImages = Config.UseVehicleImages ~= false,
        isHouseGarage = true,
    }
end)

lib.callback.register('prism-advancedgarage:server:saveVehicleInHouseGarage', function(source, houseId, vehicleNetId, vehProps, vehicleGarageType, garageType)
    if not houseId then return false, 'invalid_house' end

    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    local entity = NetworkGetEntityFromNetworkId(vehicleNetId)
    if not entity or entity == 0 then return false, 'no_vehicle' end

    garageType = garageType or 'car'

    if vehicleGarageType ~= garageType then
        return false, 'not_allowed_model'
    end

    local identifier = isQB and Player.PlayerData.citizenid or Player.identifier
    local plate = vehProps.plate or GetVehicleNumberPlateText(entity)
    local normalizedPlate = NormalizePlate(plate)
    local garageKey = GetHouseGarageKey(houseId)

    local query, params
    if isESX then
        query = 'UPDATE `owned_vehicles` SET `stored` = 1, `garage_name` = ?, `vehicle` = ?, `garage_type` = ? WHERE `owner` = ? AND ' .. plateCompare .. ' = ?'
        params = { garageKey, json.encode(vehProps), garageType, identifier, normalizedPlate }
    else
        query = 'UPDATE `player_vehicles` SET `stored` = 1, `garage_name` = ?, `mods` = ?, `garage_type` = ?, `fuel` = ?, `engine` = ?, `body` = ? WHERE `citizenid` = ? AND ' .. plateCompare .. ' = ?'
        params = { garageKey, json.encode(vehProps), garageType, vehProps.fuelLevel or 100, vehProps.engineHealth or 1000, vehProps.bodyHealth or 1000, identifier, normalizedPlate }
    end

    local affectedRows = exports.oxmysql:updateSync(query, params)
    if affectedRows > 0 then
        return true, 'saved', vehicleNetId
    end
    return false, 'not_owner'
end)

lib.callback.register('prism-advancedgarage:server:spawnHouseVehicle', function(source, vehicle, houseId, spawnCoords)
    local Player = GetPlayer(source)
    if not Player then return false, 'no_player' end

    if not houseId or not spawnCoords then return false, 'invalid_data' end

    local garageKey = GetHouseGarageKey(houseId)

    if vehicle.garageName ~= garageKey then
        return false, 'wrong_garage'
    end

    local identifier = isQB and Player.PlayerData.citizenid or Player.identifier
    local normalizedPlate = NormalizePlate(vehicle.plate)
    local modsField = isESX and 'vehicle' or 'mods'

    local checkQuery = string.format('SELECT `stored`, `%s` as mods FROM `%s` WHERE `%s` = ? AND %s = ? LIMIT 1', modsField, tableName, ownerColumn, plateCompare)
    local result = exports.oxmysql:singleSync(checkQuery, { identifier, normalizedPlate })

    if not result then return false, 'not_owner' end
    if result.stored == 0 or result.stored == false then return false, 'not_stored' end

    local mods = type(result.mods) == 'string' and json.decode(result.mods) or result.mods

    local vehicleType = 'automobile'
    if vehicle.garageType == 'boat' then
        vehicleType = 'boat'
    elseif vehicle.garageType == 'air' then
        vehicleType = 'heli'
    end

    local spawnedVehicle, netId = SpawnVehicleServer(vehicle.model, vector3(spawnCoords.x, spawnCoords.y, spawnCoords.z), spawnCoords.w or 0.0, vehicleType, source)

    if spawnedVehicle and netId then
        SetVehicleNumberPlateText(spawnedVehicle, vehicle.plate)

        local updateQuery = string.format('UPDATE `%s` SET `stored` = 0 WHERE `%s` = ? AND %s = ?', tableName, ownerColumn, plateCompare)
        exports.oxmysql:execute(updateQuery, { identifier, normalizedPlate })

        if GiveTemporaryKeys then
            GiveTemporaryKeys(source, vehicle.plate)
        end

        return true, { netId = netId, mods = mods, plate = vehicle.plate }
    end

    return false, 'spawn_failed'
end)
