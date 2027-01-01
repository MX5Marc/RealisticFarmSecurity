# Building padlocks · 0.4.1.0

## Agreed behaviour

Expand the existing standalone single-player padlock to compatible shed doors, linked double leaves, sliding bays, roller shutters and the North Wales Sheep Barn's animated gates. Keep native fence locks intact. Deploy this version to the managed test environment with the other installed versions preserved. Leave GPS, tariffs, ADS, RFA and all buildings untouched.

Use the existing secondary action on the closed panel within 2.5 m. Allow only an owned placeable on owned land. Keep the controller's primary action for local collection. Hide the fitted purchase from inventory and retain its native ID. Return the lock to the inventory or Hand Tools menu if the host, ownership, trigger, panel or hook no longer validates. The mod does not create duplicate purchases or force a door shut. See the [player guide](../README.md) and [snapshot contract](Integration.md).

## Implementation choices

Identify the first physical panel in the full aim ray, allowing a narrow seam when both sides belong to the same opening. Match its ancestors against part, clip or rolling-segment nodes of ordinary door or gate controls. Require stationary closed time zero and normal open and close labels. Exclude timed, reversed and unrelated controls. Keep the building ID, native save ID, trigger name and position, collider name, world position and normal. Two stock roller doors may have identical generated save IDs. Recheck the physical panel on load using a short ray through the saved contact. Check building collisions first so a bale leaning against the door does not silently remove a lock.

A single native control may operate two leaves. Lock the control once. A second animation that moves the same panel must also be blocked, or the lock could be bypassed by operating that control. Retain those guards until every padlock using them has been collected. Ordinary independent controls retain their own behaviour. Check native activation dependencies only at installation, since another open bay can temporarily disable interaction. Count only directly fitted padlocks in building evidence. The public building report considers recognised animated controls, never the physical security of the entire site.

## Engine references checked before coding

Local paths below are relative to C:/Users/marcc/Documents/FS25Development/References/Fs dataS 1.25 files/scripts_decompiled. The folder label predates FS25 1.26.0.0. Use the IDE checks and private native trials to assess the contracts actually exercised. No proprietary Lua or base-game artwork ships in the mod.

| Reference | Contract |
|---|---|
| placeables/specializations/PlaceableAnimatedObjects.lua 5–10, 30–83, 84–99, 120–145 | onLoad constructs spec_animatedObjects.animatedObjects with indexed dependencies. getCanBeTriggered checks access and other animations' time. onPostFinalizePlacement registers objects and farm ownership. Save and load walk the XML order. getAnimatedObjectBySaveId returns the first match. onDelete deletes the objects and clears the list. |
| objects/AnimatedObject.lua 29–48, 50–77, 138–157, 166–217, 350–362, 371–410, 458–488, 498–541 | load stores saveId or a generated name, part nodes, clipRootNode, rollingGateAnimations and triggerNode. Controls use string actions and translated text. loadFromXMLFile restores time and direction. setDirection(0) also starts movement. setAnimTime drives parts, clip and rolling state. hourChanged can set direction directly, so scheduled objects are excluded. triggerCallback registers and removes the native activatable. |
| animation/RollingGateAnimation.lua 29–73, 78–106 | load groups segments by length. setState walks segmentsByLength, segments and their nodes. Spline-only coverage is synthetic unless a compatible placeable is available. |
| objects/AnimatedObjectActivatable.lua 11–46, 74–107 and misc/ActivatableObjectsSystem.lua 67–92 | Toggle and continuous inputs request setDirection. getIsActivatable queries getCanBeTriggered. The current trigger releases its binding when eligibility changes. Trigger position comes from getWorldTranslation(triggerNode). |
| I18N.lua 179–197, placeables/PlaceableSystem.lua 330–335, placeables/Placeable.lua 569–616, 772, 841, 872 | getText(key,environment) falls back to standard localised text. Resolve getPlaceableByUniqueId(id), getUniqueId(), isDeleted and getOwnerFarmId before associating or reporting a lock. |
| player/Player.lua 666–701, 766–798, 1134–1164 and handTools/HandTool.lua 55–68, 395–400, 464–476, 491–515, 561–597, 750–778 | getLookRay supplies origin and direction. Register new typed attributes under the existing tool key. onPostLoad reads them before the first running restore. saveToXMLFile uses the qualified key. setHolder(nil,true) drops the purchase. Pickup obeys the inventory capacity check. The existing secondary action leaves native primary activation available for unlocked doors. |
| CollisionFlag.lua 202–209, vehicles/specializations/HydraulicHammer.lua 105–107, utils/ObjectChangeUtil.lua 195–204, i3d/I3DUtil.lua 365–408 and economy/FarmlandManager.lua 302–304 | BUILDING uses bit 12. raycastClosest(origin,direction,distance,callback,receiver,mask) supplies the nearest hit. Traverse getParent on KINEMATIC colliders, checking owner at the contact. |
| shop/StoreManager.lua 483–487, shop/BuyHandToolData.lua 50–69, player/PlayerMover.lua 156–164, 244–254, player/PlayerCamera.lua 314–318 and utils/MathUtil.lua 144–147 | Observer only. Resolve the item, set price and holder and wait for buy(callback,target) to complete. Position using teleportTo and set camera pitch and yaw before invoking the action callback. |
| FSBaseMission.lua 2250–2257, SavegameController.lua 718–745, 784–789, main.lua 1127–1135 | Observer only. Guard the isolated profile, issue saveSavegame(true), check completion and error code, then request normal exit via doExit(). |

The GIANTS IDE under %APPDATA%/Code/User/globalStorage/giantssoftware.farmingsimulator-ide corroborates the engine calls in stubs/Hub-36010173/giants-engine/engine_bindings.lua 1575, 1654, 1752, 2187, 2480 and 3458. In gameSource/dataS/scripts compare placeables/specializations/PlaceableAnimatedObjects.lua 25–26, 99, 207–210, objects/AnimatedObject.lua 60–108, 178–205, 244–268, 635–662 and objects/AnimatedObjectActivatable.lua 102–111. No separate IDE spline module was found. See [0.4.0.0 notes](Surveillance.md) for existing hooks and inventory safeguards.

The installed examples under data/placeables were brandless/toolSheds/toolShed01/toolShed01.xml 69–80, groha/variko/variko.xml 107–211, rudolfHormann/garageSmall/garageSmall.xml 100–138 and rudolfHormann/cowBarnMedium/cowBarnMedium.xml 115–162. The North Wales Sheep Barn Revision 06 files barn.xml and sheepFold.xml each define 23 controls. Its barn.i3d places moving colliders under separate paired pivots. The garageSmall scene puts shutter colliders under the animation clip. Variko explicitly moves a neighbouring leaf.

## Verification on 30 December 2026

The isolated Riverbend Springs single-player save used FS25 1.26.0.0 on PC, GIANTS Engine 10.0.0 build 50804. Both runs loaded only the three ZIPs below. The in-game observer used the native hand-tool purchase flow, checked action registration and invoked the Lua callbacks. It moved and aimed the player for each test. It is excluded from the playable build.

| Enabled mod | Version and source | ZIP SHA-256 |
|---|---|---|
| FS25_DM_RealisticFarmSecurity | 0.4.1.0, uncommitted codex/pir-prototype with no base commit | 0a52edd61b48ef097478b2ac7e4f86d7a5851a11a3cb162f62c89678e2d6ea2e |
| FS25_DM_NorthWalesSheepBarn | 1.4.0.0, local untracked Revision 06 | 30554ca299a326ba40373d5e6f2c31eab3556268b06bd3a4ad38c86be312fee6 |
| FS25_DM_SecurityTrial | 0.0.0.1, local uncommitted test observer | 6b9affe61557feb98ce444f48285299257613bd77e0c0a449570b9b2e91c9ea7 |

Run 20261230T202342480 fitted six locks. The tool shed's double doors counted once. The garage had two of three shutters locked, the Variko one of five controls and the Sheep Barn two of 23, at the west entrance and pen A. All six refused activation and movement. A shared sliding control stayed blocked. An independent bay opened and remained open when saved.

Run 20261230T202724698 restored the six original hand-tool IDs and the open neighbouring bay. It checked the same four building reports, closed the neighbouring bay, retrieved each lock through the controller and confirmed native opening movement on all six. Both runs ended normally with no Lua errors. The game logged virtual texture resolution warnings. The temporary slot and its backup were archived. Settings and input binding hashes were unchanged.

The three offline Lua suites passed, including rejection of obstructed, moving and unowned targets and the shared-panel tests. The mod descriptor and eight hand tools passed their installed XSDs. GIANTS Editor passed the model audit. Test Runner 0.9.25 run 20261230T202119571 passed 12 of 15 modules. The outstanding release checks are ModDescCheck (descriptor 116, development version, German description and changelog), PublicLuaCheck (existing protected call in WallMeter.lua) and ShaderCheckEditor (console material configuration).

Manual mouse and F1 behaviour, visual placement on other buildings, spline-only rollers in game and gameplay with the complete managed profile still need testing. Multiplayer stays disabled. The enabled selections above apply only to the isolated trials.
