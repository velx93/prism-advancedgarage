if not Config.AdminCommands or not Config.AdminCommands.enabled then return end

local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'
local acePermission = Config.AdminCommands.acePermission or 'group.admin'

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(plate, '%s+', ''))
end

local function GetPlayerByIdentifier(identifier)
    if isQB then
        local players = exports['qb-core']:GetCoreObject().Functions.GetQBPlayers()
        for _, player in pairs(players) do
            if player.PlayerData.citizenid == identifier then
                return player.PlayerData.source
            end
        end
    else
        local players = ESX.GetExtendedPlayers()
        for _, player in ipairs(players) do
            if player.identifier == identifier then
                return player.source
            end
        end
    end
    return nil
end

local function NotifyPlayer(source, title, message, type)
    TriggerClientEvent('ox_lib:notify', source, {
        title = title,
        description = message,
        type = type or 'info'
    })
end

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
            'SELECT 1 FROM `' .. tableName .. '` WHERE `plate` = ? LIMIT 1',
            { plate }
        )

        if not exists then
            return plate
        end
    end

    local fallback = prefix .. tostring(os.time()):sub(-8 + #prefix)
    return string.sub(fallback, 1, 8)
end
exports('GenerateUniquePlate', GenerateUniquePlate)

local cmdConfig = Config.AdminCommands.givevehicle
if cmdConfig and cmdConfig.enabled then
    lib.addCommand(cmdConfig.command, {
        help = 'Give the vehicle you are sitting in to a player',
        params = {
            { name = 'target', type = 'playerId', help = 'Target player ID' },
            { name = 'plate', type = 'string', help = 'Custom plate (optional)', optional = true },
        },
        restricted = acePermission
    }, function(source, args, raw)
        local targetSource = args.target
        local customPlate = args.plate

        local targetPlayer = GetPlayer(targetSource)
        if not targetPlayer then
            NotifyPlayer(source, 'Garage Admin', 'Player not found', 'error')
            return
        end

        local identifier = isQB and targetPlayer.PlayerData.citizenid or targetPlayer.identifier
        local vehicleData = lib.callback.await('prism-advancedgarage:client:getAdminVehicleData', source)

        if not vehicleData then
            NotifyPlayer(source, 'Garage Admin', 'You must be sitting in a vehicle', 'error')
            return
        end

        local plate
        if customPlate then
            plate = string.sub(NormalizePlate(customPlate), 1, 8)
            local existingPlate = exports.oxmysql:scalarSync(
                'SELECT `plate` FROM `' .. tableName .. '` WHERE `plate` = ? LIMIT 1',
                { plate }
            )
            if existingPlate then
                NotifyPlayer(source, 'Garage Admin', 'Plate already exists: ' .. plate, 'error')
                return
            end
        else
            plate = GenerateUniquePlate()
        end

        local defaultGarage = cmdConfig.defaultGarage or 'main_garage'
        local insertQuery
        local insertParams

        if isESX then
            local vehData = vehicleData.props or { model = vehicleData.modelHash, plate = plate }
            vehData.plate = plate
            insertQuery = 'INSERT INTO `owned_vehicles` (`owner`, `plate`, `vehicle`, `stored`, `garage_type`, `garage_name`) VALUES (?, ?, ?, 1, ?, ?)'
            insertParams = { identifier, plate, json.encode(vehData), vehicleData.garageType, defaultGarage }
        else
            local modsJson = vehicleData.props and json.encode(vehicleData.props) or '{}'
            local license = targetPlayer.PlayerData.license or ''
            insertQuery = 'INSERT INTO `player_vehicles` (`citizenid`, `license`, `plate`, `vehicle`, `hash`, `mods`, `stored`, `garage_type`, `garage_name`, `fuel`, `engine`, `body`) VALUES (?, ?, ?, ?, ?, ?, 1, ?, ?, 100, 1000, 1000)'
            insertParams = { identifier, license, plate, vehicleData.modelName, vehicleData.modelHash, modsJson, vehicleData.garageType, defaultGarage }
        end

        local insertId = exports.oxmysql:insertSync(insertQuery, insertParams)

        if insertId then
            TriggerClientEvent('prism-advancedgarage:client:setVehiclePlate', source, vehicleData.netId, plate)

            local targetName = isQB
                and (targetPlayer.PlayerData.charinfo.firstname .. ' ' .. targetPlayer.PlayerData.charinfo.lastname)
                or targetPlayer.getName()

            NotifyPlayer(source, 'Garage Admin', 'Gave ' .. vehicleData.modelName .. ' (' .. plate .. ') to ' .. targetName, 'success')
            NotifyPlayer(targetSource, 'Garage', 'You received a vehicle: ' .. vehicleData.modelName .. ' (' .. plate .. ')', 'success')

            print('[prism-advancedgarage] Admin ' .. GetPlayerName(source) .. ' gave vehicle ' .. vehicleData.modelName .. ' (' .. plate .. ') to ' .. targetName .. ' (' .. identifier .. ')')
        else
            NotifyPlayer(source, 'Garage Admin', 'Failed to give vehicle', 'error')
        end
    end)
end

cmdConfig = Config.AdminCommands.removevehicle
if cmdConfig and cmdConfig.enabled then
    lib.addCommand(cmdConfig.command, {
        help = 'Remove a vehicle by plate',
        params = {
            { name = 'plate', type = 'string', help = 'Vehicle plate' },
        },
        restricted = acePermission
    }, function(source, args, raw)
        local plate = NormalizePlate(args.plate)

        local vehicleInfo = exports.oxmysql:singleSync(
            'SELECT `' .. ownerColumn .. '`, `vehicle` FROM `' .. tableName .. '` WHERE `plate` = ? LIMIT 1',
            { plate }
        )

        if not vehicleInfo then
            NotifyPlayer(source, 'Garage Admin', 'Vehicle not found: ' .. plate, 'error')
            return
        end

        local vehicles = GetAllVehicles()
        for i = 1, #vehicles do
            local veh = vehicles[i]
            if DoesEntityExist(veh) then
                local vehPlate = GetVehicleNumberPlateText(veh)
                if vehPlate and NormalizePlate(vehPlate) == plate then
                    DeleteEntity(veh)
                    break
                end
            end
        end

        local affectedRows = exports.oxmysql:updateSync('DELETE FROM `' .. tableName .. '` WHERE `plate` = ?', { plate })

        if affectedRows > 0 then
            NotifyPlayer(source, 'Garage Admin', 'Removed vehicle: ' .. plate, 'success')

            local ownerSource = GetPlayerByIdentifier(vehicleInfo[ownerColumn])
            if ownerSource then
                NotifyPlayer(ownerSource, 'Garage', 'Your vehicle (' .. plate .. ') has been removed by an admin', 'error')
            end

            print('[prism-advancedgarage] Admin ' .. GetPlayerName(source) .. ' removed vehicle ' .. plate .. ' (owner: ' .. vehicleInfo[ownerColumn] .. ')')
        else
            NotifyPlayer(source, 'Garage Admin', 'Failed to remove vehicle', 'error')
        end
    end)
end

cmdConfig = Config.AdminCommands.setvehicleowner
if cmdConfig and cmdConfig.enabled then
    lib.addCommand(cmdConfig.command, {
        help = 'Transfer vehicle ownership to another player',
        params = {
            { name = 'plate', type = 'string', help = 'Vehicle plate' },
            { name = 'target', type = 'playerId', help = 'New owner player ID' },
        },
        restricted = acePermission
    }, function(source, args, raw)
        local plate = NormalizePlate(args.plate)
        local targetSource = args.target

        local targetPlayer = GetPlayer(targetSource)
        if not targetPlayer then
            NotifyPlayer(source, 'Garage Admin', 'Target player not found', 'error')
            return
        end

        local newOwner = isQB and targetPlayer.PlayerData.citizenid or targetPlayer.identifier

        local currentOwner = exports.oxmysql:scalarSync(
            'SELECT `' .. ownerColumn .. '` FROM `' .. tableName .. '` WHERE `plate` = ? LIMIT 1',
            { plate }
        )

        if not currentOwner then
            NotifyPlayer(source, 'Garage Admin', 'Vehicle not found: ' .. plate, 'error')
            return
        end

        local vehicles = GetAllVehicles()
        for i = 1, #vehicles do
            local veh = vehicles[i]
            if DoesEntityExist(veh) then
                local vehPlate = GetVehicleNumberPlateText(veh)
                if vehPlate and NormalizePlate(vehPlate) == plate then
                    DeleteEntity(veh)
                    break
                end
            end
        end

        local affectedRows = exports.oxmysql:updateSync(
            'UPDATE `' .. tableName .. '` SET `' .. ownerColumn .. '` = ?, `stored` = 1 WHERE `plate` = ?',
            { newOwner, plate }
        )

        if affectedRows > 0 then
            local targetName = isQB
                and (targetPlayer.PlayerData.charinfo.firstname .. ' ' .. targetPlayer.PlayerData.charinfo.lastname)
                or targetPlayer.getName()

            NotifyPlayer(source, 'Garage Admin', 'Transferred ' .. plate .. ' to ' .. targetName, 'success')
            NotifyPlayer(targetSource, 'Garage', 'You received a vehicle: ' .. plate, 'success')

            local previousOwnerSource = GetPlayerByIdentifier(currentOwner)
            if previousOwnerSource and previousOwnerSource ~= targetSource then
                NotifyPlayer(previousOwnerSource, 'Garage', 'Your vehicle (' .. plate .. ') has been transferred to another player', 'info')
            end

            print('[prism-advancedgarage] Admin ' .. GetPlayerName(source) .. ' transferred vehicle ' .. plate .. ' from ' .. currentOwner .. ' to ' .. newOwner)
        else
            NotifyPlayer(source, 'Garage Admin', 'Failed to transfer vehicle', 'error')
        end
    end)
end

cmdConfig = Config.AdminCommands.listvehicles
if cmdConfig and cmdConfig.enabled then
    lib.addCommand(cmdConfig.command, {
        help = 'List all vehicles owned by a player',
        params = {
            { name = 'target', type = 'playerId', help = 'Target player ID' },
        },
        restricted = acePermission
    }, function(source, args, raw)
        local targetSource = args.target

        local targetPlayer = GetPlayer(targetSource)
        if not targetPlayer then
            NotifyPlayer(source, 'Garage Admin', 'Player not found', 'error')
            return
        end

        local identifier = isQB and targetPlayer.PlayerData.citizenid or targetPlayer.identifier
        local targetName = isQB
            and (targetPlayer.PlayerData.charinfo.firstname .. ' ' .. targetPlayer.PlayerData.charinfo.lastname)
            or targetPlayer.getName()

        local vehicles = exports.oxmysql:executeSync(
            'SELECT `plate`, `vehicle`, `stored`, `garage_name`, `impound_location` FROM `' .. tableName .. '` WHERE `' .. ownerColumn .. '` = ?',
            { identifier }
        )

        if not vehicles or #vehicles == 0 then
            NotifyPlayer(source, 'Garage Admin', targetName .. ' has no vehicles', 'info')
            return
        end

        TriggerClientEvent('chat:addMessage', source, { args = { 'Vehicle List', targetName .. ' owns ' .. #vehicles .. ' vehicle(s):' } })

        for i, veh in ipairs(vehicles) do
            local status = veh.stored == 1 and 'Stored' or 'Out'
            if veh.impound_location then
                status = 'Impounded'
            end

            local model = veh.vehicle
            if isESX and type(model) == 'string' then
                local decoded = json.decode(model)
                model = decoded and decoded.model or 'Unknown'
            end

            TriggerClientEvent('chat:addMessage', source, {
                args = { '', i .. '. ' .. veh.plate .. ' | ' .. tostring(model) .. ' | ' .. status .. ' | ' .. (veh.garage_name or 'N/A') }
            })
        end
    end)
end

print('[prism-advancedgarage] Admin commands loaded')
