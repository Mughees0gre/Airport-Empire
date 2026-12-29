# Airport Empire — UI package (`ui/`)

Godot 4.8 target (GDScript, Compatibility renderer, Android-first landscape).
Presentation only: **no gameplay or economy logic lives here.** The HUD reads
plain Dictionaries whose keys mirror `docs/WORLD_DATA_API.md`
(branch `arena/e6694a68-airport-empire`, Arena AI 3) and emits signals; the
integrator owns all state changes.

## Layout of this folder

```
ui/
  theme/ui_theme.tres          The Theme resource (one file, all tokens)
  hud.tscn / hud.gd            Gameplay HUD (top bar, flight list, gates, bottom bar)
  components/
    top_bar.tscn/.gd           Money / Passengers / Flights chips + pause button
    stat_chip.tscn/.gd         Label + value chip (gold money variant)
    status_badge.tscn/.gd      Tinted status pill (ok/warn/bad/info/locked)
    flight_row.tscn/.gd        One flight in the operations list (tap to select)
    ui_progress_bar.tscn/.gd   Caption + tintable progress bar
    ui_panel.tscn/.gd          Titled panel with a content container
    ui_button.tscn/.gd         Standard button (>=48px, theme states)
    confirm_dialog.tscn/.gd    Modal confirm/cancel
    land_purchase_panel.tscn/.gd  Parcel purchase panel (4 display states)
  demo/ui_demo.tscn/.gd        Demo scene: state switcher + sample data
  tools/                       Headless checkers (dev only, not in main scene)
  screenshots/                 Captured renders at 1280x720 and 2400x1080
```

World note (from the current brief): terminal near origin, airside +Z,
landside −Z, runway along X, first target = terminal, two stands, apron,
landscaping. The HUD is screen-space and does not depend on world axes; the
centre of the screen is left clear for the 3D airport (HUD root
`mouse_filter = IGNORE`, centre Control ignores input and shows only the
faint placeholder label "Airport", which the integrator may delete).

## Theme tokens (`ui/theme/ui_theme.tres`)

Dark navy surfaces, white text, blue actions, gold money, green/amber/red
status. Apply by assigning the theme to a root Control (HUD and every
component already do), or `control.theme = preload("res://ui/theme/ui_theme.tres")`.

| Token | Value | Used for |
|---|---|---|
| Panel bg | `#131E33` | PanelContainer panels |
| Panel border | `#2B3C63` (1px, radius 10) | Panel edge definition |
| Inset bg / border | `#0D1526` / `#233354` | Panel, list rows, inputs |
| Raised bg | `#1B2A47` | Chips, selected rows |
| Button normal | `#1D2C4E` on `#33507F` | Default action |
| Button hover | `#24406E` on `#3E639C` | PC hover |
| Button pressed | `#2F7DE1` on `#5FA0EC` | Action blue (clear pressed state) |
| Button disabled | `#182338`, text `#8194B3` | Unavailable actions |
| Button focus | 2px `#7FB2F0` outline | Keyboard/gamepad focus |
| Action blue | `#2F7DE1` | Progress fills, accents |
| Gold | `#F2C14E` | **Money values only** |
| Status green/amber/red | `#46B968` / `#E8A13C` / `#E05B57` | Badges, dots, progress tints |
| Text / muted | `#F4F7FC` / `#9FB0CC` | Labels |

Type: theme `default_font_size = 16`; Button 16, Label 15, ProgressBar 13,
OptionButton/LineEdit 15. No font file is bundled (repo ships none) — the
theme uses the engine default font; drop a licensed `.ttf` in and set
`default_font` on the theme to swap everywhere.
Spacing: container separation 8 (H/V/Grid), MarginContainer 16/12,
PanelContainer content margins 16/12, buttons 14/8, radii panel 10 /
controls 8 / chips 12. Touch targets: buttons enforce ≥48px height in code.

## Data contract (what the integrator feeds)

### AirportState fields (WORLD_DATA_API §3) → HUD

| Field | Type | HUD use |
|---|---|---|
| `airport_name` | String | Top bar title |
| `balance` | int | Money chip (gold, thousands separators) |
| `passenger_count` | int | Passengers chip |
| `active_flights` | int | Flights chip |
| `total_income`, `total_expenses` | int | Not shown in HUD v1 (available) |
| `expansion_level` | int | Not shown in HUD v1 (available) |
| `gates` | Array[GateState] | Gate list + summary (see below) |
| `runways` | Array[RunwayState] | Not shown in HUD v1 (available) |

`hud.set_state_dict(state.to_dictionary())` reads the top-bar fields and
`gates`. Gate entries consumed (`GateState` fields):
`gate_index:int`, `status:String` (**pass `status_label()` text**, e.g.
"Occupied"), `flight_id:String` (may be `""`), `aircraft_type:String`.
If a `gate_summary` dict `{total, free, occupied}` is present it is used
verbatim; otherwise the HUD counts free/occupied from the gates array.

### Flights list (HUD-defined mapping — the sim pushes, UI displays)

`hud.set_flights(Array[Dictionary])` with keys:
`flight_id:String`, `aircraft_type:String`, `route:String`,
`status_label:String`, `status_kind:String` (`ok|warn|bad|info|locked`),
`gate_label:String`. `hud.set_selected_flight(Dictionary)` accepts the same
keys plus optional `turnaround_pct:float` (0–100, drives the amber progress
bar in the gate panel).

### Land panel (`LandPurchasePanel.set_parcel_view`)

Consumes a `LandRegistry.parcel_view(id, balance)` dictionary (API §5.1):
`id:StringName`, `display_name`, `description`, `development_label`,
`purchase_price:int`, `ownership_label`, `is_owned:bool`, `is_locked:bool`,
`requirements_met:bool`, `requirements_summary:String`, `blocked_label:String`,
`can_request_purchase:bool`, `balance_known:bool`, `available_funds:int`,
`can_afford:bool`. Display state derives as: owned → OWNED; else locked or
requirements unmet → LOCKED; else balance known and insufficient →
INSUFFICIENT ("Not enough money"); else affordable → Buy enabled.
Unknown-balance views (`balance_known=false`, pass `available_funds=-1`)
never claim "cannot afford".

## Signals inventory

Emitted by this package:

| Signal | From | Args | Meaning |
|---|---|---|---|
| `flight_selected` | `hud.gd` | `flight_id: StringName` | Flight row tapped; HUD already updated its detail block |
| `land_requested` | `hud.gd` | — | Bottom-bar "Land" button |
| `pause_requested` | `hud.gd` | — | Top-bar pause button (component-internal, re-emitted) |
| `selected` | `flight_row.gd` | `flight_id: StringName` | Row tapped / `ui_accept` |
| `purchase_requested` | `land_purchase_panel.gd` | `parcel_id: StringName` | Buy pressed **and** confirm dialog accepted |
| `confirmed` / `cancelled` | `confirm_dialog.gd` | — | Dialog result (dialog hides itself) |

Connect these (owned by the world/economy layer, API §3/§5.2):
`AirportState.changed`, `financials_changed(balance,total_income,total_expenses)`,
`flights_changed(active_flights,passenger_count)`,
`land_changed(owned,locked,expansion_level)`, `expansion_level_changed(level)`,
`gate_changed(index,status)`, `runway_changed(index,status)`;
`LandRegistry.parcel_added(id)`, `ownership_changed(id,ownership)`,
`parcel_purchased(id,price)`, `purchase_rejected(id,code,message)`,
`expansion_level_changed(level)`.

Suggested wiring (integrator side):

```gdscript
var world = SampleAirport.build_world()   # scripts/world on Arena 3's branch
world.state.changed.connect(func() -> void:
	hud.set_state_dict(world.state.to_dictionary()))
land_panel.purchase_requested.connect(func(id: StringName) -> void:
	var code := world.request_purchase(id)  # economy validator owns the money
	if code != LandRegistry.PurchaseResult.OK:
		land_panel.set_parcel_view(world.parcel_view(id, world.state.balance)))
```

The UI never writes `balance` or ownership. Money moves only inside the
economy validator (API §6.1); refresh the panel from a fresh `parcel_view`.

## Scaling & layout

Anchors + containers only (no fixed positions). Project stretch is
`canvas_items` + `expand` from the engine-default 1152×648 base, so wider
windows grow the centre (verified: logical centre 476px at 1280×720 →
764px at 2400×1080). Flight and gate panels collapse to a 64px rail
(`set_flight_panel_collapsed(bool)` / `set_gate_panel_collapsed(bool)`, also
via their Hide buttons and the bottom bar). Minimum touch target 48px.

## Verification (what was actually run)

Run in this sandbox with **Godot 4.5.1-stable** (headless + Xvfb/OpenGL3) —
a 4.8 binary was not obtainable here, so **behaviour on Godot 4.8 exactly,
and on Android hardware, is NOT VERIFIED**. All resources use plain
format-3 scenes/themes with no 4.8-only APIs, but re-run the tools below on
4.8 before shipping.

```bash
godot --headless --path . --script res://ui/tools/check_resources.gd -- res://ui/theme/ui_theme.tres
godot --headless --path . --script res://ui/tools/smoke_components.gd   # 8 components instantiate + APIs
godot --headless --path . --script res://ui/tools/smoke_hud.gd          # sample state -> panels/centre rects
godot --headless --path . --script res://ui/tools/smoke_land.gd         # 4 land states + buy flow
godot --headless --path . --script res://ui/tools/smoke_demo.gd         # demo state switching + mock purchase
xvfb-run -a godot --path . --resolution 1280x720  --script res://ui/tools/layout_check.gd -- 1280x720   # 15 PASS
xvfb-run -a godot --path . --resolution 2400x1080 --script res://ui/tools/layout_check.gd -- 2400x1080  # 15 PASS
xvfb-run -a godot --path . --resolution 1280x720  --script res://ui/tools/capture.gd -- res://ui/demo/ui_demo.tscn ui/screenshots/demo_1280x720.png
```

A harmless `ERR_CANT_OPEN` audio warning appears under Xvfb (no audio
device in sandbox); it does not affect UI rendering. Known cosmetic: the
flight list's scrollbar can show while content just fits (ScrollContainer
auto mode) — functional, unfixed.

## Choices made (overnight log)

1. **Dark navy per this brief** supersedes the earlier charcoal/steel-blue
   SVG mockups in `assets/design/` (kept as history; this `ui/` package is
   the implementation-facing design).
2. **No `class_name`s** — components are referenced by `preload` paths so
   scenes load headlessly without editor class-cache registration.
3. **Flight row is two lines** (code/aircraft/gate over route/status):
   a one-line row forced the 1280px panel to ~570px; two-line holds 340px
   and keeps the centre clear (found via render, not guessed).
4. **Demo "Low funds" simulates a 5,000-credit wallet** via
   `funds_override`, so the insufficient state shows without draining the
   HUD mock balance (24,500 sample from WORLD_DATA_API).
5. **Confirm dialog is parented inside the land panel** (covers the panel);
   reparent to the viewport root if a full-screen modal is wanted.
6. **Gold is money-only**; blue is the sole action accent; panel collapse
   uses "Hide" / ">" / "<" text buttons (no icon font dependency).
7. Centre placeholder label "Airport" exists so the clear centre reads in
   the demo; delete it when the 3D view is behind the HUD.
