# Wall electricity meter · 0.3.0.0

## Scope and design

Offer a purchasable, drill-fitted electricity monitor. Keep the security lamp's individual F1 readout. A meter is a display only. Read RFA's combined metered load and month history when available. Label standalone lighting figures explicitly. Do not extrapolate missing months, expose an unrelated farm, count this item as a PIR, or charge money for usage. Reuse the saved native tool ID and the ownership checks for the wall. Preserve standalone gameplay with no RFA dependency. The proposed test price is 95 and carried weight is 1.4 kg.

## Local contracts checked before implementation · 30 December 2026

The following paths are relative to `C:\Users\marcc\Documents\FS25Development\References\Fs dataS 1.25 files\scripts_decompiled`. The reference label differs from FS25 1.26.0.0. See [existing engine notes](Contracts.md) and [F1 contracts](Readout.md) for the base fitting and HUD paths.

- `handTools/HandTool.lua` 55–68, 303, 332, 395–400, 464–475, 491–515 and `handTools/HandToolSystem.lua` 237–270 register paths under the row key, raise onPostLoad(savegame) before onLoadFinished, call saveToXMLFile(xml,qualifiedKey,usedMods), drop the previous holder on setHolder(nil,true) and raise onDelete before deletion. Player inventory handlers in `player/Player.lua` 666–701, 781–798 drop the item and start holding the selected tool. `handTools/specializations/HandToolHPWLance.lua` 152–159 registers ACTIVATE_HANDTOOL with continuous callbacks for a held drill action.
- `player/Player.lua` 1134–1164 supplies getLookRay() as origin and direction. `vehicles/specializations/HydraulicHammer.lua` 105–111 passes position, direction, length, callback, receiver and mask to raycastClosest. Resolve the owned host with `placeables/PlaceableSystem.lua` 330–331 and farmland with `economy/FarmlandManager.lua` 302–304. Local GIANTS IDE `stubs/Hub-36010173/giants-engine/engine_bindings.lua` 361, 926, 2325, 3458, 3835, 4858, 4880 confirms clone, getChild, getVisibility, raycastClosest, setDirection, setTranslation and setVisibility.
- `BaseMission.lua` 180–184, 357–361, 792–827, 863–872, 1001–1003 updates the environment before listener update(dt) and draws help before listener draw. `gui/hud/HUD.lua` 225–229, 323–325 and `gui/hud/InputHelpDisplay.lua` 298–304, 369–383, 447–452 queue addExtraPrintText(text) for one visible frame, uppercase and width-limit it. Keep scope and units short. IDE `gameSource/dataS/scripts/placeables/specializations/PlaceableChargingStation.lua` 200 corroborates the call.
- `environment/Environment.lua` 375–386, 423–455 gives currentYear and currentPeriod before calendar notifications. Read period = year × 12 + period from the same environment used for the lamp ledger. The RFA adapter is per mission. No additional saved counter, payment or engine hook.
- The disposable trial uses `shop/BuyHandToolData.lua` 14–38, 50–69. Set store item, owner and holder, updatePrice(), buy(callback,target), then onBought posts the shop price before callback(target,tool,state,args). Test camera, teleport, draw observer and shutdown follow [F1 contracts](Readout.md).
- Trial-only contracts in the same reference tree include shop/StoreManager.lua 483–487 (getItemByXMLFilename), player/Player.lua 766–798 (setCurrentHandTool), FSBaseMission.lua 2250–2257 and SavegameController.lua 718–745, 784–789. For our disposable copy only, saveSavegame(true) delegates to a blocking save with backup. Check support, sleep and saving state before requesting it. Wait for getIsSaving() to clear and getSavingErrorCode() to return Savegame.ERROR_OK. main.lua 1127–1135 queues normal exit.

## Verification · 30 December 2026

Private tests used FS25 1.26.0.0, GIANTS Engine 10.0.0 build 50804, MapUS and a copy of the prior meter save. The three entries below were the only mods selected and loaded. No external gameplay mods were enabled. All work was local and uncommitted. RFA used codex/rfa-electricity-meter at base 4658149778978d5014b72d4b80083e4a1e6cc2d8. Farm Security used codex/pir-prototype with no base commit.

| Mod | First run SHA-256 | Reload and final build SHA-256 |
|---|---|---|
| FS25_DM_RealisticFarmFinance 1.59.0.2 | 1e0e3e1a94da48a45d6da5184d71ad68fc2f323252ed5bd7988dd421ed03bbaa | 351bc86d451ec4d70dd552d881761e152376f526c0c03dd02c9b9520ceeef885 |
| FS25_DM_RealisticFarmSecurity 0.3.0.0 | 877139618e5c2034fca716e68bb9e8862e2693a518e5f16b2bcbbd8048a35603 | f6a09958a6eca586f7933c7b383d94850dfe67715d4298b829c9ec001b64daca |
| FS25_DM_SecurityTrial 0.0.0.1, private observer | 3b7608199d8796fa21066119a084b943f16f3a91a795232b56edd9765852cd65 | cb16caac5d0810076a19b5333907fd86f0abcd28e004cd773d86d867352f76c8 |

The first run 20261230T192655960 used the native store purchase path. The meter cost 95. The observer positioned and cancelled a fitting, positioned it again and activated the drill. It verified combined consumption and saved the meter on the garage wall. Between runs, provider alias handling, fault reporting, cashflow help and the observer checks were updated. The purchase path was unchanged.

Run 20261230T193300688 restored the exact HandToolc0049e23799ec623f6febb7c95d78302 on the final pair. One lamp in standby reported 0.5 W, 1.007 Wh this month and a partial 4.429 Wh last month. The observer added a synthetic 80 W load with 1.234 kWh this month. The F1 draw path showed 80.5 W, one of two loads active and 1.235 kWh. The observer checked actual LCD segment visibility for the leading zero and the changed units digit. Removing the source returned the meter to the lighting total. No Lua errors occurred. Both logs recorded virtual texture resolution warnings. The trial slot and its own backup were archived and the settings and input binding hashes stayed unchanged.

Offline coverage included two wall displays, standalone readings, registration, bad providers, farm isolation, daily and yearly rollover and an independently timed 50.5 W hour. RFA's standalone run passed 543 Lua suites and 31 Python tests. A final change to warning suppression was also separately tested by period. The security XML documents passed their installed XSDs. GIANTS Editor measured 0.2267 × 0.3335 × 0.0985 m and verified the 49 LCD segments.

GIANTS Test Runner 0.9.25 passed 12 of 15 modules on the security package. ModDescCheck reported the pre-release version, descriptor 116, German description and changelog requirements. ShaderCheckEditor flagged a console material. PublicLuaCheck flags the protected call used to isolate optional API failures. The display logs a warning for the outage and shows an unavailable reading.

The shared test profile was left alone. Combined gameplay with the full mod set, physical input, visual legibility on other HUD scales, other farms in a real save and third-party providers remain untested. Multiplayer reporting is disabled. The reporting API does not bill.
