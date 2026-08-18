local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'

local impoundEnabled = Config.Impound and Config.Impound.enabled
local impoundLocationCache = {}

local function BuildImpoundLocationCache()
    if not impoundEnabled then return end
    for _, loc in ipairs(Config.Impound.Locations or {}) do
        impoundLocationCache[loc.key] = loc.label
    end
end
BuildImpoundLocationCache()

local jobVehiclePrefixes = {}
local function BuildJobVehicleCache()
    if not Config.JobGarages or not Config.JobGarages.enabled or not Config.JobGarages.Vehicles then
        return
    end
    for _, vehicles in pairs(Config.JobGarages.Vehicles) do
        for _, veh in ipairs(vehicles) do
            local prefix = string.upper(string.gsub(veh.plate or '', '%s+', ''))
            if prefix ~= '' then
                jobVehiclePrefixes[prefix] = true
            end
        end
    end
end
BuildJobVehicleCache()

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end


local plateCompare = "UPPER(REPLACE(`plate`, ' ', ''))"

local function IsJobVehicle(plate)
    if not Config.JobGarages or not Config.JobGarages.enabled then
        return false
    end

    local normalizedPlate = NormalizePlate(plate)
    for prefix in pairs(jobVehiclePrefixes) do
        if string.sub(normalizedPlate, 1, #prefix) == prefix then
            return true
        end
    end

    return false
end

local function GetImpoundDataFromRow(row)
    if not impoundEnabled then return nil end
    if not row.impound_location or row.impound_location == '' then return nil end

    local currentTime = os.time() * 1000
    local releaseTime = row.impound_release_time or 0
    local isRetrievable = row.impound_retrievable ~= 0
    local canRetrieve = isRetrievable and (currentTime >= releaseTime)

    return {
        isImpounded = true,
        impoundReason = row.impound_reason,
        impoundCost = row.impound_cost or 0,
        impoundLocation = row.impound_location,
        impoundLocationLabel = impoundLocationCache[row.impound_location],
        impoundedBy = row.impounded_by,
        impoundedAt = row.impounded_at,
        releaseTime = releaseTime,
        retrievable = isRetrievable,
        canRetrieve = canRetrieve
    }
end

local vehicleQueryESX = [[
    SELECT ov.`plate`, ov.`vehicle`, ov.`garage_type`, ov.`garage_name`, ov.`fav`, ov.`nickname`, ov.`stored`,
           ov.`impound_location`, ov.`impound_reason`, ov.`impound_retrievable`, ov.`impound_release_time`,
           ov.`impound_cost`, ov.`impounded_by`, ov.`impounded_at`,
           ov.`insurance_type`, ov.`insurance_expires`,
           pv.`location_key` AS `parking_location`, pv.`spot_id` AS `parking_spot`
    FROM `owned_vehicles` ov
    LEFT JOIN `parking_vehicles` pv ON TRIM(ov.`plate`) = TRIM(pv.`plate`) AND (pv.`expires_at` IS NULL OR pv.`expires_at` > NOW())
    WHERE ov.`owner` = ? AND (ov.`garage_type` = ? OR (ov.`garage_type` IS NULL AND ? = 'car'))
]]

local vehicleQueryQB = [[
    SELECT pv_main.`plate`, pv_main.`hash`, pv_main.`vehicle`, pv_main.`garage_type`, pv_main.`garage_name`,
           pv_main.`fav`, pv_main.`nickname`, pv_main.`stored`, pv_main.`fuel`, pv_main.`engine`, pv_main.`body`,
           pv_main.`last_used`, pv_main.`impound_location`, pv_main.`impound_reason`,
           pv_main.`impound_retrievable`, pv_main.`impound_release_time`, pv_main.`impound_cost`,
           pv_main.`impounded_by`, pv_main.`impounded_at`,
           pv_main.`insurance_type`, pv_main.`insurance_expires`,
           parking.`location_key` AS `parking_location`, parking.`spot_id` AS `parking_spot`
    FROM `player_vehicles` pv_main
    LEFT JOIN `parking_vehicles` parking ON BINARY UPPER(REPLACE(pv_main.`plate`, ' ', '')) = BINARY UPPER(REPLACE(parking.`plate`, ' ', '')) AND (parking.`expires_at` IS NULL OR parking.`expires_at` > NOW())
    WHERE pv_main.`citizenid` = ? AND (pv_main.`garage_type` = ? OR (pv_main.`garage_type` IS NULL AND ? = 'car'))
]]

local vehicleDataCache = {}
local vehicleCacheTTL = 10

local function GetCachedVehicleData(identifier, garageType)
    local key = identifier .. '_' .. garageType
    local cached = vehicleDataCache[key]
    if cached and (os.time() - cached.time) < vehicleCacheTTL then
        return cached.data
    end
    return nil
end

local function SetCachedVehicleData(identifier, garageType, data)
    local key = identifier .. '_' .. garageType
    vehicleDataCache[key] = { data = data, time = os.time() }
end

function InvalidateVehicleCache(identifier, garageType)
    if identifier and garageType then
        vehicleDataCache[identifier .. '_' .. garageType] = nil
    elseif identifier then
        for key in pairs(vehicleDataCache) do
            if string.find(key, identifier, 1, true) == 1 then
                vehicleDataCache[key] = nil
            end
        end
    end
end

function GetAllVehicleDatas(src, garageType)
    local Player = GetPlayer(src)
    if not Player then return {} end

    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid

    local cached = GetCachedVehicleData(identifier, garageType)
    if cached then return cached end

    local vehicles = {}

    local query = isESX and vehicleQueryESX or vehicleQueryQB
    local result = exports.oxmysql:executeSync(query, { identifier, garageType, garageType })

    if not result then return vehicles end

    for i = 1, #result do
        local v = result[i]
        local vehicleEntry

        local isParked = v.parking_location ~= nil and v.parking_location ~= ''

        if isParked then
            goto continue
        end

        if isESX then
            local vehData = type(v.vehicle) == 'string' and json.decode(v.vehicle) or v.vehicle or {}
            vehicleEntry = {
                identifier = identifier,
                plate = v.plate,
                model = vehData.model,
                vehicleName = vehData.model,
                garageType = v.garage_type,
                garageName = v.garage_name,
                isFav = v.fav,
                nickName = v.nickname or "",
                isStored = v.stored,
                fuel = vehData.fuelLevel or 0,
                engine = vehData.engineHealth or 0,
                body = vehData.bodyHealth or 0,
                isParked = isParked,
                parkingLocation = v.parking_location,
                parkingSpot = v.parking_spot,
            }
        else
            vehicleEntry = {
                identifier = identifier,
                plate = v.plate,
                model = v.hash,
                garageType = v.garage_type,
                garageName = v.garage_name,
                isFav = v.fav,
                nickName = v.nickname or "",
                isStored = v.stored,
                fuel = v.fuel or 0,
                engine = v.engine or 0,
                body = v.body or 0,
                vehicleName = v.vehicle,
                last_used = v.last_used or "",
                isParked = isParked,
                parkingLocation = v.parking_location,
                parkingSpot = v.parking_spot,
            }
        end

        local impoundData = GetImpoundDataFromRow(v)
        if impoundData then
            for key, value in pairs(impoundData) do
                vehicleEntry[key] = value
            end
        end

        if v.insurance_type and v.insurance_expires then
            local isExpired = true
            local expiresFormatted = ''
            local expiresTimestamp = nil
            local expiresVal = v.insurance_expires

            if type(expiresVal) == 'number' then
                if expiresVal > 9999999999 then
                    expiresTimestamp = math.floor(expiresVal / 1000)
                else
                    expiresTimestamp = math.floor(expiresVal)
                end
            elseif type(expiresVal) == 'string' then
                local year, month, day, hour, min, sec = string.match(expiresVal, "(%d+)-(%d+)-(%d+) (%d+):(%d+):(%d+)")
                if not year then
                    year, month, day = string.match(expiresVal, "(%d+)-(%d+)-(%d+)")
                end
                if year then
                    expiresTimestamp = os.time({
                        year = tonumber(year),
                        month = tonumber(month),
                        day = tonumber(day),
                        hour = tonumber(hour) or 0,
                        min = tonumber(min) or 0,
                        sec = tonumber(sec) or 0
                    })
                end
            end

            if expiresTimestamp then
                isExpired = os.time() > expiresTimestamp
                expiresFormatted = os.date('%d-%m-%Y', expiresTimestamp)
            end

            if not isExpired and expiresTimestamp then
                local tier = Config.Insurance and Config.Insurance.tiers and Config.Insurance.tiers[v.insurance_type]
                vehicleEntry.insurance = {
                    type = v.insurance_type,
                    label = tier and tier.label or v.insurance_type,
                    expires = expiresFormatted,
                    color = tier and tier.color or '#9CA3AF',
                    coverage = tier and tier.impoundCoverage or 0
                }
            end
        end

        vehicles[#vehicles + 1] = vehicleEntry

        ::continue::
    end

    SetCachedVehicleData(identifier, garageType, vehicles)
    return vehicles
end

local function IsVehicleTypeAllowedInGarage(garageType, vehicleGarageType)
    if not vehicleGarageType then
        if Config.Debug then
            print('[prism-advancedgarage] IsVehicleTypeAllowedInGarage: No vehicle type provided, defaulting to car')
        end
        return garageType == 'car'
    end

    if Config.Debug then
        print('[prism-advancedgarage] IsVehicleTypeAllowedInGarage: garageType=' .. tostring(garageType) .. ', vehicleGarageType=' .. tostring(vehicleGarageType))
    end

    return garageType == vehicleGarageType
end

function SaveVehicleInGarage(Player, garageData, entity, vehProps, vehicleGarageType)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid
    local plate = vehProps.plate or GetVehicleNumberPlateText(entity)

    if IsJobVehicle(plate) then
        return false, 'job_vehicle'
    end

    if not IsVehicleTypeAllowedInGarage(garageData.garageType, vehicleGarageType) then
        return false, 'not_allowed_model'
    end

    local normalizedPlate = NormalizePlate(plate)
    local query, params
    if isESX then
        query = 'UPDATE `owned_vehicles` SET `stored` = 1, `garage_name` = ?, `vehicle` = ?, `garage_type` = ? WHERE `owner` = ? AND ' .. plateCompare .. ' = ?'
        params = { garageData.key, json.encode(vehProps), garageData.garageType, identifier, normalizedPlate }
    else
        query = 'UPDATE `player_vehicles` SET `stored` = 1, `garage_name` = ?, `mods` = ?, `garage_type` = ?, `fuel` = ?, `engine` = ?, `body` = ? WHERE `citizenid` = ? AND ' .. plateCompare .. ' = ?'
        params = { garageData.key, json.encode(vehProps), garageData.garageType, vehProps.fuelLevel or 100, vehProps.engineHealth or 1000, vehProps.bodyHealth or 1000, identifier, normalizedPlate }
    end

    local affectedRows = exports.oxmysql:updateSync(query, params)
    if affectedRows > 0 then
        InvalidateVehicleCache(identifier)
        return true, 'saved'
    end
    return false, 'not_owner'
end

function RenameVehicle(Player, newName, vehicle)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid

    if not newName or type(newName) ~= 'string' then
        return false, 'invalid_name'
    end

    newName = newName:gsub('[<>"\'/\\%%]', '')
    newName = newName:sub(1, 30)

    if #newName < 1 then
        return false, 'invalid_name'
    end

    if not vehicle or not vehicle.plate then
        return false, 'invalid_vehicle'
    end

    local normalizedPlate = NormalizePlate(vehicle.plate)
    local query = 'UPDATE `' .. tableName .. '` SET `nickname` = ? WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'

    local affectedRows = exports.oxmysql:updateSync(query, { newName, identifier, normalizedPlate })
    if affectedRows > 0 then
        InvalidateVehicleCache(identifier)
        return true, 'renamed'
    end
    return false, 'not_owner'
end

function ToggleFavorite(Player, vehicle)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid
    local newFavStatus = not vehicle.isFav
    local normalizedPlate = NormalizePlate(vehicle.plate)
    local query = 'UPDATE `' .. tableName .. '` SET `fav` = ? WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'

    local affectedRows = exports.oxmysql:updateSync(query, { newFavStatus, identifier, normalizedPlate })
    if affectedRows > 0 then
        InvalidateVehicleCache(identifier)
        return true, newFavStatus
    end
    return false, nil
end

function GetVehicleMods(Player, plate)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid
    local normalizedPlate = NormalizePlate(plate)

    local query, modsField
    if isESX then
        query = 'SELECT `vehicle`, `stored` FROM `owned_vehicles` WHERE `owner` = ? AND ' .. plateCompare .. ' = ? LIMIT 1'
        modsField = 'vehicle'
    else
        query = 'SELECT `mods`, `stored` FROM `player_vehicles` WHERE `citizenid` = ? AND ' .. plateCompare .. ' = ? LIMIT 1'
        modsField = 'mods'
    end

    local result = exports.oxmysql:singleSync(query, { identifier, normalizedPlate })
    if result then
        local mods = type(result[modsField]) == 'string' and json.decode(result[modsField]) or result[modsField] or {}
        return mods, result.stored
    end
    return nil, nil
end

function SetVehicleStored(Player, plate, stored)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid
    local normalizedPlate = NormalizePlate(plate)

    local query
    if stored then
        query = 'UPDATE `' .. tableName .. '` SET `stored` = 1 WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'
    else

        if isESX then
            query = 'UPDATE `' .. tableName .. '` SET `stored` = 0 WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'
        else
            query = 'UPDATE `' .. tableName .. '` SET `stored` = 0, `last_used` = CURDATE() WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'
        end
    end

    local affectedRows = exports.oxmysql:updateSync(query, { identifier, normalizedPlate })
    if affectedRows > 0 then
        InvalidateVehicleCache(identifier)
    end
    return affectedRows > 0
end

function TransferVehicle(Player, plate, targetGarageId)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid
    local normalizedPlate = NormalizePlate(plate)
    local query = 'UPDATE `' .. tableName .. '` SET `garage_name` = ? WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'

    local affectedRows = exports.oxmysql:updateSync(query, { targetGarageId, identifier, normalizedPlate })
    if affectedRows > 0 then
        InvalidateVehicleCache(identifier)
    end
    return affectedRows > 0
end

function ReturnVehicleToGarage(Player, plate)
    local identifier = isESX and Player.identifier or Player.PlayerData.citizenid
    local normalizedPlate = NormalizePlate(plate)
    local query = 'UPDATE `' .. tableName .. '` SET `stored` = 1 WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ?'

    local affectedRows = exports.oxmysql:updateSync(query, { identifier, normalizedPlate })
    if affectedRows > 0 then
        InvalidateVehicleCache(identifier)
    end
    return affectedRows > 0
end
