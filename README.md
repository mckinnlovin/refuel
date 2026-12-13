# refuel

Custom fuel script for FiveM. Pump menu, prompts, jerry cans and notifications, all standalone.

No framework, no database, no economy. Fuel lives on the vehicle entity, no persistence layer.

## What it does

- 27 stations around the map, city, Sandy, Paleto, Route 68, Grapeseed, north coast
- NUI pump: presets or slider for litres, live fill progress, cancel any time
- prompts in a small card at the bottom, no floating text on the forecourt
- jerry cans via `WEAPON_PETROLCAN`, 20 L, fill at the pump, pour into a car with its own progress card
- low fuel warning at 15%, rearmed once you get back above 25%
- keeps `GetVehicleFuelLevel` in sync so speedos with a fuel gauge still read correctly
- notifications use `ox_lib` if it's running, otherwise the stock GTA feed
- optional little HUD, off by default since most servers already have a speedo

## Install

Drop the folder in your resources, any category folder works.

```cfg
ensure refuel
```

For the admin commands:

```cfg
add_ace group.admin refuel.admin allow
```

Then `refresh` and `ensure refuel`. Walk to a pump on foot and press E.

## Commands

| Command | Who | What |
| --- | --- | --- |
| `/fuelstations` | everyone | toggle station blips |
| `/fuelset <0-100>` | admin | set fuel on the nearest vehicle |
| `/fueldebug` | admin | station, vehicle, fuel values in console |
| `/fuelscan` | admin | list pump props around you |

## Exports

```lua
local fuel = exports['refuel']:GetFuel(vehicle) -- 0-100
exports['refuel']:SetFuel(vehicle, 50)          -- 0-100
```

```lua
AddEventHandler('refuel:client:refueled', function(vehicle, litres)
    -- pump fill or jerry can pour finished
end)
```

## Config

Everything lives in `config.lua` and most of it is commented. The usual knobs:

- `Config.Pump.rate`, how fast the pump fills, litres per second
- `Config.ConsumptionScale`, global burn multiplier
- `Config.Notifications.provider`, `'auto'` by default, or force one provider
- `Config.JerryCan`, capacity, pour speed, on/off
- `Config.Stations`, add your own, `/fuelscan` gives you the coordinates
- `Config.ModelCapacity`, per model tank sizes if a class default looks wrong

Fuel burn is RPM based, tune the curve in `Config.FuelUsage`.

## Notes

- No economy on the server this was built for, so the pump shows "Complimentary". Prices were not worth faking.
- Fuel isn't saved to a database. It lives as long as the vehicle entity does.
- If a station never prompts, walk the forecourt and run `/fuelscan`. The pump model probably isn't in `Config.PumpModels`.
- The HUD is off by default so it doesn't stack with an existing speedometer. Set `Config.HUD.enabled = true` if you want it.

## Author

[mckinnlovin](https://github.com/mckinnlovin).

Lexend Deca is licensed under the SIL Open Font License, see `html/fonts/OFL.txt`.

## License

GPLv3. See `LICENSE`.
