local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'

if isQB then
    QBCore = exports['qb-core']:GetCoreObject()
elseif isESX then
    ESX = exports['es_extended']:getSharedObject()
end

local garageCache = {}
local garageList = {}

local function BuildGarageCache()
    garageCache = {}
    garageList = {}
    for _, v in pairs(Config.Garages) do
        garageCache[v.key] = v
        garageList[#garageList + 1] = {
            id = v.key,
            label = v.label,
            garageType = v.garageType
        }
    end
end

BuildGarageCache()

GetPlayer = function(src)
    if isESX then
        return ESX.GetPlayerFromId(src)
    elseif isQB then
        return QBCore.Functions.GetPlayer(src)
    end
end

GetPlayerName = function(player)
    if isESX then
        return player.getName()
    elseif isQB then
        local charinfo = player.PlayerData.charinfo
        return charinfo.firstname .. ' ' .. charinfo.lastname
    end
end

GetPlayerJobServer = function(player)
    if isESX then
        if player and player.job then
            return player.job.name, player.job.grade
        end
    elseif isQB then
        local pd = player and player.PlayerData
        if pd and pd.job then
            return pd.job.name, pd.job.grade.level
        end
    end
    return nil, 0
end

GetPlayerGangServer = function(player, source)
    local gangSystem = Config.GangSystem or 'auto'

    if gangSystem == 'none' then
        return nil, 0
    end

    if (gangSystem == 'auto' and GetResourceState('rcore_gangs') == 'started') or gangSystem == 'rcore_gangs' then
        if source then
            local gang = exports.rcore_gangs:GetPlayerGang(source)
            if gang then
                return gang.name, gang.rank or 0
            end
        end
        return nil, 0
    end

    if (gangSystem == 'auto' or gangSystem == 'qb') and isQB then
        local pd = player and player.PlayerData
        if pd and pd.gang then
            return pd.gang.name, pd.gang.grade and pd.gang.grade.level or 0
        end
        return nil, 0
    end

    -- ESX does not have native gang support
    -- Use 'custom' and edit this function if you have a gang resource for ESX
    if gangSystem == 'custom' then
        -- Custom gang integration - edit this section for your gang resource
        -- Example:
        -- local gang = exports['your_gang_resource']:GetPlayerGang(source)
        -- if gang then
        --     return gang.name, gang.grade or 0
        -- end
        return nil, 0
    end

    return nil, 0
end

local vehicleLabelCache = {}
GetVehicleLabelFromModel = function(model)
    if not model then return 'Unknown' end
    if type(model) == 'number' then return 'Vehicle' end

    local cached = vehicleLabelCache[model]
    if cached then return cached end

    local label = model:gsub("^%l", string.upper)
    vehicleLabelCache[model] = label
    return label
end

HasMoney = function(player, amount)
    if isESX then
        local cash = player.getAccount('money').money
        local bank = player.getAccount('bank').money
        return (cash + bank) >= amount
    elseif isQB then
        local money = player.PlayerData.money
        return (money.cash or 0) + (money.bank or 0) >= amount
    end
    return false
end

RemoveMoney = function(player, amount)
    if isESX then
        local cash = player.getAccount('money').money
        if cash >= amount then
            player.removeAccountMoney('money', amount)
        else
            local remaining = amount - cash
            if cash > 0 then
                player.removeAccountMoney('money', cash)
            end
            player.removeAccountMoney('bank', remaining)
        end
    elseif isQB then
        local cash = player.PlayerData.money.cash or 0
        if cash >= amount then
            player.Functions.RemoveMoney('cash', amount)
        else
            local remaining = amount - cash
            if cash > 0 then
                player.Functions.RemoveMoney('cash', cash)
            end
            player.Functions.RemoveMoney('bank', remaining)
        end
    end
end

GetGarages = function()
    return garageList
end

GetGarageData = function(garageid)
    return garageCache[garageid]
end

SpawnVehicleServer = function(model, coords, heading, vehicleType, playerSource)
    local vehType = vehicleType or 'automobile'
    local vehicle = nil
    local netId = nil
    local modelHash = nil

    if type(model) == 'number' then
        modelHash = model
    elseif type(model) == 'string' then
        local numModel = tonumber(model)
        if numModel then
            modelHash = numModel
        else
            modelHash = joaat(model)
        end
    else
        return nil, nil
    end

    if isESX then
        local spawnPromise = promise.new()

        ESX.OneSync.SpawnVehicle(modelHash, coords, heading, {}, function(networkId)
            if networkId and networkId > 0 then
                local veh = NetworkGetEntityFromNetworkId(networkId)
                spawnPromise:resolve({ vehicle = veh, netId = networkId })
            else
                spawnPromise:resolve(nil)
            end
        end)

        local result = Citizen.Await(spawnPromise)
        if result then
            vehicle = result.vehicle
            netId = result.netId
        end
    elseif isQB then
        local source = playerSource or 0

        vehicle = QBCore.Functions.CreateVehicle(source, modelHash, vehType, coords, false)

        if vehicle and vehicle ~= 0 and DoesEntityExist(vehicle) then
            SetEntityHeading(vehicle, heading)
            local success = lib.waitFor(function()
                local id = NetworkGetNetworkIdFromEntity(vehicle)
                if id and id > 0 then
                    netId = id
                    return true
                end
            end, nil, 5000)

            if not success then
                if DoesEntityExist(vehicle) then
                    DeleteEntity(vehicle)
                end
                return nil, nil
            end
        end
    end

    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return nil, nil
    end

    if not netId or netId <= 0 then
        if DoesEntityExist(vehicle) then
            DeleteEntity(vehicle)
        end
        return nil, nil
    end

    return vehicle, netId
end
