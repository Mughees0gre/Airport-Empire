# M3 Economy Module — API and Integration Notes

**Author:** Arena AI 3 (economy prototype)
**Status:** standalone prototype, **not integrated** into M2 or any scene
**Branch:** `arena/e6694a68-airport-empire` (session branch; see "Branch" below)
**Engine:** Godot 4.8, GDScript, no renderer dependencies

---

## 1. What this module is

A self-contained airport economy: balance, income, operating expenses, gate
unlocks and upgrades. It has **no dependency on M2**: it never imports a scene,
a node, `AirportFlightManager` or `ReservationManager`. Callers report events to
it and it decides whether money may move.

```
scripts/economy/
  economy_config.gd    EconomyConfig   (Resource)  all tunable values
  economy_upgrade.gd   EconomyUpgrade  (RefCounted) one upgrade + level maths
  economy_manager.gd   EconomyManager  (RefCounted) balance, transactions, gates, upgrades
  economy_demo.gd      runnable walkthrough, no scene required
data/economy/
  default_economy.tres               the same defaults as a tunable Resource
tests/
  test_economy_manager.gd            headless suite
docs/
  M3_ECONOMY_API.md                  this file
```

No existing file was modified. `project.godot`, scenes, `scripts/m2/`,
`scripts/simulation/`, `ARCHITECTURE.md` and the existing tests are untouched.

---

## 2. Quick start

```gdscript
var config := EconomyConfig.new()          # code defaults
# or, identical values, editable in the inspector:
# var config: EconomyConfig = load("res://data/economy/default_economy.tres")
var economy := EconomyManager.new(config)
economy.install_default_upgrades()

# a flight finished its service
economy.award_flight_income(&"FL001", &"small")     # returns Result.OK
economy.charge_flight_expenses(&"FL001")            # 4 cost categories, atomic

# player actions
if economy.unlock_gate(1) != EconomyManager.Result.OK:
    pass                                            # show "not enough money"
economy.buy_upgrade(&"crew_training")

print(economy.balance())
```

Run the demonstration:

```bash
godot --headless --path . --script scripts/economy/economy_demo.gd
```

Run the tests:

```bash
godot --headless --path . --script tests/test_economy_manager.gd
```

Both scripts are `extends SceneTree` and exit with code 0 on success / 1 on
failure (the demo always exits 0).

---

## 3. Money rules

- **Credits are whole numbers (`int`).** No floating-point balances, no rounding
  drift. `MAX_BALANCE = 2147483647`.
- **Every mutating call returns `EconomyManager.Result`** (an `int` enum). Only
  `OK` means something changed.
- **Failures change nothing**: no balance move, no history entry, no success
  signal. They emit `transaction_rejected(code, amount, label)` instead.
- **References make transactions idempotent.** A transaction carrying a
  reference can only be applied once per reason. `award_flight_income(&"FL001")`
  therefore cannot pay the same flight twice, and `charge_flight_expenses()`
  cannot charge it twice.
- **Purchases are not idempotent by reference but by state**: a gate cannot be
  bought twice (`ALREADY_OWNED`), an upgrade stops at `MAX_LEVEL`.
- **Atomic bundles**: `charge_flight_expenses()` pre-checks all four categories
  and either charges all of them or none.

---

## 4. `EconomyConfig` (Resource)

All financial values live here. Change these, not code.

| Property | Default | Meaning |
|---|---|---|
| `starting_balance` | 600 | credits the airport starts with |
| `default_flight_income` | 120 | income for an unlisted aircraft type |
| `flight_income_by_type` | `{"small": 120, "medium": 220}` | income per aircraft type (String keys) |
| `operating_cost` | 20 | per-flight airport operating cost |
| `staff_cost` | 15 | per-flight staff cost |
| `servicing_cost` | 10 | per-flight aircraft servicing |
| `maintenance_cost` | 5 | per-flight infrastructure maintenance |
| `initial_gate_count` | 1 | gates owned before any purchase |
| `gate_count` | 3 | total gates the economy knows about |
| `gate_unlock_costs` | `[0, 800, 1400]` | price per gate index (owned gates ignored) |
| `default_upgrades` | see file | `crew_training`, `shop_lease` definitions |
| `max_history_entries` | 0 | history cap, 0 = unlimited |

Helpers: `flight_income_for(aircraft_type)`, `gate_unlock_cost(index)`,
`total_flight_expenses()`.

Defaults are **placeholders for the first balancing pass**, not final economy
values.

---

## 5. `EconomyManager` API

### Income

| Method | Returns | Notes |
|---|---|---|
| `award_flight_income(flight_id, aircraft_type := &"")` | `Result` | amount from config; idempotent per flight id |
| `add_income(amount, reason, reference := &"")` | `Result` | generic earning; reference dedupes |
| `income_received(amount, reason, reference)` | signal | after the balance moved |

### Expenses

| Method | Returns | Notes |
|---|---|---|
| `charge_expense(amount, reason, reference := &"")` | `Result` | generic operating cost |
| `charge_flight_expenses(flight_id)` | `Result` | four configured categories, atomic, idempotent |
| `expense_charged(amount, reason, reference)` | signal | one per category |

### Gates

| Method | Returns | Notes |
|---|---|---|
| `unlock_gate(gate_index)` | `Result` | `ALREADY_OWNED`, `INSUFFICIENT_FUNDS`, `UNKNOWN_GATE` |
| `is_gate_owned(index)` / `owned_gate_count()` / `owned_gate_indices()` | `bool` / `int` / `Array[int]` | ownership state |
| `gate_unlock_cost(index)` | `int` | `-1` for an unknown gate |
| `gate_count()` | `int` | from config |
| `gate_unlocked(index, cost, balance)` | signal | after purchase |

### Upgrades

| Method | Returns | Notes |
|---|---|---|
| `register_upgrade(id, display_name, base_cost, max_level, effect_per_level, cost_growth := 1.5)` | `Result` | custom upgrades |
| `install_default_upgrades()` | `int` | installs from `EconomyConfig.default_upgrades`, returns count |
| `buy_upgrade(id)` | `Result` | `MAX_LEVEL`, `INSUFFICIENT_FUNDS`, `UNKNOWN_UPGRADE` |
| `upgrade_level(id)` / `upgrade_effect(id)` / `upgrade_next_cost(id)` / `upgrade_max_level(id)` / `upgrade_is_maxed(id)` / `upgrade_display_name(id)` | mixed | `-1` for unknown ids |
| `upgrade_ids()` / `upgrade_snapshot()` | `Array` | registration order, plain dictionaries |
| `upgrade_purchased(id, level, cost, balance)` | signal | after purchase |

Cost of the next level = `round(base_cost * cost_growth ^ level)`, minimum 1.
`effect_per_level` is **game-defined**: the economy only multiplies it by the
level. `crew_training` (3 levels, +5 effect each) and `shop_lease`
(2 levels, +25 each) are placeholders to prove the framework, not balance
decisions.

### Queries and signals

| Method | Returns |
|---|---|
| `balance()`, `starting_balance()` | `int` |
| `total_income()` | `int` |
| `total_expenses()` | `int` (operating + purchases) |
| `total_operating_expenses()`, `total_purchases()` | `int` |
| `net()` | `int` income − expenses |
| `can_afford(amount)` | `bool` |
| `transaction_count()`, `history()`, `recent_transactions(count)` | history |
| `has_reference(reason, reference)` | `bool` |
| `snapshot()` | `Dictionary` for debug / future saving |
| `EconomyManager.result_to_string(code)` | `String` (static) |

Signals: `balance_changed(new_balance, delta, reason)`,
`income_received(amount, reason, reference)`,
`expense_charged(amount, reason, reference)`,
`gate_unlocked(gate_index, cost, balance)`,
`upgrade_purchased(upgrade_id, level, cost, balance)`,
`transaction_rejected(code, amount, label)`.

`balance_changed` fires for income, expenses **and** purchases, so a HUD only
needs that one signal to stay correct.

### Result codes

`OK`, `INVALID_AMOUNT`, `AMOUNT_TOO_LARGE`, `INVALID_REASON`,
`INVALID_REFERENCE`, `INSUFFICIENT_FUNDS`, `DUPLICATE_TRANSACTION`,
`UNKNOWN_GATE`, `ALREADY_OWNED`, `UNKNOWN_UPGRADE`, `MAX_LEVEL`,
`INVALID_CONFIG`.

### Transaction history

Each entry is a copy of:

```gdscript
{
  "sequence": 7,             # monotonic, survives the history cap
  "type": "income",          # income | expense | gate_unlock | upgrade
  "amount": 120,             # magnitude, always positive
  "signed_amount": 120,      # + income, - spending
  "reason": "flight_income",
  "reference": "flight:FL001",
  "balance_before": 600,
  "balance_after": 720,
}
```

Invariant: `balance == starting_balance + total_income() - total_expenses()`,
and every entry's `balance_after` chains into the next `balance_before`.

---

## 6. Integration recipe for Freebuff (not done here)

The module is intentionally not connected to M2. When the owner approves
integration:

1. **Create one instance** where the airport simulation is created, e.g. in
   `AirportFlightManager._ready()` next to `manager = ReservationManager.new(...)`:
   `economy = EconomyManager.new(EconomyConfig.new())` (or a tuned `.tres`).
2. **Pay on completion.** In `_on_path_finished()`, `Step.TAKEOFF` branch, after
   `flight.state = State.DEPARTED`, call
   `economy.award_flight_income(flight_id, aircraft_type)`. The reference makes a
   double call harmless even if the signal fires twice.
3. **Charge at service time.** When a flight enters `TURNAROUND` (or at the same
   `TAKEOFF` completion, whichever the design prefers), call
   `economy.charge_flight_expenses(flight_id)`. It is atomic and idempotent.
4. **Gate unlocks.** Replace any placeholder gate ownership with
   `economy.is_gate_owned(index)`; the UI calls `economy.unlock_gate(index)` and
   shows `result_to_string()` on failure. Note M2 currently assumes 2 gates while
   `ReservationManager` is constructed with a fixed gate count — those two must be
   reconciled by whoever owns the production integration, not by this module.
5. **HUD.** Connect `balance_changed` only; derive everything else from queries.
6. **Upgrade effects** stay in the consuming system: read
   `economy.upgrade_effect(&"crew_training")` and apply it (e.g. reduce turnaround
   seconds). The economy does not touch gameplay values.

---

## 7. Testing

`tests/test_economy_manager.gd` — 18 cases, covering: initial balance, income,
income by type, duplicate income, generic expense, the per-flight bundle, bundle
atomicity, gate purchase, gate failures (owned/insufficient/unknown), upgrades,
max level, upgrade failures, invalid amounts and overflow, invalid
reasons/references, history accuracy, history cap, and a 400-step randomized
balance-consistency run. Expected values are derived from `EconomyConfig`, never
hardcoded.

```bash
godot --headless --path . --script tests/test_economy_manager.gd
```

Exit code 0 / 1. **Execution status:** the suite was written and statically
checked (`gdparse`/`gdlint` clean) and its expected numbers were cross-checked
against a line-by-line model of the rules, but **it has not been executed in
Godot** — no engine binary was obtainable in the development sandbox. See the
assignment report for the exact reason.

---

## 8. Limitations

- **No persistence loader.** `snapshot()` exists for debugging; there is no
  `from_dict()` and no save format yet (M3 save/load is a separate decision).
- **No time-based costs.** Costs are per event; rent/salary over time needs a
  clock owner (M4 scheduling).
- **No locked-gate vs unowned-gate distinction.** The economy knows ownership
  only; visibility rules belong to progression/UI.
- **Upgrade effects are inert data.** No gameplay system consumes them yet.
- **Single currency**, no loans, taxes, loans or price variation.
- **History is in memory only** and capped only when configured.
- `data/economy/default_economy.tres` mirrors the code defaults; it was written by
  hand and **not loaded in a Godot editor** (no engine was available in the
  development sandbox), so treat `EconomyConfig.new()` as the verified path.
- The **branch name** is `arena/e6694a68-airport-empire`, not `arena/m3-economy`:
  the session is pinned to one branch and cannot create another. Content is
  standalone and can be cherry-picked to any branch.
