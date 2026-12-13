-- pump detection, the pump menu, refuel sessions and station blips

local L = Refuel

local nearStation = nil
local nearPump = 0
local atPump = false
local nearbyVehicle = nil
local panelOpen = false
local lastPanelClose = 0

local refuel = {
    running = false,
    cancelled = false,
    mode = nil,
    vehicle = 0,
    anchor = nil,
    reason = nil,
}

local function isNearPump(station)
    if not station then return false, 0, 0.0 end

    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local stationDistance = #(coords - station.coords)
    if stationDistance > (station.radius or 35.0) then return false, 0, stationDistance end

    local pump, pumpDistance = L.FindNearestPump(station)
    if pump ~= 0 then
        return pumpDistance <= Config.Pump.pumpDistance + 0.75, pump, pumpDistance
    end

    return stationDistance <= Config.Pump.fallbackDistance, 0, stationDistance
end

local function getEligibleVehicle(coords)
    local vehicle = L.GetClosestVehicle(coords, Config.Pump.vehicleDistance + 2.0)
    if not vehicle then return nil end
    if L.IsVehicleBlacklisted(vehicle) then return nil end
    if #(coords - GetEntityCoords(vehicle)) > Config.Pump.vehicleDistance then return nil end
    if GetPedInVehicleSeat(vehicle, -1) ~= 0 then return nil end
    return vehicle
end

local function validateVehicle(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then
        return false, 'No vehicle nearby.'
    end

    local ped = PlayerPedId()
    if IsPedInAnyVehicle(ped, false) then
        return false, Config.Strings.exitVehicle
    end

    local coords = GetEntityCoords(ped)
    if #(coords - GetEntityCoords(vehicle)) > Config.Pump.vehicleDistance + 1.0 then
        return false, 'That vehicle is too far away.'
    end

    if GetPedInVehicleSeat(vehicle, -1) ~= 0 then
        return false, 'The vehicle is occupied.'
    end

    if Config.Pump.requireEngineOff and IsVehicleEngineOn(vehicle) then
        return false, Config.Strings.engineOn
    end

    return true
end

local function setPanelFocus(open)
    panelOpen = open
    SetNuiFocus(open, open)
    if not open then
        lastPanelClose = GetGameTimer()
    end
end

local function closePanel()
    if not panelOpen then return end
    setPanelFocus(false)
    L.SendNUI({ action = 'panelClose' })
    L.HidePrompt()
end

local function buildPanelData(preferredMode)
    local ped = PlayerPedId()
    local coords = GetEntityCoords(ped)
    local vehicle = nearbyVehicle

    if vehicle and (not DoesEntityExist(vehicle) or #(coords - GetEntityCoords(vehicle)) > Config.Pump.vehicleDistance + 1.0) then
        vehicle = nil
    end

    if not vehicle then
        vehicle = getEligibleVehicle(coords)
    end

    local canLitres = L.GetCanLitres(ped)
    local hasCan = HasPedGotWeapon(ped, Config.JerryCanWeapon, false)
    local mode = preferredMode

    if mode ~= 'can' and vehicle then
        mode = 'vehicle'
    elseif mode ~= 'vehicle' then
        mode = 'can'
    end

    local data = {
        brand = Config.Brand,
        tagline = Config.Tagline,
        station = nearStation and nearStation.name or 'Fuel Station',
        mode = mode,
        engineOn = vehicle and IsVehicleEngineOn(vehicle) or false,
        vehicle = nil,
        can = {
            owned = hasCan,
            litres = canLitres,
            capacity = Config.JerryCan.capacity,
        },
        strings = {
            complimentary = Config.Strings.complimentary,
            tankFull = Config.Strings.tankFull,
            engineOn = Config.Strings.engineOn,
            takeCan = Config.Strings.takeCan,
            fillCan = Config.Strings.fillCan,
        },
    }

    if vehicle then
        local percent = L.GetFuel(vehicle)
        local litres, capacity = L.GetFuelLitres(vehicle)
        data.vehicle = {
            label = L.GetModelName(vehicle),
            plate = L.GetPlate(vehicle),
            fuel = percent,
            litres = litres,
            capacity = capacity,
        }
    end

    return data, vehicle
end

local function openPanel(preferredMode)
    if panelOpen or refuel.running then return end
    if GetGameTimer() - lastPanelClose < 350 then return end

    local atPumpNow = isNearPump(nearStation)
    if not atPumpNow then
        L.Notify('error', 'Fuel', 'Move closer to the pump.')
        return
    end

    local data, vehicle = buildPanelData(preferredMode)
    nearbyVehicle = vehicle
    setPanelFocus(true)
    L.SendNUI({ action = 'panelOpen', data = data })
    L.HidePrompt()
end

local function finishRefuel(completed, added, mode, vehicle)
    refuel.running = false

    L.StopFuelAnim()
    L.ResetLowFuelWarning()

    if panelOpen then
        L.SendNUI({
            action = 'refuelFinished',
            completed = completed,
            added = added or 0.0,
            mode = mode,
            reason = refuel.reason,
        })

        SetTimeout(1400, function()
            closePanel()
        end)
    end

    if completed then
        if mode == 'can' then
            L.Notify('success', 'Jerry can', ('Filled your jerry can with **%.1f L**.'):format(added))
        elseif vehicle and vehicle ~= 0 then
            L.Notify('success', 'Refuelled', ('Added **%.1f L** to your %s.'):format(added, L.GetModelName(vehicle)))
            TriggerEvent('refuel:client:refueled', vehicle, added)
        end
    else
        L.Notify('warning', 'Refuelling stopped', refuel.reason or Config.Strings.cancel)
    end

    refuel.mode = nil
    refuel.vehicle = 0
    refuel.anchor = nil
    refuel.reason = nil
    refuel.cancelled = false
    lastPanelClose = GetGameTimer()
end

local function runVehicleRefuel(vehicle, amount)
    local startFuel = L.GetFuel(vehicle)
    local capacity = L.GetVehicleCapacity(vehicle)
    local startLitres = (startFuel / 100.0) * capacity
    local target = L.Clamp(amount, 0.0, capacity - startLitres)
    local added = 0.0

    local pumpCoords = refuel.anchor or GetEntityCoords(vehicle)
    local anchorRadius = refuel.anchor and 6.0 or (Config.Pump.vehicleDistance + 3.0)

    L.PlayFuelAnim()

    while refuel.running do
        Wait(200)

        if not DoesEntityExist(vehicle) then
            refuel.reason = 'The vehicle is no longer available.'
            refuel.running = false
            break
        end

        local currentPed = PlayerPedId()

        if IsPedInAnyVehicle(currentPed, false) then
            refuel.reason = Config.Strings.exitVehicle
            refuel.running = false
            break
        end

        if Config.Pump.requireEngineOff and IsVehicleEngineOn(vehicle) then
            refuel.reason = Config.Strings.engineOn
            refuel.running = false
            break
        end

        if #(GetEntityCoords(currentPed) - pumpCoords) > anchorRadius then
            refuel.reason = 'You moved away from the pump.'
            refuel.running = false
            break
        end

        local step = math.min(Config.Pump.rate * 0.2, target - added)
        if step <= 0.0 then break end

        added = added + step
        local newFuel = L.Clamp(startFuel + (added / capacity) * 100.0, 0.0, 100.0)
        L.SetFuel(vehicle, newFuel)

        L.SendNUI({
            action = 'refuelProgress',
            mode = 'vehicle',
            added = added,
            target = target,
            litres = startLitres + added,
            capacity = capacity,
            fuel = newFuel,
        })
    end

    finishRefuel(not refuel.cancelled and added >= target - 0.02, added, 'vehicle', vehicle)
end

local function runCanRefuel(amount)
    local startLitres = L.GetCanLitres(PlayerPedId())
    local capacity = Config.JerryCan.capacity
    local target = L.Clamp(amount, 0.0, capacity - startLitres)
    local added = 0.0
    local pumpCoords = refuel.anchor or GetEntityCoords(PlayerPedId())

    L.PlayFuelAnim()

    while refuel.running do
        Wait(200)

        local currentPed = PlayerPedId()
        if #(GetEntityCoords(currentPed) - pumpCoords) > 6.0 then
            refuel.reason = 'You moved away from the pump.'
            refuel.running = false
            break
        end

        local step = math.min(Config.Pump.rate * 0.2, target - added)
        if step <= 0.0 then break end

        added = added + step
        L.SetCanLitres(currentPed, startLitres + added)

        L.SendNUI({
            action = 'refuelProgress',
            mode = 'can',
            added = added,
            target = target,
            litres = startLitres + added,
            capacity = capacity,
        })
    end

    finishRefuel(not refuel.cancelled and added >= target - 0.02, added, 'can', 0)
end

local function startRefuel(mode, amount)
    if refuel.running then return false, 'A refuel is already in progress.' end
    if not nearStation then return false, 'No station nearby.' end

    local ok = isNearPump(nearStation)
    if not ok then return false, 'Move closer to the pump.' end

    local anchor = GetEntityCoords(PlayerPedId())

    amount = tonumber(amount) or 0.0

    if mode == 'vehicle' then
        local vehicle = nearbyVehicle
        if not vehicle or not DoesEntityExist(vehicle) then
            vehicle = getEligibleVehicle(GetEntityCoords(PlayerPedId()))
        end

        local valid, reason = validateVehicle(vehicle)
        if not valid then return false, reason end

        local capacity = L.GetVehicleCapacity(vehicle)
        local available = capacity - L.GetFuelLitres(vehicle)
        if available <= 0.1 then return false, Config.Strings.tankFull end

        amount = L.Clamp(amount, 0.1, available)
        refuel.running = true
        refuel.cancelled = false
        refuel.mode = 'vehicle'
        refuel.vehicle = vehicle
        refuel.anchor = anchor
        refuel.reason = nil

        L.SendNUI({
            action = 'refuelStarted',
            mode = 'vehicle',
            target = amount,
            capacity = capacity,
            startLitres = L.GetFuelLitres(vehicle),
        })

        CreateThread(function() runVehicleRefuel(vehicle, amount) end)
        return true
    elseif mode == 'can' then
        if not Config.JerryCan.enabled then
            return false, 'Jerry cans are disabled.'
        end

        local ped = PlayerPedId()
        if not HasPedGotWeapon(ped, Config.JerryCanWeapon, false) then
            return false, 'You do not have a jerry can.'
        end

        local available = Config.JerryCan.capacity - L.GetCanLitres(ped)
        if available <= 0.1 then return false, Config.Strings.jerryCanFull end

        amount = L.Clamp(amount, 0.1, available)
        refuel.running = true
        refuel.cancelled = false
        refuel.mode = 'can'
        refuel.vehicle = 0
        refuel.anchor = anchor
        refuel.reason = nil

        L.SendNUI({
            action = 'refuelStarted',
            mode = 'can',
            target = amount,
            capacity = Config.JerryCan.capacity,
            startLitres = L.GetCanLitres(ped),
        })

        CreateThread(function() runCanRefuel(amount) end)
        return true
    end

    return false, 'Unknown fuel mode.'
end

CreateThread(function()
    while true do
        Wait(400)

        if panelOpen or refuel.running or (Refuel.IsPouring and Refuel.IsPouring()) then
            Wait(300)
        else
            local ped = PlayerPedId()
            local coords = GetEntityCoords(ped)
            local inVehicle = IsPedInAnyVehicle(ped, false)
            local station = L.GetNearestStation(coords)

            nearStation = station
            local pumpOk, pump, _ = isNearPump(station)
            atPump = pumpOk
            nearPump = pump or 0

            if inVehicle then
                nearbyVehicle = nil

                if atPump and station then
                    L.ShowPrompt('E', Config.Strings.exitVehicle, station.name)
                else
                    L.HidePrompt()
                end
            else
                local vehicle = getEligibleVehicle(coords)
                nearbyVehicle = vehicle

                if atPump and station then
                    if vehicle then
                        local isFull = L.GetFuel(vehicle) >= 99.9
                        local engineOn = IsVehicleEngineOn(vehicle)
                        local sub = isFull and Config.Strings.tankFull
                            or (engineOn and Config.Strings.engineOnHint or station.name)
                        L.ShowPrompt('E', Config.Strings.pressServices, sub)
                    elseif Config.JerryCan.enabled then
                        local hasCan = HasPedGotWeapon(ped, Config.JerryCanWeapon, false)
                        local canLitres = L.GetCanLitres(ped)

                        if not hasCan then
                            L.ShowPrompt('E', Config.Strings.takeCan, station.name)
                        elseif canLitres >= Config.JerryCan.capacity - 0.05 then
                            L.ShowPrompt('E', Config.Strings.jerryCanFull, station.name)
                        else
                            L.ShowPrompt('E', Config.Strings.fillCan, station.name)
                        end
                    else
                        L.HidePrompt()
                    end
                elseif Config.JerryCan.enabled and vehicle and HasPedGotWeapon(ped, Config.JerryCanWeapon, false) then
                    local canLitres = L.GetCanLitres(ped)
                    local vehicleFull = L.GetFuel(vehicle) >= 99.9
                    local engineOn = IsVehicleEngineOn(vehicle)

                    if canLitres <= 0.05 then
                        L.ShowPrompt('E', Config.Strings.jerryCanEmpty, L.GetModelName(vehicle))
                    elseif vehicleFull then
                        L.ShowPrompt('E', Config.Strings.tankFull, L.GetModelName(vehicle))
                    elseif engineOn then
                        L.ShowPrompt('E', Config.Strings.engineOn, L.GetModelName(vehicle))
                    else
                        L.ShowPrompt('E', Config.Strings.pourCan, L.GetModelName(vehicle))
                    end
                else
                    L.HidePrompt()
                end
            end
        end
    end
end)

CreateThread(function()
    while true do
        Wait(0)

        if not panelOpen and not refuel.running and not (Refuel.IsPouring and Refuel.IsPouring()) and L.IsPromptVisible() then
            if not IsPedInAnyVehicle(PlayerPedId(), false) and IsControlJustReleased(0, 38) then
                if atPump then
                    openPanel(nearbyVehicle and 'vehicle' or 'can')
                elseif nearbyVehicle then
                    Refuel.StartPour(nearbyVehicle)
                end
            end
        end
    end
end)

RegisterNUICallback('closePanel', function(_, cb)
    if refuel.running then
        refuel.cancelled = true
        refuel.running = false
    end
    closePanel()
    cb({ ok = true })
end)

RegisterNUICallback('cancelRefuel', function(_, cb)
    if refuel.running then
        refuel.cancelled = true
        refuel.running = false
    end
    cb({ ok = true })
end)

RegisterNUICallback('startRefuel', function(data, cb)
    if not panelOpen then
        cb({ ok = false, error = 'The pump is closed.' })
        return
    end

    local mode = data and data.mode == 'can' and 'can' or 'vehicle'
    local amount = tonumber(data and data.litres) or 0.0
    local ok, reason = startRefuel(mode, amount)

    cb({ ok = ok, error = reason })
end)

RegisterNUICallback('takeCan', function(_, cb)
    if not panelOpen then
        cb({ ok = false, error = 'The pump is closed.' })
        return
    end

    local ok = isNearPump(nearStation)
    if not ok then
        cb({ ok = false, error = 'Move closer to the pump.' })
        return
    end

    if not Config.JerryCan.enabled then
        cb({ ok = false, error = 'Jerry cans are disabled.' })
        return
    end

    local ped = PlayerPedId()
    if HasPedGotWeapon(ped, Config.JerryCanWeapon, false) then
        cb({ ok = false, error = 'You already have a jerry can.' })
        return
    end

    GiveWeaponToPed(ped, Config.JerryCanWeapon, Config.JerryCanMaxAmmo, false, true)

    L.Notify('success', 'Jerry can', ('You received a full **%.0f L** jerry can.'):format(Config.JerryCan.capacity))
    L.SendNUI({
        action = 'canUpdate',
        can = {
            owned = true,
            litres = Config.JerryCan.capacity,
            capacity = Config.JerryCan.capacity,
        },
    })
    cb({ ok = true })
end)

-- blips
local blips = {}
local blipsVisible = Config.Blips.enabled

local function removeBlips()
    for i = 1, #blips do
        if DoesBlipExist(blips[i]) then
            RemoveBlip(blips[i])
        end
    end
    blips = {}
end

local function addStationBlip(station)
    local blip = AddBlipForCoord(station.coords)
    SetBlipSprite(blip, Config.Blips.sprite)
    SetBlipColour(blip, Config.Blips.colour)
    SetBlipScale(blip, Config.Blips.scale)
    SetBlipAsShortRange(blip, true)

    BeginTextCommandSetBlipName('STRING')
    AddTextComponentString(Config.Blips.label)
    EndTextCommandSetBlipName(blip)

    blips[#blips + 1] = blip
    return blip
end

local function refreshBlips()
    removeBlips()
    if not blipsVisible then return end

    if Config.Blips.nearestOnly then
        local station = L.GetNearestStation(GetEntityCoords(PlayerPedId()))
        if station then addStationBlip(station) end
    else
        for i = 1, #Config.Stations do
            addStationBlip(Config.Stations[i])
        end
    end
end

CreateThread(function()
    if not Config.Blips.enabled then return end

    while true do
        refreshBlips()
        Wait(Config.Blips.nearestOnly and Config.Blips.refreshMs or 15000)
    end
end)

RegisterCommand('fuelstations', function()
    blipsVisible = not blipsVisible
    refreshBlips()
    L.Notify('info', 'Fuel stations', blipsVisible and 'Station blips enabled.' or 'Station blips hidden.')
end, false)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    removeBlips()
end)
