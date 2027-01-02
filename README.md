# Realistic Farm Security 1.0.0.5

**Mod for Farming Simulator** by Derwen Modding · Farming Simulator 25 v1.26.0.0 · PC · Single-player

Light up the yard when someone walks past, lock the shed at night and check the gates through live CCTV. Fit the equipment yourself with a cordless drill and ladder. Use the handheld controller to find gaps in coverage and the Derwen E100 wall meter to see how much electricity your equipment uses.

**No other mod is required.** If you use a compatible version of Realistic Farm Administration, its monitoring contract controls live cameras and alarms. Lights, locks and meters always work independently of the contract.

## Installation

1. [Download FS25_DM_RealisticFarmSecurity.zip](https://github.com/MX5Marc/RealisticFarmSecurity/releases/download/v1.0.0.0/FS25_DM_RealisticFarmSecurity.zip) from the [GitHub release](https://github.com/MX5Marc/RealisticFarmSecurity/releases/tag/v1.0.0.0). The source code archives are for developers.
2. Close the game and back up your save. Put the ZIP, still zipped and with its original name, in your Farming Simulator 25 mods folder. Keep only one copy.
3. Enable **Realistic Farm Security** when loading your save. Find all eight items under **Hand Tools → Miscellaneous**.

## Try it in five minutes

Buy the floodlight and cordless drill. Stand within 1.8 m of a clear wall on your own building and land. Position the lamp with **Activate hand tool**, then equip the drill, aim at the bracket and hold the same action for 4.2 seconds. Walk across the sensor after dusk. Look at the light with F1 open to see power use and lit time.

The lamp casts shadows. The game limits how many nearby lights can cast shadows at once.

## Monitoring and coverage

If you use Realistic Farm Administration (RFA) 1.60.0.0, open **My farm → Insurance centre → Farm security** in the Farm Office and choose **Start monitoring** to enable live CCTV and alarms. F1 shows the service status on the controller. Pay the monthly invoice using **View bills**. A grace period keeps monitoring available. Cancellation or suspension closes the feed, stops the siren and disarms alarms. After service resumes, arm each alarm again. Floodlights, locks, wall meters and the controller work regardless of the contract.

RFA 1.60 also includes lights on farm-owned buildings on your own land. The wall meter shows **RFA metered loads (est.)** when the total includes estimated wattages. Native fixtures without a stated rating use 40 W each. Switch a shed light on and off to see the live power change. Metering adds no electricity bill.

Without RFA, F1 shows **Monitoring   Standalone** and you can use every device. If a linked service is temporarily unavailable, live feeds and sirens pause and existing arming settings are retained.

Equip the controller, open F1 and cycle past the last device to **Check here**. With no devices installed, this is the first screen. Stand at a parking spot or entrance to check PIR lighting, CCTV and armed alarm coverage one metre above your feet. Walk to another spot for an updated reading or use **Activate hand tool** to refresh. Daylight inhibits PIR lighting. This checks a single point and cannot certify the perimeter.

## Rename, remove and move equipment

Aim the drill at the front of your fitted camera, alarm, meter or lamp within 1.8 m and use **Secondary hand tool** (right-click with the bindings used below). Choose **Rename** on cameras or alarms to set a label of up to 24 characters. Clear it to restore the default. The controller uses these names and sends the alarm name to RFA when it triggers.

Choose **Remove and collect** and confirm. Lamps and meters go straight to confirmation. The original purchase returns to your inventory or to **Hand Tools** if your inventory is full. Fit it in the new location as usual. Names and existing electricity readings survive removal. A detached device draws no power. Refitted alarms start disarmed. See the [monitoring notes and test guide](docs/Monitoring.md).

## CCTV, motion alarm and padlocks

1. Buy the **security controller** (55) and a **drill** (95). The **C16 CCTV camera** (145) and **A12 motion alarm** (115) use the same wall preview and 4.2 second drill hold as the floodlight. Place the camera facing the yard. It looks 16° down. Leave clear space in front of the lens and sensor.
2. Equip the controller on foot with F1 visible. **Right-click** to cycle fittings and **left-click** to use the selected device. Check F1 for your bindings for **Secondary hand tool** and **Activate hand tool**. F1 shows the device number, state, distance and world coordinates. Left-click on the selected camera to enter or leave live view. Moving away or switching tools returns you to the player. There is no recorded footage or identification.
3. Select the alarm. **Activate hand tool** arms it with a ten-second exit delay. Wait still for **Armed**, then walk across its view. A moving player or occupied vehicle within the 15 m cone can trigger the flashing sounder, even in daylight. This includes the owner. It sounds for ten seconds, then waits five seconds to rearm. Use **Activate hand tool** again to silence and disarm. A saved armed alarm gives a fresh ten-second delay on reload.
4. Buy a **Derwen door and gate padlock** (35). With the padlock equipped, stand within 2.5 m of a closed, stationary opening on your own farm. Aim at the door panel near its latch and **right-click**. For a construction fence gate, face the middle. No drilling is needed.
5. Switch to empty hands and try opening it. Try an adjacent door too. Equip the controller beside the lock and **right-click** until F1 shows the selected door or gate. **Left-click** to unlock. Collect the padlock from the Hand Tools menu if your inventory is full. Switch back to empty hands before opening the door. Unlock before sending a helper through.

One lock covers both leaves when a single control operates them together. Fit separate locks to independently operated openings. A sliding door may share a panel with its neighbour. Locking it also stops controls that would move that panel. Independent bays remain usable under the building's normal opening rules.

Use compatible native hinged, sliding and rolling doors, including the North Wales Sheep Barn's animated openings, or standard construction fence gates. Aim at the panel itself if the latch or gap has no collision. Fixed scenery, custom scripts, automatic schedules and the husbandry's separate perimeter fence are outside this feature. Selling a building is still possible. Lost ownership or a missing door returns the padlock to inventory or the Hand Tools menu. See [door checks](docs/Doors.md) and [CCTV and fence tests](docs/Surveillance.md).

## First floodlight installation

1. Buy the three tools under Hand Tools → Miscellaneous. The starting prices are 65 for the light, 95 for the drill and 145 for the ladder. They total 10.1 kg against the standard 15 kg carried-tool allowance. Free space first if needed.
2. Start with a vertical wall on your own farm building and owned land. An FS25 placeable with a stable save ID is required. Avoid gates, moving doors, scenery and corners. For a first check, use an ordinary ground-level spot within 1.8 m.
3. Equip the lamp and centre the wall. Look for the preview and the F1 prompt. Use **Activate hand tool** to position it. Use the same action again with the lamp selected to cancel. A provisional lamp cannot provide security.
4. Select the drill. Aim at the centre of the bracket and hold **Activate hand tool** for 4.2 seconds. Releasing, looking away or switching tools resets progress. The drill is reusable. The finished lamp leaves carried inventory and keeps its original ID.
5. After dusk, walk across the front of the sensor. The nominal range is 15 m. It holds for 30 seconds after the last movement. It switches off in daylight. Stand far enough away to stay within the downward field of view.

## Working at height

- Equip the ladder on level ground about 2 m from a clear wall. Use **Activate hand tool** to place it. A placed ladder still occupies an inventory slot. The deployed ladder blocks the player. Previewing and carrying it leave the path clear.
- **Face the centre of the rungs and keep walking forward.** The player stops at the ladder and starts climbing after a short hold. You can have the drill or floodlight equipped. Walking into an outer rail stops you. Step back and line up with the centre.
- To mount manually, select the ladder near its feet, look ahead and use **Activate hand tool**. Both methods use **forward/back** to ascend and descend. Release to hold your height. Select the lamp and drill normally. The highest supported foot position is 2.24 m. Descend to the bottom to leave.
- With the ladder selected, looking steeply down changes the action to **Step off ladder** while mounted or **Pick up ladder** at ground level. Descend before collecting. If descent is blocked, sustained backward input releases the controller and normal collision and gravity resume.
- Use the active in-game bindings shown in F1. If two actions share a key, assign separate buttons in the game settings.

## Derwen E100 wall meter

1. Buy the **Derwen E100 electricity meter** under Hand Tools → Miscellaneous for 95. It weighs 1.4 kg. Use the same drill as the light.
2. Face a clear, vertical wall on a building and land your farm owns. Position the meter within 1.8 m using **Activate hand tool**. Select the drill, aim at the middle of the meter and hold the action for 4.2 seconds.
3. Stand in front of the meter and look at it with **F1** visible. Its seven-digit display shows measured kWh this game month, rounded to the nearest Wh. Use F1 to see small changes, instantaneous power, active and connected devices, today, this month and last month where available.

**Security devices only** means the meter is reading Farm Security directly. Each installed camera draws 5 W continuously. Each alarm uses 1 W at rest and 12 W while sounding. The controller and padlocks add no mains load. **RFA metered loads** means Realistic Farm Administration is combining participating sources. The **(est.)** suffix means at least one displayed period includes estimated consumption.

**Partial readings** flags missing coverage. Dashes on the panel indicate unavailable data or a value beyond its 9999.999 kWh capacity. Buying another meter gives a second view of the same readings. A meter never resets consumption and adds no electricity charge. See the [meter notes](docs/WallMeter.md).

## Electricity

On foot, stand within **8 metres** of a fitted lamp on your farm. Face the front, centre the view on its housing and press **F1** if help is hidden. You can keep your hands empty. Look away to clear the reading.

- **Standby** shows the sensor's 0.5 W draw. **Lamp on** shows 50 W including the sensor. These are the in-game power ratings.
- **This month** shows that lamp's measured energy including standby, in Wh below 1 kWh and kWh thereafter. The native help panel capitalises units.
- **Lit** shows the in-game hours, minutes and seconds the lamp has shone this month. Standby time is excluded.

For a quick check, cross the sensor after dusk and aim at the lamp again. Stop moving for 30 seconds of play to see it return to standby. At 60× speed a full hold covers about half an in-game hour. Daylight and sleep count as standby.

Metering starts when the drill finishes fitting the lamp. Existing 0.2.0.0 readings carry over. Older unmetered lamps start at their first measured load. A reading covers only the time recorded. If the meter cannot supply a reading, F1 shows **Meter unavailable**.

The mod keeps the current month and up to 12 previous months in `rfsElectricity.xml` inside the save. Saving while lit records consumption through the save. On reload the sensor returns to standby until the next movement. Farm Security supplies [read-only figures for other mods](docs/Integration.md#electricity-usage). It has no bill, tariff or power supply requirement. See [F1 behaviour and checks](docs/Readout.md).

## Saving and limitations

A save cancels provisional fittings. Installed equipment and deployed ladders use their native hand-tool records. Temporary timers and live camera sessions are cleared on reload. If a host disappears or ceases to be owned, the fitting should return to inventory or the native Hand Tools menu if full. Keep a backup of your save if you plan to return to an earlier build.

Wall fittings require an owned, static, vertical placeable wall. Collision quality on individual buildings matters. Rented land, AI vehicle scans and multiplayer are unsupported. RFA owns theft decisions, insurance and monitoring invoices.

## Licence

This is a free mod by Derwen Modding. You can play, make private edits and share gameplay videos. Please share the official download link. Get written permission before redistributing files, publishing edits, bundling the mod with a map or reusing scripts or assets. Third-party rights remain in place.

Read the [Derwen Modding Licence v1.0](LICENSE.txt) or see the end of `modDesc.xml` inside the playable ZIP.

## Development

See the [changelog](CHANGELOG.md), [integration API](docs/Integration.md), [monitoring contract](docs/Monitoring.md), [engine notes](docs/Contracts.md) and [build instructions](docs/Workshop.md). The repository includes the editable artwork, tools and tests. The game ZIP contains only the runtime files.
