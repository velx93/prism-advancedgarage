local VehicleKeys = {}
local PlayerKeyCache = {}
local VehicleLockState = {}

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(plate, '%s+', ''))
end

local function GetPlayerIdentifier(source)
    local player = GetPlayer(source)
    if not player then return nil end

    if Config.Framework == 'qb' or Config.Framework == 'qbx' then
        return player.PlayerData.citizenid
    elseif Config.Framework == 'esx' then
        return player.identifier
    end
    return nil
end

local function LoadKeysFromDatabase()
    local tableName = Config.Framework == 'esx' and 'owned_vehicles' or 'player_vehicles'
    local ownerColumn = Config.Framework == 'esx' and 'owner' or 'citizenid'

    exports.oxmysql:execute('SELECT `plate`, `' .. ownerColumn .. '` FROM `' .. tableName .. '`', {}, function(results)
        if results and type(results) == 'table' then
            for _, row in ipairs(results) do
                local plate = row.plate
                local owner = row[ownerColumn]
                if plate and owner then
                    local normalizedPlate = NormalizePlate(plate)
                    VehicleKeys[normalizedPlate] = VehicleKeys[normalizedPlate] or {
                        owner = owner,
                        keys = {}
                    }
                    VehicleKeys[normalizedPlate].keys[owner] = { permanent = true, name = 'Owner' }
                end
            end
            print('[prism-advancedgarage] Loaded ' .. #results .. ' vehicle keys from database')
        end
    end)

    exports.oxmysql:execute('SELECT * FROM `prism_vehicle_keys`', {}, function(results)
        if results then
            for _, row in ipairs(results) do
                local plate = row.plate
                local identifier = row.identifier
                local permanent = row.permanent == 1
                local name = row.holder_name

                if plate and identifier then
                    local normalizedPlate = NormalizePlate(plate)
                    VehicleKeys[normalizedPlate] = VehicleKeys[normalizedPlate] or { owner = nil, keys = {} }
                    VehicleKeys[normalizedPlate].keys[identifier] = { permanent = permanent, name = name }
                end
            end
            print('[prism-advancedgarage] Loaded ' .. #results .. ' shared keys from database')
        end
    end)
end

local function ClearSharedKeysFromDatabase()
    local result = exports.oxmysql:executeSync('DELETE FROM `prism_vehicle_keys`', {})
    if result and result.affectedRows and result.affectedRows > 0 then
        print('[prism-advancedgarage] Cleared ' .. result.affectedRows .. ' shared keys on restart')
    end
end

local function InitializeKeysTable()
    exports.oxmysql:execute([[
        CREATE TABLE IF NOT EXISTS `prism_vehicle_keys` (
            `id` INT AUTO_INCREMENT PRIMARY KEY,
            `plate` VARCHAR(50) NOT NULL,
            `identifier` VARCHAR(100) NOT NULL,
            `permanent` TINYINT(1) DEFAULT 0,
            `holder_name` VARCHAR(100),
            `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            UNIQUE KEY `unique_key` (`plate`, `identifier`)
        )
    ]], {}, function(success)
        if success then
            if Config.VehicleKeys.clearSharedKeysOnRestart then
                ClearSharedKeysFromDatabase()
            end
            LoadKeysFromDatabase()
        end
    end)
end

AddEventHandler('onResourceStart', function(resource)
    if resource == GetCurrentResourceName() then
        InitializeKeysTable()
    end
end)

local function IsJobVehiclePlate(plate)
    if not Config.JobGarages or not Config.JobGarages.enabled then return false, nil end

    local normalizedPlate = NormalizePlate(plate)

    for jobName, vehicles in pairs(Config.JobGarages.Vehicles) do
        for _, veh in ipairs(vehicles) do
            local jobPlate = NormalizePlate(veh.plate or '')
            if jobPlate ~= '' and (normalizedPlate == jobPlate or string.sub(normalizedPlate, 1, #jobPlate) == jobPlate) then
                return true, jobName, veh.minGrade or 0
            end
        end
    end

    return false, nil, 0
end

local function IsGangVehiclePlate(plate)
    if not Config.GangGarages or not Config.GangGarages.enabled then return false, nil end

    local normalizedPlate = NormalizePlate(plate)

    for gangName, vehicles in pairs(Config.GangGarages.Vehicles or {}) do
        for _, veh in ipairs(vehicles) do
            local gangPlate = NormalizePlate(veh.plate or '')
            if gangPlate ~= '' and (normalizedPlate == gangPlate or string.sub(normalizedPlate, 1, #gangPlate) == gangPlate) then
                return true, gangName, veh.minGrade or 0
            end
        end
    end

    return false, nil, 0
end

function HasVehicleKeys(source, plate)
    if not Config.VehicleKeys.ENABLE then return true end
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false end

    if PlayerKeyCache[source] then
        if PlayerKeyCache[source][normalizedPlate] then return true end
        if PlayerKeyCache[source][plate] then return true end
        local trimmedPlate = string.gsub(plate, '%s+', '')
        if PlayerKeyCache[source][trimmedPlate] then return true end
    end

    if VehicleKeys[normalizedPlate] and VehicleKeys[normalizedPlate].keys[identifier] then
        return true
    end
    if VehicleKeys[plate] and VehicleKeys[plate].keys[identifier] then
        return true
    end

    local isJobVehicle, requiredJob, minGrade = IsJobVehiclePlate(plate)
    if isJobVehicle and requiredJob then
        local player = GetPlayer(source)
        if player then
            local playerJob, playerGrade = GetPlayerJobServer(player)
            if playerJob == requiredJob and playerGrade >= minGrade then
                return true
            end
        end
    end


    local isGangVehicle, requiredGang, gangMinGrade = IsGangVehiclePlate(plate)
    if isGangVehicle and requiredGang then
        local player = GetPlayer(source)
        if player then
            local playerGang, gangGrade = GetPlayerGangServer(player, source)
            if playerGang == requiredGang and gangGrade >= gangMinGrade then
                return true
            end
        end
    end

    return false
end

function GiveTemporaryKeys(source, plate)
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)
    PlayerKeyCache[source] = PlayerKeyCache[source] or {}
    PlayerKeyCache[source][normalizedPlate] = true

    TriggerClientEvent('prism-advancedgarage:client:syncKeys', source, PlayerKeyCache[source])

    return true
end

function GivePermanentKeys(source, plate, targetIdentifier, holderName)
    if not plate or not targetIdentifier then return false end

    local normalizedPlate = NormalizePlate(plate)

    VehicleKeys[normalizedPlate] = VehicleKeys[normalizedPlate] or { owner = nil, keys = {} }
    VehicleKeys[normalizedPlate].keys[targetIdentifier] = { permanent = true, name = holderName or 'Unknown' }

    exports.oxmysql:execute([[
        INSERT INTO `prism_vehicle_keys` (`plate`, `identifier`, `permanent`, `holder_name`)
        VALUES (?, ?, 1, ?)
        ON DUPLICATE KEY UPDATE `permanent` = 1, `holder_name` = ?
    ]], { normalizedPlate, targetIdentifier, holderName, holderName })

    for playerId, _ in pairs(GetPlayers()) do
        local pIdentifier = GetPlayerIdentifier(tonumber(playerId))
        if pIdentifier == targetIdentifier then
            PlayerKeyCache[tonumber(playerId)] = PlayerKeyCache[tonumber(playerId)] or {}
            PlayerKeyCache[tonumber(playerId)][normalizedPlate] = true
            TriggerClientEvent('prism-advancedgarage:client:syncKeys', tonumber(playerId), PlayerKeyCache[tonumber(playerId)])
            break
        end
    end

    return true
end

function RemoveKeys(source, plate, targetIdentifier)
    if not plate then return false end

    local normalizedPlate = NormalizePlate(plate)

    if targetIdentifier then
        if VehicleKeys[normalizedPlate] and VehicleKeys[normalizedPlate].keys[targetIdentifier] then
            if VehicleKeys[normalizedPlate].owner == targetIdentifier then
                return false
            end
            VehicleKeys[normalizedPlate].keys[targetIdentifier] = nil

            exports.oxmysql:execute('DELETE FROM `prism_vehicle_keys` WHERE `plate` = ? AND `identifier` = ?', { normalizedPlate, targetIdentifier })

            for playerId, _ in pairs(GetPlayers()) do
                local pIdentifier = GetPlayerIdentifier(tonumber(playerId))
                if pIdentifier == targetIdentifier then
                    if PlayerKeyCache[tonumber(playerId)] then
                        PlayerKeyCache[tonumber(playerId)][normalizedPlate] = nil
                        TriggerClientEvent('prism-advancedgarage:client:syncKeys', tonumber(playerId), PlayerKeyCache[tonumber(playerId)])
                    end
                    break
                end
            end
        end
    else
        if PlayerKeyCache[source] then
            PlayerKeyCache[source][normalizedPlate] = nil
            TriggerClientEvent('prism-advancedgarage:client:syncKeys', source, PlayerKeyCache[source])
        end
    end

    return true
end

function GetPlayerKeys(source)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return {} end

    local keys = {}

    for plate, data in pairs(VehicleKeys) do
        if data.keys[identifier] then
            keys[plate] = {
                permanent = data.keys[identifier].permanent,
                isOwner = data.owner == identifier
            }
        end
    end

    if PlayerKeyCache[source] then
        for plate, _ in pairs(PlayerKeyCache[source]) do
            if not keys[plate] then
                keys[plate] = { permanent = false, isOwner = false }
            end
        end
    end

    return keys
end

function GetKeyHolders(plate)
    if not plate then return {} end

    local normalizedPlate = NormalizePlate(plate)
    local holders = {}

    if VehicleKeys[normalizedPlate] then
        for identifier, data in pairs(VehicleKeys[normalizedPlate].keys) do
            table.insert(holders, {
                identifier = identifier,
                name = data.name,
                permanent = data.permanent,
                isOwner = VehicleKeys[normalizedPlate].owner == identifier
            })
        end
    end

    return holders
end

function SetVehicleOwner(plate, ownerIdentifier)
    if not plate or not ownerIdentifier then return end

    local normalizedPlate = NormalizePlate(plate)

    VehicleKeys[normalizedPlate] = VehicleKeys[normalizedPlate] or { owner = nil, keys = {} }
    VehicleKeys[normalizedPlate].owner = ownerIdentifier
    VehicleKeys[normalizedPlate].keys[ownerIdentifier] = { permanent = true, name = 'Owner' }
end

function SetVehicleLockState(netId, locked, initiatorSource)
    VehicleLockState[netId] = locked
    for _, playerId in ipairs(GetPlayers()) do
        local pid = tonumber(playerId)
        local skipEffects = (pid == initiatorSource)
        TriggerClientEvent('prism-advancedgarage:client:syncLockState', pid, netId, locked, skipEffects)
    end
end

function GetVehicleLockState(netId)
    return VehicleLockState[netId] or false
end

AddEventHandler('playerDropped', function()
    local source = source
    PlayerKeyCache[source] = nil
end)

RegisterNetEvent('prism-advancedgarage:server:onPlayerLoaded', function()
    local source = source
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return end

    PlayerKeyCache[source] = PlayerKeyCache[source] or {}

    for plate, data in pairs(VehicleKeys) do
        if data.keys[identifier] then
            PlayerKeyCache[source][plate] = true
        end
    end

    TriggerClientEvent('prism-advancedgarage:client:syncKeys', source, PlayerKeyCache[source])
end)

lib.callback.register('prism-advancedgarage:server:hasVehicleKeys', function(source, plate)
    return HasVehicleKeys(source, plate)
end)

lib.callback.register('prism-advancedgarage:server:getPlayerKeys', function(source)
    return GetPlayerKeys(source)
end)

lib.callback.register('prism-advancedgarage:server:getKeyHolders', function(source, plate)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return {} end

    local normalizedPlate = NormalizePlate(plate)

    if VehicleKeys[normalizedPlate] and VehicleKeys[normalizedPlate].owner == identifier then
        return GetKeyHolders(normalizedPlate)
    end

    return {}
end)

lib.callback.register('prism-advancedgarage:server:giveKeys', function(source, plate, targetServerId, permanent)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false end

    local normalizedPlate = NormalizePlate(plate)

    if not HasVehicleKeys(source, normalizedPlate) then
        return false
    end

    if permanent then
        if not VehicleKeys[normalizedPlate] or VehicleKeys[normalizedPlate].owner ~= identifier then
            return false
        end
    end

    local targetIdentifier = GetPlayerIdentifier(targetServerId)
    if not targetIdentifier then return false end

    local targetPlayer = GetPlayer(targetServerId)
    local targetName = targetPlayer and GetPlayerName(targetPlayer) or 'Unknown'

    if permanent then
        return GivePermanentKeys(source, normalizedPlate, targetIdentifier, targetName)
    else
        return GiveTemporaryKeys(targetServerId, normalizedPlate)
    end
end)

lib.callback.register('prism-advancedgarage:server:removeKeys', function(source, plate, targetIdentifier)
    local identifier = GetPlayerIdentifier(source)
    if not identifier then return false end

    local normalizedPlate = NormalizePlate(plate)

    if targetIdentifier then
        if not VehicleKeys[normalizedPlate] or VehicleKeys[normalizedPlate].owner ~= identifier then
            return false
        end
    end

    return RemoveKeys(source, normalizedPlate, targetIdentifier)
end)

lib.callback.register('prism-advancedgarage:server:toggleVehicleLock', function(source, netId)
    if not Config.VehicleKeys.Lock.ENABLE then return false end

    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not DoesEntityExist(vehicle) then return false end

    local plate = GetVehicleNumberPlateText(vehicle)
    if not HasVehicleKeys(source, plate) then
        return false, 'no_keys'
    end

    local currentState = GetVehicleLockState(netId)
    local newState = not currentState
    SetVehicleLockState(netId, newState, source)

    return true, newState
end)

lib.callback.register('prism-advancedgarage:server:forceLockState', function(source, netId, locked)
    local vehicle = NetworkGetEntityFromNetworkId(netId)
    if not DoesEntityExist(vehicle) then return false end

    SetVehicleLockState(netId, locked, source)
    return true
end)

lib.callback.register('prism-advancedgarage:server:getVehicleLockState', function(source, netId)
    return GetVehicleLockState(netId)
end)

RegisterNetEvent('prism-advancedgarage:server:registerVehicleKeys', function(plate, vehicleNetId)
    local source = source
    if not plate or not vehicleNetId then return end

    local vehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if not vehicle or not DoesEntityExist(vehicle) then return end

    local actualPlate = GetVehicleNumberPlateText(vehicle)
    if not actualPlate then return end

    local normalizedPlate = NormalizePlate(plate)
    local normalizedActualPlate = NormalizePlate(actualPlate)

    if normalizedPlate ~= normalizedActualPlate then return end

    local playerPed = GetPlayerPed(source)
    if not playerPed or playerPed == 0 then return end

    local playerCoords = GetEntityCoords(playerPed)
    local vehicleCoords = GetEntityCoords(vehicle)
    local distance = #(playerCoords - vehicleCoords)

    if distance > 10.0 then return end

    GiveTemporaryKeys(source, normalizedPlate)
end)

exports('HasVehicleKeys', HasVehicleKeys)
exports('GiveTemporaryKeys', GiveTemporaryKeys)
exports('GivePermanentKeys', GivePermanentKeys)
exports('RemoveKeys', RemoveKeys)
exports('GetPlayerKeys', GetPlayerKeys)
exports('SetVehicleOwner', SetVehicleOwner)

if Config.VehicleKeys.ENABLE and Config.VehicleKeys.Lockpick.ENABLE and Config.VehicleKeys.Lockpick.usable_item.ENABLE then
    local itemName = Config.VehicleKeys.Lockpick.usable_item.item_name

    if Config.Framework == 'qb' or Config.Framework == 'qbx' then
        QBCore.Functions.CreateUseableItem(itemName, function(source)
            TriggerClientEvent('prism-advancedgarage:client:useLockpick', source)
        end)
    elseif Config.Framework == 'esx' then
        ESX.RegisterUsableItem(itemName, function(source)
            TriggerClientEvent('prism-advancedgarage:client:useLockpick', source)
        end)
    end
end
