-- init, fuel burn, low fuel warning, optional hud, exports and the admin commands

local L = Refuel
local lowFuelWarned = false
local hudVisible = false

L.BuildLookupTables()

DecorRegister(Config.FuelDecor, 1)

function L.ResetLowFuelWarning()
    lowFuelWarned = false
end

CreateThread(function()
    local currentVehicle = 0

    while true do
        Wait(1000)

        local ped = PlayerPedId()

        if IsPedInAnyVehicle(ped, false) then
            local vehicle = GetVehiclePedIsIn(ped, false)

            if vehicle ~= currentVehicle then
                currentVehicle = vehicle
                lowFuelWarned = false

                if not L.IsVehicleBlacklisted(vehicle) then
                    local fuel
                    if DecorExistOn(vehicle, Config.FuelDecor) then
                        fuel = L.GetFuel(vehicle)
                    else
                        local nativeFuel = GetVehicleFuelLevel(vehicle)
                        if nativeFuel and nativeFuel > 1.0 then
                            fuel = L.Clamp(nativeFuel, 0.0, 100.0)
                        else
                            fuel = math.random(200, 800) / 10.0
                        end
                    end
                    L.SetFuel(vehicle, fuel)
                end
            end

            if not L.IsVehicleBlacklisted(vehicle) and GetPedInVehicleSeat(vehicle, -1) == ped then
                if IsVehicleEngineOn(vehicle) then
                    local rpm = L.Clamp(GetVehicleCurrentRpm(vehicle), 0.0, 1.0)
                    local usage = Config.FuelUsage[L.Round(rpm, 1)] or 0.0
                    local classMultiplier = Config.Classes[GetVehicleClass(vehicle)] or 1.0
                    local fuel = L.GetFuel(vehicle) - (usage * classMultiplier * (Config.ConsumptionScale or 1.0) / 10.0)

                    fuel = L.Clamp(fuel, 0.0, 100.0)
                    L.SetFuel(vehicle, fuel)

                    if fuel <= Config.LowFuel.percent and not lowFuelWarned then
                        lowFuelWarned = true
                        L.Notify('warning', 'Low fuel', ('Your tank is at **%d%%**. Find a station soon.'):format(L.Round(fuel, 0)))
                    elseif fuel >= Config.LowFuel.rearm then
                        lowFuelWarned = false
                    end
                end
            end
        else
            if currentVehicle ~= 0 then
                currentVehicle = 0
                lowFuelWarned = false
            end
        end
    end
end)

CreateThread(function()
    if not Config.HUD.enabled then return end

    local unit = Config.HUD.unit == 'kmh' and 'kmh' or 'mph'

    while true do
        Wait(200)

        local ped = PlayerPedId()
        local inVehicle = IsPedInAnyVehicle(ped, false)
        local vehicle = inVehicle and GetVehiclePedIsIn(ped, false) or 0
        local show = inVehicle and vehicle ~= 0 and not L.IsVehicleBlacklisted(vehicle)

        if show then
            local fuel, capacity = L.GetFuelLitres(vehicle)
            local speed = GetEntitySpeed(vehicle)
            if unit == 'kmh' then
                speed = speed * 3.6
            else
                speed = speed * 2.236936
            end

            L.SendNUI({
                action = 'hud',
                visible = true,
                fuel = L.GetFuel(vehicle),
                litres = fuel,
                capacity = capacity,
                speed = math.floor(speed + 0.5),
                unit = unit,
                low = L.GetFuel(vehicle) <= Config.LowFuel.percent,
            })
            hudVisible = true
        elseif hudVisible then
            hudVisible = false
            L.SendNUI({ action = 'hud', visible = false })
        end
    end
end)

function GetFuel(vehicle)
    return L.GetFuel(vehicle)
end

function SetFuel(vehicle, fuel)
    return L.SetFuel(vehicle, fuel)
end

RegisterCommand('fuelset', function(_, args)
    if not L.IsPlayerAdmin() then
        L.Notify('error', 'Fuel', 'You do not have permission to use this command.')
        return
    end

    local ped = PlayerPedId()
    local vehicle = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or L.GetClosestVehicle(GetEntityCoords(ped), 12.0)
    if not vehicle then
        L.Notify('error', 'Fuel', 'No vehicle nearby.')
        return
    end

    local value = tonumber(args[1])
    if not value then
        L.Notify('info', 'Fuel', 'Usage: /fuelset <0-100>')
        return
    end

    value = L.Clamp(value, 0.0, 100.0)
    L.SetFuel(vehicle, value)
    L.ResetLowFuelWarning()
    L.Notify('success', 'Fuel set', ('%s is now at **%.0f%%**.'):format(L.GetModelName(vehicle), value))
end, false)

RegisterCommand('fueldebug', function()
    if not L.IsPlayerAdmin() then
        L.Notify('error', 'Fuel', 'You do not have permission to use this command.')
        return
    end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local station = L.GetNearestStation(coords)
    local vehicle = IsPedInAnyVehicle(ped, false) and GetVehiclePedIsIn(ped, false) or L.GetClosestVehicle(coords, 15.0)

    print('[refuel] fueldebug')
    print(('  station: %s'):format(station and station.name or 'none'))

    if vehicle then
        local litres, capacity = L.GetFuelLitres(vehicle)
        print(('  vehicle: %s [%s] class %d'):format(L.GetModelName(vehicle), L.GetPlate(vehicle), GetVehicleClass(vehicle)))
        print(('  fuel: %.1f%% | %.1f / %.1f L | blacklisted: %s'):format(L.GetFuel(vehicle), litres, capacity, tostring(L.IsVehicleBlacklisted(vehicle))))
    else
        print('  vehicle: none nearby')
    end

    L.Notify('info', 'Fuel debug', station and ('Nearest station: ' .. station.name) or 'No station nearby.')
end, false)

RegisterCommand('fuelscan', function()
    if not L.IsPlayerAdmin() then
        L.Notify('error', 'Fuel', 'You do not have permission to use this command.')
        return
    end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local station = L.GetNearestStation(coords)
    local found = 0

    print('[refuel] fuelscan')
    if station then
        print(('  station: %s (%.2f, %.2f, %.2f)'):format(station.name, station.coords.x, station.coords.y, station.coords.z))
    else
        print('  station: none in range')
    end

    for model in pairs(Config.PumpModels) do
        local object = GetClosestObjectOfType(coords.x, coords.y, coords.z, 20.0, model, false, true, true)
        if object and object ~= 0 and DoesEntityExist(object) then
            local pumpCoords = GetEntityCoords(object)
            local distance = #(coords - pumpCoords)
            print(('  pump model %d at %.2f, %.2f, %.2f (%.1fm)'):format(model, pumpCoords.x, pumpCoords.y, pumpCoords.z, distance))
            found = found + 1
        end
    end

    if found == 0 then
        print('  no pump props within 20m')
    end

    L.Notify('info', 'Fuel scan', ('%d pump prop(s) found. Check the console.'):format(found))
end, false)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    SetNuiFocus(false, false)
    L.SendNUI({ action = 'forceClose' })
end)
