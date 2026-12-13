-- stuff the other client files lean on: fuel get/set, prompts, notifications,
-- station and pump lookup, vehicle helpers

Refuel = Refuel or {}
local L = Refuel

-- jerry can weapon and ammo constants
Config.JerryCanWeapon = Config.JerryCanWeapon or 883325847
Config.JerryCanMaxAmmo = Config.JerryCanMaxAmmo or 4500

local prompt = {
    visible = false,
    key = nil,
    text = nil,
    sub = nil,
}

local notifyProvider = nil
local notifyWarned = false

function L.Round(value, places)
    local mult = 10 ^ (places or 0)
    return math.floor((value or 0) * mult + 0.5) / mult
end

function L.Clamp(value, minValue, maxValue)
    if value < minValue then return minValue end
    if value > maxValue then return maxValue end
    return value
end

function L.SendNUI(payload)
    payload.action = payload.action or 'update'
    SendNUIMessage(payload)
end

local function resolveNotifyProvider()
    local provider = Config.Notifications.provider or 'auto'

    if provider == 'ox_lib' then return 'ox_lib' end
    if provider == 'native' then return 'native' end

    if GetResourceState('ox_lib') == 'started' then return 'ox_lib' end
    return 'native'
end

function L.Notify(kind, title, description, duration)
    local provider = notifyProvider or resolveNotifyProvider()
    notifyProvider = provider

    if provider ~= 'native' and GetResourceState(provider) ~= 'started' then
        provider = resolveNotifyProvider()
        notifyProvider = provider
    end

    kind = kind or 'info'
    title = title or Config.Brand
    description = description or ''
    duration = duration or Config.Notifications.duration

    if provider == 'ox_lib' then
        local oxKind = kind == 'info' and 'inform' or kind
        local ok = pcall(function()
            exports.ox_lib:notify({
                type = oxKind,
                title = title,
                description = description,
                duration = duration,
            })
        end)
        if ok then return end
    end

    if not notifyWarned then
        notifyWarned = true
        if Config.Debug then
            print(('[refuel] no notification provider available, using native feed'))
        end
    end

    local body = description ~= '' and (title .. ': ' .. description) or title
    SetNotificationTextEntry('STRING')
    AddTextComponentSubstringPlayerName(('%s'):format(body or Config.Brand))
    DrawNotification(false, true)
end

function L.ShowPrompt(key, text, sub)
    if prompt.visible and prompt.key == key and prompt.text == text and prompt.sub == sub then
        return
    end

    prompt.visible = true
    prompt.key = key
    prompt.text = text
    prompt.sub = sub

    L.SendNUI({
        action = 'prompt',
        visible = true,
        key = key or 'E',
        text = text or '',
        sub = sub or '',
    })
end

function L.IsPromptVisible()
    return prompt.visible
end

function L.HidePrompt()
    if not prompt.visible then return end

    prompt.visible = false
    prompt.key = nil
    prompt.text = nil
    prompt.sub = nil

    L.SendNUI({ action = 'prompt', visible = false })
end

function L.GetModelName(vehicle)
    local model = GetEntityModel(vehicle)
    local modelName = GetDisplayNameFromVehicleModel(model)
    local display = modelName and GetLabelText(modelName) or nil

    if not display or display == '' or display == 'NULL' then
        display = modelName
    end
    if not display or display == '' or display == 'NULL' then
        display = tostring(model)
    end
    return display
end

function L.GetPlate(vehicle)
    return (GetVehicleNumberPlateText(vehicle) or ''):gsub('%s+$', '')
end

function L.GetVehicleCapacity(vehicle)
    local model = GetEntityModel(vehicle)
    local override = Config.ModelCapacityHashes and Config.ModelCapacityHashes[model]
    if override and override > 0 then return override end

    local class = GetVehicleClass(vehicle)
    return Config.ClassCapacity[class] or Config.DefaultCapacity
end

function L.GetFuel(vehicle)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return 0.0 end

    if DecorExistOn(vehicle, Config.FuelDecor) then
        return L.Clamp(DecorGetFloat(vehicle, Config.FuelDecor), 0.0, 100.0)
    end

    return L.Clamp(GetVehicleFuelLevel(vehicle), 0.0, 100.0)
end

function L.SetFuel(vehicle, fuel)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return false end
    if type(fuel) ~= 'number' then return false end

    fuel = L.Clamp(fuel, 0.0, 100.0)
    SetVehicleFuelLevel(vehicle, fuel + 0.0)
    DecorSetFloat(vehicle, Config.FuelDecor, GetVehicleFuelLevel(vehicle))
    return true
end

function L.GetFuelLitres(vehicle)
    local capacity = L.GetVehicleCapacity(vehicle)
    return (L.GetFuel(vehicle) / 100.0) * capacity, capacity
end

function L.IsVehicleBlacklisted(vehicle)
    if not vehicle or vehicle == 0 then return true end
    if Config.BlacklistHashes and Config.BlacklistHashes[GetEntityModel(vehicle)] then return true end
    return false
end

function L.GetNearestStation(coords)
    local best, bestDistance = nil, 1000000.0

    for i = 1, #Config.Stations do
        local station = Config.Stations[i]
        local distance = #(coords - station.coords)

        if distance < bestDistance then
            best = station
            bestDistance = distance
        end
    end

    return best, bestDistance
end

function L.FindNearestPump(station)
    local bestObject, bestDistance = 0, 1000000.0
    local center = GetEntityCoords(PlayerPedId())
    local radius = station.radius or 35.0

    for model in pairs(Config.PumpModels) do
        local object = GetClosestObjectOfType(center.x, center.y, center.z, radius, model, false, true, true)
        if object and object ~= 0 and DoesEntityExist(object) then
            local distance = #(center - GetEntityCoords(object))
            if distance < bestDistance then
                bestObject = object
                bestDistance = distance
            end
        end
    end

    return bestObject, bestDistance
end

function L.GetClosestVehicle(coords, maxDistance)
    local vehicle = GetClosestVehicle(coords.x, coords.y, coords.z, maxDistance or 15.0, 0, 70)
    if not vehicle or vehicle == 0 or not DoesEntityExist(vehicle) then return nil end
    return vehicle
end

function L.GetCanAmmo(ped)
    if not HasPedGotWeapon(ped, Config.JerryCanWeapon, false) then return 0 end
    return GetAmmoInPedWeapon(ped, Config.JerryCanWeapon)
end

function L.GetCanLitres(ped)
    local ammo = L.GetCanAmmo(ped)
    return (ammo / Config.JerryCanMaxAmmo) * Config.JerryCan.capacity
end

function L.SetCanLitres(ped, litres)
    litres = L.Clamp(litres, 0.0, Config.JerryCan.capacity)
    local ammo = math.floor((litres / Config.JerryCan.capacity) * Config.JerryCanMaxAmmo + 0.5)
    SetPedAmmo(ped, Config.JerryCanWeapon, ammo)
end

local function loadAnimDict(dict)
    if HasAnimDictLoaded(dict) then return true end

    RequestAnimDict(dict)
    local deadline = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) do
        if GetGameTimer() > deadline then return false end
        Wait(10)
    end
    return true
end

function L.PlayFuelAnim()
    local ped = PlayerPedId()
    if loadAnimDict('timetable@gardener@filling_can') then
        TaskPlayAnim(ped, 'timetable@gardener@filling_can', 'gar_ig_5_filling_can', 2.0, 8.0, -1, 50, 0.0, false, false, false)
    end
end

function L.StopFuelAnim()
    ClearPedTasks(PlayerPedId())
    RemoveAnimDict('timetable@gardener@filling_can')
end

function L.BuildLookupTables()
    Config.ModelCapacityHashes = {}
    for name, capacity in pairs(Config.ModelCapacity or {}) do
        Config.ModelCapacityHashes[GetHashKey(name)] = capacity
    end

    Config.BlacklistHashes = {}
    for i = 1, #Config.Blacklist do
        local entry = Config.Blacklist[i]
        if type(entry) == 'string' then
            Config.BlacklistHashes[GetHashKey(entry)] = true
        elseif type(entry) == 'number' then
            Config.BlacklistHashes[entry] = true
        end
    end
end

function L.IsPlayerAdmin()
    return IsPlayerAceAllowed(PlayerId(), 'refuel.admin')
end

function L.DebugPrint(message)
    if Config.Debug then
        print(('[refuel] %s'):format(message))
    end
end
