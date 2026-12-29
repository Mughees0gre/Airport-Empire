# Environment demo audit and isolated repair

Date of audit: current Arena session, against the untracked workspace copy
of the previous environment package.

## Finding 1 — stray instance-ID lines (confirmed)

`environment/scenes/airport_environment_demo.tscn` contains **69 bare lines**
consisting only of an ext-resource ID, for example:

```text
scene_8_terminal_building
scene_9_control_tower
scene_10_aircraft_hangar
```

A Godot `.tscn` line must be blank, a section header (`[...]`), or a
`property = value` assignment. These bare tokens appear immediately after
instance-node headers/transforms, so they are invalid scene content and can
prevent the demo from loading. The same generator bug also affected:

- `environment/scenes/living_airport_demo.tscn` — 65 bare lines.
- `environment/world/distant_scenery.tscn` — 23 bare lines.
- `environment/world/formal_garden.tscn` — 2 bare lines.
- `environment/world/service_yard.tscn` — 1 bare line.

The original files have been left untouched for audit evidence. The new hero
assets in `environment/hero/` are generated with a corrected writer that does
not emit the instance ID as a node property line.

## Finding 2 — original demo camera pointed up (confirmed)

Original camera basis (row-major Transform3D entries) gives a local −Z
forward vector of approximately:

```text
(0.000, +0.625, -0.776)
```

The positive Y component means the camera pitched upward into the sky.

Repaired forward vector in the isolated copy:

```text
(0.000, -0.625, -0.776)
```

## Finding 3 — additional transform-convention risk

The previous generator flattened basis columns where Godot scene text expects
row-major basis entries. That effectively transposes rotations. Pure yaw
signs are reversed, and the living demo cameras point toward the wrong
azimuth. The isolated repaired static demo intentionally preserves the other
original transforms except for removing invalid lines and correcting the
camera; the new hero generator computes row-major `Ry * Rx * Rz` transforms
and validates camera forward vectors numerically.

## Isolated repair produced

- `environment/repaired/airport_environment_demo.tscn`
  - Removed exactly 69 bare instance-ID lines.
  - Corrected only the Camera3D transform.
  - Remaining bare lines: 0.
  - The original demo was not overwritten.

Additional isolated copies were produced with the same stray-line removal
(originals untouched; rotations/camera transforms preserved as authored by
the previous generator, so orientations carry that generator's transpose
caveat — the hero assets supersede these for production use):

- `environment/repaired/living_airport_demo.tscn` — 65 bare lines removed.
- `environment/repaired/distant_scenery.tscn` — 23 bare lines removed.
- `environment/repaired/formal_garden.tscn` — 2 bare lines removed.
- `environment/repaired/service_yard.tscn` — 1 bare line removed.

Engine loading/rendering still needs to be confirmed in Godot 4.8. A genuine
engine binary was attempted in this sandbox: `Godot_v4.8-stable_linux.x86_64`
is published on GitHub releases, but the asset download redirects to
`release-assets.githubusercontent.com`, which this sandbox's egress proxy
blocks (TLS connect failure). The npm package `@ringozz/godot@4.8.0-727`
was also checked; it contains godot-cpp binding sources, not a runnable
engine. Engine runs and Godot screenshots therefore remain **NOT TESTED** —
all visual checking for this pass used a custom geometric (z-buffer)
renderer over the authored scene data plus numeric camera-forward
validation, which must not be represented as engine evidence.
