# Airport Empire — Visual Refinement Audit (premium transformation)

> **Scope:** Design-only refinement on branch `arena/ui-visual-refinement`.
> No production scenes, scripts, `project.godot`, or other agents' files were
> modified. Implementation in Godot remains Freebuff's, subject to project-owner
> approval. Companion machine-readable tokens: `assets/design/design_tokens.json`.
>
> **Previous appearance audited:** commit `f03cf96` on `arena/visual-design`
> (`ui_m2_mockup.svg` + `component_sheet.svg`). **Improved:** this branch.
> Side-by-side proof: `assets/design/comparison_before_after.png`.
> Reference images studied for common language only (lush cinematic sim;
> dark operations-board UI) — no interface, logos, or assets copied.

---

## 1. Method & renderer reality check

- Previous and improved mockups were rendered at 1280×720 and compared element
  by element (panels, separators, backdrop values, type, icons, states).
- **Godot 4.8 Compatibility constraint (verified against renderer feature
  limits):** Compatibility (OpenGL ES 3) does **not** provide the Forward+
  feature set — no HDR pipeline equivalent, no SSAO, no screen-space
  reflections, no volumetric fog, no SDFGI. Glow exists but is deliberately
  not used here (fill-rate cost on Android, no design need). Therefore every
  “filmic” effect below is **authored/baked** (gradients, albedo values,
  shadow bands, one vignette texture) rather than renderer post-processing.
  Anything that would need Forward+ features is explicitly excluded (§5).
- The mockup backdrop remains a plain authored representation (no plane or
  building art — that is scene work owned by Freebuff/Arena 2). It demonstrates
  material, light-direction, and grading *intent* with flat shapes only.

## 2. Five biggest visual weaknesses in the previous mockup (`f03cf96`)

| # | Weakness | Evidence in previous screen | Severity |
| --- | --- | --- | --- |
| W1 | **Flat, pasted-on panels** | Single solid charcoal fill everywhere; no light direction, no top highlight, hard uniform separators. Panels read as stickers over the field. | High |
| W2 | **Backdrop has no depth or grading** | Flat mid-green field and flat asphalt at similar value; runway, taxiway, and apron separate only by hue. No falloff, vignette, or contact shading — flat grey-green wash. | High |
| W3 | **Typography shouts uniformly** | Every eyebrow/label in tracked uppercase (`FLIGHTS`, `SELECTED FLIGHT`, title), so hierarchy relies on shouting, not size/weight/space. | Medium |
| W4 | **Separators & edges are blunt** | Full-strength divider lines end abruptly at panel edges; panel corners/rows used mixed radii (6px panels, mixed controls) with no stated token. | Medium |
| W5 | **No material/light language carried into the system** | Tokens were flat colours only — no roughness/metallic/glass guidance, no lighting direction, no per-technique performance cost. Freebuff would have had to invent the premium layer. | High |

## 3. Previous vs improved

| Aspect | Previous (`f03cf96`) | Improved (this branch) |
| --- | --- | --- |
| Panels | Flat `#1E2328` fill, rx6, uniform border | Vertical graphite gradient (`#272F36 → #1D2228`), rx8, 1px top highlight, fading separators |
| Backdrop | Flat `#5E7057` field, flat `#31343A` runway | Gradient ground (`#77875F → #57684E`) and asphalt (`#3B3F45 → #2A2D32`), SE runway edge brighter (one light direction), apron contact-shadow bands + concrete joint lines |
| Framing | Uniform dim overlay only | Dim overlay **plus radial vignette** (transparent centre → 38% edges) for focus falloff |
| Headings | Tracked uppercase everywhere | Sentence case (`Flights`, `Selected flight`, `Future features · M3 proposals`); tracking removed from HUD titles |
| Depth | One shadow filter on details panel | Two elevation tiers retained (E1 list/strip, E2 details) now over gradient surfaces with highlights — layered, not pasted |
| System docs | Flat colour list only | Token set + material/light/performance tables (§4–§5, `design_tokens.json`) |

Unchanged on purpose: layout, 8pt grid, 4-size/2-weight Barlow scale, tabular
numerals, one-accent + status-only colour, stroke icons, automatic M2 gate
assignment, plain player wording, M3-proposal labelling, locked coordinates
(Gate 1 east / Gate 2 west in the world, simply not printed on screen).

## 4. Techniques applied — and what each costs

| Technique | Where it appears now | Godot 4.8 Compatibility implementation route (Freebuff, later) | Expected cost |
| --- | --- | --- | --- |
| Filmic falloff gradients (ground, asphalt) | Backdrop vertical gradients | Vertex colours or one reused gradient texture on existing meshes/materials | **Negligible** — same draw calls, no extra pass. Watch gradient banding on Android; dither only if visible. |
| Radial vignette | Backdrop overlay | **Bake into the ground gradient texture** (recommended) — zero runtime cost. A single transparent full-screen quad is the fallback (1 overdraw layer; avoid if fill-rate is tight) | Negligible if baked; Low if quad |
| Panel surface gradient + top highlight | All HUD panels; sheet elevation demo | One cached 1×64 `GradientTexture2D` in a reusable `StyleBoxTexture`, shared by every panel | **Negligible** — one tiny texture, reused |
| Fading separators | Panel dividers (6 in HUD) | Same cached gradient texture rotated for strips, or shader-free thin `ColorRect` with alpha texture | **Negligible** |
| Authored contact shading (AO substitute) | Apron bottom shadow bands; panel drop shadows | Baked dark bands in materials/geometry; UI `StyleBox` shadow | **Negligible** — no SSAO pass (unsupported in Compatibility anyway) |
| Consistent light direction | Brighter SE runway edge, NW edge dimmer, shadows fall +y | Existing single `DirectionalLight3D` only; edge values authored in albedo | **Zero added** — no new lights |
| Material separation tokens | Tokens in §5 / JSON (roughness/metallic per surface) | Parameter changes on existing `StandardMaterial3D`s (`roughness`, `metallic`, `specular_mode`) | **Zero** — same shaders; values only |
| Glass without SSR | Token guidance: flat blue-grey glass + authored light top band | `StandardMaterial3D` transparency alpha ~0.85, low roughness for sky-ambient reflection only; **no** planar reflections | **Negligible** — one transparent material; keep transparent objects few and sorted |
| Controlled palette (no post grading) | Muted stops listed in JSON; no oversaturated greens/blues | Authored albedos only; environment tonemap left default | **Zero** — no post pass |
| Typography discipline | Sentence-case headings, tracking only on 11px sheet labels, tabular numerals | Existing Barlow theme font (OFL); `font_variant` tabular via font settings | **Zero** |

## 5. Explicitly avoided (performance / Compatibility)

Real-time planar reflections, volumetric fog, SSAO/SDFGI/SSR (Forward+-only),
glow/bloom pass, extra dynamic lights, high-resolution tiling textures,
per-object shader variation, heavy particles, and full-screen transparent
stacks. Normal maps: **not** adopted by default; justify only for the two
large flat surfaces (runway/apron) at ≤512px tiling **if** on-device contrast
testing shows authored joint lines are insufficient — cost then is one extra
texture sample on those two materials, still cheap, but it is a scene-owner
decision, not assumed here.

## 6. Refined tokens (summary — machine-readable copy in `design_tokens.json`)

- **Panels:** gradient `#272F36 → #1D2228`, radius 8, border `#394049`, top highlight white 7%, opacity 92% (E1) / 95% (E2), soft shadow per elevation tier.
- **Top bar:** gradient `#20262D → #171B1F`, 96% opacity.
- **Field:** ground `#77875F → #57684E`, asphalt `#3B3F45 → #2A2D32`, concrete `#8E9494` with joint `#7E8585` and contact shadow black 12%.
- **Type:** Barlow (SIL OFL), 24/600, 16/600, 13/400, 11/400; sentence-case headings; tabular numerals for time/money/codes.
- **Materials for later scene work:** concrete roughness .95/metal 0; asphalt .9/0;
  painted markings .6/0; glass .15/0 with alpha .85; metal trim .35/.85.
  One directional light (existing), ambient from sky as-is; no added lights.

## 7. Files in this refinement

- `assets/design/ui_m2_mockup.svg` — improved 1280×720 HUD (this branch)
- `assets/design/component_sheet.svg` — elevation demos updated to gradient surfaces
- `assets/design/design_tokens.json` — reusable tokens (palette/type/material/light/motion)
- `assets/design/comparison_before_after.png` — previous vs improved proof
- `docs/VISUAL_REFINEMENT_AUDIT.md` — this audit

## 8. Remaining limitations

- Mockups are authored 2D representations, not Godot renders; on-device
  appearance (banding, shadow softness, text rendering with the real Barlow
  font file) must be verified by Freebuff on Android hardware.
- Compatibility-renderer feature statements should be re-verified against the
  exact 4.8 build used for export before implementation.
- Backdrop detail (planes, buildings, vegetation) remains scene-owner work;
  this refinement intentionally supplies only grading/material/light direction.
- GitHub push from this sandbox still requires credentials (see final report);
  the branch is committed locally.
