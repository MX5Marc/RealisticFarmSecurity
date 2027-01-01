# Floodlight electricity · 0.2.0.0

## Agreed scope

Measure the operating time, activations, live load and energy consumption of commissioned PIR lamps for each farm. Provide a read-only monthly API with timing detail for a future tariff provider. Persist readings across saves. Leave prices, payments, electricity supply, insurance and theft decisions to future work. No dependency or change to ADS or RFA. The standalone mod still targets single-player.

Use the discussed 50 W lit and 0.5 W standby as provisional gameplay ratings. The lit rating includes the sensor. The power figures are independent of graphics settings. During normal play the existing PIR and real-time hold determine the state. Sleep puts the sensor on standby so an accelerated night cannot stretch one ordinary trigger over hours. Preview, inventory, invalid and switched-off fittings draw nothing. Begin measuring existing installations on upgrade. Do not infer past consumption.

Accept when a real saved lamp reports standby and lit time independently, repeated motion extends one activation, readings survive a second process, and the existing security API stays at version 1. Exercise paused clocks, time acceleration, overlap, farm isolation, removal, month end, stale handles and malformed history separately.

## Verification · 29 December 2026

The private test build uses the existing FS25_DM_RealisticFarmSecurity identity. See [the v1 provider contract](Integration.md#electricity-usage) for full units and field meanings. No tariff or payment is part of this test.

| Input | Exact build |
|---|---|
| Game | FS25 PC 1.26.0.0, engine 50804, single player, Riverbend Springs MapUS, farm 1 |
| Security ZIP | 0.2.0.0 · SHA-256 `bc4eb767be2ff532733624bc277121457238c448d850d5f8e9ef1d8c55b2a1b9` |
| Private observer | FS25_DM_SecurityTrial 0.0.0.1 · SHA-256 `b801a3249455da6bed7708851676c85f61b918a42fe7acb1a42fa814144caf8e` |
| Source | Local uncommitted codex/pir-prototype with no base commit. Observer and runtime from the same source tree. |
| Save selection | Only the above two mods, confirmed in the saved career and game logs. No external mods, RFA or ADS. Disposable slot 18 named RFS meter isolated 18. |

The guarded test used an existing native lamp from the 0.1.0.1 garage fixture. Its copy started at 23:50 on day 5 of a five-day month at 60× speed. A scripted crossing activated the PIR. The observer checked actual beam visibility, the public report, copied interval data and the other farm's zero reading. The save was taken during the hold. In the saved data one activation spans midnight.

| RFA period | Lit game time | Standby game time | Activations | Total kWh through the save |
|---|---:|---:|---:|---:|
| 18, tracking began mid-month | 316.105 s | 279.895 s | 1 | 0.0044292215 |
| 19, from midnight | 61.877 s | 0 s | 0 | 0.0008594028 |

The period 18 interval ended at game millisecond 518400000. The next interval began at exactly that value. Combined on-time was 377.982 seconds. The test excludes the remainder of the first process after the save from the reload comparison.

The final Riverbend processes are recorded under Hub/TestResults/FarmSecurity/meter-trial/20261229T215947598 and 20261229T220129790. In the first process the lamp returned to 0.5 W after its normal hold. In the fresh process the API reported exactly 316105 and 61877 lit milliseconds with counts of one and zero respectively. Only standby usage increased after loading. The example consumer in Integration.md read the same values from the saved attributes in a separate Lua 5.1 simulation. Both game logs reached normal exit without Lua errors or observer failures. The two base-map texture resolution warnings remained. The matching GIANTS report is in Meter/build/runner-20261229T215733795.

The offline tests used Lua 5.4.7 from DerwenSimulationEnvironment main 1720e38 clean. Coverage, interaction and electricity suites exercised two simultaneous lamps, a retrigger, a stopped clock, normal and sleep acceleration, time jumps and rewinds, a year boundary, 500 colocated devices, removal, ownership changes, repeated saves, malformed data, retention and stale API handles. Independent review repeated checks with Lua 5.1 and 5.4 and exercised the revised reader with 176 corruptions of the earlier trial's saved attributes and 20 simulated round trips. Those tests use simulated engine calls.

Installed schemas validated modDesc and all three hand tools. The package builder checked model references, ladder collision, the lamp shadow map, archive integrity and 26 runtime files. GIANTS Test Runner 0.9.25 reported 13 of 15 groups passed on this ZIP, including PublicLuaCheck. ModDescCheck still expects 117, a major version of at least 1, a German description and an in-description changelog. ShaderCheckEditor flags an uncached diffuse and emissive combination for consoles. The standard EditorCheck reports zero scenes examined. The earlier separate geometry inspection passed on the same model files. This is a private PC build.

The read-only full profile check substituted this ZIP in memory and checked all 34 identities, including 10 external pins, with no missing declared dependencies. The separate local meter-checks/Profile.json holds the hashes, repository revisions and dirty state. The shared profile and cache remained unchanged. Full-profile gameplay, live consumer integration, actual player sleep, long-career performance, Trefor and multiplayer remain unverified. No changes to RFA, ADS, prices or farm balances.

## Contracts inspected before implementation

Paths relative to the local scripts_decompiled, installed IDE stub and game roots in [Contracts.md](Contracts.md). The 1.25-labelled reference needs runtime corroboration on FS25 1.26.0.0.

- BaseMission.lua 180–184, 357–362, 650–662, 792–829. loadMap(name) precedes running updates. Pausing clears isRunning. environment:update(dt) precedes mod listener update(dt), followed by sleep manager update. deleteMap() tears down the mission. handTools/HandTool.lua 383–403 raises onDelete before removing the native tool. handTools/HandToolSystem.lua 167–184 writes the native objects separately. farms/FarmManager.lua 2–8 sets IDs 1–8.
- environment/Environment.lua 207–237, 302–304, 375–427, 437–466, 539–555. Environment saves dayTime in float minutes and restores game milliseconds, currentMonotonicDay advances across midnight while currentDay can change with season length. updateTimeValues computes currentYear and currentPeriod before period publication and the mod update. At a change of period split at midnight, including when daysPerPeriod changes. Use the same year * 12 + period key as RealisticFarmFinance 4658149 scripts/FinanceRepository.lua 107–113. Do not settle from within the earlier calendar callback.
- misc/SleepManager.lua 3, 129–131, 247–295. getIsSleeping() reports the accelerated sleep window. FSBaseMission.lua 2184–2202 and FSCareerMissionInfo.lua 586–588 provide getEffectiveTimeScale() as scale times multiplier. No change to game settings.
- FSBaseMission.lua 1712–1725, 2250–2257 → SavegameController.lua 718–745, 391–410 → FSCareerMissionInfo.lua 438–446, 250–255, 346–362, 417. saveSavegame(blocking) passes missionInfo to the controller. The callback sets the current save directory before saveToXMLFile() writes the environment and tools. utils/Utils.lua 397–403 appendedFunction(original,extra) forwards the same arguments in order. Read the destination from that invocation. Mission00.lua 374–375, 712–714 uses fileExists and loadXMLFile on the save. SavegameController.lua 311–320 copies ordinary files to backup.
- IDE stubs/Hub-36010173/giants-engine/engine_bindings.lua 603, 618, 2521, 2551, 2569, 2660, 3614–3617, 5048, 5054. createXMLFile(name,path,root), loadXMLFile(name,path), hasXMLProperty(handle,path), get/setXMLInt and get/setXMLString, saveXMLFile(handle) returning success, delete(handle). Store absolute millisecond values as decimal strings to avoid 32-bit XML integer overflow.
- Isolated observer only. player/Player.lua 625–627 and 1228–1230 delegates teleportTo(x,y,z,flag,noEvent) to player/PlayerMover.lua 244–255. IDE engine_bindings.lua 2187 and 2325 cover getTerrainHeightAtWorldPos(terrain,x,y,z) and getVisibility(node). FSBaseMission.lua 2087–2096 reads money by farm. SavegameController.lua 784–789 exposes getIsSaving and getSavingErrorCode. main.lua 1127–1135 defers doExit(). The guarded observer uses a copy of the previous two-mod Riverbend fixture.
- main.lua 255, 391–421 and gui/ModSelectionScreen.lua 237 read autoStartSavegameId, modsDirectory and autoStart. FSCareerMissionInfo.lua 169, 312 reads and saves the disposable career's timeScale. xml/XMLFile.lua 365–370 checks zero-based repeated node positions with hasXMLProperty. IDE engine_bindings.lua 2517–2521 warns that getXMLInt truncates fractional values. Read the schema version as a string and require an exact match.
