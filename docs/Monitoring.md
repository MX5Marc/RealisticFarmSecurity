# Monitoring and portable wall equipment · 0.8.0.0

Farm Security owns the fittings, local movement detection, siren, live view and point evidence. Realistic Farm Administration (RFA) owns contract decisions, invoices, incident history and notifications. A standalone installation needs neither RFA nor an electricity supplier. The PC build remains single-player.

## Service contract

The controller shows operational state before a custom name. Local scripts_decompiled/gui/hud/InputHelpDisplay.lua 373–381 calls Utils.limitTextToWidth on each line. The IDE gui/hud/InputHelpDisplay.lua 175 exposes draw(offsetX, offsetY). Long names must not obscure the state.

Farm Security advertises `RFS_SecurityAPI:getCapabilities().monitoring == true`. The provider API remains at version 1. With a compatible `g_currentMission.rffSecurityApi`, call `api:getApiVersion()` and `api:getMonitoring(farmId)`. Require version 1, `schemaVersion = 1`, an exact farm match and consistent `status` and `enabled` fields. Missing or unsupported interfaces at startup leave the game standalone. A previously linked interface that disappears during that mission becomes unavailable.

| F1 state | Alarm and CCTV | Surveillance evidence at a valid point |
|---|---|---|
| Standalone | Available | Ordinary checks |
| Active or grace period, enabled true | Available | Ordinary checks |
| No contract or suspended, enabled false | Disarm, stop sirens and close feeds. Re-arm after service resumes | Complete `none` with reason `monitoring` |
| Unavailable, invalid response, wrong farm or exception | Stop sirens and close feeds. Preserve saved arming intent | Incomplete `unknown` with reason `monitoring` |

The wire values are `active`, `grace`, `inactive`, `suspended` and `unavailable`. Farm Security adds `standalone` locally. A valid surveillance query returns the service state as `monitoring` and may include a device `name`. Names are display labels and can repeat. Keep the stable native tool ID for identity. A surveillance read checks service afresh. Controller actions check before activation. The motion scan checks service every 250 ms and on each update while viewing or sounding. While disabled, devices cannot contribute surveillance evidence. The lighting and lock APIs remain independent. A motion alarm calls optional `api:reportAlarm(farmId, id, label)` once at the start of each monitored trigger. A failed callback cannot suppress the local siren.

The controller's last entry, **Check here**, samples current PIR, camera and armed alarm coverage at foot height plus one metre. It refreshes every 500 ms, on a move over 25 cm, on service or sun changes or when activated. It uses the public point queries, including farm checks, line of sight and their existing budgets. A point cannot establish coverage of a whole building. The drill's secondary action uses the same front-facing housing and unobstructed aim as F1 inspection, limited to 1.8 m. Before a confirmed change the mod checks the original tool, current holder, fitting, ownership, mounting surface and sightline again. Changing tools, teleporting or unloading invalidates the edit.

The optional `#deviceName` string lives on the original camera or alarm under its existing hand-tool specialisation. A detached named tool has no anchor version. Refit starts a new placement, preserving its name and historical electricity intervals. Cameras still consume 5 W while installed, including during suspension. Alarms consume 1 W at rest or 12 W while sounding. Removing a fitting closes its live interval. The passive meter labels combined RFA readings **(est.)** when the current or previous period reports `estimated == true`.

## Engine evidence

The references below are relative to `C:/Users/marcc/Documents/FS25Development/References/Fs dataS 1.25 files/scripts_decompiled`. The local installation's `VERSION` file reports 1.26.0.0. The 1.25 folder label is unverified and decompilation may distort names and control flow. Only contract notes are retained. See also [the original tool contracts](Contracts.md) and [camera and alarm verification](Surveillance.md).

| Local file and lines | Contract or call order checked |
|---|---|
| `mods.lua` 476–489, `BaseMission.lua` 721–723 and 789–826, `FSBaseMission.lua` 1084–1100 | Mod namespace and global fallback. `getIsServer()` and `getFarmId()` resolve the server and local farm. Environment and vehicle updates precede running mod `update(dt)` calls. No dependency on mod listener order. |
| `environment/Environment.lua` 146–154, 378–386 and 462–463 | Current period, day, monotonic day and logical sun state. The cross-mod fixture advances day and period and reads again while the RFA snapshot is stale. |
| `handTools/HandToolSystem.lua` 20–22 and 111–113, `handTools/HandTool.lua` 55–68, 300–303 and 458–476 | Register save paths with the generic row key. `onLoad` precedes `onPostLoad(savegame)`. `saveToXMLFile(xmlFile, key, usedModNames)` receives the key qualified by the specialisation. `getHandToolByUniqueId(id)` resolves the native purchase. |
| `handTools/HandTool.lua` 491–515, 561–596, 610–612, 641–647 and 750–778 | `setHolder(holder, noEventSend)` calls the old holder's drop before pickup. Held start attaches then raises its event before registering actions. Held end detaches then raises its event. `addActionEvent(action, target, callback, up, down, always, active, state)` stores successful registrations. |
| `handTools/specializations/HandToolHands.lua` 278–285, `handTools/specializations/HandToolHPWLance.lua` 152–159, `input/InputBinding.lua` 607–622 and 635–653 | Native primary hold and secondary activation. Duplicate triggers can fail. Retry only missing events, with a press for management and continuous values for drilling. |
| `player/Player.lua` 625–627, 666–701, 768–798, 809–819, 1082–1088, 1134–1148 and 1158–1164, `player/stateMachine/PlayerOnFootStateMachine.lua` 79–81, `player/PlayerMover.lua` 180–182 | Check current farm, held tool and control. `getCanPickupHandTool(tool)` tests access and mass. `getLookRay()` returns origin and direction. On foot `getPosition()` delegates to the mover and capsule. |
| `gui/InGameMenuStatisticsFrame.lua` 677 and 1130–1157 | The native Hand Tools list checks visibility, access and farm. Pickup checks capacity, confirms and assigns the local holder. |
| `vehicles/specializations/HydraulicHammer.lua` 105–111, `placeables/PlaceableSystem.lua` 330–332, `economy/FarmlandManager.lua` 291–304 | `raycastClosest` takes origin, direction, length, callback name, receiver and mask. Callback includes actor, XYZ, distance and normal. Check `getPlaceableByUniqueId(id)` and `getOwnerIdAtWorldPosition(x,z)`. |
| `gui/base/Gui.lua` 324–331, 340–379, 397–432 and 608–646, `gui/dialogs/YesNoDialog.lua` 8–21 and 85–103 | Active dialogs count as visible. `YesNoDialog.show(callback, nil, text, title)` closes before invoking `callback(confirmed, args)`. Confirmed changes recheck the game state. |
| `gui/dialogs/OptionDialog.lua` 1–20 and 30–45, `gui/InGameMenuMultiplayerFrame.lua` 952–959 | `OptionDialog.show(callback, text, title, options, initialIndex)` uses a one-based choice or zero on Back. It inherits the yes/no callback path. |
| `gui/dialogs/TextInputDialog.lua` 9–17, 69–98 and 106–129, `gui/dialogs/PlaceableInfoDialog.lua` 106–125, `gui/InGameMenuSettingsFrame.lua` 1190 | `TextInputDialog.show(callback, nil, initial, prompt, ime, max, button, args, body, filter)` applies the native text filter. Closure receives `(text, confirmed, args)` after close. Limit to 24 characters with `utf8Strlen`. |
| `BaseMission.lua` 1001–1003 and 1007–1009, `gui/hud/HUD.lua` 323–325, `gui/hud/InputHelpDisplay.lua` 369–383 and 447–452 | `addExtraPrintText(text)` delegates to HUD, then visible input help. Native text is uppercased and clipped to width. |
| `CameraManager.lua` 42–58, 69–92 and 103–149, `sounds/SoundManager.lua` 775–786, `objects/Can.lua` 47–49 | Restore an active owned camera before removal and deletion. The siren uses the existing playback and `stopSample(sample, delay, fadeTime)` path. |

IDE cross-check under `%APPDATA%/Code/User/globalStorage/giantssoftware.farmingsimulator-ide` used `stubs/Hub-36010173/giants-engine/engine_bindings.lua` lines 721, 3220, 3458, 4541, 4880, 5193 and 5491 for entity existence, audio, raycast, visibility and UTF-8 length. Under `gameSource/dataS/scripts`, see `handTools/HandTool.lua` 173–176, 703–719 and 908, `handTools/HandToolSystem.lua` 173, `player/Player.lua` 1136–1145 and `economy/FarmlandManager.lua` 439. The local IDE subset lacks the option and text dialog classes. Their native call sites and callback order were checked in the decompiled files. Native focus, control bindings and save behaviour still require gameplay checks.

## Verification

Offline on 1 January 2027, using the uncommitted RealisticFarmSecurity development copy and a staged RFA 1.60.0.0. Lua 5.4.7 from DerwenSimulationEnvironment ran `tests/coverage.lua`, `tests/electricity.lua` and `tests/interaction.lua`. Pass the simulation environment's `dse/lua` as the first argument. Passing the RFA checkout as the second argument to `interaction.lua` also exercises the actual `scripts/SecurityMonitoring.lua`, `AdministrationCalendar.lua`, `InvoiceService.lua` and `Electricity.lua`. This uses simulated game objects, farm permissions, time, free invoice capacity and repository data. The real RFA modules and RFS agreed on missing-provider startup, monitoring activation, a named alarm event, 6 W idle and 17 W sounding for the pair, stale month, grace, suspension and shutdown. The separate synthetic tests exercised callback arguments, cancellation, detached names, blocked changes, relocation, retained history, locks, unknown service and current-position reads. `tools/package.py` validated nine XMLs against installed XSDs and checked asset paths, ZIP integrity and root layout.

No native game session, enabled save selection or external gameplay mods were used in these tests. They establish neither GIANTS runtime nor multiplayer compatibility. No deployment or save changes were made by this check. Older 0.4.1.1 game results cover an earlier build.

### Focused integration check

On 1 January 2027 the disposable Riverbend Springs slot 19 ran on PC FS25 1.26.0.0, GIANTS Engine 10.0.0 build 50804. Run 20270101T141526091 selected and loaded just the two mods below and the private observer. All three builds were local and uncommitted. No third-party gameplay mods were enabled.

| Package | Source | SHA-256 |
|---|---|---|
| FS25_DM_RealisticFarmSecurity 0.8.0.0 | codex/pir-prototype, no commits | de9a0803374b1582800aac79ef36ae166eb56d74be6dee1d3790ccc2e02874e3 |
| FS25_DM_RealisticFarmFinance 1.60.0.0 | codex/farm-security-lighting, base c6f71eb | 082c8221a49af5c050d351a409cf78ddb86a67e912481c15b1652f2650ba5d75 |
| FS25_DM_SecurityTrial 0.0.0.1 | Private Hub observer | f5bd1c1634acd2990d650abc207b1b9ebef03940df7311a8b6da3332cec5e05f |

RFA and Farm Security agreed on no contract, active and cancelled. Rejoining kept one 25-unit invoice. The Farm Office controls existed and refreshed. The combined electricity API summed 6.5 W of device load with 2,040 W of estimated night lighting. The stable and garage switches added 360 W, consumption rose, then switching off restored the initial load. The game logged virtual texture resolution warnings. The packaged RFA build adds nine non-English catalogues to these changes. All Lua, English and other runtime files match. These checks exercised service calls and native lighting switches. Manual controls, phone delivery, save and reload and the full mod profile still need play testing.

### Gameplay checks still required

1. On a disposable save with only Farm Security selected, fit each wall device. Rename the camera and alarm. Save, reload, remove and refit. Check that full inventory returns the original purchase to Hand Tools.
2. Enable compatible RFA. Confirm the unmonitored state blocks both alarms and live view while a floodlight activates, the wall meter reads and a nearby padlock can still be collected. Check that changing farm ownership invalidates pending edits.
3. Start monitoring in Farm Office. Test **Check here** inside and outside each cone and behind an obstruction. Trigger a named alarm and verify the RFA incident entry. Test native text filtering, F1 clipping, first-person live view and the optional phone notification.
4. Test cancellation, arrears, grace, suspension, payment and re-arming. Confirm detached fittings stop drawing power, previously recorded energy remains and RFA estimates are labelled. Repeat with the managed integration set and record its versions and selections.
