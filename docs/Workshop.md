# Building Realistic Farm Security

## Art

The four additional scenes are art/camera.blend, art/alarm.blend, art/padlock.blend and art/remote.blend. The camera optic and live node share the same pitch. The alarm has a separate illuminated lens. The generated alarm sweep uses Blender's audio encoder and contains no music.

art/lamp.blend, art/drill.blend and art/ladder.blend are editable, unbranded, metre-scale scenes with the catalogue camera and packed colour atlas. The original WAV and source PNGs live beside them. The drill has a separate chuck mesh. The charcoal lamp has a housing, galvanised bracket, visible fixings, individual diode faces, separate lit lens and a small sensor. The ladder has 12 treads on 280 mm centres, grooved treads, feet and standoffs. The current models are economical first passes. No copied game mesh or GIANTS script is distributed.

The exporter converts Blender (x,y,z) to GIANTS (x,z,-y). The lamp wall plane is local Z=0. Positive local Z faces away from the wall. The spotlight points along its negative local Z after the mounting rotations. The world root of the ladder is at the feet. Its rail length is 3.4 m and lean is 14 degrees. Top contact uses an 88 mm standoff at 3.35 m. Grip, mounting, PIR, beam, bit-tip and foot/rung markers are assembled in tools/export.py after geometry export. Edit the marker transforms there. Collision-free hand assets and cloned visuals share geometry.

## Rebuild

The supplied runtime folder is already built. Rebuilding the generated artwork overwrites the corresponding sources. Preserve any manual Blender edits separately first. Use Python with Pillow, NumPy and lxml. Use the DSE Lua 5.4 interpreter for the fixtures. The commands below assume the Derwen sibling repository layout and a configured Python.

```powershell
python tools/atlas.py
$blender='C:/Program Files/Blender Foundation/Blender 5.3/blender.exe'
& $blender -b --factory-startup --python-exit-code 1 -P tools/art.py -- drill lamp ladder meter camera alarm padlock remote
& $blender -b --factory-startup --python-exit-code 1 -P tools/siren.py
& $blender -b --factory-startup --python-exit-code 1 -P tools/sound.py
python tools/export.py
python tools/ladder_collision.py
python tools/package.py
$dse='../DerwenSimulationEnvironment'
& "$dse/.runtime/lua.exe" tests/coverage.lua "$dse/dse/lua"
& "$dse/.runtime/lua.exe" tests/interaction.lua
& "$dse/.runtime/lua.exe" tests/electricity.lua
```

Blender 5.3.1, io_export_i3d 10.0.2, its bundled i3dConverter and Editor 10.0.14 textureTool generated the assets. The models were reopened and measured by a dedicated Editor script. The runtime files were saved by i3dConverter. Final manual GE save, detailed grip and bit-tip alignment, wear, shader tuning and visual inspection on different graphics presets remain open. No engine source is needed by the shipped ZIP.

The original four-second drill candidate is retained in art. The runtime uses a mono 44.1 kHz Vorbis transcode to avoid FS25's raw-WAV performance warning. Decoded length is 185,220 frames, exactly 4.2 seconds. Peak was 0.562. Audible timing and balance require a listening pass.

The private Test Runner script tests/editor.ps1 takes the path to TestRunner_public.exe via -Runner. Inspect both the report XML and measurements.xml. The bundled EditorCheck may discover zero hand-tool scenes. The separate inspector opens each file, checks the exported channel counts, nodes, beam direction and dimensions, and saves its own report.

The private Riverbend harness lives under Hub/TestResults/FarmSecurity. It uses a copied disposable fixture, a separate observer ZIP, an idle-game guard, input hashes and an exclusive deployment lock. It is intentionally restricted to that workspace and disposable slot. The observer is never shipped to players. Do not put tests or saves into the mod ZIP.

Version 0.1.0.1 adds a separate player collision shape. The ladder_collision.py tool takes the climbVolume guide from the raw Blender export, bakes its faces into a 0.480 × 3.380 × 0.070 m box beginning 10 mm above the feet, then invokes i3dConverter. The package builder checks the player mask and keeps static physics out of the inventory scenes. The trial fixture builder selects the new observer with python tests/prepare.py --ladder. The observer is restricted to the isolated harness and uses a fresh purchase run followed by a separate resume run.

Version 0.1.0.2 stores the shadow settings in the lamp and in tools/export.py. Repack the supplied runtime with tools/package.py to reproduce this build. Fresh GIANTS conversions can rewrite binary shapes and add explicit default attributes. The exporter and packaging checks preserve the shadow configuration. See [the lighting test](Shadows.md) for the private observer and test conditions.

For version 0.2.0.0 the local tests/prepare_meter.py copies the original disposable ladder fixture into a separate meter-trial folder. It sets the copy to 23:50 on the last day of period 18 at 60× speed. tests/MeterTrial.lua checks the two-mod run, requests a native save while lit and checks the readings again after a fresh launch. Only use the guarded Hub harness with the dedicated empty slot. The workshop does not contain game saves.

Version 0.3.0.0 supplies an editable meter.blend. To rebuild just the meter, pass only meter to tools/art.py after the Blender double dash, then run python tools/export.py meter and python tools/package.py. The shop render includes a sample zero display. The in-game model uses two shared segment meshes with 49 individually named instances. tests/inspect.lua measures the assembled enclosure and verifies the initial hidden state in GIANTS Editor. tests/WallMeterTrial.lua is an isolated observer, excluded from the playable ZIPs.
