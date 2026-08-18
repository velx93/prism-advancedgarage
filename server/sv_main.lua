AddEventHandler('txAdmin:events:serverShuttingDown', function()
    if Config.ResetGarageOnRestart then
        local tableName = Config.Framework == 'esx' and 'owned_vehicles' or 'player_vehicles'

        exports.oxmysql:update('UPDATE `' .. tableName .. '` SET `stored` = ?', { true }, function(affectedRows)
            if affectedRows and affectedRows > 0 then
                print('[prism-advancedgarage] Reset ' .. affectedRows .. ' vehicles to stored state')
            end
        end)
    end
end)
