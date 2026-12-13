-- jerry can, pours into a nearby car with a progress card

local L = Refuel
local pouring = false

function Refuel.IsPouring()
    return pouring
end

function Refuel.StartPour(vehicle)
    if pouring or not Config.JerryCan.enabled then return end
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return end

    local ped = PlayerPedId()

    if IsPedInAnyVehicle(ped, false) then
        L.Notify('error', 'Jerry can', Config.Strings.exitVehicle)
        return
    end

    if not HasPedGotWeapon(ped, Config.JerryCanWeapon, false) then
        L.Notify('error', 'Jerry can', 'You do not have a jerry can.')
        return
    end

    local canLitres = L.GetCanLitres(ped)
    if canLitres <= 0.05 then
        L.Notify('warning', 'Jerry can', Config.Strings.jerryCanEmpty)
        return
    end

    if GetPedInVehicleSeat(vehicle, -1) ~= 0 then
        L.Notify('error', 'Jerry can', 'The vehicle is occupied.')
        return
    end

    if IsVehicleEngineOn(vehicle) then
        L.Notify('warning', 'Jerry can', Config.Strings.engineOn)
        return
    end

    local capacity = math.max(1.0, L.GetVehicleCapacity(vehicle))
    if L.GetFuel(vehicle) >= 99.9 then
        L.Notify('info', 'Jerry can', Config.Strings.tankFull)
        return
    end

    pouring = true
    L.HidePrompt()

    L.SendNUI({
        action = 'pourStart',
        title = 'Pouring jerry can',
        subtitle = L.GetModelName(vehicle),
        litres = canLitres,
        target = canLitres,
        canLitres = canLitres,
        capacity = Config.JerryCan.capacity,
        fuel = L.GetFuel(vehicle),
    })

    CreateThread(function()
        local added = 0.0
        local remaining = canLitres
        local stopReason = nil
        local completed = false

        L.PlayFuelAnim()

        local nextStep = GetGameTimer() + 200

        while pouring do
            Wait(0)

            if IsControlJustReleased(0, 38) then
                stopReason = 'Cancelled'
                break
            end

            if GetGameTimer() >= nextStep then
                nextStep = nextStep + 200
                local currentPed = PlayerPedId()

                if not DoesEntityExist(vehicle) then
                    stopReason = 'The vehicle is no longer available.'
                    break
                end

                if IsPedInAnyVehicle(currentPed, false) or GetPedInVehicleSeat(vehicle, -1) ~= 0 then
                    stopReason = 'The vehicle is occupied.'
                    break
                end

                if IsVehicleEngineOn(vehicle) then
                    stopReason = Config.Strings.engineOn
                    break
                end

                if #(GetEntityCoords(currentPed) - GetEntityCoords(vehicle)) > Config.Pump.vehicleDistance then
                    stopReason = 'You moved away from the vehicle.'
                    break
                end

                local vehicleFuel = L.GetFuel(vehicle)
                if vehicleFuel >= 99.95 then
                    completed = true
                    break
                end

                if remaining <= 0.01 then
                    completed = true
                    break
                end

                local availablePercent = 100.0 - vehicleFuel
                local availableLitres = (availablePercent / 100.0) * capacity
                local step = math.min(Config.JerryCan.pourRate * 0.2, remaining, availableLitres)
                if step <= 0.0 then
                    completed = true
                    break
                end

                added = added + step
                remaining = remaining - step

                L.SetFuel(vehicle, vehicleFuel + (step / capacity) * 100.0)
                L.SetCanLitres(currentPed, remaining)

                L.SendNUI({
                    action = 'pourProgress',
                    litres = remaining,
                    target = canLitres,
                    canLitres = remaining,
                    capacity = Config.JerryCan.capacity,
                    fuel = L.GetFuel(vehicle),
                    added = added,
                })
            end
        end

        if not stopReason then completed = true end

        pouring = false
        L.StopFuelAnim()

        L.SendNUI({
            action = 'pourEnd',
            completed = completed,
            added = added,
            reason = stopReason,
        })

        if completed and added > 0.0 then
            L.Notify('success', 'Jerry can', ('Poured **%.1f L** into the vehicle.'):format(added))
            TriggerEvent('refuel:client:refueled', vehicle, added)
        elseif stopReason and added > 0.0 then
            L.Notify('warning', 'Jerry can', ('Stopped after **%.1f L**. %s'):format(added, stopReason))
        elseif stopReason then
            L.Notify('warning', 'Jerry can', stopReason)
        end
    end)
end
