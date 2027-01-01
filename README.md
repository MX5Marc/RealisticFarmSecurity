# Realistic Farm Security

Single-player development build 0.8.0.0 for FS25 on PC. Buy live CCTV, motion alarms, door and gate padlocks and a handheld security controller alongside the floodlight, wall meter, drill and 3.4 m ladder. All eight items are in Hand Tools → Miscellaneous. No other mod is required.

To check [the two changes in 0.4.1.1](docs/Views.md), release the movement keys halfway up the ladder and aim the drill at a fixed point. Your view should stay still until you move or turn. For CCTV, stand a few metres in front of the lens before opening live view. You should see your own character holding the controller when in shot. Walking away still closes the feed.

The floodlight now casts shadows. Existing fittings pick up the change when the save loads. FS25 limits the number of lights that can cast shadows at once. Other nearby lights can affect the result. See the [in-game shadow comparison](docs/Shadows.md).

Use the supplied FS25_DM_RealisticFarmSecurity.zip on a disposable save. With FS25 closed, put the ZIP in your chosen test mods directory and enable Realistic Farm Security on the save's mod selection screen. Keep the filename unchanged and use only one copy. The workshop archive contains the editable art, tooling and tests. Keep it outside the game's mods directory. Rebuilding the project writes the playable ZIP to dist.

## Monitoring and coverage

With Realistic Farm Administration (RFA) 1.60, open **My farm → Insurance centre → Farm security** in the Farm Office and choose **Start monitoring** to enable live CCTV and alarms. F1 shows the service status on the controller. Pay the monthly invoice using **View bills**. A grace period keeps monitoring available. Cancellation or suspension closes the feed, stops the siren and disarms alarms. After service resumes, arm each alarm again. Floodlights, locks, wall meters and the controller work regardless of the contract.

RFA 1.60 also includes lights on farm-owned buildings on your own land. The wall meter shows **RFA metered loads (est.)** when the total includes estimated wattages. Native fixtures without a stated rating use 40 W each. Switch a shed light on and off to see the live power change. Metering adds no electricity bill.

Without RFA, F1 shows **Monitoring   Standalone** and you can use every device. If a linked service is temporarily unavailable, live feeds and sirens pause and existing arming settings are retained.

Equip the controller, open F1 and cycle past the last device to **Check here**. With no devices installed, this is the first screen. Stand at a parking spot or entrance to check PIR lighting, CCTV and armed alarm coverage one metre above your feet. Walk to another spot for an updated reading or use **Activate hand tool** to refresh. Daylight inhibits PIR lighting. This checks a single point and cannot certify the perimeter.

## Rename, remove and move equipment

Aim the drill at the front of your fitted camera, alarm, meter or lamp within 1.8 m and use **Secondary hand tool** (right-click on the test profile). Choose **Rename** on cameras or alarms to set a label of up to 24 characters. Clear it to restore the default. The controller uses these names and sends the alarm name to RFA when it triggers.

Choose **Remove and collect** and confirm. Lamps and meters go straight to confirmation. The original purchase returns to your inventory or to **Hand Tools** if your inventory is full. Fit it in the new location as usual. Names and existing electricity readings survive removal. A detached device draws no power. Refitted alarms start disarmed. See the [monitoring notes and test guide](docs/Monitoring.md).

## CCTV, motion alarm and padlocks

1. Buy the **security controller** (55) and a **drill** (95). The **C16 CCTV camera** (145) and **A12 motion alarm** (115) use the same wall preview and 4.2 second drill hold as the floodlight. Place the camera facing the yard. It looks 16° down. Leave clear space in front of the lens and sensor.
2. Equip the controller on foot with F1 visible. **Right-click** to cycle fittings and **left-click** to use the selected device. Those are Secondary hand tool and Activate hand tool on the test profile. Both also have X assigned, so use the mouse. F1 shows the device number, state, distance and world coordinates. Left-click on the selected camera to enter or leave live view. Moving away or switching tools returns you to the player. There is no recorded footage or identification.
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
- Use the active in-game bindings shown in F1. The trial profile mapped Activate hand tool to left mouse or X. Controller bindings and physical input remain to be playtested.

## Derwen E100 wall meter

1. Buy the **Derwen E100 electricity meter** under Hand Tools → Miscellaneous for 95. It weighs 1.4 kg. Use the same drill as the light.
2. Face a clear, vertical wall on a building and land your farm owns. Position the meter within 1.8 m using **Activate hand tool**. Select the drill, aim at the middle of the meter and hold the action for 4.2 seconds.
3. Stand in front of the meter and look at it with **F1** visible. Its seven-digit display shows measured kWh this game month, rounded to the nearest Wh. Use F1 to see small changes, instantaneous power, active and connected devices, today, this month and last month where available.

**Security devices only** means the meter is reading Farm Security directly. Each installed camera draws 5 W continuously. Each alarm uses 1 W at rest and 12 W while sounding. The controller and padlocks add no mains load. **RFA metered loads** means Realistic Farm Administration is combining participating sources. The **(est.)** suffix means at least one displayed period includes estimated consumption.

**Partial readings** flags missing coverage. Dashes on the panel indicate unavailable data or a value beyond its 9999.999 kWh capacity. Buying another meter gives a second view of the same readings. A meter never resets consumption and adds no electricity charge. See the [meter notes](docs/WallMeter.md).

## Electricity

On foot, stand within **8 metres** of a fitted lamp on your farm. Face the front, centre the view on its housing and press **F1** if help is hidden. You can keep your hands empty. Look away to clear the reading.

- **Standby** shows the sensor's 0.5 W draw. **Lamp on** shows 50 W including the sensor. These are provisional gameplay ratings.
- **This month** shows that lamp's measured energy including standby, in Wh below 1 kWh and kWh thereafter. The native help panel capitalises units.
- **Lit** shows the in-game hours, minutes and seconds the lamp has shone this month. Standby time is excluded.

For a quick check, cross the sensor after dusk and aim at the lamp again. Stop moving for 30 seconds of play to see it return to standby. At 60× speed a full hold covers about half an in-game hour. Daylight and sleep count as standby.

Metering starts when the drill finishes fitting the lamp. Existing 0.2.0.0 readings carry over. Older unmetered lamps start at their first measured load. A reading covers only the time recorded. If the meter cannot supply a reading, F1 shows **Meter unavailable**.

The mod keeps the current month and up to 12 previous months in `rfsElectricity.xml` inside the save. Saving while lit records consumption through the save. On reload the sensor returns to standby until the next movement. This build supplies [read-only figures for other mods](docs/Integration.md#electricity-usage). It has no bill, tariff or power supply requirement. See [F1 behaviour and checks](docs/Readout.md).

## Saving and limitations

A save cancels provisional fittings. Installed equipment and deployed ladders use their native hand-tool records. Temporary timers and live camera sessions are cleared on reload. If a host disappears or ceases to be owned, the fitting should return to inventory or the native Hand Tools menu if full. Test on a copy. Version 0.4 reads the earlier lamp ledger and saves a version 2 ledger with device types. Keep a backup to return to an earlier build.

Wall fittings require an owned, static, vertical placeable wall. Collision quality on individual buildings matters. Rented land, final hand alignment, AI vehicle scans and multiplayer remain outside this build. RFA owns theft decisions, insurance and monitoring invoices.

See [the ladder test](docs/Ladder.md), [integration contract](docs/Integration.md), [engine notes](docs/Contracts.md), [original validation ledger](docs/Validation.md) and [asset workflow](docs/Workshop.md).
