# World foundation (branch `world-foundation`)

This note describes the production scene layout prepared after the M2 stability pass.
It does not replace `ARCHITECTURE.md` or `docs/M2_ARCHITECTURE.md`.

## 1. Branch layout

- `m2-stability`: gameplay-only branch from `679533a` with the waiting-aircraft fix `659f83c`.
  It does not contain the visual commit `71d3f14` or the new visual kit.
- `m2-gates`: the previous M2 branch (`71d3f14` mixed into it) plus the merged stability fix.
- `visual-upgrade`: the CC0 visual kit `63bf3ae` plus the merged stability fix.
- `world-foundation` (this branch): `visual-upgrade` plus the modular world scenes, camera rig,
  and the palette alignment below.

`71d3f14` only added `scenes/AircraftM2.tscn` and changed visuals in `scenes/AirportM2.tscn`.
It did not change scripts, paths, coordinates, or simulation code.

## 2. World scene tree

`scenes/world/World.tscn` is the production world scene. `scenes/AirportM2.tscn` is now a thin
wrapper that instances it, so the existing M2 flight-flow tests run on the real world scene.

```text
World
- Terrain        scenes/world/Terrain.tscn     ground, sun, sky/environment, SSAO switch, MultiMesh details
- Airfield       scenes/world/Airfield.tscn    runway, taxiways, aprons, stands, decals, Paths
- Terminal       scenes/world/Terminal.tscn     terminal blocks, gate signs, tower
- Landside       scenes/world/Landside.tscn     placeholder (no approved assets yet)
- LandParcels    scenes/world/LandParcels.tscn  placeholder (no approved assets yet)
- Traffic        scenes/world/Traffic.tscn      placeholder (no approved assets yet)
- Simulation     scenes/simulation/Simulation.tscn  Flights, FlightManager
- CameraRig      scenes/camera/CameraRig.tscn   Camera3D and ManagementCamera script
- UI             scenes/ui/UI.tscn              CanvasLayer placeholder (no approved UI yet)
```

M2 path and coordinate contracts are unchanged:
gate 1 `(18, 0.7, 12)`, gate 2 `(-18, 0.7, 12)`, one shared runway, separate taxi paths,
shared Landing and Takeoff paths. `FlightManager` reads `../../Airfield/Paths` and `../Flights`.

## 3. Camera rig

`scripts/camera/management_camera.gd` drives the `Camera3D` child of `CameraRig`:
perspective projection, 40 degree field of view, pitch limited to 35-60 degrees,
yaw limited to -45..45 degrees, smooth eased zoom/pan/rotation.

Presets (`set_preset`, or keys 1-4):
1. Airport overview
2. Terminal apron
3. Landside entrance
4. Land expansion overview

Controls: W/A/S/D or arrow keys pan; middle or right mouse drag pan; mouse wheel zoom;
Q/E rotate; one-finger drag pans; two-finger pinch zooms and twist rotates.

## 4. Palette alignment

The visual kit materials were adjusted toward the official reference palette: olive-green
grass and trees, white/light-grey terminal roofs, blue glass, amber accent sign.

## 5. Integration status

Arena 1 (UI), Arena 2 (landside, parcels, traffic, environment assets) and Arena 3 (world-data
interfaces) have not supplied approved deliverables yet. `Landside`, `LandParcels`, `Traffic`
and `UI` are empty placeholder scenes. No unfinished assets were integrated.
