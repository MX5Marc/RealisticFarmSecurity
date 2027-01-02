# Realistic Farm Security

## 1.0.0.5 · Padlock and drill

- Replaced both tools and their shop images with the detailed Derwen models. Each has its own first-person position and right-hand grip.
- Installed padlocks now hang from a steel eye on the gate or door. Existing locks keep their positions.
- In first person the drill reaches the fixing during installation. It approaches the CCTV screw from below to clear the camera. Releasing the action brings the drill back.

## 1.0.0.4 · Derwen E100

- Updated the wall meter and shop image with a recessed seven-digit display, a numbered cover seal and ribbed cable glands. The green DATA light indicates a complete reading.
- Kept the meter's purchase, mounting, saved identity, monthly kWh display and F1 readout. The seal and optical port are cosmetic.

## 1.0.0.3 · Derwen RC-1

- Replaced the original handheld and shop image with a contoured RC-1. The tick activates the selected device and the chevrons cycle devices. The standby display is static. CCTV still opens full screen.
- Adjusted the right-hand grip for the new casing in live CCTV. Kept the first-person position, purchase, save identity and controls. No new dependencies.

## 1.0.0.1 · Controller orientation

- Turn the controller screen and buttons towards the player in first person and towards the character in live CCTV. Keep the same position on screen and in the right hand.
- Use the Derwen Modding artwork in the mod selection menu.

## 1.0.0.0 · 1 January 2027 · First public release

- Install floodlights, live CCTV, alarms and wall meters with the drill and ladder. Secure compatible shed doors, shutters and gates with padlocks.
- Check coverage from the controller and read electricity use in F1. All eight tools work in single-player without other mods.
- Link compatible Realistic Farm Administration for monitoring, theft and insurance integration and farm electricity totals.
- Retain the gameplay and save format of 0.8.0.0. This release adds English and German mod descriptions, the distribution licence and installation guidance.

## 0.8.0.0 · 1 January 2027 · Monitoring and equipment management

- Link live CCTV, alarm operation and surveillance evidence to an optional RFA monitoring contract. Keep full standalone operation and independent lighting, locks and wall meters.
- Show monitoring status and coverage at your current position on the controller. Send a named alarm event to RFA when a monitored siren starts.
- Use the drill to rename cameras and alarms, collect wall equipment and fit it elsewhere. Retain original purchases, saved names and electricity history.
- Mark estimated RFA totals on the wall meter when either displayed period includes an estimate.

## 0.4.1.1 · 31 December 2026 · Ladder and live CCTV

- Stop ladder movement corrections when idle. Smooth the approach to the top and alignment with the rails while climbing.
- Show your dressed character holding the security controller in live CCTV. Restore normal visibility and grip when the feed closes.
- Keep the existing controls, mounted devices, save format and API.

## 0.4.1.0 · 30 December 2026 · Door and gate padlock

- Reuse the existing padlock on compatible hinged, sliding and roller doors and animated livestock gates. One purchase secures a pair operated together.
- Target the physical panel, remember its building, trigger and position, and release the correct padlock beside the opening with the security controller. Keep older fence locks and meter history.
- Add separate building coverage and door-lock snapshots. Count a closed, unpadlocked door as unlocked. Keep tariffs, RFA and ADS unchanged.

## 0.4.0.0 · 30 December 2026 · CCTV, motion alarms and padlocks

- Install a C16 camera and A12 motion alarm with the existing drill. Use the controller for a live view, arming and silencing.
- Lock individual closed native fence gates. Unlock beside the gate to collect and reuse the padlock.
- Expose detached surveillance and gate evidence alongside the original lighting calls. Include installed cameras and alarms in measured electricity usage. Load version 1 history and write a typed version 2 ledger.
- Keep the standalone single-player scope. No GPS, tariff, billing or RFA changes.

## 0.3.0.0 · 30 December 2026 · Wall electricity meter

- Buy and drill-fit the Derwen E100. Its display shows measured monthly kWh. F1 gives current demand, connected and active loads, daily and monthly usage and the previous month's reading when available.
- Read combined consumption from RFA when its new API is available. Standalone installations show security lighting. No change to PIR coverage, metering rates, settlement or the existing saved lamp history.

## 0.2.0.1 · 30 December 2026 · F1 electricity readout

- Look directly at a fitted lamp on your farm within eight metres to see live watts, measured energy and lit time for the current month. The rows follow the F1 help setting and disappear when you look away.
- Existing lamp histories, meter ratings, API, light behaviour and finances are unchanged. See [readout checks](docs/Readout.md).

## 0.2.0.0 · 29 December 2026 · Floodlight electricity

- Added per-farm and per-lamp operating time, standby time, activation counts, live watts, usage intervals and kWh in the existing v1 API.
- Retained the current month and up to 12 earlier months in a separate, versioned save file. Existing lamps start with their first measured reading. Removed equipment retains its historical usage.
- A sleeping player leaves the lamp on standby. Brightness, sensitivity, shadows and normal hold time are unchanged. No money is taken. See [electricity behaviour and tests](docs/Electricity.md).

## 0.1.0.2 · 28 December 2026 · Floodlight shadows

- Enabled a 512 px shadow map on the PIR spotlight. Adopted the local Sheep Barn test fix in the standalone source and model exporter.
- Verified a previously installed fitting in FS25. A solid partition blocked the direct light. The same lamp lit the floor behind it when the private test switched shadow mapping off.
- Brightness, colour, aim, range, sensitivity, timer, ladder, drill, save schema and the RFA API remain unchanged. See [the shadow test](docs/Shadows.md).

## 0.1.0.1 · 28 December 2026 · Ladder collision

- A placed ladder blocks the player. Walk straight into the centre and keep holding forward to climb, even with a different tool equipped. Activate remains available with the ladder selected.
- The deployed body follows the rails and is removed when you collect the ladder. A restored ladder gets a fresh body. Keep the previous ZIP name and save format.
- The drill, PIR settings, floodlight output and public API are unchanged. See [the test record](docs/Ladder.md).

## 0.1.0.0 · 28 December 2026 · Private PC test build

- Added three original purchasable hand tools with native inventory and save IDs. The floodlight can be positioned on an owned wall and secured with the drill. The ladder supports climbing, changing tools at height, descending and collection.
- Added automatic night lighting for movement by the local player or occupied vehicle. Commissioned lights and deployed ladders persist. Unfinished work grants no coverage.
- Added a read-only v1 API for incident-time lighting evidence. No provider is required for RFA to operate and the security mod works without RFA.
- After the first purchase trial, converted the supplied drill sample to Ogg and tightened recovery, climbing and placement checks. Keep the ZIP hash in [Validation](docs/Validation.md) when comparing these builds.

See the [control guide](README.md) and the [RFA integration notes](docs/Integration.md). Multiplayer is disabled.
