# Using Realistic Farm Security from RFA

## Provider v1

### Monitoring in 0.8.0.0

The mod-local provider now advertises `getCapabilities().monitoring == true`. RFA publishes the mission-local `g_currentMission.rffSecurityApi`. Farm Security checks `api:getApiVersion() == 1` and `api:getMonitoring(farmId)`. See [the monitoring contract](Monitoring.md) for supported states, failure handling and the optional alarm callback. Existing lighting and lock calls remain independent. Surveillance returns a `monitoring` status with a valid query. Each verified camera or alarm may include a user-supplied `name`. Use the stable tool `id` for identity.

### Building access in 0.4.1.0

Use the existing mod-local provider and check `getCapabilities().doorLocks` and `getCapabilities().buildingSecurity`. These calls are single-player, read-only and current only. They return new tables. They have no billing, insurance or theft effects.

| Call | Result |
|---|---|
| `api:getDoorLocks(farmId)` | Verified fitted building locks in devices. Each has the native hand-tool id, host placeable ID, door save ID, trigger name, x, y, z and locked=true. Fence gates stay in getGateLocks. |
| `api:getBuildingSecurity(farmId, hostId)` | The same snapshot for a building, with total, locked, openings, devices and coverage. Pass the owning placeable's unique ID. Each opening reports its door and trigger, trigger coordinates, closed, locked and optional lockId. A double door operated by one control counts once. |

For a complete report, coverage is `none`, `partial` or `all` across the recognised native opening controls. Check complete before using counts. A closed door, a blocked neighbour or an unavailable action does not count as a fitted lock. A non-owner or absent host returns unknown. Known unsupported or reversed controls make coverage incomplete. A building without compatible controls cannot qualify as fully locked. Some doors reuse a default native save ID, so never identify an entrance by that value alone.

The result is evidence of installed locks only. It cannot certify a secure perimeter, determine whether an asset is inside, or discover every custom entrance, open side or window. If a future consumer needs historical evidence, store the snapshot at the time of the event. Keep unavailable and unknown distinct from an unlocked building.

### Additional calls in 0.4.0.0

The original security position and asset calls remain lighting-only. Discover the extra calls through `api:getCapabilities()` flags `liveCCTV`, `motionAlarm` and `gateLocks`.

| Call | Live evidence |
|---|---|
| `api:getSurveillanceAtPosition(farmId,x,y,z)` | Visible operating cameras and armed or sounding alarms. The returned point and timestamp describe the instant queried. |
| `api:getSurveillanceForAsset(farmId,asset)` | Same evidence for an asset with kind, uniqueId, x, y, z and optional matching farmId. A vehicle's own resolved collision counts as a clear endpoint. The caller owns identity and coordinates. |
| `api:getGateLocks(farmId)` | Verified individual locks with id, host, gate template, ordered endpoints sx, sz, ex, ez and locked=true. Match a specific gate before drawing a conclusion. A locked gate alone cannot establish a secure perimeter. |

Use the same runtime lookup as below. Each call returns a fresh schemaVersion 1 snapshot with status, complete and devices. A verified result establishes at least one qualifying device. A complete none means no match now. Preserve unknown and unavailable separately. Never infer an exhaustive count when complete is false. For an invalid or inaccessible device, retry after the next ownership sweep.

Surveillance entries have id, type (`camera` or `alarm`), mode, los, recording=false, installedDay and installedTime. A camera is online or live. An alarm qualifies while armed or sounding. A coverage query never starts a siren or switches camera. The camera check uses a conservative 30° half-angle and 15 m distance for evidence, even if more scenery appears in the actual live image. No recording, identification, tracking, theft or insurance outcome is implied.

### Lighting access

RFS works independently. Neither mod needs the other to load. Keep a missing provider distinct from a working provider which found no qualifying light. Resolve at incident evaluation, after mission startup. The ZIP basename is the runtime name. The public surface is the mod-local RFS_SecurityAPI table. Use colon calls. Treat implementation globals as private.

```lua
local function readLighting(farmId, vehicle, period)
    local id = "FS25_DM_RealisticFarmSecurity"
    local env = g_modIsLoaded and g_modIsLoaded[id] and _G[id]
    local api = type(env) == "table" and rawget(env, "RFS_SecurityAPI")
    if not api or type(api.getApiVersion) ~= "function" or api:getApiVersion() ~= 1 then
        return {status="unavailable"}
    end
    if not vehicle or not vehicle.rootNode or not entityExists(vehicle.rootNode)
        or vehicle:getOwnerFarmId() ~= farmId then
        return {status="unknown"}
    end
    local x,y,z = getWorldTranslation(vehicle.rootNode)
    return api:getSecurityEvidence(farmId, {
        kind="vehicle", uniqueId=vehicle:getUniqueId(), farmId=farmId, x=x, y=y, z=z
    }, {period=period})
end
```

This example illustrates the lighting lookup. Guard optional calls against a failed provider, map exceptions to unavailable and record a diagnostic.

| Method | Meaning |
|---|---|
| getApiVersion() | Integer 1 |
| getCapabilities() | Fresh flags. currentOnly applies to security evidence. electricityMeter advertises a separate consumption history. No identification, immobilisation, incident recording or tracking. |
| getElectricityUsage(farmId,period) | Meter snapshot for the requested farm and game month. Omit period for the current month. |
| getSecurityAtPosition(farmId,x,y,z,context) | Assess a point in world metres using the current mission environment. |
| getSecurityForAsset(farmId,descriptor,context) | Same assessment with a caller-supplied kind, uniqueId and x,y,z. Optional descriptor farmId must match. |
| getSecurityEvidence(farmId,descriptor,context) | Same fresh snapshot as getSecurityForAsset. Persist it immediately if needed for a case. |

The optional context accepts numeric period and sequence tags. They are echoed into the result. A historical time, an unrecognised field, or a descriptor without a point returns unknown. A position on a farm or pasture cannot prove coverage across its whole boundary. Asset identity and contemporaneous coordinates are caller-owned. The provider flags assetIdentityVerified=false. A target vehicle can itself be the first LOS hit when the unique ID matches the live vehicle system entry.

## Interpreting a snapshot

- **verified** means at least one commissioned automatic PIR could illuminate this point in current darkness. A clear path, correct farm, live host and mounting surface were checked. It does not establish a recorded incident, a detected person or an actual rendered beam.
- **none** means the assessment completed and found no qualifying automatic lighting now. In daylight this is normal even with installed lights. Never use it as proof of failure to purchase or maintain security.
- **unknown** means the query was invalid, unsupported or inconclusive. A blocked sightline is distinct from an untested or unresolved one.
- **unavailable** covers startup, teardown and stale handles. A missing or incompatible provider must be mapped here by the consumer.

For valid points, schemaVersion, farmId, x, y, z, timestamp.currentDay, timestamp.currentMonotonicDay, timestamp.dayTime (game milliseconds since midnight), isSunOn and complete describe the assessment. devices is a sorted list of matching geometric candidates with id, type, mode, geometric, operational, nightCapable, dayCapable, installedDay, installedTime, los and qualifies. LOS is clear, blocked, unknown or notTested. Only qualifies=true contributes. The single deterrentLighting boolean caps the benefit of overlap. A positive result with complete=false establishes at least one qualifying light but cannot establish a complete count. The query checks up to 96 nearby candidates and 16 sightlines. Each incident sightline can also require five short bracket support rays. No mutable device tables, callbacks, handles or economic weights appear in returned data.

## Electricity usage

Version 0.3.0.0 adds the optional `getElectricitySummary(farmId, period)` for RFA and the wall meter. It follows the same v1 reporting rules as the full read below, skips device and interval copies and includes current-day `todayKWh`, `connectedCount` and `activeCount` for the live period. The full v1 read remains available. The monitor is a passive display and never appears in security coverage or measured devices.

RFA resolves the Farm Security provider directly. Do not register it a second time. Meter inspection calls `g_currentMission.rffElectricityApi:getElectricityUsage(farmId, period)` on a compatible v1 service. The local summary is used when that integration is absent. Other reporting mods can follow RFA's `docs/ELECTRICITY-API.md` to register without a dependency on Farm Security.

Introduced in 0.2.0.0. Keep provider version 1 and check the optional capability. Resolve the provider as above. Guard calls when a provider can be missing or out of date.

```lua
local function readUsage(api, farmId, period)
    if type(api) == "table" and type(api.getApiVersion) == "function"
        and api:getApiVersion() == 1 and type(api.getCapabilities) == "function"
        and type(api.getElectricityUsage) == "function" then
        local caps = api:getCapabilities()
        if caps and caps.electricityMeter then
            local result = api:getElectricityUsage(farmId, period)
            if type(result) == "table" and result.schemaVersion == 1 then return result end
        end
    end
    return {status="unavailable", complete=false}
end
```

The period is `currentYear * 12 + currentPeriod` from FS25, matching RFA. Read the previous month after the first running update in a new month. During the earlier calendar callback a request can return `unknown` with reason `clock`. Retry later. Each query returns a fresh copy. Reading never consumes a reading, changes a timer or posts a charge.

| Field | Meaning |
|---|---|
| status | `ok` gives measured figures, possibly partial. `unknown` covers invalid inputs, unavailable periods, clock corrections or invalid history. `unavailable` covers startup, pause or stale handles. Missing data must remain distinct from zero kWh. |
| farmId, period, trackedFromMs, asOfMs | Farm and month, first measured instant of that month, and time of the most recent meter update. The latter can be later than a closed period. |
| complete, closed | Complete means tracking started at the month boundary without a known gap. Closed means the month has ended. Check both before treating a figure as a full month. An upgrade part-way through the month gives usable partial readings. |
| currentW, isOn | Present only for the current period. Total instantaneous load and whether any fitting is lit. |
| activations, onMs, standbyMs | Transitions into the active state and sums of device-milliseconds in each powered state. Two simultaneous fittings each contribute their duration. The activation belongs to the starting month even across midnight. Camera operation is continuous. For alarms only the siren counts as active. |
| activeKWh, standbyKWh, kWh | Consumption in kilowatt-hours by state and total. Use the unrounded total. `billed=false` means Farm Security has made no payment. |
| devices | Sorted by native tool ID. Each row has id, type (pirFloodlight, camera or alarm), ratedW, standbyW, activations, time and energy fields, and intervals. Live rows also have connected, currentW and isOn. Disconnected devices retain prior readings. |
| devices[i].intervals | Chronological ranges with fromMs inclusive, toMs exclusive, on and watts. The open range is projected to asOfMs. A future tariff provider can split these at its own rate boundaries. |

The clock is `(currentMonotonicDay - 1) * 86400000 + dayTime`, rounded to game milliseconds. A range uses `watts * (toMs - fromMs) / 3600000000` kWh. Elapsed hours are independent of rendering. This data cannot establish why the lamp activated or whether a particular asset was covered.

One future supplier should own pricing and settlement. RFA already recognises paid ADS electricity transactions. The checked ADS 0.13.6.0 build requires a supported connection and offers no confirmed external fixed-lamp registration path. Farm Security has no payment hook or import. Do not add this consumption as a second charge to an existing bill.

## Historical RFA integration review before 0.8.0.0

The findings below describe the December baseline. For the current handshake and cross-mod checks see [Monitoring.md](Monitoring.md).

Local RealisticFarmFinance main 5677a03, descriptor 1.59.0.0, 28 December 2026. Rechecked the integration files against 4658149 (1.59.0.1) following the ADS electricity change. The cited services are unchanged. The single new statement label moves the FinanceRepository line ranges below forward by one line.

1. In scripts/FleetManagementService.lua, inspectTheftCustodyCandidate (273–319) returns neutral security. runTheftCalendarTrial (336–376) currently collects IDs, rolls once per month and picks a candidate. Preserve the candidate's evidence before the roll if approved balancing will use lighting. Do not silently collapse unknown into an uninsured state.
2. At incident creation (686–749) attach the selected snapshot before removing the vehicle from physics. Keep existing anti-theft recovery logic separate. The provider cannot reconstruct yesterday's lights. Calendar callbacks may precede the new sun-state calculation, so a simulated night event must use the actual recorded observation time or be marked unsupported.
3. Later persistence must explicitly carry the incident snapshot and purchased terms in scripts/FinanceRepository.lua (1328–1375, 3203–3249). Review scripts/TheftCaseService.lua (25–67) and scripts/InsuranceClaimService.lua (405–460) against that record. Never reassess an old claim from a current lamp. Approval of any premiums, theft probability, policy conditions or settlement rules is separate.
4. Discovery matches scripts/ADSIntegration.lua (70–71, 177–178) and the versioned style in scripts/InsuranceHistoryAPI.lua (139–154). No ADS, Mobile Phone or RFA imports are present.

## Cost and limits

16 m spatial cells cover negative and positive world coordinates. The sensor uses a 15 m slant range, 130° horizontal field, 70° down, 15° up and a 0.08 m movement threshold per accumulated sample. A single local player or occupied vehicle is sampled at 300 ms intervals at night. The first sample, actor changes and discontinuities over 50 m initialise the baseline. A 30 s hold follows the last qualified movement. A rotating cursor prevents permanent starvation beyond the 16 live sightline checks. At most eight nearby spot beams are rendered. Distant or unrendered lighting can still qualify for an incident. Unoccupied AI vehicles are outside this first slice. The current ownership sweep runs once per second, including dormant fittings. Large-map FPS and that sweep still need profiling.
