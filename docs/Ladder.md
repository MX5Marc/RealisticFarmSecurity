# Ladder collision and walk-on climbing · 0.1.0.1

28 December 2026 · PC single player · Private test build

Marc's test of 0.1.0.0 confirmed the drill, brightness and sensitivity. Walking into the ladder passed through it. The previous automated check began with Activate at the feet, so it never tested approach. The old deployed ladder reused only the collision-free graphic.

## Agreed behaviour

Walk straight into the centre and keep forward held to climb. Keep the deployed ladder in inventory. You can have another tool selected. The existing Activate control still mounts a selected ladder at its feet. Backwards movement descends. Look down with the ladder selected to collect it from the ground. The two controls enter the same signed, collision-aware climb controller.

The deployed player barrier is a 480 mm wide inclined box aligned to the rails. It is separate from carried items, previews, wall targeting and PIR checks. The centre test requires a grounded player within 190 mm of the centreline and 240–490 mm out from the feet, with a forward direction within about 23 degrees of straight on. Lateral input, a jump or a menu cancels the short approach hold. The threshold is 150 ms of sampled movement, counting up to 50 ms per update. The controller retains the existing 2.24 m height limit. The saved data stays at rfsKit schema 1. The body is rebuilt on load. If the player's capsule overlaps the proposed ladder on reload, the ladder returns to inventory to avoid trapping the player.

## Evidence

FS25 PC 1.26.0.0. Fresh Riverbend Springs processes, MapUS, farm 1, guarded disposable slot 18 named RFS isolated 18. Separate trial directory with exactly two ZIPs loaded and selected, FS25_DM_RealisticFarmSecurity 0.1.0.1 and FS25_DM_SecurityTrial 0.0.0.1. No external mods. Both builds are local uncommitted code on codex/pir-prototype. See [engine contracts](Contracts.md) for local reference lines, including the difference between the 1.25 reference and 1.26 runtime. See [the earlier baseline](Validation.md) for 0.1.0.0.

| Build | Runtime SHA-256 | Private observer SHA-256 |
|---|---|---|
| First trial | `54b95eb7bf6d1fd00d803ee6125a62bb2b9aa0221534ab033b14963ffb489536` | `83697c961b2752227d647c3723f26d0924f2ad28c78c66157b45d75b14d4222e` |
| Final | `befc5f6671bd5dec169fd59758d440580353c2e0339219ac975f8588cb117d17` | `5bbc9d04b740837e3648737abd7ca76d540181f01458d722ce62ae81868fd285` |

The observer sets starting positions and view, then calls the game's movement input path from 1.6 m in front of the feet. No teleport or Activate is used for the centre ascent. The off-centre run walks directly towards an outer rail, 222 mm off centre. Repeating the approach after collection checks for invisible residual collision. Measurements use player foot positions projected onto the wall normal. The trial wall belongs to the preplaced garage01.

| Log folder under Hub/TestResults/FarmSecurity/trial | Result |
|---|---|
| 20261228T170442889 | First candidate. Purchased all three tools. Rail stopped the player 0.309 m out. Manual mount and descent worked. Centred forward input with the drill climbed 1.306 m. Switched to the lamp and drilled it in at 3.103 m. Night evidence verified. Saved on ladder, descended, retrieved and walked 0.249 m beyond the former rail line. |
| 20261228T170655850 | Final ZIP. Loaded the commissioned lamp and ladder saved while mounted with a free player. The same lamp returned verified at night. The rail stopped the player 0.309 m out, manual mounting worked, and the centre approach climbed 1.303 m. After descent and pickup the player walked 0.140 m beyond the former rail line. |
| 20261228T170830534 | Final ZIP, fresh save. Purchased the three tools again, deployed the ladder, stopped at the rail at 0.309 m and mounted manually. The centre walk climbed 1.303 m. Completed a fitting 3.103 m above ground, verified night coverage and saved while mounted. Descended, collected the ladder and walked 0.142 m past its former rail. |

FS25 logged a successful save in both fresh runs. Each archived handTools.xml contains a single fitted lamp and deployed ladder. The first save supplied the replay. No Lua error, call stack or observer failure appeared in the three logs. Base-map texture resolution and foliage warnings remain. Disposable saves and backups were archived in 20261228T170827548 and 20261228T171026481. Game settings and input bindings retained their original hashes.

## Review and limits

- Independent review caught an overly broad clearance rejection affecting a player far behind a wall. The final build checks the upper and lower capsule ends. The replay test now requires both saved items before movement. A returned lamp cannot fall through to fresh placement.
- Offline coverage and interaction checks passed on Lua 5.4.7 with DerwenSimulationEnvironment main 1720e38 clean. New cases cover oblique, reverse, lateral, airborne, menu and interrupted approach, rear clearance, a missing or inactive body, rail alignment and removal. They simulate the controller. The actual movement measurements above come from FS25.
- Four XML files passed the installed schemas. The package builder parsed all four I3Ds and checked references and collision attributes. The converter generated the binary companion for the new box. No fresh Test Runner or console compatibility claim. The earlier release findings remain open.
- Physical keyboard and controller feel, other buildings, full-profile conflicts and multiplayer remain untested for this patch. Player contact is the scope of the collision. Vehicles and loose objects are outside that scope. No managed deployment or RFA changes.
