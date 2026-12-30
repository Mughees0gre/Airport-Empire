# Asset Sources — Premium Stylised Airport (Android / Godot 4.8)

Researched 2026-12-28. **Method:** only pages actually opened are listed below. Any
field a page did not state is marked **NOT VERIFIED**. No files were downloaded.

**Reference style** (from `hero_preview_NONENGINE.png` in the repo root): flat-shaded
low-poly primitives, saturated flat colours, chunky proportions — white/grey terminal
with dark-blue glass bands and tail fins, grey apron, blob trees, plain materials,
almost no texture detail. Style-match verdicts below use that as the yardstick:
**Strong** = same faceted/flat-colour family; **Partial** = usable with retinting or
material simplification; **Weak** = realistic/detailed, clashes with the reference.

---

## Free options (CC0 preferred)

### Airliner

- **Poly by Google — "Airplane"** (single model)
  - Link: https://poly.pizza/m/8ciDd9k8wha
  - Price: Free
  - Licence: **CC Attribution** — commercial game use allowed **with credit** to Poly by Google
  - Format: OBJ / GLTF
  - Triangles: NOT VERIFIED (page shows unlabelled stat figures; no triangle count in page text)
  - Style match: **Strong** — simple faceted low-poly jet, very close to the reference look

### Terminal pieces

- **HERA Airport — Free tier** (itch.io pack, name-your-price)
  - Link: https://heraklessi.itch.io/hera-airport
  - Price: $0 (Free download, 14 models)
  - Licence: author's terms on page — use in personal/commercial projects, modify freely; do not resell/redistribute the files
  - Format: FBX and GLB, PNG texture (single shared 256×256 texture for the pack)
  - Triangles: pack-wide claim on page — "every asset stays under 6.5k triangles"
  - Style match: **Strong** (cozy toy-like low-poly)
  - Caveat: the page does **not** enumerate which 14 models are in the free tier — contents NOT VERIFIED

### Jet bridge

- **3D CAD Browser — "Jet Bridge"** (single model, by user "misha", 2014)
  - Link: https://www.3dcadbrowser.com/3d-model/jet-bridge
  - Price: Free download
  - Licence: page lists "Royalty-Free License — commercial and editorial use according to site license terms; redistribution of source files is not allowed" — full terms NOT VERIFIED, read them before shipping
  - Format: MAX, OBJ, FBX, C4D, BLEND
  - Triangles: NOT VERIFIED (no count in page text)
  - Style match: **Weak** — detailed model with realistic proportions; will clash with the flat reference style. Listed for completeness; the stylised fit is HERA Pro (paid, below)

### Control tower

- **Christian4100 — "Control Tower Low Poly"** (Sketchfab, single model)
  - Link: https://sketchfab.com/3d-models/control-tower-low-poly-a9c07d507e504adc85cf5c5dbdbcf597
  - Price: Free
  - Licence: **CC Attribution (CC BY 4.0)** — commercial use allowed **with credit** to Christian4100
  - Format: downloadable file formats NOT VERIFIED on page (check the download options on Sketchfab)
  - Triangles: **888** (832 vertices) — stated on page
  - Style match: **Partial–Strong** — simple low-poly tower; one standalone prop, no matching terminal set

### Ground vehicles

- **Kenney — Car Kit**
  - Link: https://kenney.nl/assets/car-kit
  - Price: Free
  - Licence: **CC0** (stated on page) — commercial use allowed, no credit needed
  - Format: NOT VERIFIED on page (45 assets listed; check the zip contents)
  - Triangles: NOT VERIFIED
  - Style match: **Strong** — Kenney's flat bold-colour low-poly matches the reference palette well
  - Caveat: road cars — airport-specific GSE (fuel truck, tug, belt loader) NOT VERIFIED as included
- **Quaternius — LowPoly Cars**
  - Link: https://quaternius.itch.io/lowpoly-cars
  - Price: $0 (name your own price)
  - Licence: **CC0** (stated on page) — commercial use allowed, no credit needed
  - Format: FBX, OBJ, Blend
  - Triangles: NOT VERIFIED
  - Content note: 8 cars; the Cop SUV is Patreon-only per the page
  - Style match: **Partial** — cars only, not airport GSE
- **Kenney — City Kit (Roads)** (also opened; landside backup)
  - Link: https://kenney.nl/assets/city-kit-roads
  - Price: Free · Licence: **CC0** · 90 assets + variations
  - Format / triangles: NOT VERIFIED on page
  - Style match: **Strong** · Exact vehicle/tree contents NOT VERIFIED from page text

### Trees

- **Quaternius — Ultimate Nature Pack** (itch.io: "150+ LowPoly Nature Models")
  - Link: https://quaternius.itch.io/150-lowpoly-nature-models
  - Price: $0 (name your own price)
  - Licence: **CC0** (stated on page) — commercial use allowed, no credit needed
  - Format: Blend, FBX, OBJ
  - Triangles: NOT VERIFIED
  - Style match: **Strong** — faceted low-poly trees, bushes, rocks, logs; caveat from pack comments: OBJ material/texture setup may need manual work in-engine

### Ground & apron textures

- **Poly Haven — "Asphalt 02"** (PBR texture set)
  - Link: https://polyhaven.com/a/asphalt_02
  - Price: Free
  - Licence: **CC0** — site licence page (https://polyhaven.com/license) states assets may be used for any purpose including commercial work, no credit required, redistribution allowed
  - Format: PBR JPG map set (diffuse, AO, ARM, normal GL, roughness, displacement), up to 8K per page — use the 1K files on Android
  - Triangles: N/A (texture)
  - Style match: **Partial** — photographic grain vs. the flat reference; use diffuse-only at 1K and tint toward the palette, or skip
- **Poly Haven — "Gravel Concrete 03"** (PBR texture set, for apron/pavements)
  - Link: https://polyhaven.com/a/gravel_concrete_03
  - Price / licence / format: same CC0 terms as above; PBR set up to 8K
  - Triangles: N/A (texture)
  - Style match: **Partial** — as above

---

## Paid options (listed separately)

### HERA Airport — Pro / Extra (itch.io)

- Link: https://heraklessi.itch.io/hera-airport
- Price: **Pro $4.99 USD** (76 models, incl. the 14 free) · **Extra $9.99 USD** (adds 102 colour variants + 10 animations)
- Licence: author's terms on page — use in personal/commercial projects, modify freely; do not resell or redistribute the files themselves
- Format: **FBX and GLB** + PNG texture (one material, one shared 256×256 texture)
- Triangles: **every asset under 6.5k, most far lighter** (stated on page)
- Contents (Pro): 5 planes incl. an airliner; 9 ground vehicles (catering truck, apron bus, fire truck, follow-me car, pushback tug, baggage tractor, baggage cart, belt loader, boarding stairs); 8 buildings incl. main terminal, gate hall, **jet bridge**, **control tower**, hangar, cargo terminal, fire station, radar tower; 14 airfield tiles (runway, thresholds, taxiway/service-road pieces, apron, gate stand, grass, helipad); 14 airside pieces (approach/PAPI/runway lights, floodlight, fence, power unit, wheel chocks…); 18 terminal pieces; luggage; 15 looping animations (incl. docking jet bridge). Extra adds colour variants + 10 more animations. Scale: 1 unit = 1 metre (page-stated)
- Style match: **Strong** — single-artist cozy low-poly ecosystem, closest overall match to the reference
- Godot note: author tested in Unity 6 and states the standard FBX/GLB "should also import into Godot" but has not tested Godot — Godot import NOT VERIFIED by me (nothing downloaded)

### Kelo Assets — Low Poly Aircraft Trio (itch.io)

- Link: https://kelo-assets.itch.io/low-poly-aircraft-trio
- Price: **$15.00 USD or more**
- Licence: commercial projects/games allowed, modify/remix allowed; no reselling/redistributing/repackaging the assets (stated on page)
- Format: **FBX** (3 models) + Unity package; no GLB listed
- Triangles: regional jet ~5,000 · narrow-body ~10,000 · wide-body ~16,000 (page-stated)
- Extras: livery colours via material parameters with presets; emissive cabin windows, landing lights and nav lights for dusk/night scenes; mobile-optimised 22×10 px albedo + emissive textures
- Style match: **Strong** (sleeker than the reference, same stylised family)
- Import note: page states forward = +Z (Godot forward is −Z → rotate 180°)

### hayq_art — Airport Stylized Terminal & Environment Pack (itch.io)

- Link: https://hayq-art.itch.io/package-name-airport-environment
- Price: **$15.99 USD or more** (also in a $79.99 bundle with 37 more packs, per page)
- Licence: **NOT VERIFIED** — no licence text on the page; confirm before buying
- Format: **NOT VERIFIED** — download is an external link; page tags Unity/Unreal/Blender only
- Triangles: NOT VERIFIED (page states 110 meshes / 39 materials / 58 textures, 70+ models)
- Contents: terminal buildings, runways, control towers, hangars, boarding gates, security checkpoints, baggage carousels, check-in counters, departure lounges
- Style match: **Partial–Strong** (chunky cartoon per screenshots; poly budget unconfirmed)
- Caveat: verify format, licence and triangle counts with the seller before purchase

### Synty — SIMPLE Airport Cartoon Assets (Synty Store)

- Link: https://syntystore.com/products/simple-airport-cartoon-assets
- Price: **$19.99 USD** (One-Time Purchase Licence; page also advertises an All-Access pass from $30 USD/mo)
- Licence (licence page opened: https://syntystore.com/pages/one-time-purchase-licence): perpetual, royalty-free, worldwide, **not limited by engine/OS/platform**; commercial games allowed as incorporated into your product; 5 team seats included per purchase; source files must not be shared outside your team
- Format: Unity 2022.3 package + **FBX source files** (no GLB listed)
- Triangles: NOT VERIFIED (page states only that characters are ~300 tris)
- Contents: 15 vehicles with variations (large/propeller/small planes, private jets, helicopter, fighter jets, fuel truck, plane tower, airport bus, stair truck, baggage tow car, taxi, family car); 123 environmental prefabs incl. main/hub terminal buildings, **airport tower (6 variants)**, **plane gangway (6 variants)**, runway tiles/modular runway, grass tiles, floodlights, luggage carts, cones, windsocks, radar tower. A true jet bridge is NOT VERIFIED (gangways may be stair-type)
- Style match: **Strong** — chunky flat cartoon, close to the reference
- Availability caveat: the product page displayed a "Sold out" badge when opened — confirm availability before budgeting

---

## Recommended set

**Core purchase — total $4.99 USD**

| Piece | Source | Cost | Licence |
|---|---|---|---|
| Airliner, terminal pieces/buildings, jet bridge, control tower, 9 ground vehicles, runway/taxiway/service-road/apron tiles, airside props, 18 terminal pieces | HERA Airport **Pro** | $4.99 | Author licence (commercial OK, no redistribution) |
| Trees, bushes, rocks | Quaternius Ultimate Nature Pack | $0 | CC0 |
| Apron/runway surface detail (optional) | Poly Haven Asphalt 02 + Gravel Concrete 03 (1K diffuse) | $0 | CC0 |

**Total: $4.99 USD.** Rationale: HERA Pro is the only option verified to cover
*every* requested category in one coherent style, ships GLB (cleanest Godot 4.8
import), caps every asset under 6.5k triangles (page-stated), and its single shared
256×256 texture is very Android-friendly.

**Optional premium airliner upgrade:** + Kelo Assets Low Poly Aircraft Trio $15.00
→ **$19.99 USD total** (three hero airliners with livery system and emissive
night windows/nav lights).

**All-free fallback — $0.00:** HERA Free tier (contents NOT VERIFIED) + Poly Pizza
Airplane (CC-BY, credit "Poly by Google") + Sketchfab control tower (CC-BY, credit
"Christian4100") + Kenney Car Kit (CC0) + Quaternius Nature Pack (CC0) + Poly Haven
(CC0). Gaps at $0: airport-specific GSE, jet-bridge style match, and whether the
HERA free tier includes the pieces you need are all unconfirmed.

**Alternative ecosystem (either/or, not additive):** Synty SIMPLE Airport, $19.99 —
if FBX-only delivery, gangway-style boarding and confirmed store availability are
acceptable. Don't buy both HERA Pro and Synty; they overlap almost entirely.

## Godot 4.8 / Android import notes

- Prefer **GLB/glTF** where offered (HERA). FBX imports in Godot 4 via the bundled
  ufbx importer. OBJ is supported, but material/texture linking varies (see the
  Quaternius pack comments) — budget time to reassign materials after import.
- Axes and scale vary per pack (HERA: 1 unit = 1 m, page-stated; Kelo: faces +Z).
  Check pivot, forward axis and scale on first import.
- Triangle budgets: the recommended core is ≤6.5k tris per asset (page-stated); the
  heaviest optional piece is the Kelo wide-body at ~16k tris — fine for a hero
  aircraft on Android within normal scene budgets.
- Godot import behaviour for every entry above is **NOT VERIFIED** (no downloads
  made for this research, per brief). Re-check each licence at purchase/download
  time; licences can change.

## Pages opened for this document (2026-12-28)

1. https://heraklessi.itch.io/hera-airport
2. https://kelo-assets.itch.io/low-poly-aircraft-trio
3. https://hayq-art.itch.io/package-name-airport-environment
4. https://poly.pizza/m/8ciDd9k8wha
5. https://sketchfab.com/3d-models/control-tower-low-poly-a9c07d507e504adc85cf5c5dbdbcf597
6. https://syntystore.com/products/simple-airport-cartoon-assets
7. https://syntystore.com/pages/one-time-purchase-licence
8. https://quaternius.itch.io/150-lowpoly-nature-models
9. https://quaternius.itch.io/lowpoly-cars
10. https://kenney.nl/assets/car-kit
11. https://kenney.nl/assets/city-kit-roads
12. https://polyhaven.com/textures
13. https://polyhaven.com/license
14. https://polyhaven.com/a/asphalt_02
15. https://polyhaven.com/a/gravel_concrete_03
16. https://www.3dcadbrowser.com/3d-model/jet-bridge
