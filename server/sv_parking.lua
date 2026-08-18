local parkingEnabled = Config.ParkingGarage and Config.ParkingGarage.enabled
if not parkingEnabled then return end

local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'

local parkingLocations = Config.ParkingGarage.Locations or {}
local pricing = Config.ParkingGarage.pricing or {}
local alertPolice = Config.ParkingGarage.alertPolice
local alertPoliceJobs = Config.ParkingGarage.alertPoliceJobs or { 'police' }
local overstayConfig = Config.ParkingGarage.overstay or { enabled = false }

local parkedVehiclesCache = {}
local spotOwnersCache = {}
local vipOwnersCache = {}
local spotLocks = {}

local function NormalizePlateInternal(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end

local plateCompare = "UPPER(REPLACE(`plate`, ' ', ''))"

local function FindParkedVehicle(plate)
    if not plate then return nil, nil end
    if parkedVehiclesCache[plate] then
        return parkedVehiclesCache[plate], plate
    end
    local normalizedInput = NormalizePlateInternal(plate)
    for cachePlate, data in pairs(parkedVehiclesCache) do
        if NormalizePlateInternal(cachePlate) == normalizedInput then
            return data, cachePlate
        end
    end
    return nil, nil
end

local locationCache = {}
for i = 1, #parkingLocations do
    local loc = parkingLocations[i]
    locationCache[loc.key] = loc

    local spotCache = {}
    for _, spot in ipairs(loc.spots) do
        spotCache[spot.id] = spot
    end
    loc.spotCache = spotCache
end

local function LoadParkingData()
    local deleted = exports.oxmysql:updateSync('DELETE FROM `parking_vehicles` WHERE `expires_at` IS NOT NULL AND `expires_at` <= NOW()')
    if deleted and deleted > 0 then
        print('^2[prism-advancedgarage] Cleaned up ' .. deleted .. ' expired parking entries^0')
    end

    local parkedResult = exports.oxmysql:executeSync('SELECT * FROM `parking_vehicles` WHERE `expires_at` IS NULL OR `expires_at` > NOW()')
    if parkedResult then
        for i = 1, #parkedResult do
            local row = parkedResult[i]
            local mods = nil
            if row.mods then
                mods = json.decode(row.mods)
            end
            parkedVehiclesCache[row.plate] = {
                owner = row.owner,
                locationKey = row.location_key,
                spotId = row.spot_id,
                model = row.model,
                mods = mods,
                expiresAt = row.expires_at,
            }
        end
    end

    local spotsResult = exports.oxmysql:executeSync('SELECT * FROM `parking_spots` WHERE `expires_at` IS NULL OR `expires_at` > NOW()')
    if spotsResult then
        for i = 1, #spotsResult do
            local row = spotsResult[i]
            local key = row.location_key .. '_' .. row.spot_id

            if row.spot_type == 'vip' then
                vipOwnersCache[key] = row.owner
            else
                spotOwnersCache[key] = {
                    owner = row.owner,
                    expiresAt = row.expires_at,
                }
            end
        end
    end
end


local function GetSpotCoords(locationKey, spotId)
    local location = locationCache[locationKey]
    if not location then return nil end
    local spotData = location.spotCache[spotId]
    if not spotData then return nil end
    return spotData.coords
end

CreateThread(function()
    Wait(1000)
    LoadParkingData()
end)

local function GetPlayerIdentifier(src)
    local Player = GetPlayer(src)
    if not Player then return nil end
    return isQB and Player.PlayerData.citizenid or Player.identifier
end

local function GetPlayerMoney(src)
    local Player = GetPlayer(src)
    if not Player then return 0 end

    if isQB then
        return Player.PlayerData.money.bank + Player.PlayerData.money.cash
    else
        return Player.getAccount('bank').money + Player.getAccount('money').money
    end
end

local function RemovePlayerMoney(src, amount)
    local Player = GetPlayer(src)
    if not Player then return false end

    if isQB then
        if Player.PlayerData.money.bank >= amount then
            Player.Functions.RemoveMoney('bank', amount, 'parking-fee')
            return true
        elseif Player.PlayerData.money.cash >= amount then
            Player.Functions.RemoveMoney('cash', amount, 'parking-fee')
            return true
        end
    else
        if Player.getAccount('bank').money >= amount then
            Player.removeAccountMoney('bank', amount)
            return true
        elseif Player.getAccount('money').money >= amount then
            Player.removeMoney(amount)
            return true
        end
    end

    return false
end

local function IsVehicleOwner(identifier, plate)
    local normalizedPlate = NormalizePlateInternal(plate)
    local query = 'SELECT 1 FROM `' .. tableName .. '` WHERE `' .. ownerColumn .. '` = ? AND ' .. plateCompare .. ' = ? LIMIT 1'
    local result = exports.oxmysql:singleSync(query, { identifier, normalizedPlate })
    return result ~= nil
end


local function CalculateOverstayFine(expiresAt)
    if not overstayConfig.enabled or not expiresAt then
        return 0
    end

    local now = os.time()
    local expires = exports.oxmysql:scalarSync('SELECT UNIX_TIMESTAMP(?)', { expiresAt })

    if not expires or now <= expires then
        return 0
    end

    local hoursOverstayed = math.ceil((now - expires) / 3600)
    local baseFine = overstayConfig.baseFine or 500
    local finePerHour = overstayConfig.finePerHour or 100
    local maxFine = overstayConfig.maxFine or 5000

    local totalFine = baseFine + (hoursOverstayed * finePerHour)
    return math.min(totalFine, maxFine)
end

local function GetSpotKey(locationKey, spotId)
    return locationKey .. '_' .. spotId
end


local function AcquireSpotLock(locationKey, spotId)
    local key = GetSpotKey(locationKey, spotId)
    if spotLocks[key] then
        return false
    end
    spotLocks[key] = true
    return true
end

local function ReleaseSpotLock(locationKey, spotId)
    local key = GetSpotKey(locationKey, spotId)
    spotLocks[key] = nil
end

local function IsSpotAvailable(locationKey, spotId, spotType, identifier)
    local key = GetSpotKey(locationKey, spotId)

    if spotType == 'vip' then
        local owner = vipOwnersCache[key]
        return owner == nil or owner == identifier
    elseif spotType == 'reserved' then
        local data = spotOwnersCache[key]
        if not data then return true end
        if data.owner == identifier then return true end

        local expiresAt = data.expiresAt
        if expiresAt then
            local now = os.time()
            local expires = exports.oxmysql:scalarSync('SELECT UNIX_TIMESTAMP(?)', { expiresAt })
            if expires and now > expires then
                spotOwnersCache[key] = nil
                return true
            end
        end
        return false
    else
        for plate, vehData in pairs(parkedVehiclesCache) do
            if vehData.locationKey == locationKey and vehData.spotId == spotId then
                return false
            end
        end
        return true
    end
end

local function GetDurationSeconds(duration, spotType)
    if spotType == 'public' then
        if duration == 'hourly' then return 3600
        elseif duration == 'daily' then return 86400
        elseif duration == 'weekly' then return 604800
        end
    elseif spotType == 'reserved' then
        if duration == 'weekly' then return 604800
        elseif duration == 'monthly' then return 2592000
        end
    end
    return 3600
end

local function GetParkingCost(spotType, duration)
    local typePrice = pricing[spotType]
    if not typePrice then return 0 end

    if spotType == 'vip' then
        return typePrice.purchase or 50000
    end

    return typePrice[duration] or 0
end

lib.callback.register('prism-advancedgarage:server:getParkingSpotData', function(source, locationKey)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return nil end

    local location = locationCache[locationKey]
    if not location then return nil end

    local spotsData = {}

    for _, spot in ipairs(location.spots) do
        local key = GetSpotKey(locationKey, spot.id)
        local spotInfo = {
            id = spot.id,
            type = spot.type,
            label = spot.label,
            coords = spot.coords,
            isAvailable = true,
            isOwned = false,
            isMine = false,
            parkedVehicle = nil,
            expiresAt = nil,
        }

        if spot.type == 'vip' then
            local owner = vipOwnersCache[key]
            if owner then
                spotInfo.isAvailable = false
                spotInfo.isOwned = true
                spotInfo.isMine = (owner == identifier)
            end
        elseif spot.type == 'reserved' then
            local data = spotOwnersCache[key]
            if data then
                spotInfo.isAvailable = false
                spotInfo.isOwned = true
                spotInfo.isMine = (data.owner == identifier)
                spotInfo.expiresAt = data.expiresAt
            end
        end

        for plate, vehData in pairs(parkedVehiclesCache) do
            if vehData.locationKey == locationKey and vehData.spotId == spot.id then
                spotInfo.isAvailable = false
                spotInfo.parkedVehicle = {
                    plate = plate,
                    isMine = (vehData.owner == identifier),
                }
                break
            end
        end

        spotsData[#spotsData + 1] = spotInfo
    end

    local mySpots = {}
    for key, owner in pairs(vipOwnersCache) do
        if owner == identifier then
            local parts = {}
            for part in string.gmatch(key, "[^_]+") do
                parts[#parts + 1] = part
            end
            if parts[1] == locationKey then
                mySpots[#mySpots + 1] = { spotId = tonumber(parts[2]), type = 'vip' }
            end
        end
    end

    for key, data in pairs(spotOwnersCache) do
        if data.owner == identifier then
            local parts = {}
            for part in string.gmatch(key, "[^_]+") do
                parts[#parts + 1] = part
            end
            if parts[1] == locationKey then
                mySpots[#mySpots + 1] = { spotId = tonumber(parts[2]), type = 'reserved', expiresAt = data.expiresAt }
            end
        end
    end

    local myParkedVehicles = {}
    for plate, vehData in pairs(parkedVehiclesCache) do
        if vehData.owner == identifier and vehData.locationKey == locationKey then
            local overstayFine = CalculateOverstayFine(vehData.expiresAt)
            myParkedVehicles[#myParkedVehicles + 1] = {
                plate = plate,
                spotId = vehData.spotId,
                expiresAt = vehData.expiresAt,
                overstayFine = overstayFine,
                isExpired = overstayFine > 0,
            }
        end
    end

    return {
        spots = spotsData,
        mySpots = mySpots,
        myParkedVehicles = myParkedVehicles,
        overstayEnabled = overstayConfig.enabled,
    }
end)

lib.callback.register('prism-advancedgarage:server:parkVehicle', function(source, data)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false, 'no_player' end

    local location = locationCache[data.locationKey]
    if not location then return false, 'invalid_location' end

    local spotData = location.spotCache[data.spotId]
    if not spotData then return false, 'invalid_spot' end


    if not AcquireSpotLock(data.locationKey, data.spotId) then
        return false, 'spot_busy'
    end


    local success, result, extraData = pcall(function()
        if not IsVehicleOwner(identifier, data.plate) then
            return false, 'not_owner'
        end

        if parkedVehiclesCache[data.plate] then
            return false, 'vehicle_already_parked'
        end

        if not IsSpotAvailable(data.locationKey, data.spotId, spotData.type, identifier) then
            if spotData.type == 'reserved' or spotData.type == 'vip' then
                return false, 'spot_reserved'
            end
            return false, 'spot_occupied'
        end

        local cost = 0
        local expiresAt = nil

        if spotData.type == 'public' then
            cost = GetParkingCost('public', data.duration or 'hourly')
            local durationSeconds = GetDurationSeconds(data.duration or 'hourly', 'public')
            expiresAt = os.date('%Y-%m-%d %H:%M:%S', os.time() + durationSeconds)
        end

        if cost > 0 then
            if GetPlayerMoney(source) < cost then
                return false, 'not_enough_money'
            end
            if not RemovePlayerMoney(source, cost) then
                return false, 'not_enough_money'
            end
        end


        local model = data.model
        local mods = data.mods
        local modsJson = mods and json.encode(mods) or nil


        local vehicleDeleted = false


        if data.netId and data.netId > 0 then
            local vehicle = NetworkGetEntityFromNetworkId(data.netId)
            if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
                DeleteEntity(vehicle)
                vehicleDeleted = true
            end
        end


        if not vehicleDeleted then
            local normalizedPlate = string.upper(string.gsub(data.plate, '%s+', ''))
            local vehicles = GetAllVehicles()
            for i = 1, #vehicles do
                local vehicle = vehicles[i]
                if DoesEntityExist(vehicle) then
                    local vehPlate = GetVehicleNumberPlateText(vehicle)
                    if vehPlate then
                        local normalizedVehPlate = string.upper(string.gsub(vehPlate, '%s+', ''))
                        if normalizedVehPlate == normalizedPlate then
                            DeleteEntity(vehicle)
                            break
                        end
                    end
                end
            end
        end

        local query = 'INSERT INTO `parking_vehicles` (`plate`, `owner`, `location_key`, `spot_id`, `model`, `mods`, `expires_at`) VALUES (?, ?, ?, ?, ?, ?, ?)'
        exports.oxmysql:execute(query, { data.plate, identifier, data.locationKey, data.spotId, model, modsJson, expiresAt })


        local updateQuery = string.format('UPDATE `%s` SET `stored` = 0 WHERE %s = ?', tableName, plateCompare)
        exports.oxmysql:execute(updateQuery, { NormalizePlateInternal(data.plate) })

        parkedVehiclesCache[data.plate] = {
            owner = identifier,
            locationKey = data.locationKey,
            spotId = data.spotId,
            model = model,
            mods = mods,
            expiresAt = expiresAt,
        }


        TriggerClientEvent('prism-advancedgarage:client:vehicleParked', -1, data.plate, {
            locationKey = data.locationKey,
            spotId = data.spotId,
            model = model,
            mods = mods,
            coords = spotData.coords,
        })

        return true, 'success'
    end)


    ReleaseSpotLock(data.locationKey, data.spotId)

    if not success then
        print('[Parking] Error in parkVehicle: ' .. tostring(result))
        return false, 'error'
    end

    return result, extraData
end)

lib.callback.register('prism-advancedgarage:server:retrieveParkedVehicle', function(source, data)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false, 'no_player' end

    local vehicleData, actualPlate = FindParkedVehicle(data.plate)
    if not vehicleData or not actualPlate then return false, 'not_found' end

    if vehicleData.owner ~= identifier then
        return false, 'not_owner'
    end


    local overstayFine = CalculateOverstayFine(vehicleData.expiresAt)

    if overstayFine > 0 then

        if GetPlayerMoney(source) < overstayFine then
            return false, 'not_enough_money_fine', overstayFine
        end


        if not RemovePlayerMoney(source, overstayFine) then
            return false, 'not_enough_money_fine', overstayFine
        end
    end

    local mods = vehicleData.mods
    local model = vehicleData.model
    local locationKey = vehicleData.locationKey
    local spotId = vehicleData.spotId


    local coords = GetSpotCoords(locationKey, spotId)
    if not coords then
        return false, 'invalid_spot'
    end


    TriggerClientEvent('prism-advancedgarage:client:vehicleUnparked', -1, actualPlate, locationKey, spotId)


    Wait(100)


    local vehicle, netId = SpawnVehicleServer(model, vector3(coords.x, coords.y, coords.z), coords.w or 0.0, 'automobile', source)

    if not vehicle or not netId then
        return false, 'spawn_failed'
    end

    SetVehicleNumberPlateText(vehicle, actualPlate)

    if GiveTemporaryKeys then
        GiveTemporaryKeys(source, actualPlate)
    end

    exports.oxmysql:execute('DELETE FROM `parking_vehicles` WHERE `plate` = ?', { actualPlate })
    parkedVehiclesCache[actualPlate] = nil

    return true, { netId = netId, mods = mods, model = model, finePaid = overstayFine }
end)

lib.callback.register('prism-advancedgarage:server:rentParkingSpot', function(source, data)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false, 'no_player' end

    local location = locationCache[data.locationKey]
    if not location then return false, 'invalid_location' end

    local spotData = location.spotCache[data.spotId]
    if not spotData or spotData.type ~= 'reserved' then return false, 'invalid_spot' end


    if not AcquireSpotLock(data.locationKey, data.spotId) then
        return false, 'spot_busy'
    end

    local success, result = pcall(function()
        if not IsSpotAvailable(data.locationKey, data.spotId, 'reserved', identifier) then
            return false, 'spot_taken'
        end

        local cost = GetParkingCost('reserved', data.duration)
        if GetPlayerMoney(source) < cost then
            return false, 'not_enough_money'
        end

        if not RemovePlayerMoney(source, cost) then
            return false, 'not_enough_money'
        end

        local durationSeconds = GetDurationSeconds(data.duration, 'reserved')
        local expiresAt = os.date('%Y-%m-%d %H:%M:%S', os.time() + durationSeconds)

        local key = GetSpotKey(data.locationKey, data.spotId)

        exports.oxmysql:execute([[
            INSERT INTO `parking_spots` (`location_key`, `spot_id`, `spot_type`, `owner`, `expires_at`)
            VALUES (?, ?, 'reserved', ?, ?)
            ON DUPLICATE KEY UPDATE `owner` = ?, `expires_at` = ?
        ]], { data.locationKey, data.spotId, identifier, expiresAt, identifier, expiresAt })

        spotOwnersCache[key] = {
            owner = identifier,
            expiresAt = expiresAt,
        }

        return true, 'success'
    end)

    ReleaseSpotLock(data.locationKey, data.spotId)

    if not success then
        print('[Parking] Error in rentParkingSpot: ' .. tostring(result))
        return false, 'error'
    end

    return result
end)

lib.callback.register('prism-advancedgarage:server:purchaseVipSpot', function(source, data)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false, 'no_player' end

    local location = locationCache[data.locationKey]
    if not location then return false, 'invalid_location' end

    local spotData = location.spotCache[data.spotId]
    if not spotData or spotData.type ~= 'vip' then return false, 'invalid_spot' end


    if not AcquireSpotLock(data.locationKey, data.spotId) then
        return false, 'spot_busy'
    end

    local success, result = pcall(function()
        local key = GetSpotKey(data.locationKey, data.spotId)

        if vipOwnersCache[key] then
            return false, 'spot_owned'
        end

        local cost = GetParkingCost('vip', nil)
        if GetPlayerMoney(source) < cost then
            return false, 'not_enough_money'
        end

        if not RemovePlayerMoney(source, cost) then
            return false, 'not_enough_money'
        end

        exports.oxmysql:execute([[
            INSERT INTO `parking_spots` (`location_key`, `spot_id`, `spot_type`, `owner`, `expires_at`)
            VALUES (?, ?, 'vip', ?, NULL)
        ]], { data.locationKey, data.spotId, identifier })

        vipOwnersCache[key] = identifier

        return true, 'success'
    end)

    ReleaseSpotLock(data.locationKey, data.spotId)

    if not success then
        print('[Parking] Error in purchaseVipSpot: ' .. tostring(result))
        return false, 'error'
    end

    return result
end)

lib.callback.register('prism-advancedgarage:server:isParkedVehicleOwner', function(source, plate)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false end

    local vehicleData = FindParkedVehicle(plate)
    if not vehicleData then return true end

    return vehicleData.owner == identifier
end)


local function GetIdentifierByServerId(targetId)
    local Player = GetPlayer(targetId)
    if not Player then return nil end
    return isQB and Player.PlayerData.citizenid or Player.identifier
end


local function GetPlayerNameByServerId(targetId)
    local Player = GetPlayer(targetId)
    if not Player then return nil end
    if isQB then
        return Player.PlayerData.charinfo.firstname .. ' ' .. Player.PlayerData.charinfo.lastname
    else
        return Player.getName()
    end
end


lib.callback.register('prism-advancedgarage:server:transferVipSpot', function(source, data)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false, 'no_player' end

    local targetId = tonumber(data.targetId)
    if not targetId then return false, 'invalid_target' end

    local targetIdentifier = GetIdentifierByServerId(targetId)
    if not targetIdentifier then return false, 'target_not_found' end

    if identifier == targetIdentifier then return false, 'cannot_transfer_self' end

    local location = locationCache[data.locationKey]
    if not location then return false, 'invalid_location' end

    local spotData = location.spotCache[data.spotId]
    if not spotData or spotData.type ~= 'vip' then return false, 'invalid_spot' end


    if not AcquireSpotLock(data.locationKey, data.spotId) then
        return false, 'spot_busy'
    end

    local success, result = pcall(function()
        local key = GetSpotKey(data.locationKey, data.spotId)


        if vipOwnersCache[key] ~= identifier then
            return false, 'not_owner'
        end


        for plate, vehData in pairs(parkedVehiclesCache) do
            if vehData.locationKey == data.locationKey and vehData.spotId == data.spotId then
                return false, 'vehicle_parked'
            end
        end

        local price = tonumber(data.price) or 0


        if price > 0 then
            local targetPlayer = GetPlayer(targetId)
            if not targetPlayer then return false, 'target_not_found' end

            local targetMoney = isQB and (targetPlayer.PlayerData.money.bank + targetPlayer.PlayerData.money.cash) or (targetPlayer.getAccount('bank').money + targetPlayer.getAccount('money').money)

            if targetMoney < price then
                return false, 'target_not_enough_money'
            end


            if isQB then
                if targetPlayer.PlayerData.money.bank >= price then
                    targetPlayer.Functions.RemoveMoney('bank', price, 'vip-spot-purchase')
                else
                    targetPlayer.Functions.RemoveMoney('cash', price, 'vip-spot-purchase')
                end
            else
                if targetPlayer.getAccount('bank').money >= price then
                    targetPlayer.removeAccountMoney('bank', price)
                else
                    targetPlayer.removeMoney(price)
                end
            end


            local sellerPlayer = GetPlayer(source)
            if sellerPlayer then
                if isQB then
                    sellerPlayer.Functions.AddMoney('bank', price, 'vip-spot-sale')
                else
                    sellerPlayer.addAccountMoney('bank', price)
                end
            end
        end


        exports.oxmysql:execute([[
            UPDATE `parking_spots` SET `owner` = ? WHERE `location_key` = ? AND `spot_id` = ? AND `spot_type` = 'vip'
        ]], { targetIdentifier, data.locationKey, data.spotId })


        vipOwnersCache[key] = targetIdentifier


        local targetName = GetPlayerNameByServerId(targetId) or ('ID: ' .. targetId)
        local sellerName = GetPlayerNameByServerId(source) or ('ID: ' .. source)

        TriggerClientEvent('prism-advancedgarage:client:spotTransferred', source, {
            type = 'sold',
            spotType = 'vip',
            location = location.label,
            spotLabel = spotData.label or ('Spot ' .. data.spotId),
            targetName = targetName,
            price = price,
        })

        TriggerClientEvent('prism-advancedgarage:client:spotTransferred', targetId, {
            type = 'received',
            spotType = 'vip',
            location = location.label,
            spotLabel = spotData.label or ('Spot ' .. data.spotId),
            fromName = sellerName,
            price = price,
        })

        return true, 'success'
    end)

    ReleaseSpotLock(data.locationKey, data.spotId)

    if not success then
        print('[Parking] Error in transferVipSpot: ' .. tostring(result))
        return false, 'error'
    end

    return result
end)


lib.callback.register('prism-advancedgarage:server:transferReservedSpot', function(source, data)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false, 'no_player' end

    local targetId = tonumber(data.targetId)
    if not targetId then return false, 'invalid_target' end

    local targetIdentifier = GetIdentifierByServerId(targetId)
    if not targetIdentifier then return false, 'target_not_found' end

    if identifier == targetIdentifier then return false, 'cannot_transfer_self' end

    local location = locationCache[data.locationKey]
    if not location then return false, 'invalid_location' end

    local spotData = location.spotCache[data.spotId]
    if not spotData or spotData.type ~= 'reserved' then return false, 'invalid_spot' end


    if not AcquireSpotLock(data.locationKey, data.spotId) then
        return false, 'spot_busy'
    end

    local success, result = pcall(function()
        local key = GetSpotKey(data.locationKey, data.spotId)


        local spotOwner = spotOwnersCache[key]
        if not spotOwner or spotOwner.owner ~= identifier then
            return false, 'not_owner'
        end


        for plate, vehData in pairs(parkedVehiclesCache) do
            if vehData.locationKey == data.locationKey and vehData.spotId == data.spotId then
                return false, 'vehicle_parked'
            end
        end


        exports.oxmysql:execute([[
            UPDATE `parking_spots` SET `owner` = ? WHERE `location_key` = ? AND `spot_id` = ? AND `spot_type` = 'reserved'
        ]], { targetIdentifier, data.locationKey, data.spotId })


        spotOwnersCache[key] = {
            owner = targetIdentifier,
            expiresAt = spotOwner.expiresAt,
        }


        local targetName = GetPlayerNameByServerId(targetId) or ('ID: ' .. targetId)
        local giverName = GetPlayerNameByServerId(source) or ('ID: ' .. source)

        TriggerClientEvent('prism-advancedgarage:client:spotTransferred', source, {
            type = 'gifted',
            spotType = 'reserved',
            location = location.label,
            spotLabel = spotData.label or ('Spot ' .. data.spotId),
            targetName = targetName,
            expiresAt = spotOwner.expiresAt,
        })

        TriggerClientEvent('prism-advancedgarage:client:spotTransferred', targetId, {
            type = 'received',
            spotType = 'reserved',
            location = location.label,
            spotLabel = spotData.label or ('Spot ' .. data.spotId),
            fromName = giverName,
            expiresAt = spotOwner.expiresAt,
        })

        return true, 'success'
    end)

    ReleaseSpotLock(data.locationKey, data.spotId)

    if not success then
        print('[Parking] Error in transferReservedSpot: ' .. tostring(result))
        return false, 'error'
    end

    return result
end)


lib.callback.register('prism-advancedgarage:server:getNearbyPlayers', function(source, coords)
    local players = {}
    local sourcePlayer = GetPlayer(source)
    if not sourcePlayer then return players end

    local allPlayers = GetPlayers()
    for i = 1, #allPlayers do
        local playerId = tonumber(allPlayers[i])
        if playerId ~= source then
            local ped = GetPlayerPed(playerId)
            if ped and ped ~= 0 then
                local playerCoords = GetEntityCoords(ped)
                local distance = #(vector3(coords.x, coords.y, coords.z) - playerCoords)

                if distance < 50.0 then
                    local Player = GetPlayer(playerId)
                    if Player then
                        local name
                        if isQB then
                            name = Player.PlayerData.charinfo.firstname .. ' ' .. Player.PlayerData.charinfo.lastname
                        else
                            name = Player.getName()
                        end

                        players[#players + 1] = {
                            id = playerId,
                            name = name,
                            distance = math.floor(distance),
                        }
                    end
                end
            end
        end
    end


    table.sort(players, function(a, b) return a.distance < b.distance end)

    return players
end)


RegisterNetEvent('prism-advancedgarage:server:requestParkedVehicles', function()
    local source = source
    local vehiclesForClient = {}

    for plate, data in pairs(parkedVehiclesCache) do
        local coords = GetSpotCoords(data.locationKey, data.spotId)
        if coords then
            vehiclesForClient[plate] = {
                locationKey = data.locationKey,
                spotId = data.spotId,
                model = data.model,
                mods = data.mods,
                coords = coords,
            }
        end
    end

    TriggerClientEvent('prism-advancedgarage:client:syncParkedVehicles', source, vehiclesForClient)
end)

local alertCooldowns = {}
local ALERT_COOLDOWN = 30000

RegisterNetEvent('prism-advancedgarage:server:alertPoliceVehicleTamper', function(plate, coords)
    local source = source
    if not alertPolice then return end
    if not plate or not coords then return end

    local playerPed = GetPlayerPed(source)
    if not playerPed or playerPed == 0 then return end

    local playerCoords = GetEntityCoords(playerPed)
    local distance = #(playerCoords - vector3(coords.x, coords.y, coords.z))
    if distance > 15.0 then return end

    local cooldownKey = source .. '_' .. NormalizePlateInternal(plate)
    local currentTime = GetGameTimer()
    if alertCooldowns[cooldownKey] and (currentTime - alertCooldowns[cooldownKey]) < ALERT_COOLDOWN then
        return
    end
    alertCooldowns[cooldownKey] = currentTime

    local vehicleData = FindParkedVehicle(plate)
    if not vehicleData then return end

    local players = GetPlayers()
    for i = 1, #players do
        local playerId = players[i]
        local Player = GetPlayer(playerId)

        if Player then
            local job = isQB and Player.PlayerData.job.name or Player.getJob().name

            for _, allowedJob in ipairs(alertPoliceJobs) do
                if job == allowedJob then
                    TriggerClientEvent('prism-advancedgarage:client:policeAlert', playerId, {
                        title = 'Vehicle Tamper Alert',
                        message = 'Someone is attempting to tamper with a protected vehicle (Plate: ' .. plate .. ')',
                        coords = coords,
                    })
                    break
                end
            end
        end
    end
end)


CreateThread(function()
    while true do
        Wait(60000)

        local now = os.time()


        for key, data in pairs(spotOwnersCache) do
            if data.expiresAt then
                local expires = exports.oxmysql:scalarSync('SELECT UNIX_TIMESTAMP(?)', { data.expiresAt })
                if expires and now > expires then
                    local parts = {}
                    for part in string.gmatch(key, "[^_]+") do
                        parts[#parts + 1] = part
                    end
                    exports.oxmysql:execute('DELETE FROM `parking_spots` WHERE `location_key` = ? AND `spot_id` = ?', { parts[1], parts[2] })
                    spotOwnersCache[key] = nil
                end
            end
        end
    end
end)


RegisterNetEvent('prism-advancedgarage:server:onPlayerLoaded', function()
    local source = source


    Wait(2000)

    local vehiclesForClient = {}

    for plate, data in pairs(parkedVehiclesCache) do
        local coords = GetSpotCoords(data.locationKey, data.spotId)
        if coords then
            vehiclesForClient[plate] = {
                locationKey = data.locationKey,
                spotId = data.spotId,
                model = data.model,
                mods = data.mods,
                coords = coords,
            }
        end
    end

    TriggerClientEvent('prism-advancedgarage:client:syncParkedVehicles', source, vehiclesForClient)
end)
