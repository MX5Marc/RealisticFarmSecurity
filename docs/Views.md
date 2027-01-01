# Steady ladder and live CCTV · 0.4.1.1

## Agreed scope

Keep walk-on and Activate mounting, collision, signed ascent and descent, free aim and fitting tools. Stop the shake even when standing still halfway up the ladder. Show the local player's own dressed model and handheld controller in live CCTV when in shot. Leave the player's camera preferences intact and restore the normal presentation when the feed ends. Single player, existing controls, saves and APIs. Deploy only the security update into the active managed test profile.

## Engine inspection

These paths are relative to C:/Users/marcc/Documents/FS25Development/References/Fs dataS 1.25 files/scripts_decompiled. The label differs from the installed 1.26.0.0. Check the private runs before inferring runtime support.

| Game Lua | Call order and contracts |
|---|---|
| player/PlayerInputComponent.lua 292–307, 328–355, 524–534 and player/stateMachine/PlayerOnFootStateMachine.lua 95–146 | onInputMoveForward(_,value) subtracts input. updateAsCurrent(dt) updates rotation and the capsule, then mover, camera offset, graphics, camera position and finally input reset. |
| player/PlayerMover.lua 176–185, 340–389 and player/PlayerCCT.lua 142–164 | updateDeltas(dt) returns metre offsets. update(dt) stores them, moves the capsule once and updates ground flags. getPosition() reads the bottom of the native capsule from the root transform. |
| player/Player.lua 1260–1271 and player/PlayerCamera.lua 215–226, 305–317, 349–360, 394–445, 452–464 | getGraphicalPosition() reads the owner's mover. focusOnPlayer uses that position, then applies view bobbing and zoom. Bobbing depends on speed and grounded state. Observe both player and active camera transforms. |
| CameraManager.lua 42–92, 103–158 and player/PlayerCamera.lua 105–165 | addCamera precedes setActiveCamera(node). Preserve any intervening camera. Actual perspective switching makes the player camera current and may change rotation. |
| player/Player.lua 590–610, 766–803, 1427–1438, gui/ConstructionScreen.lua 119–135 | A first-person body is normally hidden. Construction mode temporarily displays it. onPerspectiveSwitched uses setModelVisibility(visible,true) and notifies the held tool. setCurrentHandTool changes the current reference before stopping the old tool. |
| graphics/HumanGraphicsComponent.lua 189–212 and graphics/HumanModel.lua 614–633 | getModelVisibility() queries the root. setModelVisibility(visible,overrideFoliageBending) respects loading and parent visibility. Preserve normal on-foot foliage bending. |
| handTools/HandTool.lua 281, 561–597, 687–749 and handTools/HandToolUtil.lua 42–52 | On hold, optional first-person lock precedes attachTool(). stopHolding restores perspective, clears isHeld and detaches before onHeldEnd. attachToolToHand() links the held root to the player's hand and aligns its grip. attachTool() uses the current player setting and perspective. |
| player/Player.lua 1228–1230, player/PlayerMover.lua 156–164, 244–255, utils/MathUtil.lua 144–147, main.lua 1127–1135 | Observer only. Stage via teleportTo(x,y,z,true,true), which publishes PLAYER_PRE_TELEPORT. Set movement yaw, then camera rotation from pitch and yaw. Exit normally via doExit(). |
| player/Player.lua 1134–1147, 1446–1454, gui/base/NavigationMarker.lua 70–85, utils/Utils.lua 568–576, handTools/HandTool.lua 802–820 | Observer only. Inspect the head and grip world coordinates on the active camera using project(x,y,z). Compare screen fractions and depth with the visible bounds. The IDE engine_bindings.lua at stubs/Hub-36010173/giants-engine lines 3373–3379 confirms the three results. Check tool attachment by root parent and grip translation. |

IDE corroboration under %APPDATA%/Code/User/globalStorage/giantssoftware.farmingsimulator-ide/gameSource/dataS/scripts includes player/stateMachine/PlayerOnFootStateMachine.lua 168–266, player/PlayerCCT.lua 247–275, player/PlayerCamera.lua 580–603 and 674–705, gui/ConstructionScreen.lua 183–194, graphics/HumanGraphicsComponent.lua 309 onward and handTools/HandTool.lua 874–908 and 1082–1169. The IDE only documents a subset of game Lua. Local references and private saves are excluded from the ZIP.

## Private comparison on 31 December 2026

PC single-player FS25 1.26.0.0, GIANTS Engine 10.0.0 build 50804, Riverbend Springs MapUS. The only two selected and loaded mods were FS25_DM_RealisticFarmSecurity and private FS25_DM_SecurityTrial 0.0.0.1. Both are local uncommitted work on codex/pir-prototype with no base commit. No external mods. Each run used the same copy of the older surveillance save with a mounted lamp, ladder and CCTV. The observer passed signed input through the game, sampled the local player and active camera, and used the controller action callbacks. This is separate from the managed profile.

| Run | Security build | Observer |
|---|---|---|
| 20261231T083308524 | 0.4.1.0 | Original |
| 20261231T083555862 | 0.4.1.1 | Original |
| 20261231T083807397 | 0.4.1.1 | Extended movement and projection checks |

| ZIP | SHA-256 |
|---|---|
| 0.4.1.0 | 0a52edd61b48ef097478b2ac7e4f86d7a5851a11a3cb162f62c89678e2d6ea2e |
| 0.4.1.1 | 7362c06e1f2ebd46c5b90667632830e49d986a85b27ab6c3d83f1ad684b280e6 |
| Original observer | da525893d24498787512acc18c95626931d7b3393ac030099956e0295dd2a97f |
| Extended observer | 8531964a60236b068004c557684076062eb33c3c0e9d84b13348c9d1a3c626e7 |

The ladder previously sent a full corrective movement every frame. At rest, both the player's feet and the camera oscillated together. Now, releasing movement stops correction. While climbing, the rail slope still follows the requested rise. Alignment errors and final approach to the top are corrected gradually. The existing capsule and camera remain active.

| Stationary test | 0.4.1.0 camera span | 0.4.1.1 first run | 0.4.1.1 repeat |
|---|---|---|---|
| Midway with drill equipped | 38.940 mm | 0 mm, 75 samples | 0 mm, 75 samples |
| At top holding forward | 51.308 mm | 0 mm, 74 samples | 0 mm, 75 samples |
| At top after release | 38.574 mm | 0 mm, 75 samples | 0 mm, 75 samples |

Span is the largest peak-to-peak change on a world axis between 550 ms and 3 seconds into each hold. The two patched runs reported no rotation changes or nonzero movement commands in these intervals. Both climbed by walking into the centre and descended normally.

On 0.4.1.0 the first-person character remained hidden during live CCTV. Both 0.4.1.1 runs showed the actual player model with the controller parented to the right hand. Grip and hand positions differed by at most 0.08 mm. The repeat confirmed projected head and grip positions inside the frame on three openings. Closing manually, walking 0.146 m and switching tools restored the expected views. The observer checked transforms and visibility flags. Actual rendering, appearance with different outfits, physical inputs and full-profile gameplay still need a visual check. Multiplayer remains disabled.

All three games exited normally with no Lua errors. FS25 reported virtual texture resolution warnings. The temporary slot was archived in 20261231T083940858. All 50 fixture files and the settings and binding hashes were unchanged. Independent review prompted the explicit second-open and movement assertions in the repeat.

Three offline Lua suites and all nine installed XSDs passed. The separate GIANTS Editor model inspection passed. Test Runner 0.9.25 run 20261231T083937601 passed 12 of 15 modules. The same three release findings remain in ModDescCheck (descriptor 116, early version, German description and changelog), PublicLuaCheck (existing WallMeter.lua protected call) and ShaderCheckEditor (console material).
