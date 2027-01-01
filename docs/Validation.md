# Realistic Farm Security · 28 December 2026

**Private single-player test baseline 0.1.0.0.** The last three launches used the same runtime bytes. There is no stable public release. Keep this ZIP as the comparison baseline for the next trial.

| Build | SHA-256 of FS25_DM_RealisticFarmSecurity.zip |
|---|---|
| Early purchase trial | `a7980094f13e9cccf4b55b641abe6987e8aeb7ab0acb3d82f14c5865e168573c` |
| Current candidate | `406ed6483aefc08e996eca8ec3790d07d8fd642974a7baa7f65e451dd95617c6` |

## Runtime evidence

FS25 PC 1.26.0.0, engine build 50804. Four fresh single-player processes used Riverbend Springs (MapUS), farm 1, disposable slot 18, name RFS isolated 18. Only FS25_DM_RealisticFarmSecurity 0.1.0.0 and the private FS25_DM_SecurityTrial 0.0.0.1 observer were selected and loaded. Both are local, uncommitted development code on codex/pir-prototype. No external mods, RFA, full integration profile or multiplayer were involved. The local reference folder marked 1.25 differs from the installed game. See [contracts and line references](Contracts.md) for corroboration and limits.

The observer used native purchase, inventory, collision, movement, save and reload paths. It set the camera, player position and time, and called action callbacks directly. These are scripted gameplay trials. The shop interface, the BuyHandToolEvent permission path, physical controls, HUD readability and audible drill feedback remain unverified.

| Local evidence folder under Hub/TestResults/FarmSecurity/trial | Observation in game.txt |
|---|---|
| 20261228T160959162 | Early build. Native purchases debited 65, 95 and 145. Equipped each tool, found ACTIVATE_HANDTOOL and saved all three. The initial WAV triggered a performance warning. |
| 20261228T161309171 | Candidate. Recovered the same IDs. On the owned garage01 wall, positioned, cancelled, repositioned, interrupted the drill and then finished once at standing reach. The lamp left carried inventory and retained its ID. At 23:00 the separate observer queried a point 1.3 m out from the lamp and got verified with one device. Movement enabled beam and LED. Saved. No repeat of the raw WAV warning. |
| 20261228T161653564 | Recovered one fitted lamp and verified coverage. Placed a ladder at the same garage, moved 1.323 m up, switched to the drill and saved while supported. Descended and dismounted within 0.074 m of the starting elevation. |
| 20261228T161912651 | A fresh process loaded the same lamp and returned verified again. The deployed ladder survived the mounted save. The player was free and collection succeeded. Exited without another save. |

The lamp retained ID `HandTool8ef312eb28ca35935bedce6ec6c618dc` at world coordinates (-717.621, 48.783, 113.971). The observer also obtained none at an empty reference point. The positive check used an equipment descriptor with a fixture ID. It established cross-mod discovery and a current lighting query. It did not validate a real vehicle identity or run an RFA claim.

| Run | Observer SHA-256, in launch order |
|---|---|
| 1 | `95f13e16c656258e257ccf955d84e6ab92b9eb07e946c9be346214a0d5a65614` |
| 2 | `d93f54cdd242caa2cc8cce2823aea89dacc6b26209a6d5e7e9ad59531509c91d` |
| 3 | `ed3e10b67bdedcf2483eb14c2e6bdeeadc3a04cb2fcf5f65e140b87b3f8768f9` |
| 4 | `e633ea38366e6d38571fbcc59e00f137b470393909128471074bdd5629679c1f` |

Each run directory retains its input receipt, observer and candidate. All logs reached #End. No error, Lua call stack or observer failure was found in those logs. Base-map foliage warnings remain. The built-in screenshot path produced black images with a 10-bit conversion diagnostic. Separate game-window captures NightLight.jpg and LadderDrill.jpg show the lit lens and equipment. The ladder frame is very dark. Neither image establishes useful yard illumination. The final archived slot under 20261228T162106070 contains both anchor records in handTools.xml. The disposable slot and its own three automatic backups were removed from the profile by archiving them locally. gameSettings.xml and inputBinding.xml matched their pre-test hashes. No managed deployment was performed.

## Package and art checks

- Installed modDesc.xsd and handTool.xsd validated the descriptor and three item XML files. The builder also parsed the I3Ds, checked references and root nodes, and verified ZIP CRCs and 22 runtime entries. It did not schema-validate the I3Ds.
- Blender 5.3.1 with GIANTS exporter 10.0.2 supplied geometry. GIANTS Editor 10.0.14 reopened all three packaged models in a separate scripted inspection. It checked hand nodes, UV counts, dimensions and the initially hidden, outward/downward beam. Lamp 272 × 208 × 122 mm, drill 84 × 233 × 260 mm, ladder 485 × 3400 × 130.5 mm. See build/ge/20261228T161536371/measurements.xml in the test snapshot. Final manual Editor save and visual polish are outstanding.
- **GIANTS Test Runner 0.9.25 failed two of 15 groups.** ModDescCheck rejected descriptor version 116, the leading zero in 0.1.0.0, the absent German description and the lack of an in-description update changelog. The game accepts descriptors up to 117 and loaded this build. ShaderCheckEditor flagged the DIFFUSEMAP and EMISSIVEMAP combination as uncached for consoles. The PC prototype retains this material. The public Lua and texture checks passed. The standard editor check found no hand-tool scenes, hence the separate inspection. No claim of ModHub compliance.
- Static reviews covered the farming sequence, RFA boundary, implementation and observer. Revisions addressed recovery, stale selection, blocked descent, pause and teleport cleanup, inconclusive sightlines and crowded scans. The hardware and manual checks below remain open.

## Offline checks and performance

Lua 5.4.7 from DerwenSimulationEnvironment main 1720e38, clean. tests/coverage.lua used its mission clock and loaded all four runtime Lua scripts for syntax checks. Tests passed for timestamps, independent copies, farm boundaries, invalid and unavailable responses, sightlines, cone, motion threshold, 30 second hold, daylight, overlap and rotating through 125 colocated lights. tests/interaction.lua passed synthetic transaction, cancellation, pause, recovery, inventory, stale API, save callbacks, climbing, tool switching, descent and cleanup scenarios. These tests stub engine behaviour.

Each operation below combines one simulated movement sample and one asset query with stubbed blocked sightlines. Each case discards ten warm-up batches and times 100 batches of 200 operations via os.clock. Values are the 95th percentile and maximum of the **batch means** in microseconds. Timer resolution and host load matter. The last column counts peak movement sightlines per sample. Incident checks have a separate budget.

| Devices | Spread p95 / max | Dense p95 / max | Peak rays spread / dense |
|---:|---:|---:|---:|
| 0 | 20 / 25 | 20 / 25 | 0 / 0 |
| 20 | 30 / 30 | 60 / 60 | 1 / 16 |
| 100 | 25 / 35 | 50 / 55 | 1 / 16 |
| 500 | 25 / 35 | 50 / 55 | 1 / 16 |

No FS25 raycast, frame time, GPU light cost or once-per-second ownership sweep is measured here. See Hub/TestResults/FarmSecurity/checks/coverage.log and interaction.log for the local output.

## Next trial

1. Buy through the shop and check F1, mouse, keyboard and controller. **Complete a fitting from the ladder** using physical controls. Check grip, bracket alignment, sound, collision against eaves, descent and repeat deployment.
2. Compare the same yard with the light off and on. Check daylight transition, inactivity, occlusion, moving and parked vehicles, corners, slopes, overlap and false activations. The motion sampler currently follows one local player or occupied vehicle.
3. Save during drilling, remove or sell a building, change land ownership, fill inventory and re-enter the same career through the menu. Verify recovery and no duplicate hooks. Try a purchased shed and a second map.
4. Profile day and night at 0, 20, 100 and 500 lamps, including clustered cases and Trefor. Compare stable-camera frame timings, real rays, active beams and ownership work.
5. Test standalone and alongside RFA and the pinned full profile. RFA was inspected read-only. See [the integration proposal](Integration.md). A future consumer must preserve the evidence at the time of an incident. Theft balancing, policy changes and multiplayer have no approval or runtime evidence in this build.
