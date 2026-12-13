-- config.lua, loaded on both sides
-- fuel is free here, no economy attached, the pump menu just shows litres
-- and a "complimentary" total

Config = {}

Config.Debug = false

-- Branding shown in the pump panel.
Config.Brand = 'San Andreas Fuel'
Config.Tagline = 'Premium forecourt service'

-- decor key borrowed from the original script, leave it alone unless you
-- know nothing else reads it
Config.FuelDecor = '_FUEL_LEVEL'

-- Consumption multiplier. 1.0 = the tuned default. Raise it for a thirstier server.
Config.ConsumptionScale = 1.0

-- notifications
-- 'auto' uses ox_lib when it's running, otherwise the stock gta feed.
-- force one with 'ox_lib' or 'native'.
Config.Notifications = {
    provider = 'auto',
    duration = 4500,
}

-- low fuel warning
Config.LowFuel = {
    percent = 15.0,  -- warn at or below this
    rearm = 25.0,    -- the warning rearms after refuelling above this
}

-- pump
Config.Pump = {
    rate = 2.5,              -- litres per second
    pumpDistance = 2.6,      -- how close you must stand to the pump object
    fallbackDistance = 14.0, -- forecourt fallback when no pump object is found
    vehicleDistance = 7.0,   -- how close the vehicle must be to you
    requireEngineOff = true,
}

-- jerry cans
Config.JerryCan = {
    enabled = true,
    capacity = 20.0, -- litres in a full can
    pourRate = 1.2,  -- litres per second while pouring
}

-- small hud, off by default
-- the server already has aophud with a fuel gauge, two gauges looked silly.
-- turn this on if you ever drop that speedometer.
Config.HUD = {
    enabled = false,
    showSpeed = true,
    unit = 'mph', -- 'mph' or 'kmh'
}

-- blips
Config.Blips = {
    enabled = true,
    nearestOnly = true,
    refreshMs = 10000,
    sprite = 361,
    colour = 4,
    scale = 0.8,
    label = 'Gas Station',
}

-- burn multiplier per class
-- 0 compacts, 1 sedans, 2 suvs, 3 coupes, 4 muscle, 5 sports classics,
-- 6 sports, 7 super, 8 bikes, 9 offroad, 10 industrial, 11 utility,
-- 12 vans, 13 cycles, 14 boats, 15 helis, 16 planes, 17 service,
-- 18 emergency, 19 military, 20 commercial, 21 trains
-- everything sits at 1.0 for now, bump a class if it feels off
Config.Classes = {
    [0] = 1.0,
    [1] = 1.0,
    [2] = 1.0,
    [3] = 1.0,
    [4] = 1.0,
    [5] = 1.0,
    [6] = 1.0,
    [7] = 1.0,
    [8] = 1.0,
    [9] = 1.0,
    [10] = 1.0,
    [11] = 1.0,
    [12] = 1.0,
    [13] = 0.0,
    [14] = 1.0,
    [15] = 1.0,
    [16] = 1.0,
    [17] = 1.0,
    [18] = 1.0,
    [19] = 1.0,
    [20] = 1.0,
    [21] = 1.0,
}

-- Tank sizes in litres, used by the interface. Purely cosmetic for consumption,
-- which runs on the native 0-100 fuel scale.
Config.DefaultCapacity = 60.0
Config.ClassCapacity = {
    [0] = 45.0,
    [1] = 60.0,
    [2] = 75.0,
    [3] = 55.0,
    [4] = 65.0,
    [5] = 55.0,
    [6] = 55.0,
    [7] = 50.0,
    [8] = 18.0,
    [9] = 70.0,
    [10] = 130.0,
    [11] = 90.0,
    [12] = 80.0,
    [14] = 200.0,
    [15] = 150.0,
    [16] = 300.0,
    [17] = 80.0,
    [18] = 70.0,
    [19] = 90.0,
    [20] = 150.0,
    [21] = 500.0,
}

-- Per-model overrides. Use the lowercase spawn name, for example ['adder'] = 45.0.
Config.ModelCapacity = {
    ['adder'] = 45.0,
    ['zentorno'] = 45.0,
    ['t20'] = 45.0,
    ['sultanrs'] = 55.0,
    ['phantom'] = 160.0,
    ['phantom2'] = 160.0,
    ['hauler'] = 150.0,
    ['packer'] = 150.0,
    ['biff'] = 140.0,
    ['mule'] = 90.0,
    ['boxville'] = 85.0,
    ['bmx'] = 0.0,
    ['scorcher'] = 0.0,
}

-- The left side is RPM rounded to one decimal, the right is how much fuel
-- (divided by 10) is removed from the tank every second.
Config.FuelUsage = {
    [1.0] = 1.4,
    [0.9] = 1.2,
    [0.8] = 1.0,
    [0.7] = 0.9,
    [0.6] = 0.8,
    [0.5] = 0.7,
    [0.4] = 0.5,
    [0.3] = 0.4,
    [0.2] = 0.2,
    [0.1] = 0.1,
    [0.0] = 0.0,
}

-- no fuel for these, by model name or hash
Config.Blacklist = {
    'bmx',
    'scorcher',
    'fixter',
    'cruiser',
    'tribike',
    'tribike2',
    'tribike3',
}

-- pump prop hashes, taken from the original. if a station never prompts,
-- /fuelscan there and add whatever model comes back
Config.PumpModels = {
    [-2007231801] = true,
    [1339433404] = true,
    [1694452750] = true,
    [1933174915] = true,
    [-462817101] = true,
    [-469694731] = true,
    [-164877493] = true,
}

-- stations, radius is the forecourt size used when looking for pumps.
-- a few of these radii are guesses, /fuelscan is the quick way to fix one.
Config.Stations = {
    { name = 'Paleto Bay Fuel',      coords = vector3(49.4187, 2778.793, 58.043), radius = 35.0 },
    { name = 'Sandy Shores Fuel',    coords = vector3(263.894, 2606.463, 44.983), radius = 35.0 },
    { name = 'Harmony Truck Stop',   coords = vector3(1207.260, 2660.175, 37.899), radius = 35.0 },
    { name = 'Route 68 Fuel',        coords = vector3(1039.958, 2671.134, 39.550), radius = 30.0 },
    { name = 'Grapeseed Fuel',       coords = vector3(2539.685, 2594.192, 37.944), radius = 30.0 },
    { name = 'Niland Avenue Fuel',   coords = vector3(1784.324, 3330.550, 41.253), radius = 30.0 },
    { name = 'North Coast Fuel',     coords = vector3(179.857, 6602.839, 31.868), radius = 30.0 },
    { name = 'Zancudo Fuel',         coords = vector3(-2554.996, 2334.400, 33.078), radius = 30.0 },
    { name = 'Chaparral Fuel',       coords = vector3(-1800.375, 803.661, 138.651), radius = 30.0 },
    { name = 'Vespucci Boulevard',   coords = vector3(-1437.622, -276.747, 46.207), radius = 30.0 },
    { name = 'Elysian Island Fuel',  coords = vector3(-2096.243, -320.286, 13.168), radius = 30.0 },
    { name = 'La Mesa Fuel',         coords = vector3(-724.619, -935.163, 19.213), radius = 30.0 },
    { name = 'Elgin Avenue Fuel',    coords = vector3(265.648, -1261.309, 29.292), radius = 30.0 },
    { name = 'Mirror Park Fuel',     coords = vector3(819.653, -1028.846, 26.403), radius = 30.0 },
    { name = 'Grove Street Fuel',    coords = vector3(176.631, -1562.025, 29.263), radius = 30.0 },
    { name = 'Carson Avenue Fuel',   coords = vector3(-319.292, -1471.715, 30.549), radius = 30.0 },
    { name = 'Palomino Fuel',        coords = vector3(620.843, 269.100, 103.089), radius = 30.0 },
    { name = 'Tataviam Fuel',        coords = vector3(1181.381, -330.847, 69.316), radius = 30.0 },
    { name = 'Sandy Airfield Fuel',  coords = vector3(2679.858, 3263.946, 55.240), radius = 30.0 },
    { name = 'Senora Desert Fuel',   coords = vector3(2005.055, 3773.887, 32.403), radius = 30.0 },
    { name = 'Paleto Forest Fuel',   coords = vector3(1687.156, 4929.392, 42.078), radius = 30.0 },
    { name = 'North Gate Fuel',      coords = vector3(1701.314, 6416.028, 32.763), radius = 30.0 },
    { name = 'West Coast Fuel',      coords = vector3(-94.462, 6419.594, 31.489), radius = 30.0 },
    { name = 'Murrieta Fuel',        coords = vector3(-526.019, -1211.003, 18.184), radius = 30.0 },
    { name = 'Strawberry Fuel',      coords = vector3(-70.215, -1761.792, 29.534), radius = 30.0 },
    { name = 'La Mesa East Fuel',    coords = vector3(1208.951, -1402.567, 35.224), radius = 30.0 },
    { name = 'Route 68 East Fuel',   coords = vector3(2581.321, 362.039, 108.468), radius = 30.0 },
}

Config.Strings = {
    exitVehicle = 'Exit the vehicle to refuel',
    pressRefuel = 'Refuel vehicle',
    pressServices = 'Fuel services',
    tankFull = 'Tank is full',
    engineOn = 'Turn off the engine',
    engineOnHint = 'Fueling requires the engine off',
    jerryCanFull = 'Jerry can is full',
    jerryCanEmpty = 'Jerry can is empty',
    takeCan = 'Take a jerry can',
    fillCan = 'Fill jerry can',
    pourCan = 'Pour jerry can',
    cancel = 'Cancel',
    complimentary = 'Complimentary',
}
