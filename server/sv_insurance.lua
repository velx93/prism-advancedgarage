local isQB = Config.Framework == 'qb' or Config.Framework == 'qbx'
local isESX = Config.Framework == 'esx'
local tableName = isESX and 'owned_vehicles' or 'player_vehicles'
local ownerColumn = isESX and 'owner' or 'citizenid'

local function NormalizePlate(plate)
    if not plate then return '' end
    return string.upper(string.gsub(tostring(plate), '%s+', ''))
end

local function GetPlayerIdentifier(source)
    local player = GetPlayer(source)
    if not player then return nil end

    if isQB then
        return player.PlayerData.citizenid
    elseif isESX then
        return player.identifier
    end
    return nil
end

local function IsInsuranceEnabled()
    return Config.Insurance and Config.Insurance.enabled
end

local function GetInsuranceTier(tierName)
    if not Config.Insurance or not Config.Insurance.tiers then return nil end
    return Config.Insurance.tiers[tierName]
end

local function GetVehicleInsurance(plate)
    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT `insurance_type`, `insurance_expires` FROM `' .. tableName .. '` WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ? LIMIT 1'
    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    if result then
        local isExpired = true
        if result.insurance_expires then
            local expiresTimestamp = os.time({
                year = tonumber(string.sub(result.insurance_expires, 1, 4)),
                month = tonumber(string.sub(result.insurance_expires, 6, 7)),
                day = tonumber(string.sub(result.insurance_expires, 9, 10)),
                hour = tonumber(string.sub(result.insurance_expires, 12, 13) or 0),
                min = tonumber(string.sub(result.insurance_expires, 15, 16) or 0),
                sec = tonumber(string.sub(result.insurance_expires, 18, 19) or 0)
            })
            isExpired = os.time() > expiresTimestamp
        end

        return {
            type = result.insurance_type,
            expires = result.insurance_expires,
            isExpired = isExpired,
            isActive = result.insurance_type ~= nil and not isExpired
        }
    end

    return { type = nil, expires = nil, isExpired = true, isActive = false }
end

local function GetWeeklyClaimsCount(plate, owner)
    local normalizedPlate = NormalizePlate(plate)
    local query = 'SELECT COUNT(*) as count FROM `vehicle_insurance_claims` WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ? AND `claimed_at` >= DATE_SUB(NOW(), INTERVAL 7 DAY)'
    local result = exports.oxmysql:singleSync(query, { normalizedPlate })

    return result and result.count or 0
end

local function PurchaseInsurance(source, plate, tierName)
    if not IsInsuranceEnabled() then
        return false, 'Insurance system is disabled'
    end

    local tier = GetInsuranceTier(tierName)
    if not tier then
        return false, 'Invalid insurance tier'
    end

    local player = GetPlayer(source)
    if not player then
        return false, 'Player not found'
    end

    local identifier = GetPlayerIdentifier(source)
    if not identifier then
        return false, 'Could not get player identifier'
    end

    local normalizedPlate = NormalizePlate(plate)
    local ownerQuery = 'SELECT `' .. ownerColumn .. '` FROM `' .. tableName .. '` WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ? LIMIT 1'
    local ownerResult = exports.oxmysql:singleSync(ownerQuery, { normalizedPlate })

    if not ownerResult or ownerResult[ownerColumn] ~= identifier then
        return false, 'You do not own this vehicle'
    end

    if not HasMoney(player, tier.price) then
        return false, 'Not enough money'
    end

    RemoveMoney(player, tier.price)

    local duration = Config.Insurance.duration or 7
    local expiresAt = os.date('%Y-%m-%d %H:%M:%S', os.time() + (duration * 24 * 60 * 60))
    local expiresFormatted = os.date('%d-%m-%Y', os.time() + (duration * 24 * 60 * 60))

    local updateQuery = 'UPDATE `' .. tableName .. '` SET `insurance_type` = ?, `insurance_expires` = ? WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ?'
    exports.oxmysql:execute(updateQuery, { tierName, expiresAt, normalizedPlate })

    return true, {
        type = tierName,
        label = tier.label,
        expires = expiresFormatted,
        color = tier.color,
        coverage = tier.impoundCoverage
    }
end

local function FileInsuranceClaim(source, plate, claimType, originalCost)
    if not IsInsuranceEnabled() then
        return false, 'Insurance system is disabled', 0
    end

    local player = GetPlayer(source)
    if not player then
        return false, 'Player not found', 0
    end

    local identifier = GetPlayerIdentifier(source)
    if not identifier then
        return false, 'Could not get player identifier', 0
    end

    local insurance = GetVehicleInsurance(plate)
    if not insurance.isActive then
        return false, 'Vehicle has no active insurance', 0
    end

    local tier = GetInsuranceTier(insurance.type)
    if not tier then
        return false, 'Invalid insurance tier', 0
    end

    local claimsCount = GetWeeklyClaimsCount(plate, identifier)
    local maxClaims = Config.Insurance.maxClaimsPerWeek or 3

    if claimsCount >= maxClaims then
        return false, 'Weekly claims limit reached (' .. maxClaims .. '/' .. maxClaims .. ')', 0
    end

    local coveragePercent = 0
    if claimType == 'impound' then
        coveragePercent = tier.impoundCoverage or 0
    end

    local amountCovered = math.floor(originalCost * (coveragePercent / 100))
    local playerPays = originalCost - amountCovered

    local normalizedPlate = NormalizePlate(plate)
    local insertQuery = 'INSERT INTO `vehicle_insurance_claims` (`plate`, `owner`, `insurance_type`, `claim_type`, `amount_covered`) VALUES (?, ?, ?, ?, ?)'
    exports.oxmysql:execute(insertQuery, { normalizedPlate, identifier, insurance.type, claimType, amountCovered })

    return true, {
        originalCost = originalCost,
        amountCovered = amountCovered,
        playerPays = playerPays,
        coveragePercent = coveragePercent,
        claimsUsed = claimsCount + 1,
        claimsMax = maxClaims
    }, playerPays
end

local function CancelInsurance(source, plate)
    if not IsInsuranceEnabled() then
        return false, 'Insurance system is disabled'
    end

    local player = GetPlayer(source)
    if not player then
        return false, 'Player not found'
    end

    local identifier = GetPlayerIdentifier(source)
    if not identifier then
        return false, 'Could not get player identifier'
    end

    local normalizedPlate = NormalizePlate(plate)
    local ownerQuery = 'SELECT `' .. ownerColumn .. '` FROM `' .. tableName .. '` WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ? LIMIT 1'
    local ownerResult = exports.oxmysql:singleSync(ownerQuery, { normalizedPlate })

    if not ownerResult or ownerResult[ownerColumn] ~= identifier then
        return false, 'You do not own this vehicle'
    end

    local updateQuery = 'UPDATE `' .. tableName .. '` SET `insurance_type` = NULL, `insurance_expires` = NULL WHERE UPPER(REPLACE(`plate`, \' \', \'\')) = ?'
    exports.oxmysql:execute(updateQuery, { normalizedPlate })

    return true, 'Insurance cancelled'
end

local function GetInsuranceInfo(plate)
    local insurance = GetVehicleInsurance(plate)

    if not insurance.isActive then
        return {
            hasInsurance = false,
            type = nil,
            label = nil,
            expires = nil,
            color = nil,
            claimsUsed = 0,
            claimsMax = Config.Insurance.maxClaimsPerWeek or 3
        }
    end

    local tier = GetInsuranceTier(insurance.type)
    local claimsCount = GetWeeklyClaimsCount(plate, '')

    return {
        hasInsurance = true,
        type = insurance.type,
        label = tier and tier.label or insurance.type,
        expires = insurance.expires,
        color = tier and tier.color or '#9CA3AF',
        coverage = tier and tier.impoundCoverage or 0,
        claimsUsed = claimsCount,
        claimsMax = Config.Insurance.maxClaimsPerWeek or 3
    }
end

lib.callback.register('prism-advancedgarage:server:getInsuranceInfo', function(source, plate)
    if not IsInsuranceEnabled() then
        return { enabled = false }
    end

    local info = GetInsuranceInfo(plate)
    info.enabled = true
    info.tiers = {}

    for tierName, tierData in pairs(Config.Insurance.tiers) do
        info.tiers[tierName] = {
            name = tierName,
            label = tierData.label,
            price = tierData.price,
            impoundCoverage = tierData.impoundCoverage,
            color = tierData.color
        }
    end

    return info
end)

lib.callback.register('prism-advancedgarage:server:purchaseInsurance', function(source, plate, tierName)
    local success, result = PurchaseInsurance(source, plate, tierName)
    return success, result
end)

lib.callback.register('prism-advancedgarage:server:cancelInsurance', function(source, plate)
    local success, result = CancelInsurance(source, plate)
    return success, result
end)

lib.callback.register('prism-advancedgarage:server:getInsuranceCoverage', function(source, plate, claimType, originalCost)
    if not IsInsuranceEnabled() then
        return false, nil, originalCost
    end

    local insurance = GetVehicleInsurance(plate)
    if not insurance.isActive then
        return false, nil, originalCost
    end

    local tier = GetInsuranceTier(insurance.type)
    if not tier then
        return false, nil, originalCost
    end

    local claimsCount = GetWeeklyClaimsCount(plate, '')
    local maxClaims = Config.Insurance.maxClaimsPerWeek or 3

    if claimsCount >= maxClaims then
        return false, { reason = 'claims_limit' }, originalCost
    end

    local coveragePercent = 0
    if claimType == 'impound' then
        coveragePercent = tier.impoundCoverage or 0
    end

    local amountCovered = math.floor(originalCost * (coveragePercent / 100))
    local playerPays = originalCost - amountCovered

    return true, {
        tierLabel = tier.label,
        coveragePercent = coveragePercent,
        originalCost = originalCost,
        amountCovered = amountCovered,
        playerPays = playerPays,
        claimsUsed = claimsCount,
        claimsMax = maxClaims
    }, playerPays
end)

exports('GetVehicleInsurance', GetVehicleInsurance)
exports('FileInsuranceClaim', FileInsuranceClaim)
exports('GetInsuranceInfo', GetInsuranceInfo)
exports('IsInsuranceEnabled', IsInsuranceEnabled)

_G.GetVehicleInsurance = GetVehicleInsurance
_G.FileInsuranceClaim = FileInsuranceClaim
_G.GetInsuranceInfo = GetInsuranceInfo
_G.IsInsuranceEnabled = IsInsuranceEnabled
