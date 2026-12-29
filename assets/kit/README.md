# Airport modular kit (CC0)

A small, consistent kit for the airport sample.
All meshes use flat shading and bevelled edges.
All materials are PBR `StandardMaterial3D` resources with different roughness and metalness values.

## Meshes (`meshes/`)

| Module | Shape |
| --- | --- |
| `slab_runway` | 12 x 0.2 x 70 m ground slab |
| `slab_taxiway` | 15 x 0.2 x 4 m ground slab |
| `slab_apron` | 22 x 0.12 x 8 m ground slab |
| `terminal_body`, `terminal_roof`, `terminal_glass` | Terminal parts |
| `tower_base`, `tower_shaft`, `tower_cabin`, `tower_roof` | Control tower parts |
| `sign_board` | Gate sign plate |
| `lamp_post`, `lamp_head` | Lamp parts (`lamp_head` uses the only emissive material) |
| `fence_post`, `fence_panel` | Fence parts (2 m modules) |
| `tree_trunk`, `tree_foliage`, `tree_top` | Stylised tree parts |

## Materials (`materials/`)

- Surfaces: `grass`, `asphalt_runway`, `asphalt_taxiway`, `concrete_apron`, `terminal_wall`, `terminal_roof`, `terminal_glass`, `metal_painted`, `metal_dark`, `sign_blue`, `sign_orange`, `lamp_glow`, `tree_foliage`, `tree_top`, `tree_trunk`, `fence_metal`.
- Decals: `decal_*` are alpha-blended planes. Compatibility does not draw `Decal` nodes, so the sample uses flat planes 6 mm above the surface.

## Textures (`textures/`)

- `noise_albedo`, `noise_roughness`: greyscale PBR variation maps (triplanar on slabs and walls).
- `decal_runway_centerline`, `decal_runway_threshold`, `decal_taxi_centerline`, `decal_hold_short`, `decal_stand_box`, `decal_tyre_wear`.

## Rebuild

```
godot --headless --path . --script res://tools/build_kit.gd
godot --headless --path . --import
godot --headless --path . --script res://tools/build_materials.gd
```

Licence: CC0 1.0. See `LICENSE.txt`.
