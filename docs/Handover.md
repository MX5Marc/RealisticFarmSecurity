# Derwen Modding — Farm Security
## Codex development handover | 28 December 2026

**Target:** Farming Simulator 25 (PC)  
**Proposed project name:** Realistic Farm Security  
**Working mod ID:** `FS25_RealisticFarmSecurity`  
**Initial development target:** v0.1.0.0, standalone PIR floodlight proof of concept  
**Status:** Ready to begin local development. No verified playable build yet.

## 1. Instructions for Codex on Marc's PC

Read this file in full and inspect the actual installed FS25 version, GIANTS Editor (GE), Blender and I3D exporter. Find the local Derwen Modding Development Hub and the existing Welsh Walls & Fences project, plus any existing security project. Follow their applicable repository instructions and conventions. Reuse authorised Derwen hand-tool, placement, save and interaction patterns where they fit. The Welsh fencing mod may only be local. Do not substitute the superseded Manual Fencing mod as though it were the same implementation.

Set up a separate project/repository or worktree for the security mod; preserve existing files if there is already a project. Keep RFA and all other mods unchanged during this first implementation. Do not publish to ModHub or merge into an existing production branch as part of this handover. Follow the Hub's existing commit/push conventions and permissions.

Work through the milestones below in order, exercising independent judgement on routine implementation details. Build a small in-game vertical slice early, then improve art and robustness. Use a disposable FS25 save and a test installation location. Record version and evidence for every passed test. If a GIANTS API or exporter behaves differently from this design, inspect the installed game scripts/SDK, adapt within the intended gameplay, and record the difference. Keep a working baseline between phases.

**Previous work:** Earlier cloud research established candidate engine APIs and design options. The earlier temporary modelling/scripting workspace was removed and no finished model, Lua implementation or I3D build could be verified or recovered. Therefore start from source development on the PC. This package contains this handover and a recovered, generated drilling sound candidate, edited to a 4.2-second mono PCM16 WAV (44.1 kHz) and checked for decoding, levels and clipping. Audition it in game; it is not a verified final sound. There is no requirement to recreate it if it works well.

## 2. Owner's approved gameplay intent

- A standalone, working PIR security floodlight mod forms the basis of a broader security system.
- Model an original wall-mounted PIR floodlight, aluminium ladder and cordless power drill in Blender. In-game all three through GE with proper FS25-compatible assets.
- Purchasable floodlight and drill in the shop. Make the ladder purchasable as well, using the most appropriate store category.
- Carry the floodlight in hand as a player inventory object; take it to a building wall and position it physically.
- Place a ladder so the player can genuinely climb it and work at height.
- Equip a **separately purchased drill** and use it to fix the floodlight to the wall, with a drilling sound during the work.
- Once commissioned, the floodlight automatically lights when movement is detected in darkness.
- Design with later RFA insurance and theft integration in mind. No RFA dependency is required to use the light.
- Respect performance, particularly on the 8192 × 8192 m Trefor map.

The model styling, dimensions, prices, sensor settings, suggested controls and technical boundaries below are starting assumptions for development. They can be refined after local tests. Do not introduce mandatory insurance conditions or expanded theft simulation in this initial mod.

## 3. Playable sequence and behaviours

1. Buy a ladder, floodlight and drill from the shop, collect/equip them via the normal hand-tool system or its validated equivalent.
2. Carry the ladder to a suitable wall and aim to position it. Preview the lean and foot contact. Confirm only when the ground, wall and ladder clearances are acceptable.
3. Approach the foot, mount the ladder and ascend to a useful working rung. Descend normally. Player can look around and select tools while supported on the ladder.
4. Select the purchased floodlight in inventory. Aim at the wall within arm's reach and see a preview attached flush with it; preview colour/text indicates valid or invalid placement. Confirm desired position.
5. The provisional fitting remains visually at the selected point. Select the separate drill, aim at the bracket and hold the installation action for about four seconds. Play the drill sound and show progress. Validate range, aim, item ownership, player state and target throughout.
6. On completion, secure the fitting and consume exactly one floodlight from inventory. The drill and ladder are reusable. The fitting must not be treated as operational before completion.
7. At dusk/night, walk or drive through the PIR field. The LED floodlight emits real illumination onto nearby terrain/buildings; it stays lit for the hold time after the last valid movement. It switches off automatically in daylight or after inactivity.
8. Return after a save/reload and confirm that the installed light is still at the same wall position and the ladder/equipment are in the correct states. Pick up the ladder, relocate it and use it again.

If the player releases the drill, looks away, moves out of reach or switches tools, stop audio and cancel/pause progress. Decide whether to reset progress or retain harmless partial work (reset is recommended for v0.1). A failed/cancelled action must leave the floodlight available, the drill intact and no duplicate installed fitting. Provide a separate cancel for the provisional fitting. Before allowing a save during this workflow, define recovery for pending placements (recommend discard preview/reservation while retaining native item). Any paid item that cannot be restored after error must have a recoverable state.

Controls should appear in the contextual F1 help menu, be bindable through FS25's controls menu and work with keyboard/gamepad. Reuse native activate-hand-tool bindings where appropriate; add only distinct actions needed for ladder mount/ascend/descend, cancel and optional removal/mode. Avoid stealing normal movement or tool inputs outside relevant contexts.

## 4. Models, materials and GIANTS Editor

Use metres and real-world proportions. Model original unbranded kit with a British agricultural/trades feel, visually restrained. Prefer a weather-resistant charcoal housing and galvanised bracket for the light, brushed aluminium for the ladder, and a generic charcoal/power-tool accent for the drill. Add subtle wear through materials/textures, not excessive geometry. No copied commercial brand logos or unlicensed assets.

| Asset | Starting specification | Required detail |
|---|---|---|
| PIR LED floodlight | Approximately 0.22–0.28 m wide, 0.15–0.22 m tall, 0.08–0.12 m deep | Cast housing, bezel, LED/lens, separate PIR sensor lens, adjustable bracket, screw holes and visible fixings, sensible rear mounting plane |
| Aluminium leaning ladder | 3.4 m length, ~0.45–0.50 m wide, 11–12 non-slip rungs spaced ~0.28 m | Extruded rails, rungs, rubber feet, caps, safe-looking wall standoffs, correct rung/hand anchor positions |
| Cordless drill/driver | ~0.22–0.28 m front-to-back, battery base and ergonomic grip | Chuck, bit, trigger, selector, ventilation, separate rotating chuck/bit if practical, grip alignment |

Aim for game-sensible triangle budgets (roughly 5–12k for light/drill, 3–8k for ladder; these are targets, not acceptance thresholds). Use reusable material atlases, correct normals, UVs and efficient textures. A detailed Blender scene can be retained separately from optimised game assets. Use GIANTS-compatible materials/shaders; do not rely on Blender-only shading. Create appropriate diffuse, normal, specular/roughness and emissive maps as actually required by the current exporter and shaders. Use modest power-of-two resolutions, DDS format/mipmaps appropriate to each slot and alpha where required. Include shop thumbnails and a mod icon. All art must be editable, with source files under version control or in the development asset archive.

**Required node/pivot contract (adapt to the validated game exporter):**

- Floodlight world root at wall-contact mounting bracket centre. Distinct body/bracket and lamp/head geometry; an explicit LED face node (inactive/active material or visibility), PIR sensor origin and forward direction, spot light origin and direction, and mount/fixing target. Define first-person and third-person hold offsets.
- Ladder root at centre of feet. Local vertical rail model with centre line/rung height markers, climb and exit anchors. Lean the installed object towards the wall by a tested angle (start around 12–15 degrees from vertical). Match actual rail length and wall contact to placement mathematics.
- Drill root/grip marker. Define first-person/third-person hand alignment and bit-tip node; chuck/bit rotation pivot optional. The drill's bit should visually reach the bracket when aiming.
- Define a canonical facing direction for exported assets and document the Blender-to-GIANTS axis conversion. GIANTS uses Y-up world coordinates. Check physical scales, material IDs and node orientation after exporting rather than trusting a matrix convention from a different pipeline.

**PC asset pipeline:**

1. Create the three .blend files with clean hierarchy, applied scale, meaningful names, UVs, materials and source textures. Use Blender batch Python for repeatable modelling/export assistance where useful.
2. Export using the installed compatible I3D exporter. Open each in GIANTS Editor, inspect meshes, hierarchy, transforms, material slots, texture paths, collision configuration, light and attachment nodes. Save engine-compatible I3D plus any required .i3d.shapes and external texture files from the correct toolchain.
3. Test native hand-held scene and separately instantiated installed scene. Reuse shared mesh data where sensible. Keep inventory geometry free of blocking collision shapes. Give deployed ladder only collision appropriate to its tested climb implementation.
4. Render icons from the actual assets; validate paths and sizes. Add drill audio sample and hook it to install progress using the supported FS25 audio system.
5. Open each export afresh, check no missing dependencies/errors, then prove each asset is visible and usable in FS25. A text-generated I3D file or Blender render alone does **not** satisfy the GE/in-game requirement.

## 5. Native FS25 research and implementation path

Research from the earlier session identified FS25's hand-tool system and raycast API as promising. These are leads to verify against the installed version and a minimal mod, not tested code.

| Interface | Candidate use |
|---|---|
| HandTool class and tool XML schema | Define native shop/inventory entries for floodlight, drill and ladder; graphics node, hand node and first-person node |
| HandTool specialization/type registration | Custom type through `handToolTypes` and `handToolSpecializations`, class extending native hand-tool behaviour |
| `onHeldStart`, `onHeldEnd`, `onRegisterActionEvents`, `onUpdate`, `onDelete` | Tool selection, actions, previews, cleanup |
| `getCarryingPlayer()`, `getIsHeld()`, `getUniqueId()`, player carried-tools collection | Find and validate native inventory object; check ownership and held state |
| `ACTIVATE_HANDTOOL` | Reuse the native activation action for drill hold or tool placement, with appropriate action registration |
| `raycastClosest` | Short player/camera ray for hit position, surface normal and rigid-body node |
| Player mover/capsule | Investigate supported climbing or collision-aware movement if no native ladder system is available |

Prototype the native inventory path first. Shop species/category and XML requirements must be confirmed against the schemas/base-game examples; `HANDTOOL` / miscellaneous hand tools were candidate values. Verify collection mechanics and inventory capacity/mass, especially whether all three items fit at once. If a full-size ladder is impractical in native inventory, make it a purchasable physical carryable/deployable item or keep an inventory handle with a realistic deployed world mesh. The floodlight and drill must still be selectable inventory tools.

Prefer the native inventory lifecycle and unique IDs, verified with purchases, selection, dropping and saving. If deletion is used to consume the purchased lamp, verify native holder cleanup and object deregistration (including when a selected tool is deleted). Never remove the same native item twice or manually change money outside the purchase. Defer changes to a safe lifecycle point when needed.

**Reference links for local inspection:**

- [GIANTS FS25 HandTool Lua documentation](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=45&class=510&version=script)
- [HandToolHPWLance — native action-event example](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=45&class=517&version=script)
- [Player API](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=69&class=597&version=script)
- [Player input component](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=69&class=600&version=script)
- [Engine raycastClosest](https://gdn.giants-software.com/documentation_scripting_fs25.php?category=19&function=516&version=engine)
- [GIANTS exporter documentation](https://gdn.giants-software.com/documentation_exporter.php)
- [I3D format](https://gdn.giants-software.com/documentation_i3d.php)
- Consult installed schemas, scripts and ModHub testing guidelines for the actual FS25 patch. Do not distribute GIANTS source or assets with the mod without authorisation.

### 5.1 Wall placement

- Use a short raycast from suitable player camera/aim origin (initial reach about 1.8 m; tune from ladder). Use hit normal, hit position and a stable world-up orientation to create a wall-facing basis. Mount only on sufficiently vertical stable surfaces. Project additional rays across bracket corners to reject edges/holes and unsuitable surfaces. Account for bracket thickness.
- Reject terrain, trees, vehicles, movable doors, the ladder itself, props outside farm permissions, overlaps and unreachable spots. Exclude preview geometry and tool/player collision from selection.
- Support purchasable buildings and map-integrated farm buildings where reliable collision and permission checks exist. For placeables, persist a stable building identifier plus local position/orientation where available. Map buildings need a verified static anchor/fingerprint and world transform fallback, with revalidation. Never persist transient engine node IDs as stable identity.
- Check land/farm ownership or explicit permitted access through actual game APIs; leased/tenanted land support can be addressed with RFA integration later. Define how shared/public land is handled; default to farm-authorised sites.
- If a building is sold/deleted or attachment invalidates, remove/disable its light reliably and define a recoverable item or clear status so it cannot grant security coverage. Do not silently attach to unrelated geometry after reload.

### 5.2 Ladder

- Aim at wall, estimate lean, project foot point to terrain, check both feet and upper contact against wall. Prohibit excessive slope, obstacles, other players, invalid lean, unsafe height or mid-air placements. Visualise invalid positions.
- Verify a native ladder/climb trigger or supported character movement API first. If unavailable, prototype a collision-aware climb controller that moves the player along the real inclined ladder line, one rung or smoothly at a time. Do not globally disable player collisions or repeatedly teleport the player through a wall.
- Preserve first-person camera and ability to equip/use lamp and drill during climb. Constrain position and allow normal aiming. Block entering vehicles, ladder removal and incompatible actions while attached as appropriate. Release controls on dismount, character change, death/reset, menu, save/load and teardown.
- Verify top/foot exits, obstruction, different ground heights, third-person alignment and clean restoration of normal player movement. For first test builds, descending back to the foot is sufficient if a safe top exit cannot yet be implemented.
- Do not move the ladder while occupied. A visual mesh plus controlled collision-aware movement may be acceptable as a first playable implementation. Document the limitations and use a real climb interaction, not a free-flight/height toggle.

### 5.3 Drill and installation transaction

Keep pending fitting separate from committed security devices. Suggested states:

`CARRIED → PREVIEW → RESERVED/POSITIONED → DRILLING → INSTALLED`

Cancel/failure before commit returns to carried. Validate the same native floodlight instance, farm, target, held drill, aim/range and placement at completion. Reserve the item during pending placement but avoid consumption until commit. Ensure exactly one installed record for one consumed item across duplicate input, cancellation, save/reload and errors. If save occurs mid-install, recover the unconsumed item and clear the preview. Plan reconciliation to prevent either ghost fittings or lost paid tools if a save fails mid-transaction.

Use `audio/drill_install.wav` from this handover as a starting sound. Move the verified final sample into the packaged mod's `sounds/` folder. Start when drilling begins, stop without a stuck loop on release/cancel, and use position/volume suitable for the nearby tool. Confirm whether FS25 needs a sound XML template or specific spatial sample flags; test playback and cancellation in game. Align the nominal hold duration with the sound (initial ~4.2 s). No sound when drilling cannot begin.

## 6. PIR lighting, performance and configuration

Suggested default gameplay settings:

| Parameter | Initial value |
|---|---|
| Horizontal sensor angle | 120°–140° total |
| Detection range | 15 m |
| Sensor vertical angle | Defined by mounting height/head/sensor direction; tune in game |
| Hold after last valid movement | 30 real-time seconds |
| Scan interval | 250–500 ms for relevant devices |
| Modes | Automatic, off, optional manual test/on |
| Default targets | Moving players and vehicles; ignore stationary vehicles and livestock initially |
| Shadows | Off by default on spot light |
| Clock | Game environment for dusk/dawn; real time within an active session for hold/drill |

Sensor is a direction/range/vertical-angle check (dot product and squared distance, or validated spatial trigger). Movement detection can use player/vehicle velocity or position change over the interval, with a small threshold to ignore jitter. If an actor enters near relevant sensors, a short line-of-sight raycast can reject occluded targets. Do not run continuous rays for every light/entity. Use existing environment day/night information; confirm time units, dusk/dawn and sleep/time acceleration. A daylight manual test can demonstrate installation functionality without changing automatic mode.

Author real spot illumination in I3D/GE with LED emissive appearance. Activate/deactivate light and visible lens consistently. Select sensible beam falloff, colour temperature and practical range. Avoid continuous updates to static meshes or unnecessarily rendering shadows.

**Performance design for Trefor:**

- Index installed lights by coarse spatial cell or relevant nearby trigger. Fixed world coordinates only; no map-wide raster or per-frame full scan.
- Only sample relevant moving actors and sensor cells; keep empty/distant devices dormant. Cache static transforms and squared ranges. More distant lights may retain their logical state without a rendered spotlight. Do not equate render culling with lack of security.
- In daylight skip automatic sensor checks/illumination. On movement use cheap broad-phase range/angle first, then raycast only qualified candidates. Throttle check frequency; cap per-tick queries and monitor overruns. Ensure overlapping sensors, moving vehicles and fast travel still work at tested intervals.
- Establish nearest-light/visibility based rendering budget (start testing 8 active shadowless spot lights near a client; tune). Use cheap emissive appearance for more distant fittings. Separate logical detection from client render state.
- Benchmark zero, 20, 100 and 500 installed lamps (spread across map, plus deliberate clustered worst case). Measure Lua update time, query counts, active spotlights and FPS/frame time against an identical baseline, camera position and entity count. Repeat at night and daylight, measure after warmup and report p95/frame spikes. Seek negligible idle overhead and bounded clustered cost. Adjust budgets based on measurements, not assumptions. Include the user's large Trefor map when available.

There need not be physically spawned thieves in RFA. Later simulated theft events can ask for security capability at the incident position/time independently of whether a local player triggered a visible light.

## 7. Project layout and persistence

Suggested source organisation (adapt to Derwen conventions):

```text
FS25_RealisticFarmSecurity/
  modDesc.xml
  items/                 # Validated native item/store XML definitions
  models/                # GE-edited I3D files, shapes and textures
  icons/                 # Shop and mod DDS artwork
  sounds/                # Validated drilling sample and audio XML if needed
  scripts/
    SecurityMod.lua      # Mission lifecycle, registration, service access
    SecurityHandTool.lua # Native tool specialization and contextual actions
    PlacementService.lua
    LadderClimb.lua
    InstallationService.lua
    DeviceRepository.lua # Ownership, stable IDs and save migration
    PirSensorService.lua # Logical motion, time, spatial lookup
    SecurityLighting.lua # Visual light management
    SecurityAPI.lua      # Read-only integration boundary
  l10n/
  tests/
  docs/
art/
  Floodlight.blend
  Ladder.blend
  Drill.blend
  textures/
  export/                # Optional generators and repeatable export tools
```

The final in-game ZIP should open at `modDesc.xml` in its root, containing only runtime files. Keep art, exporter scripts, test harness and documentation in a companion source/workshop directory or archive. Verify supported modDesc version and required XML fields locally. For this prototype use British English localisation, helpful F1 prompts and meaningful debug logs. Avoid log spam, missing assets and per-frame allocations.

Persist versioned device and deployed ladder records in the actual savegame directory using FS25 save hooks. Record stable unique ID, farm ID, device type, parent identity (where valid), transform, orientation, mode, installation state, installation timestamp and operational status. Native inventory remains native; reconcile reserved/installed state against it. Do not persist raw engine IDs, handles or temporary rendered nodes. On load validate schema/version, instantiate once, re-check host geometry as appropriate, handle missing records safely and log useful diagnostics. Clear all loaded nodes, audio samples, callbacks, input events, hooks and temporary previews on mission deletion. Never mutate shared base assets on disk.

First iteration may be single-player only if multiplayer would substantially delay the proof of concept. Mark the mod accordingly in modDesc and documentation; avoid silently pretending it supports MP. Design farm ownership and state mutation boundaries now. Multiplayer later requires server authority over possession, placement, consumption, ownership, timing and persistence; clients render previews/audio/lighting and send validated requests. Race, late-join and duplication tests are mandatory before advertising MP.

## 8. Future RFA integration contract

Keep this mod independently usable with no RFA, ADS, Mobile Phone or other Derwen mod loaded. Validate optional mod detection via the actual FS25 environment. Use an explicitly versioned, narrow API exposed through the supported cross-mod mechanism. The following functions describe recommended semantics and are not existing APIs:

```lua
getApiVersion() -> 1
getCapabilities() -> {pirLighting=true, ...}
getSecurityAtPosition(farmId, x, y, z, context) -> result
getSecurityForAsset(farmId, assetDescriptor, context) -> result
getSecurityEvidence(farmId, assetDescriptor, context) -> result
```

Result should distinguish verified coverage, no verified coverage, unsupported/unknown status, and unavailable provider. Include farm and position, timestamp, qualifying device IDs/types, geometric coverage, operational mode, night/day capability, LOS evaluation or unknown, and schema version. Return copied data, not mutable device records. A PIR floodlight is mainly deterrence and detection support, not an immobiliser, tracker, camera or guarantee of recovery. Separate security capabilities from suggested risk weights. Installed but disabled or invalidated devices must not count as operational. Multiple overlapping devices must not provide unlimited protection.

RFA owns theft risks, insurance policies, premiums, incident evidence and claims. Keep those decisions out of the security mod. Later:

- Add a provider adapter in RFA following its current service/repository patterns. Consult the current code: [RFA repository](https://github.com/MX5Marc/RealisticFarmAdministration), especially `scripts/TheftCaseService.lua`, `scripts/InsuranceClaimService.lua`, `scripts/FleetManagementService.lua`, `scripts/ADSIntegration.lua`. Verify current branch state; names/symbols may have changed.
- At a theft decision, query device capabilities and incident-time location before calculating probability; combine with existing asset security, ADS and trackers using approved balancing and diminishing returns. Keep provider unavailable/unknown separate from verified absence.
- Snapshot policy requirements and verified security evidence at incident creation. Do not infer past coverage from current device placement, or reject claims merely because a mod is absent or the provider returned unknown. Future policy-specific security conditions must be disclosed at purchase/renewal and approved by Marc; preserve existing policy terms. Design appropriate handling of genuinely verified breaches.
- Support future implements, loose stock/diesel and livestock theft via asset descriptors and stable farm/pasture identifiers. Security categories can expand to CCTV, alarms, gate locks, GPS trackers and other devices. Later integrate Mobile Phone alerts and Freeform Pastures/Welsh Walls & Fences access-point protection where useful.
- Do not edit RFA or enable claim denial, premium adjustments or theft frequency changes in v0.1.0.0. Prove the API in standalone test fixtures first.

Use DSE for repeatable tests of pure Lua geometry, movement thresholds, hold timers, spatial query caps, persistence data, deterministic evidence, overlap/diminishing-return calculations and provider compatibility. FS25 remains the authority for physics, player inventory, I3D, collision, audio and performance.

## 9. Implementation milestones

| ID | Deliverable | Evidence required before moving on |
|---|---|---|
| M0 | Setup and reconnaissance | Confirm game/GE/exporter versions, applicable local project conventions, relevant code and compatibility. Establish clean test save and mod build workflow. |
| M1 | Native item vertical slice | Shop purchase/collection, inventory select, equip, unload/reload a minimal hand tool, clean logs. |
| M2 | Three original production-intent assets | .blend files and correctly exported GE-saved I3Ds for all items; textures, shop icons, grips and mount/ladder nodes; all three visible in game. |
| M3 | Physical ladder | Deploy against wall, climb and descend whilst carrying/equipping tools; retrieval and redeployment; tested collision-safe cleanup. |
| M4 | Install transaction | Wall aim/preview, provisional floodlight, separate drill, hold action, sound, cancel, exactly-once item consumption, committed fitting; installation at ground reach and from ladder. |
| M5 | Working PIR | Actual engine spot beam in darkness, movement/direction/hold, day/night and occlusion where validated, manual test. |
| M6 | Save/load and ownership | Persistent placement and ladder records, save mid-action recovery, building sale, repeat loads, permission checks, clean teardown. |
| M7 | Performance and integration foundation | Spatially bounded detection/rendering, measurements at scale, versioned read-only API and DSE tests. |
| M8 | v0.1.0.0 test package | Installable ZIP, editable Blender/workshop assets, changelog, control guide, test evidence and outstanding defects. No claim of ModHub readiness or MP unless tested. |
| Later | RFA adapter, insurance conditions, other security devices, MP | Separate development and policy approval; independent test plan. |

A usable implementation of M1–M5 is the initial priority. Add save/load robustness as the features are developed, rather than relying on a late retrofit. Do not wait for a final polished model before testing hand-tool mechanics.

## 10. In-game verification checklist

Use both a base-game map with a purchased shed and an ordinary map-integrated farm building; add Trefor/Derwen buildings when accessible. Capture log excerpts, build version, save details and screenshots/clips of successful key paths.

| Test | Expected result |
|---|---|
| Buy each item once | Correct cost and shop thumbnail/category; native inventory/collection has one item each |
| Equip and switch items | Correct model, sensible third/first person grip, no clipping that obscures controls |
| Unauthorised or unsuitable surface | No install, meaningful feedback, no item consumption |
| Deploy ladder on valid wall | Feet touch ground, head contacts wall, no obstructed exit |
| Invalid slope/clearance; occupied removal | Reject safely; no flight/penetration or loss |
| Climb several rungs and descend | Player supported at height, can aim/equip tools, normal control restored |
| Place light without drill | Provisional fit at correct angle; cannot commit, inventory recoverable |
| Drill installation at ground and ladder height | Audible drill during action, visually sensible drill tip/bracket alignment; one light consumed and exactly one working fitting |
| Cancel repeatedly / switch tools mid-drill | Sound stops, progress safely clears, no free/lost/duplicate item |
| Day/night and movement | Night activation on moving actor in field, hold timer, off after inactivity or daytime |
| Outside cone/behind wall/parked vehicle | No false activation under validated detection rules |
| Overlapping lamps / many lamps | Stable logical states, limited rendering cost and measured scan rates |
| Save/reload completed installation | Transform, mode, ownership and fitting ID survive exactly once |
| Save/reload mid-install or climbing | Safe recovery, player normal controls, no ghost light or lost native item |
| Sell/demolish host building | Fitting disabled/removed with defined recoverable handling; no security reported |
| Exit to menu/restart | No nodes, registered actions, repeated hooks, sound or errors left behind |
| Standalone and optional RFA loaded | Security mod works by itself; RFA remains unaffected before adapter development |
| Large-map benchmark | Repeatable baseline and measured overhead at all defined device counts |
| MP if attempted | Server-validated installation, replicated activation and ownership, late join/reload, no duplicates |

Run XML/schema and Lua syntax checks, packaging/resource validation and DSE tests in addition to the in-game checklist. Treat engine-dependent functionality as unverified until observed in the actual game. Record confirmed working features, failed tests, untested changes and the current stable version for Marc's weekly validation log.

## 11. Output expected from the desktop Codex session

- Standalone `FS25_RealisticFarmSecurity.zip`, v0.1.0.0 test candidate with valid store definitions, scripts, assets, audio and mod icon.
- Editable `.blend` source for the floodlight, aluminium ladder and drill; source textures, GE-saved I3D assets and export notes.
- Short controls/installation guide and README giving requirements and known limitations.
- Test ledger and benchmark results with the confirmed stable baseline. Log exact any outstanding defects and next task.
- No changes to RFA financial/insurance behavior in this first release.

**Start with M0 and M1 now.** Verify the native shop/inventory and input route using the installed FS25 version, then build the physical model and interaction vertical slice. Continue work incrementally and report any genuine engine blocker to Marc, with evidence and viable alternatives.
