local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'

if isQB then
    QBCore = exports['qb-core']:GetCoreObject()
elseif isESX then
    ESX = exports['es_extended']:getSharedObject()
end

AddEventHandler('QBCore:Client:OnPlayerLoaded', function()
    TriggerEvent('prism-advancedgarage:client:OnPlayerLoaded')
    TriggerServerEvent('prism-advancedgarage:server:onPlayerLoaded')
end)

RegisterNetEvent('esx:playerLoaded', function()
    TriggerEvent('prism-advancedgarage:client:OnPlayerLoaded')
    TriggerServerEvent('prism-advancedgarage:server:onPlayerLoaded')
end)

RegisterTargets = function(identifier, debug, coords, options)
    CreateThread(function()
        if GetResourceState('ox_target') == 'started' then
            exports.ox_target:addBoxZone({
                coords = coords,
                size = vector3(1, 1, 1),
                rotation = 0,
                debug = debug,
                options = options
            })
        elseif GetResourceState('qb-target') == 'started' then
            exports['qb-target']:AddBoxZone(identifier, coords, 2.0, 2.0, {
                name = identifier,
                heading = 0,
                debugPoly = debug,
                minZ = coords.z - 1,
                maxZ = coords.z + 1,
            }, {
                options = options
            })
        end
    end)
end

ShowTextUI = function(text)
    lib.showTextUI(text)
end

HideTextUI = function()
    lib.hideTextUI()
end

Draw3DText = function(coords, text)
    local onScreen, _x, _y = World3dToScreen2d(coords.x, coords.y, coords.z)
    if not onScreen then return end

    SetTextScale(0.35, 0.35)
    SetTextFont(4)
    SetTextProportional(1)
    SetTextColour(255, 255, 255, 215)
    SetTextEntry("STRING")
    SetTextCentre(true)
    AddTextComponentString(text)
    DrawText(_x, _y)
end

GetVehicleProperties = function(vehicle)
    return lib.getVehicleProperties(vehicle)
end

SetVehicleProperties = function(vehicle, properties)
    lib.setVehicleProperties(vehicle, properties)
end

TriggerNotify = function(title, type, message)
    lib.notify({
        type = type,
        description = message,
        title = title,
    })
end

local cachedPlayerJob = nil
local cachedPlayerGrade = 0
local jobCacheValid = false

GetPlayerJob = function()
    if jobCacheValid and cachedPlayerJob then
        return cachedPlayerJob, cachedPlayerGrade
    end

    if isQB then
        local PlayerData = QBCore.Functions.GetPlayerData()
        if PlayerData and PlayerData.job then
            cachedPlayerJob = PlayerData.job.name
            cachedPlayerGrade = PlayerData.job.grade.level
            return cachedPlayerJob, cachedPlayerGrade
        end
    elseif isESX then
        local PlayerData = ESX.GetPlayerData()
        if PlayerData and PlayerData.job then
            cachedPlayerJob = PlayerData.job.name
            cachedPlayerGrade = PlayerData.job.grade
            return cachedPlayerJob, cachedPlayerGrade
        end
    end
    return cachedPlayerJob, cachedPlayerGrade
end

UpdateCachedJob = function(jobName, jobGrade)
    cachedPlayerJob = jobName
    cachedPlayerGrade = jobGrade or 0
    jobCacheValid = true
    SetTimeout(2000, function()
        jobCacheValid = false
    end)
end

local cachedPlayerGang = nil
local cachedGangGrade = 0
local gangCacheValid = false

GetPlayerGang = function()
    if gangCacheValid and cachedPlayerGang then
        return cachedPlayerGang, cachedGangGrade
    end

    local gangSystem = Config.GangSystem or 'auto'
    if gangSystem == 'none' then
        return nil, 0
    end

    if (gangSystem == 'auto' and GetResourceState('rcore_gangs') == 'started') or gangSystem == 'rcore_gangs' then
        local gang = exports.rcore_gangs:GetPlayerGang()
        if gang then
            cachedPlayerGang = gang.name
            cachedGangGrade = gang.rank or 0
            return cachedPlayerGang, cachedGangGrade
        end
        return nil, 0
    end

    if (gangSystem == 'auto' or gangSystem == 'qb') and isQB then
        local PlayerData = QBCore.Functions.GetPlayerData()
        if PlayerData and PlayerData.gang then
            cachedPlayerGang = PlayerData.gang.name
            cachedGangGrade = PlayerData.gang.grade and PlayerData.gang.grade.level or 0
            return cachedPlayerGang, cachedGangGrade
        end
        return nil, 0
    end

    -- ESX does not have native gang support - gangs are typically jobs
    -- Use 'custom' and edit this function if you have a gang resource for ESX
    if gangSystem == 'custom' then
        -- Custom gang integration - edit this section for your gang resource
        -- Example:
        -- local gang = exports['your_gang_resource']:GetPlayerGang()
        -- if gang then
        --     cachedPlayerGang = gang.name
        --     cachedGangGrade = gang.grade or 0
        --     return cachedPlayerGang, cachedGangGrade
        -- end
        return nil, 0
    end

    return nil, 0
end

UpdateCachedGang = function(gangName, gangGrade)
    cachedPlayerGang = gangName
    cachedGangGrade = gangGrade or 0
    gangCacheValid = true
    SetTimeout(2000, function()
        gangCacheValid = false
    end)
end

RegisterNetEvent('QBCore:Client:OnGangUpdate', function(gangInfo)
    if gangInfo then
        UpdateCachedGang(gangInfo.name, gangInfo.grade and gangInfo.grade.level or 0)
    end
end)

local cachedIdentifierAccess = {}

HasGarageAccess = function(garage)
    if not garage.Restricted then return true end

    local restriction = garage.Restricted
    local playerJob, playerGrade = GetPlayerJob()
    local playerGang, gangGrade = GetPlayerGang()

    if type(restriction) == 'string' then
        return playerJob == restriction
    end

    if type(restriction) == 'table' then
        if restriction.jobs then
            for _, job in ipairs(restriction.jobs) do
                if type(job) == 'string' then
                    if playerJob == job then return true end
                elseif type(job) == 'table' and playerJob == job.name then
                    if not job.minGrade or playerGrade >= job.minGrade then
                        return true
                    end
                end
            end
        end

        if restriction.gangs and playerGang then
            for _, gang in ipairs(restriction.gangs) do
                if type(gang) == 'string' then
                    if playerGang == gang then return true end
                elseif type(gang) == 'table' and playerGang == gang.name then
                    if not gang.minGrade or gangGrade >= gang.minGrade then
                        return true
                    end
                end
            end
        end

        if restriction.identifiers then
            local cacheKey = garage.key
            if cachedIdentifierAccess[cacheKey] ~= nil then
                return cachedIdentifierAccess[cacheKey]
            end

            local hasAccess = lib.callback.await('prism-advancedgarage:server:checkIdentifierAccess', false, restriction.identifiers)
            cachedIdentifierAccess[cacheKey] = hasAccess
            return hasAccess
        end
    end

    return false
end

RegisterNetEvent('prism-advancedgarage:client:clearIdentifierCache', function()
    cachedIdentifierAccess = {}
end)

VehicleKeysHelper = {}

local keysEnabled = Config.VehicleKeys.ENABLE

VehicleKeysHelper.HasKeys = function(plate)
    if not keysEnabled then return true end
    if not plate then return false end
    if _G.HasVehicleKeysLocal then
        return _G.HasVehicleKeysLocal(plate)
    end
    return true
end

VehicleKeysHelper.HasKeysServer = function(plate)
    if not keysEnabled then return true end
    if not plate then return false end
    if _G.HasVehicleKeys then
        return _G.HasVehicleKeys(plate)
    end
    return lib.callback.await('prism-advancedgarage:server:hasVehicleKeys', false, plate)
end

VehicleKeysHelper.GiveKeys = function(plate, vehicle)
    if not keysEnabled or not plate then return end
    TriggerEvent('prism-advancedgarage:client:giveKeys', plate)
    local netId = vehicle and NetworkGetNetworkIdFromEntity(vehicle) or nil
    if netId and netId > 0 then
        TriggerServerEvent('prism-advancedgarage:server:registerVehicleKeys', plate, netId)
    end
end

VehicleKeysHelper.RemoveKeys = function(plate)
    if not keysEnabled or not plate then return end
    TriggerEvent('prism-advancedgarage:client:removeKeys', plate)
end

local lockEnabled = Config.VehicleKeys.Lock.ENABLE

VehicleKeysHelper.ToggleLock = function(vehicle)
    if not lockEnabled or not vehicle or not DoesEntityExist(vehicle) then return end
    if _G.ToggleVehicleLock then
        _G.ToggleVehicleLock(vehicle)
    end
end

VehicleKeysHelper.IsLocked = function(vehicle)
    if not lockEnabled or not vehicle or not DoesEntityExist(vehicle) then return false end
    if _G.IsVehicleLocked then
        return _G.IsVehicleLocked(vehicle)
    end
    local lockStatus = GetVehicleDoorLockStatus(vehicle)
    return lockStatus == 2 or lockStatus == 3
end

VehicleKeysHelper.StartHotwire = function(vehicle)
    if not Config.VehicleKeys.Hotwire.ENABLE or not vehicle or not DoesEntityExist(vehicle) then return false end
    if _G.StartHotwire then
        return _G.StartHotwire(vehicle)
    end
    return false
end

VehicleKeysHelper.StartLockpick = function(vehicle)
    if not Config.VehicleKeys.Lockpick.ENABLE or not vehicle or not DoesEntityExist(vehicle) then return false end
    if _G.StartLockpick then
        return _G.StartLockpick(vehicle)
    end
    return false
end

exports('VehicleKeysHelper', function()
    return VehicleKeysHelper
end)

FuelHelper = {}

local fuelSystem = Config.FuelSystem
local fuelExportSystems = {
    LegacyFuel = true,
    ['ps-fuel'] = true,
    ['lj-fuel'] = true,
    ['cdn-fuel'] = true,
    hyon_gas_station = true,
    okokGasStation = true,
    nd_fuel = true,
    myFuel = true,
    lc_fuel = true,
    ['Renewed-Fuel'] = true,
}

FuelHelper.GetFuel = function(vehicle)
    if not DoesEntityExist(vehicle) then return 0 end

    if fuelExportSystems[fuelSystem] then
        return exports[fuelSystem]:GetFuel(vehicle)
    elseif fuelSystem == 'ti_fuel' then
        local level = exports['ti_fuel']:getFuel(vehicle)
        return level
    elseif fuelSystem == 'ox_fuel' then
        return GetVehicleFuelLevel(vehicle)
    elseif fuelSystem == 'rcore_fuel' then
        return exports.rcore_fuel:GetVehicleFuelPercentage(vehicle)
    else
        return GetVehicleFuelLevel(vehicle)
    end
end

FuelHelper.SetFuel = function(vehicle, level)
    if not DoesEntityExist(vehicle) then return end

    level = level or 100.0

    if fuelExportSystems[fuelSystem] then
        exports[fuelSystem]:SetFuel(vehicle, level)
    elseif fuelSystem == 'ti_fuel' then
        exports['ti_fuel']:setFuel(vehicle, level, nil)
    elseif fuelSystem == 'ox_fuel' then
        Entity(vehicle).state.fuel = level
    elseif fuelSystem == 'rcore_fuel' then
        exports.rcore_fuel:SetVehicleFuel(vehicle, level)
    else
        SetVehicleFuelLevel(vehicle, level + 0.0)
        DecorSetFloat(vehicle, '_FUEL_LEVEL', level + 0.0)
    end
end

exports('FuelHelper', function()
    return FuelHelper
end)

ExternalKeysHelper = {}

local externalKeySystem = Config.VehicleKeys.externalKeySystem or 'builtin'
local keysEnabled = Config.VehicleKeys.ENABLE

ExternalKeysHelper.GiveKeys = function(plate, vehicleEntity, origin)
    if not keysEnabled or not plate then return end

    origin = origin or 'garage'

    if externalKeySystem == 'builtin' then
        VehicleKeysHelper.GiveKeys(plate, vehicleEntity)
    elseif externalKeySystem == 'none' then
        return
    elseif externalKeySystem == 'qb-vehiclekeys' then
        TriggerEvent('qb-vehiclekeys:client:AddKeys', plate)
    elseif externalKeySystem == 'jaksam-vehicles-keys' then
        TriggerServerEvent('vehicles_keys:selfGiveVehicleKeys', plate)
    elseif externalKeySystem == 'mk_vehiclekeys' then
        exports['mk_vehiclekeys']:AddKey(plate)
    elseif externalKeySystem == 'qs-vehiclekeys' then
        local model = vehicleEntity and GetEntityModel(vehicleEntity) or nil
        exports['qs-vehiclekeys']:GiveKeys(plate, model)
    elseif externalKeySystem == 'wasabi_carlock' then
        exports.wasabi_carlock:GiveKey(plate)
    elseif externalKeySystem == 'cd_garage' then
        TriggerEvent('cd_garage:AddKeys', plate)
    elseif externalKeySystem == 'okokGarage' then
        TriggerEvent('okokGarage:GiveKeys', plate)
    elseif externalKeySystem == 't1ger_keys' then
        exports['t1ger_keys']:GiveKey(plate)
    elseif externalKeySystem == 'MrNewbVehicleKeys' then
        exports['MrNewbVehicleKeys']:GiveKeys(plate)
    elseif externalKeySystem == 'Renewed' then
        exports['Renewed-Vehiclekeys']:addKey(plate)
    elseif externalKeySystem == 'tgiann-hotwire' then
        exports['tgiann-hotwire']:addCarKey(plate)
    elseif externalKeySystem == 'qbx_vehiclekeys' then
        exports.qbx_vehiclekeys:GiveKeys(plate)
    elseif externalKeySystem == 'qs-advancedgarages' then
        TriggerEvent('qs-advancedgarages:client:GiveKeys', plate)
    else
        VehicleKeysHelper.GiveKeys(plate, vehicleEntity)
    end
end

ExternalKeysHelper.RemoveKeys = function(plate, vehicleEntity, origin)
    if not keysEnabled or not plate then return end

    origin = origin or 'garage'

    if externalKeySystem == 'builtin' then
        VehicleKeysHelper.RemoveKeys(plate)
    elseif externalKeySystem == 'none' then
        return
    elseif externalKeySystem == 'qb-vehiclekeys' then
        TriggerEvent('qb-vehiclekeys:client:RemoveKeys', plate)
    elseif externalKeySystem == 'jaksam-vehicles-keys' then
        TriggerServerEvent('vehicles_keys:selfRemoveVehicleKeys', plate)
    elseif externalKeySystem == 'mk_vehiclekeys' then
        exports['mk_vehiclekeys']:RemoveKey(plate)
    elseif externalKeySystem == 'qs-vehiclekeys' then
        exports['qs-vehiclekeys']:RemoveKeys(plate)
    elseif externalKeySystem == 'wasabi_carlock' then
        exports.wasabi_carlock:RemoveKey(plate)
    elseif externalKeySystem == 'cd_garage' then
        TriggerEvent('cd_garage:RemoveKeys', plate)
    elseif externalKeySystem == 'okokGarage' then
        TriggerEvent('okokGarage:RemoveKeys', plate)
    elseif externalKeySystem == 't1ger_keys' then
        exports['t1ger_keys']:RemoveKey(plate)
    elseif externalKeySystem == 'MrNewbVehicleKeys' then
        exports['MrNewbVehicleKeys']:RemoveKeys(plate)
    elseif externalKeySystem == 'Renewed' then
        exports['Renewed-Vehiclekeys']:removeKey(plate)
    elseif externalKeySystem == 'tgiann-hotwire' then
        exports['tgiann-hotwire']:removeCarKey(plate)
    elseif externalKeySystem == 'qbx_vehiclekeys' then
        exports.qbx_vehiclekeys:RemoveKeys(plate)
    elseif externalKeySystem == 'qs-advancedgarages' then
        TriggerEvent('qs-advancedgarages:client:RemoveKeys', plate)
    else
        VehicleKeysHelper.RemoveKeys(plate)
    end
end

exports('ExternalKeysHelper', function()
    return ExternalKeysHelper
end)

_G.VehicleGiveKeys = ExternalKeysHelper.GiveKeys
_G.VehicleRemoveKeys = ExternalKeysHelper.RemoveKeys

local function convertModelToHash(model)
    if type(model) == 'number' then
        return model
    elseif type(model) == 'string' then
        return joaat(model)
    end
    return 0
end

GetVehicleLabel = function(model)
    local hash = convertModelToHash(model)
    local modelName = GetDisplayNameFromVehicleModel(hash)
    return modelName
end

ProcessVehicleLabels = function(vehicles)
    if not vehicles then return vehicles end

    for i = 1, #vehicles do
        local v = vehicles[i]
        if v.vehicleName == nil or type(v.vehicleName) == 'number' then
            local model = v.model or v.vehicleName
            v.vehicleName = GetVehicleLabel(model)
        end
    end

    return vehicles
end

exports('GetVehicleLabel', GetVehicleLabel)
exports('ProcessVehicleLabels', ProcessVehicleLabels)
