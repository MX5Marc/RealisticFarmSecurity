# F1 electricity readout · 0.2.0.1

## Scope

Show the current power state, measured energy and lit time for the installed floodlight the local player is looking at. Both totals cover the current game month. Energy includes standby. Keep the meter, schema, v1 API, trigger logic, shadows, save format and finances unchanged. Use native F1 visibility, with no extra binding or overlay. Omit the reading when looking away. Never invent usage when the meter is unavailable.

Eight metres, a 0.18 m aiming tolerance around the front of the housing and the player's farm only are gameplay choices. The mounted visual has no rigid body. Use nearby registered fittings, verify the selected one and test for obstructions between the eye and housing. A fair test includes a restored lamp, hidden help, looking away, motion, rising consumption and standby after expiry.

## Local engine checks · 30 December 2026

Paths below are relative to `C:\Users\marcc\Documents\FS25Development\References\Fs dataS 1.25 files\scripts_decompiled`. The reference label differs from installed FS25 1.26.0.0. Use runtime results only for exercised paths. See [engine contracts](Contracts.md) and [meter tests](Electricity.md) for existing registration, sleep, time and ownership checks.

| Files and lines | Signatures and sequence |
|---|---|
| BaseMission.lua 51, 792–829, 850–879, 1001–1003 | Environment update precedes mod listener update(dt). Add rows there, after the sensor update. draw() calls hud:drawInputHelp() before mod draw listeners, outside a visible GUI or fade. mission:addExtraPrintText(text) delegates to the HUD. |
| gui/hud/HUD.lua 100, 139–143, 225–229, 323–325, 366–380 | SHOW_HELP_MENU drives setInputHelpVisible(visible). drawInputHelp() requires a visible HUD with no in-game message or follow delay. addExtraPrintText(text) calls inputHelp:addHelpText(text). |
| gui/hud/InputHelpDisplay.lua 137–145, 286–304, 369–383, 447–452 and utils/Utils.lua 16–31 | addHelpText(text) queues visible help. draw processes extra text after actions and extensions, then clears rows. drawExtraText(x,y,text) uppercases and calls Utils.limitTextToWidth(text,size,width,false,"...") before rendering. Resubmit each visible frame. |
| placeables/specializations/PlaceableChargingStation.lua 80, 126–137 | Native onUpdate submits live charging information through mission:addExtraPrintText(text). |
| player/Player.lua 625, 1090, 1134–1164 and player/PlayerTargeter.lua 69–80 | getFarmId(), getIsInVehicle(), getIsControlled() and getLookRay() for the local player. A ray has origin xyz then forward xyz. Origin is the camera in first person or the head in third person, and may be absent. |
| vehicles/specializations/HydraulicHammer.lua 105–111 | raycastClosest(x,y,z,dx,dy,dz,length,callbackName,receiver,mask) uses a direction and length. Reuse the existing closest-hit callback and object mask. |
| Private observer only · player/PlayerCamera.lua 308–318, utils/MathUtil.lua 144–147, player/PlayerMover.lua 156–163, 244–254, player/Player.lua 1228–1231, main.lua 1127–1135 | directionToPitchYaw(unitX,unitY,unitZ) gives pitch then yaw. setMovementYaw(yaw) precedes camera:setRotation(pitch,yaw,0). player:teleportTo(x,y,z,true,true) delegates to the mover with pre-teleport notification. doExit() requests normal shutdown. Test only the copied fixture. |

Installed GIANTS IDE cross-checks under `%APPDATA%/Code/User/globalStorage/giantssoftware.farmingsimulator-ide` include `gameSource/dataS/scripts/placeables/specializations/PlaceableChargingStation.lua` 200, `gameSource/dataS/scripts/player/PlayerTargeter.lua` 153, `gameSource/dataS/scripts/vehicles/specializations/HydraulicHammer.lua` 159 and `stubs/Hub-36010173/giants-engine/engine_bindings.lua` 2249, 2325, 3458 for text width, visibility and closest-hit casting.

## Implementation and offline checks

The help text is submitted at the end of each eligible update. The current aim is checked every frame using the existing spatial grid and at most one extra obstruction ray to the selected light. Totals are refreshed every 150 ms of play, or immediately when the target, light state or period changes. The internal single-lamp read shares the existing energy calculation and omits the detailed interval copies. Other mods still get detached API results. The game capitalises the labels and condenses spacing.

The coverage, electricity and interaction suites passed using the Lua runtime in DerwenSimulationEnvironment at clean commit `1720e3865a71c2ade62663f75dfd711a520b6389`. Checks included two lamps spaced 32 cm apart, energy and time, hand-tool previews, sight lines, unavailable history, menus, vehicles, sleep and farm boundaries. A separate synthetic 20-hour lit interval displayed 1.000 kWh and reset to 0.000 Wh at the month change.

The package tool verified all four XML documents against the installed game XSDs and produced the same 26-entry runtime ZIP on repeat builds. GIANTS Test Runner 0.9.25 passed 13 of 15 modules including PublicLuaCheck. Two release checks failed. ModDescCheck expects descriptor 117, a German description, a release version starting at 1 or higher and an in-game changelog. ShaderCheckEditor reported the existing uncached diffuse and emissive material combination for consoles. This build targets single-player PC testing.

## FS25 trial · 30 December 2026

The private Riverbend run `20261230T185252741` used FS25 1.26.0.0, GIANTS Engine 10.0.0 build 50804 at 60× on a copy of the archived 0.2.0.0 meter fixture. These were the only two selected and loaded mods. There were no external mod dependencies.

| Mod | Source state | SHA-256 |
|---|---|---|
| FS25_DM_RealisticFarmSecurity 0.2.0.1 | codex/pir-prototype, uncommitted, no base commit | 852BC7FEA2791387D4CA621619B86EF3594F3C343B77B4AF5D9D3095ABF14E56 |
| FS25_DM_SecurityTrial 0.0.0.1 | Private observer from the same working copy, omitted from the playable ZIP | F6083ADFE967879951B7350242E168022701706B8F02920DD21566C073C53A60 |

The observer called the native drawing routine, recorded its input and checked the width of the uppercase text at the active UI scale. It operated the test camera and the HUD's input-help visibility method. The first setup run spawned 68.74 m from the target, so the observer was changed to move into range. A second run found that FS25 condenses spaces in the displayed text. The assertion was corrected. All three runs used the same playable ZIP.

At 6.75 m the restored garage lamp showed 0.5 W standby, 0.901 Wh and 1 minute 1 second lit. The reading disappeared when looking away or hiding F1, then returned without duplicate rows. Movement triggered 50 W and the displayed total rose from 2.487 Wh to 5.669 Wh. The meter API continued advancing between text refreshes. The reading and beam both returned to standby after the hold expired. The final reading was 25.997 Wh and 31 minutes 3 seconds lit. The test observed no clipped text or Lua errors. The log contained two virtual texture resolution warnings. The isolated slot was archived after checking its files. The settings and bindings matched their pre-run hashes.

Physical F1 key input, gamepad and other display scales, third-person aim and gameplay with the full managed mod selection remain unverified. Multiplayer is disabled.
