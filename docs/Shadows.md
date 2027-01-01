# Realistic Farm Security 0.1.0.2 · Spotlight shadows

28 December 2026 · FS25 PC 1.26.0.0 · Single player

The original brief kept the beam shadowless for performance. The request following the North Wales Sheep Barn test supersedes that choice. The standalone security lamp now requests a 512 × 512 shadow map. No barn dependency or change to RFA is involved.

The existing managed test ZIP, local pinned cache and the earlier NorthWalesSheepBarn-04/lighting test build already agreed. The Farm Security checkout still had 0.1.0.1 and the exporter explicitly disabled shadows. The 0.1.0.2 asset, matching exporter settings, version label, Editor inspection and packaging regression checks are now in the standalone source. The 19 m beam retains its 87 degree cone, downward aim, colour and intensity. The PIR logic, drill, ladder, installation, evidence API and saved data did not change.

## Game trial

The separate observer used the archived 0.1.0.1 ladder test from Riverbend Springs, MapUS, slot 18, farm 1, RFS isolated 18. The exact runtime and private observer were the only two ZIPs present and enabled. Both are local uncommitted development work on codex/pir-prototype. No external dependencies were loaded.

| Package | Version | SHA-256 |
|---|---|---|
| FS25_DM_RealisticFarmSecurity | 0.1.0.2 | `6956e700d89c7b9b3ac6ae3912f61de4da13b0455ed6697652db06a19f7cb8cd` |
| FS25_DM_SecurityTrial | 0.0.0.1 | `d3832672cc37a4ee55dce4765b6c08b08052f1fc477d3b447525059245560e03` |

At 23:00 the lamp fitted to garage01 returned with its original ID and shadow mapping enabled at 512 px. Motion switched on the beam and lens. A temporary 1.38 m high partition stood in front of the lamp on a bright test surface. The camera was stationary for all three captures.

| Capture | Engine readback | Observed result |
|---|---|---|
| authored.jpg | true, 512 | The partition casts a clear shadow on the floor. |
| control.jpg | false, 512 | The floor behind the same partition is fully lit. |
| restored.jpg | true, 512 | The original shadow returns. |

Only the private observer toggled the beam's shadow map during the comparison. The lens and beam remained on for all three frames, then the motion hold expired normally. The bright test surface makes the edge easy to see. This test does not calibrate exposure or measure illuminance.

Local evidence lives in Hub/TestResults/FarmSecurity/shadow/trial/20261228T182352566 with the three original window captures in Hub/TestResults/FarmSecurity/shadow. No game errors, Lua call stacks or observer failures were found. Base-map texture resolution warnings remain. The copied slot was archived after exit without a resave. Settings and input binding hashes stayed unchanged. The managed profile was already on the matching ZIP and was left alone.

The current graphics profile reports a maximum of five shadow lights. The mod retains its existing eight-beam rendering limit. FS25 can omit some shadows in a busy yard. The trial checked a base-game garage, one security light and a temporary obstruction. The specific barn, simultaneous work lights, lower graphics presets, GPU performance at scale, the full profile and multiplayer remain unverified.

## Verification and engine contracts

- The package check ran the installed schemas on modDesc and three hand-tool files, parsed I3Ds, checked resources, verified the 24 runtime files and checked ZIP integrity. It also rejects a missing or disabled beam shadow map. Re-exporting the original Blender geometry with the updated exporter retained the shadow settings. Repackaging the supplied runtime reproduced the managed ZIP byte for byte. The stock converter can emit extra default attributes and different binary shape data after a full art rebuild.
- The earlier Editor test in NorthWalesSheepBarn-04/lighting/build/ge/20261228T171230849/measurements.xml recorded 512 px on both the source lamp and an installed-style clone. The offline interaction and coverage tests used Lua 5.4.7 with DerwenSimulationEnvironment main 1720e38 clean. The earlier Test Runner release findings remain open.
- Local paths use the roots in [Contracts.md](Contracts.md). The installed game example data/placeables/brandless/constructibles/buildableFarmHouse01/buildableFarmHouse01.i3d lines 189 and 193 uses the same 512 px spot shadow settings. The custom lamp is cloned from graphics in scripts/Security.lua, model then device then register. The lights function uses setVisibility for the visible beam and lens. No live shadow setter is added to the mod.
- Reference scripts_decompiled/placeables/specializations/PlaceableLights.lua 343–390 selects profile groups and sets light visibility. i3d/I3DUtil.lua 195–204 sets the casting flag for shapes. environment/Environment.lua 57–62 distinguishes shape casting and receiving. These are separate from the light's own shadow map. The 1.25-labelled reference has no direct call to the light getter. IDE stubs/Hub-36010173/giants-engine/engine_bindings.lua 1273–1276 confirms getLightCastingShadowMap(lightId) returns a boolean and depth map resolution. Lines 4068–4076 document setLightShadowMap(lightId, enabled, resolution) and light priority. The IDE gameSource/dataS/scripts/vehicles/specializations/components/RealLight.lua 279–301 corroborates the setter for enable and disable. The live FS25 trial above confirms both lamp calls.
- The private tests/ShadowTrial.lua uses BaseMission.lua 813–827 for update order, player/Player.lua 1228–1230 and player/PlayerMover.lua 244–254 for the staging teleport, player/PlayerMover.lua 156–164, player/PlayerCamera.lua 308–321 and utils/MathUtil.lua 144–147 for yaw and pitch, and main.lua 1127–1135 for deferred exit. The node load and link contracts are documented in Contracts.md. tests/prepare_shadow.py requires the original disposable fixture and guide mesh. Use the local guarded ShadowTrial.ps1 harness only with a free slot. The comparison objects and observer are excluded from the playable ZIP.
