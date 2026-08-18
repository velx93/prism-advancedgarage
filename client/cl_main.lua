IsUiOpened = false
isTextUIOpen = false
local isSavingVehicle = false

local InitJobGarages
local InitGangGarages

local Garages = Config.Garages
local markerEnabled = Config.MakerConfig.enable
local interactionMethod = Config.InteractionMethod
local useTextUI = interactionMethod == 'textui'
local useDrawText = interactionMethod == 'drawtext'
local useTarget = interactionMethod == 'target'
local openGarageKey = Config.Keys.OpenGarage
local saveVehicleKey = Config.Keys.SaveVehicle
local pedEnabled = Config.PedConfig.enable
local jobGaragesEnabled = Config.JobGarages and Config.JobGarages.enabled
local gangGaragesEnabled = Config.GangGarages and Config.GangGarages.enabled

local markerType, markerSizeX, markerSizeY, markerSizeZ
local markerColorR, markerColorG, markerColorB, markerColorA
local bobUpAndDown, visibilityDistance

if markerEnabled then
    local markerConfig = Config.MakerConfig.marker
    markerType = markerConfig.markerType
    markerSizeX, markerSizeY, markerSizeZ = markerConfig.size.x, markerConfig.size.y, markerConfig.size.z
    markerColorR, markerColorG, markerColorB, markerColorA = markerConfig.color.r, markerConfig.color.g, markerConfig.color.b, markerConfig.color.a
    bobUpAndDown = Config.MakerConfig.bowUpandDown
    visibilityDistance = Config.MakerConfig.markerVisibilityDistance
end

local blipConfig = Config.BlipConfiguration

local PlayerPedId = PlayerPedId
local GetEntityCoords = GetEntityCoords
local IsPedInAnyVehicle = IsPedInAnyVehicle
local Wait = Wait

local function CheckPositionOccupied(coords, radius)
    return IsPositionOccupied(coords.x, coords.y, coords.z, radius or 3.0, false, true, false, false, false, 0, false)
end

local sin, cos, rad = math.sin, math.cos, math.rad
local function CalculateOffsetPosition(baseCoords, heading, offsetDistance)
    local r = rad(heading)
    return vector4(
        baseCoords.x + (offsetDistance * sin(r)),
        baseCoords.y + (offsetDistance * cos(r)),
        baseCoords.z,
        heading
    )
end

function FindAvailableSpawnPoint(spawnCoords)
    local spawnPoints = (type(spawnCoords) == 'table' and spawnCoords[1]) and spawnCoords or { spawnCoords }

    for i = 1, #spawnPoints do
        if not CheckPositionOccupied(spawnPoints[i], 3.0) then
            return spawnPoints[i]
        end
    end

    return nil
end

lib.callback.register('prism-advancedgarage:client:getAvailableSpawnPoint', function(spawnCoords)
    return FindAvailableSpawnPoint(spawnCoords)
end)

local function MarkerThread()
    if not markerEnabled then return end

    local accessibleGarages = {}
    local function RefreshAccessibleGarages()
        accessibleGarages = {}
        for _, v in pairs(Garages) do
            if HasGarageAccess(v) then
                accessibleGarages[#accessibleGarages + 1] = v
            end
        end
    end
    RefreshAccessibleGarages()

    CreateThread(function()
        while true do
            local sleep = 500

            if not IsUiOpened then
                local coords = GetEntityCoords(PlayerPedId())

                for i = 1, #accessibleGarages do
                    local v = accessibleGarages[i]
                    local gCoords = v.garageCoords
                    local dist = #(coords - gCoords)

                    if dist <= visibilityDistance then
                        sleep = 0
                        DrawMarker(
                            markerType,
                            gCoords.x, gCoords.y, gCoords.z,
                            0.0, 0.0, 0.0,
                            180.0, 0.0, 0.0,
                            markerSizeX, markerSizeY, markerSizeZ,
                            markerColorR, markerColorG, markerColorB, markerColorA,
                            bobUpAndDown,
                            false, 2, false, nil, nil, false
                        )
                    end

                    local sCoords = v.saveVehicleCoords
                    if sCoords then
                        local sDist = #(coords - sCoords)

                        if sDist <= visibilityDistance then
                            sleep = 0
                            DrawMarker(
                                markerType,
                                sCoords.x, sCoords.y, sCoords.z,
                                0.0, 0.0, 0.0,
                                180.0, 0.0, 0.0,
                                markerSizeX, markerSizeY, markerSizeZ,
                                markerColorR, markerColorG, markerColorB, markerColorA,
                                bobUpAndDown,
                                false, 2, false, nil, nil, false
                            )
                        end
                    end
                end
            end

            Wait(sleep)
        end
    end)
end

local function InitInteractionThread()
    local saveText = Locales.Client.SaveVehicle
    local openText = Locales.Client.OpenGarage

    CreateThread(function()
        while true do
            local sleep = 1000

            if not IsUiOpened then
                local ped = PlayerPedId()
                local coords = GetEntityCoords(ped)
                local nearGarage = false
                local isInVehicle = IsPedInAnyVehicle(ped, false)

                for _, v in pairs(Garages) do
                    if HasGarageAccess(v) then
                        local garageCoords = v.garageCoords
                        local saveCoords = v.saveVehicleCoords or garageCoords
                        local checkCoords = isInVehicle and saveCoords or garageCoords
                        local dist = #(coords - checkCoords)

                        if dist <= v.InteractionDistance then
                            nearGarage = true
                            sleep = 0

                            local displayText = isInVehicle and saveText or openText
                            local controlKey = isInVehicle and saveVehicleKey or openGarageKey
                            local eventName = isInVehicle and 'prism-advancedgarage:client:saveVehicleIngarage' or 'prism-advancedgarage:client:openGarage'

                            if useTextUI then
                                if not isTextUIOpen then
                                    isTextUIOpen = true
                                    ShowTextUI(displayText)
                                end
                            elseif useDrawText then
                                Draw3DText(checkCoords, displayText)
                            end

                            if IsControlJustReleased(0, controlKey) then
                                TriggerEvent(eventName, v.key)
                            end
                            break
                        end
                    end
                end

                if not nearGarage and isTextUIOpen then
                    isTextUIOpen = false
                    HideTextUI()
                end
            elseif isTextUIOpen then
                isTextUIOpen = false
                HideTextUI()
            end

            Wait(sleep)
        end
    end)
end

local function InitRegisterThreads()
    local openLabel = Locales.target.openGarage
    local saveLabel = Locales.target.saveVehicle

    CreateThread(function()
        for _, v in pairs(Garages) do
            local garageData = v
            local hasSeparateSaveCoords = v.saveVehicleCoords ~= nil

            if hasSeparateSaveCoords then
                RegisterTargets(v.key .. '_open', Config.Debug, v.garageCoords, {
                    {
                        event = 'prism-advancedgarage:client:openGarage',
                        icon = 'fas fa-warehouse',
                        label = openLabel,
                        canInteract = function()
                            return HasGarageAccess(garageData)
                        end
                    }
                })
                RegisterTargets(v.key .. '_save', Config.Debug, v.saveVehicleCoords, {
                    {
                        event = 'prism-advancedgarage:client:saveVehicleIngarage',
                        icon = 'fas fa-car',
                        label = saveLabel,
                        canInteract = function()
                            return IsPedInAnyVehicle(PlayerPedId(), false) and HasGarageAccess(garageData)
                        end
                    }
                })
            else
                RegisterTargets(v.key, Config.Debug, v.garageCoords, {
                    {
                        event = 'prism-advancedgarage:client:openGarage',
                        icon = 'fas fa-warehouse',
                        label = openLabel,
                        canInteract = function()
                            return HasGarageAccess(garageData)
                        end
                    },
                    {
                        event = 'prism-advancedgarage:client:saveVehicleIngarage',
                        icon = 'fas fa-car',
                        label = saveLabel,
                        canInteract = function()
                            return IsPedInAnyVehicle(PlayerPedId(), false) and HasGarageAccess(garageData)
                        end
                    }
                })
            end
        end
    end)
end

local function OpenGarage(data)
    data.themeSettings = Config.ThemeSettings
    data.locale = Locales.ui
    SendNUIMessage({ action = 'openGarage', data = data })
    SetNuiFocus(true, true)
    IsUiOpened = true
end

local garageBlips = {}

local function RemoveAllGarageBlips()
    for i = 1, #garageBlips do
        local blip = garageBlips[i]
        if DoesBlipExist(blip) then
            RemoveBlip(blip)
        end
    end
    garageBlips = {}
end

local function CreateGarageBlips()
    RemoveAllGarageBlips()


    if Config.StackBlips then
        AddTextEntry('BLIP_CAT_12', 'Garages')
    end

    for _, v in pairs(Garages) do
        if v.ShowBlip and HasGarageAccess(v) then
            local cfg = blipConfig[v.garageType]
            local blip = AddBlipForCoord(v.garageCoords)
            SetBlipSprite(blip, cfg.sprite)
            SetBlipColour(blip, cfg.color)
            SetBlipScale(blip, cfg.size)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(v.label)
            EndTextCommandSetBlipName(blip)
            SetBlipAsShortRange(blip, true)
            if Config.StackBlips then
                SetBlipCategory(blip, 12)
            end
            garageBlips[#garageBlips + 1] = blip
        end
    end
end

function InitializeInteraction()
    if useDrawText or useTextUI then
        InitInteractionThread()
    elseif useTarget then
        InitRegisterThreads()
    end
end

local spawnedPeds = {}

local function SpawnGaragePeds()
    if not pedEnabled then return end

    local pedModel = Config.PedConfig.model
    local pedAnim = Config.PedConfig.anim
    local modelHash = joaat(pedModel)

    RequestModel(modelHash)
    while not HasModelLoaded(modelHash) do Wait(10) end

    local hasAnim = pedAnim and pedAnim.clip and pedAnim.anim
    if hasAnim then
        RequestAnimDict(pedAnim.clip)
        while not HasAnimDictLoaded(pedAnim.clip) do Wait(10) end
    end

    for _, garage in pairs(Garages) do
        local coords = garage.garageCoords
        local ped = CreatePed(4, modelHash, coords.x, coords.y, coords.z - 1.0, garage.pedHeading or 0.0, false, true)

        if DoesEntityExist(ped) then
            FreezeEntityPosition(ped, true)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)

            if hasAnim then
                TaskPlayAnim(ped, pedAnim.clip, pedAnim.anim, 8.0, -8.0, -1, 1, 0, false, false, false)
            end

            spawnedPeds[#spawnedPeds + 1] = ped
        end
    end

    SetModelAsNoLongerNeeded(modelHash)
end

local function SpawnJobGaragePeds()
    if not pedEnabled or not jobGaragesEnabled then return end

    local pedModel = Config.PedConfig.model
    local pedAnim = Config.PedConfig.anim
    local modelHash = joaat(pedModel)

    RequestModel(modelHash)
    while not HasModelLoaded(modelHash) do Wait(10) end

    local hasAnim = pedAnim and pedAnim.clip and pedAnim.anim
    if hasAnim then
        RequestAnimDict(pedAnim.clip)
        while not HasAnimDictLoaded(pedAnim.clip) do Wait(10) end
    end

    for _, jobData in pairs(Config.JobGarages.Locations) do
        for _, loc in ipairs(jobData.garages or {}) do
            local coords = loc.coords
            local ped = CreatePed(4, modelHash, coords.x, coords.y, coords.z - 1.0, loc.pedHeading or 0.0, false, true)

            if DoesEntityExist(ped) then
                FreezeEntityPosition(ped, true)
                SetEntityInvincible(ped, true)
                SetBlockingOfNonTemporaryEvents(ped, true)

                if hasAnim then
                    TaskPlayAnim(ped, pedAnim.clip, pedAnim.anim, 8.0, -8.0, -1, 1, 0, false, false, false)
                end

                spawnedPeds[#spawnedPeds + 1] = ped
            end
        end
    end

    SetModelAsNoLongerNeeded(modelHash)
end

function RemoveAllGaragePeds()
    for i = 1, #spawnedPeds do
        local ped = spawnedPeds[i]
        if DoesEntityExist(ped) then
            DeleteEntity(ped)
        end
    end
    spawnedPeds = {}
end

local function InitGaragePeds()
    RemoveAllGaragePeds()
    SpawnGaragePeds()
    SpawnJobGaragePeds()
end

RegisterNetEvent('prism-advancedgarage:client:OnPlayerLoaded', function()
    InitializeInteraction()
    CreateGarageBlips()
    MarkerThread()
    InitJobGarages()
    InitGangGarages()
    InitGaragePeds()
end)

RegisterNetEvent('prism-advancedgarage:client:openGarage', function(garageid)
    local Data = lib.callback.await('prism-advancedgarage:client:getGarageData', false, garageid)
    if not Data then return end
    if Data.vehicles then
        ProcessVehicleLabels(Data.vehicles)
    end
    OpenGarage(Data)
end)

local function GetVehicleGarageType(vehicle)
    local modelHash = GetEntityModel(vehicle)
    if IsThisModelAPlane(modelHash) or IsThisModelAHeli(modelHash) then
        return 'air'
    elseif IsThisModelABoat(modelHash) then
        return 'boat'
    end
    return 'car'
end

RegisterNetEvent('prism-advancedgarage:client:saveVehicleIngarage', function(garageid)
    if isSavingVehicle then
        TriggerNotify('error', Locales.notify.pleaseWait)
        return
    end

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)

    if vehicle and vehicle ~= 0 then
        isSavingVehicle = true
        local vehicleProps = GetVehicleProperties(vehicle)
        local vehicleGarageType = GetVehicleGarageType(vehicle)
        local plate = GetVehicleNumberPlateText(vehicle)
        local success, message, netId = lib.callback.await('prism-advancedgarage:server:saveVehicleInGarage', false, garageid, VehToNet(vehicle), vehicleProps, vehicleGarageType)

        if success then
            ExternalKeysHelper.RemoveKeys(plate, vehicle, 'garage')
            TaskLeaveVehicle(ped, vehicle, 0)
            while IsPedInVehicle(ped, vehicle, false) do Wait(100) end
            ClearPedTasksImmediately(ped)
            Wait(100)

            local vehToDelete = NetToVeh(netId)
            if vehToDelete and DoesEntityExist(vehToDelete) then
                SetEntityAsMissionEntity(vehToDelete, true, true)
                DeleteVehicle(vehToDelete)
            end

            TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.vehicleSaved)
        else
            local errorMessages = {
                not_owner = Locales.notify.notOwner,
                job_vehicle = Locales.notify.cannotSaveJobVehicle or 'You cannot save job vehicles in this garage',
                not_allowed_model = Locales.notify.wrongVehicleType or 'This vehicle type cannot be stored in this garage'
            }
            TriggerNotify(Locales.notify.garageTitle, 'error', errorMessages[message] or Locales.notify.saveFailed)
        end
        isSavingVehicle = false
    end
end)

AddEventHandler('onResourceStart', function(resource)
    if resource == GetCurrentResourceName() then
        TriggerEvent('prism-advancedgarage:client:OnPlayerLoaded')
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        RemoveAllGarageBlips()
        RemoveAllGaragePeds()
    end
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function()
    CreateGarageBlips()
    CreateJobGarageBlips()
end)

RegisterNetEvent('esx:setJob', function(job, lastJob)
    if job and UpdateCachedJob then
        UpdateCachedJob(job.name, job.grade)
    end
    CreateGarageBlips()
    CreateJobGarageBlips()
end)

local jobGarageBlips = {}

local function RemoveAllJobGarageBlips()
    for i = 1, #jobGarageBlips do
        local blip = jobGarageBlips[i]
        if DoesBlipExist(blip) then
            RemoveBlip(blip)
        end
    end
    jobGarageBlips = {}
end

function CreateJobGarageBlips()
    RemoveAllJobGarageBlips()
    if not jobGaragesEnabled then return end

    local playerJob = GetPlayerJob()
    if not playerJob then return end

    local jobData = Config.JobGarages.Locations[playerJob]
    if not jobData or not jobData.garages then return end


    if Config.StackBlips then
        AddTextEntry('BLIP_CAT_13', 'Job Garages')
    end

    for _, loc in ipairs(jobData.garages) do
        if loc.showBlip then
            local blip = AddBlipForCoord(loc.coords)
            SetBlipSprite(blip, loc.blipSprite or 357)
            SetBlipColour(blip, loc.blipColor or 3)
            SetBlipScale(blip, 0.7)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(loc.label)
            EndTextCommandSetBlipName(blip)
            SetBlipAsShortRange(blip, true)
            if Config.StackBlips then
                SetBlipCategory(blip, 13)
            end
            jobGarageBlips[#jobGarageBlips + 1] = blip
        end
    end
end

local function JobGarageMarkerThread()
    if not jobGaragesEnabled or not markerEnabled then return end

    CreateThread(function()
        local cachedJob = nil
        local cachedGarages = nil

        while true do
            local sleep = 500

            if not IsUiOpened then
                local playerJob = GetPlayerJob()

                if playerJob ~= cachedJob then
                    cachedJob = playerJob
                    cachedGarages = nil
                    if playerJob then
                        local jobData = Config.JobGarages.Locations[playerJob]
                        if jobData and jobData.garages then
                            cachedGarages = jobData.garages
                        end
                    end
                end

                if cachedGarages then
                    local coords = GetEntityCoords(PlayerPedId())
                    for i = 1, #cachedGarages do
                        local loc = cachedGarages[i]
                        local dist = #(coords - loc.coords)
                        if dist <= visibilityDistance then
                            sleep = 0
                            DrawMarker(
                                markerType,
                                loc.coords.x, loc.coords.y, loc.coords.z,
                                0.0, 0.0, 0.0,
                                180.0, 0.0, 0.0,
                                markerSizeX, markerSizeY, markerSizeZ,
                                markerColorR, markerColorG, markerColorB, markerColorA,
                                bobUpAndDown,
                                false, 2, false, nil, nil, false
                            )
                        end
                    end
                end
            end

            Wait(sleep)
        end
    end)
end

local function JobGarageInteractionThread()
    if not jobGaragesEnabled then return end

    CreateThread(function()
        while true do
            local sleep = 1000

            if not IsUiOpened then
                local ped = PlayerPedId()
                local coords = GetEntityCoords(ped)
                local playerJob = GetPlayerJob()
                local isInVehicle = IsPedInAnyVehicle(ped, false)

                if playerJob then
                    local jobData = Config.JobGarages.Locations[playerJob]
                    if jobData and jobData.garages then
                        for idx, loc in ipairs(jobData.garages) do
                            local dist = #(coords - loc.coords)
                            if dist <= loc.interactionDistance then
                                sleep = 0

                                local displayText = isInVehicle and '[G] Store Job Vehicle' or '[E] Open Job Garage'
                                local controlKey = isInVehicle and saveVehicleKey or openGarageKey
                                local eventName = isInVehicle and 'prism-advancedgarage:client:storeJobVehicle' or 'prism-advancedgarage:client:openJobGarage'

                                if useTextUI then
                                    if not isTextUIOpen then
                                        isTextUIOpen = true
                                        ShowTextUI(displayText)
                                    end
                                elseif useDrawText then
                                    Draw3DText(loc.coords, displayText)
                                end

                                if IsControlJustReleased(0, controlKey) then
                                    TriggerEvent(eventName, playerJob, idx, loc.garageType)
                                end
                                break
                            end
                        end
                    end
                end
            end

            Wait(sleep)
        end
    end)
end

RegisterNetEvent('prism-advancedgarage:client:openJobGarage', function(jobNameOrData, garageIndex, garageType)
    local jobName, gIndex, gType
    if type(jobNameOrData) == 'table' then
        jobName, gIndex, gType = jobNameOrData.jobName, jobNameOrData.garageIndex, jobNameOrData.garageType
    else
        jobName, gIndex, gType = jobNameOrData, garageIndex, garageType
    end

    local data = lib.callback.await('prism-advancedgarage:server:getJobGarageData', false, jobName, gIndex, gType)
    if data then
        data.isJobGarage = true
        OpenGarage(data)
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', 'Unable to access job garage')
    end
end)

RegisterNetEvent('prism-advancedgarage:client:storeJobVehicle', function(jobNameOrData, garageIndex, garageType)
    local jobName, gType
    if type(jobNameOrData) == 'table' then
        jobName, gType = jobNameOrData.jobName, jobNameOrData.garageType
    else
        jobName, gType = jobNameOrData, garageType
    end

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if not vehicle or vehicle == 0 then return end

    local plate = GetVehicleNumberPlateText(vehicle)
    local model = GetEntityModel(vehicle)
    local success, message = lib.callback.await('prism-advancedgarage:server:storeJobVehicle', false, plate, model, jobName, gType)

    if success then
        TaskLeaveVehicle(ped, vehicle, 0)
        while IsPedInVehicle(ped, vehicle, false) do Wait(100) end
        ClearPedTasksImmediately(ped)
        Wait(100)

        SetEntityAsMissionEntity(vehicle, true, true)
        DeleteVehicle(vehicle)
        TriggerNotify(Locales.notify.garageTitle, 'success', 'Vehicle stored')
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', message or 'This is not a job vehicle')
    end
end)

local function InitJobGarageTargets()
    if not jobGaragesEnabled or not useTarget then return end

    for jobName, jobData in pairs(Config.JobGarages.Locations) do
        for idx, loc in ipairs(jobData.garages or {}) do
            local garageKey = 'job_garage_' .. jobName .. '_' .. idx
            RegisterTargets(garageKey, Config.Debug, loc.coords, {
                {
                    event = 'prism-advancedgarage:client:openJobGarage',
                    icon = 'fas fa-warehouse',
                    label = 'Open ' .. loc.label,
                    args = { jobName = jobName, garageIndex = idx, garageType = loc.garageType },
                    canInteract = function()
                        return GetPlayerJob() == jobName and not IsPedInAnyVehicle(PlayerPedId(), false)
                    end
                },
                {
                    event = 'prism-advancedgarage:client:storeJobVehicle',
                    icon = 'fas fa-car',
                    label = 'Store Vehicle',
                    args = { jobName = jobName, garageIndex = idx, garageType = loc.garageType },
                    canInteract = function()
                        return GetPlayerJob() == jobName and IsPedInAnyVehicle(PlayerPedId(), false)
                    end
                }
            })
        end
    end
end

InitJobGarages = function()
    CreateJobGarageBlips()
    JobGarageMarkerThread()
    if useDrawText or useTextUI then
        JobGarageInteractionThread()
    elseif useTarget then
        InitJobGarageTargets()
    end
end

RegisterNetEvent('prism-advancedgarage:client:initJobGarages', function()
    InitJobGarages()
end)





local gangGarageBlips = {}

local function RemoveAllGangGarageBlips()
    for i = 1, #gangGarageBlips do
        local blip = gangGarageBlips[i]
        if DoesBlipExist(blip) then
            RemoveBlip(blip)
        end
    end
    gangGarageBlips = {}
end

function CreateGangGarageBlips()
    RemoveAllGangGarageBlips()
    if not gangGaragesEnabled then return end

    local playerGang = GetPlayerGang()
    if not playerGang then return end

    local gangData = Config.GangGarages.Locations[playerGang]
    if not gangData or not gangData.garages then return end


    if Config.StackBlips then
        AddTextEntry('BLIP_CAT_14', 'Gang Garages')
    end

    for _, loc in ipairs(gangData.garages) do
        if loc.showBlip then
            local blip = AddBlipForCoord(loc.coords)
            SetBlipSprite(blip, loc.blipSprite or 357)
            SetBlipColour(blip, loc.blipColor or 4)
            SetBlipScale(blip, 0.7)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentSubstringPlayerName(loc.label)
            EndTextCommandSetBlipName(blip)
            SetBlipAsShortRange(blip, true)
            if Config.StackBlips then
                SetBlipCategory(blip, 14)
            end
            gangGarageBlips[#gangGarageBlips + 1] = blip
        end
    end
end

local function GangGarageMarkerThread()
    if not gangGaragesEnabled or not markerEnabled then return end

    CreateThread(function()
        local cachedGang = nil
        local cachedGarages = nil

        while true do
            local sleep = 500

            if not IsUiOpened then
                local playerGang = GetPlayerGang()

                if playerGang ~= cachedGang then
                    cachedGang = playerGang
                    cachedGarages = nil
                    if playerGang then
                        local gangData = Config.GangGarages.Locations[playerGang]
                        if gangData and gangData.garages then
                            cachedGarages = gangData.garages
                        end
                    end
                end

                if cachedGarages then
                    local coords = GetEntityCoords(PlayerPedId())
                    for i = 1, #cachedGarages do
                        local loc = cachedGarages[i]
                        local dist = #(coords - loc.coords)
                        if dist <= visibilityDistance then
                            sleep = 0
                            DrawMarker(
                                markerType,
                                loc.coords.x, loc.coords.y, loc.coords.z,
                                0.0, 0.0, 0.0,
                                180.0, 0.0, 0.0,
                                markerSizeX, markerSizeY, markerSizeZ,
                                markerColorR, markerColorG, markerColorB, markerColorA,
                                bobUpAndDown,
                                false, 2, false, nil, nil, false
                            )
                        end
                    end
                end
            end

            Wait(sleep)
        end
    end)
end

local function GangGarageInteractionThread()
    if not gangGaragesEnabled then return end

    CreateThread(function()
        while true do
            local sleep = 1000

            if not IsUiOpened then
                local ped = PlayerPedId()
                local coords = GetEntityCoords(ped)
                local playerGang = GetPlayerGang()
                local isInVehicle = IsPedInAnyVehicle(ped, false)

                if playerGang then
                    local gangData = Config.GangGarages.Locations[playerGang]
                    if gangData and gangData.garages then
                        for idx, loc in ipairs(gangData.garages) do
                            local dist = #(coords - loc.coords)
                            if dist <= loc.interactionDistance then
                                sleep = 0

                                local useOwnedVehicles = gangData.useOwnedVehicles
                                local displayText = isInVehicle and '[G] Store Gang Vehicle' or '[E] Open Gang Garage'
                                local controlKey = isInVehicle and saveVehicleKey or openGarageKey
                                local eventName = isInVehicle
                                    and (useOwnedVehicles and 'prism-advancedgarage:client:storeGangOwnedVehicle' or 'prism-advancedgarage:client:storeGangVehicle')
                                    or 'prism-advancedgarage:client:openGangGarage'

                                if useTextUI then
                                    if not isTextUIOpen then
                                        isTextUIOpen = true
                                        ShowTextUI(displayText)
                                    end
                                elseif useDrawText then
                                    Draw3DText(loc.coords, displayText)
                                end

                                if IsControlJustReleased(0, controlKey) then
                                    TriggerEvent(eventName, playerGang, idx, loc.garageType, useOwnedVehicles)
                                end
                                break
                            end
                        end
                    end
                end
            end

            Wait(sleep)
        end
    end)
end

RegisterNetEvent('prism-advancedgarage:client:openGangGarage', function(gangNameOrData, garageIndex, garageType, useOwnedVehicles)
    local gangName, gIndex, gType, ownedVehicles
    if type(gangNameOrData) == 'table' then
        gangName = gangNameOrData.gangName
        gIndex = gangNameOrData.garageIndex
        gType = gangNameOrData.garageType
        ownedVehicles = gangNameOrData.useOwnedVehicles
    else
        gangName, gIndex, gType, ownedVehicles = gangNameOrData, garageIndex, garageType, useOwnedVehicles
    end

    local data = lib.callback.await('prism-advancedgarage:server:getGangGarageData', false, gangName, gIndex, gType, ownedVehicles)
    if data then
        data.isGangGarage = true
        data.useOwnedVehicles = ownedVehicles
        OpenGarage(data)
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', 'Unable to access gang garage')
    end
end)

RegisterNetEvent('prism-advancedgarage:client:storeGangVehicle', function(gangNameOrData, garageIndex, garageType)
    local gangName, gType
    if type(gangNameOrData) == 'table' then
        gangName, gType = gangNameOrData.gangName, gangNameOrData.garageType
    else
        gangName, gType = gangNameOrData, garageType
    end

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if not vehicle or vehicle == 0 then return end

    local plate = GetVehicleNumberPlateText(vehicle)
    local model = GetEntityModel(vehicle)
    local success, message = lib.callback.await('prism-advancedgarage:server:storeGangVehicle', false, plate, model, gangName, gType)

    if success then
        TaskLeaveVehicle(ped, vehicle, 0)
        while IsPedInVehicle(ped, vehicle, false) do Wait(100) end
        ClearPedTasksImmediately(ped)
        Wait(100)

        SetEntityAsMissionEntity(vehicle, true, true)
        DeleteVehicle(vehicle)
        TriggerNotify(Locales.notify.garageTitle, 'success', 'Vehicle stored')
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', message or 'This is not a gang vehicle')
    end
end)

RegisterNetEvent('prism-advancedgarage:client:storeGangOwnedVehicle', function(gangNameOrData, garageIndex, garageType)
    local gangName, gIndex, gType
    if type(gangNameOrData) == 'table' then
        gangName = gangNameOrData.gangName
        gIndex = gangNameOrData.garageIndex
        gType = gangNameOrData.garageType
    else
        gangName, gIndex, gType = gangNameOrData, garageIndex, garageType
    end

    local ped = PlayerPedId()
    local vehicle = GetVehiclePedIsIn(ped, false)
    if not vehicle or vehicle == 0 then return end

    local plate = GetVehicleNumberPlateText(vehicle)
    local props = GetVehicleProperties(vehicle)
    local fuel = FuelHelper.GetFuel(vehicle)

    local gangData = Config.GangGarages.Locations[gangName]
    if not gangData then
        TriggerNotify(Locales.notify.garageTitle, 'error', 'Invalid gang garage')
        return
    end

    local locationData = gangData.garages[gIndex]
    if not locationData then
        TriggerNotify(Locales.notify.garageTitle, 'error', 'Invalid garage location')
        return
    end

    local garageKey = 'gang_' .. gangName .. '_' .. gIndex

    local success, message = lib.callback.await('prism-advancedgarage:server:saveVehicle', false, plate, props, fuel, garageKey, gType)
    if success then
        ExternalKeysHelper.RemoveKeys(plate, vehicle, 'gang_garage')
        TaskLeaveVehicle(ped, vehicle, 0)
        while IsPedInVehicle(ped, vehicle, false) do Wait(100) end
        ClearPedTasksImmediately(ped)
        Wait(100)

        SetEntityAsMissionEntity(vehicle, true, true)
        DeleteVehicle(vehicle)
        TriggerNotify(Locales.notify.garageTitle, 'success', Locales.notify.saveSuccess)
    else
        TriggerNotify(Locales.notify.garageTitle, 'error', message or 'Failed to store vehicle')
    end
end)

local function InitGangGarageTargets()
    if not gangGaragesEnabled or not useTarget then return end

    for gangName, gangData in pairs(Config.GangGarages.Locations) do
        for idx, loc in ipairs(gangData.garages or {}) do
            local garageKey = 'gang_garage_' .. gangName .. '_' .. idx
            local useOwnedVehicles = gangData.useOwnedVehicles
            RegisterTargets(garageKey, Config.Debug, loc.coords, {
                {
                    event = 'prism-advancedgarage:client:openGangGarage',
                    icon = 'fas fa-warehouse',
                    label = 'Open ' .. loc.label,
                    args = { gangName = gangName, garageIndex = idx, garageType = loc.garageType, useOwnedVehicles = useOwnedVehicles },
                    canInteract = function()
                        return GetPlayerGang() == gangName and not IsPedInAnyVehicle(PlayerPedId(), false)
                    end
                },
                {
                    event = useOwnedVehicles and 'prism-advancedgarage:client:storeGangOwnedVehicle' or 'prism-advancedgarage:client:storeGangVehicle',
                    icon = 'fas fa-car',
                    label = 'Store Vehicle',
                    args = { gangName = gangName, garageIndex = idx, garageType = loc.garageType },
                    canInteract = function()
                        return GetPlayerGang() == gangName and IsPedInAnyVehicle(PlayerPedId(), false)
                    end
                }
            })
        end
    end
end

InitGangGarages = function()
    CreateGangGarageBlips()
    GangGarageMarkerThread()
    if useDrawText or useTextUI then
        GangGarageInteractionThread()
    elseif useTarget then
        InitGangGarageTargets()
    end
end

RegisterNetEvent('prism-advancedgarage:client:initGangGarages', function()
    InitGangGarages()
end)
