extends PanelContainer
## Land purchase panel. Presentation only — it never touches money or
## ownership. Feed it LandRegistry.parcel_view(id, balance) dictionaries
## (docs/WORLD_DATA_API.md §5.1) via set_parcel_view(); on Buy + confirm it
## emits purchase_requested(parcel_id) and the integrator calls
## registry.request_purchase(parcel_id).
##
## Display states: AFFORDABLE (buy enabled), INSUFFICIENT (known balance
## too low), LOCKED (locked parcel or unmet requirements), OWNED.

signal purchase_requested(parcel_id: StringName)

enum State { AFFORDABLE, INSUFFICIENT, LOCKED, OWNED }

const GOLD: Color = Color(0.949, 0.7569, 0.3059)
const AMBER: Color = Color(0.9098, 0.6314, 0.2353)
const GREEN: Color = Color(0.2745, 0.7255, 0.4118)
const MUTED: Color = Color(0.624, 0.690, 0.800)

var _parcel_id: StringName = &""
var _price: int = 0
var _available_funds: int = -1
var _state: int = State.LOCKED

@onready var _title: Label = %Title
@onready var _badge: PanelContainer = %StatusBadge
@onready var _dev_label: Label = %DevLabel
@onready var _desc: Label = %Desc
@onready var _price_value: Label = %PriceValue
@onready var _funds_label: Label = %FundsLabel
@onready var _reason_label: Label = %ReasonLabel
@onready var _progress: VBoxContainer = %FundsProgress
@onready var _buy_btn: Button = %BuyButton
@onready var _dialog: Control = %ConfirmDialog

func _ready() -> void:
	_buy_btn.pressed.connect(_on_buy_pressed)
	_dialog.connect("confirmed", _on_dialog_confirmed)

func get_state() -> int:
	return _state

func set_parcel_view(view: Dictionary) -> void:
	_parcel_id = StringName(String(view.get("id", "")))
	_price = int(view.get("purchase_price", 0))
	_available_funds = int(view.get("available_funds", -1)) if bool(view.get("balance_known", false)) else -1
	_title.text = String(view.get("display_name", "Land parcel"))
	_dev_label.text = String(view.get("development_label", ""))
	_desc.text = String(view.get("description", ""))
	_price_value.text = _fmt(_price) + " credits" if _price > 0 else "Included"
	_state = _derive_state(view)
	_apply_state(view)

func _derive_state(view: Dictionary) -> int:
	if bool(view.get("is_owned", false)):
		return State.OWNED
	if bool(view.get("is_locked", false)) or not bool(view.get("requirements_met", true)):
		return State.LOCKED
	if bool(view.get("balance_known", false)) and not bool(view.get("can_afford", true)):
		return State.INSUFFICIENT
	if bool(view.get("can_request_purchase", false)):
		return State.AFFORDABLE
	return State.LOCKED

func _apply_state(view: Dictionary) -> void:
	var ownership_label: String = String(view.get("ownership_label", ""))
	match _state:
		State.AFFORDABLE:
			_badge.call("set_status", ownership_label if not ownership_label.is_empty() else "Available", 3)
			_buy_btn.disabled = false
			_buy_btn.text = "Buy — %s credits" % _fmt(_price)
			_reason_label.text = ""
		State.INSUFFICIENT:
			_badge.call("set_status", "Not enough money", 1)
			_buy_btn.disabled = true
			_buy_btn.text = "Not enough money"
			_reason_label.text = "You have %s of %s credits." % [_fmt(_available_funds), _fmt(_price)]
		State.LOCKED:
			_badge.call("set_status", ownership_label if not ownership_label.is_empty() else "Locked", 4)
			_buy_btn.disabled = true
			_buy_btn.text = "Locked"
			var reason: String = String(view.get("requirements_summary", ""))
			if reason.is_empty():
				reason = String(view.get("blocked_label", ""))
			_reason_label.text = reason
		State.OWNED:
			_badge.call("set_status", "Owned", 0)
			_buy_btn.disabled = true
			_buy_btn.text = "Owned"
			_reason_label.text = ""
	_reason_label.visible = not _reason_label.text.is_empty()
	var show_funds: bool = _available_funds >= 0 and _state != State.OWNED
	_funds_label.visible = show_funds
	if show_funds:
		_funds_label.text = "You have %s credits" % _fmt(_available_funds)
		_funds_label.add_theme_color_override("font_color", GREEN if _state == State.AFFORDABLE else AMBER)
	_progress.visible = show_funds and _price > 0
	if _progress.visible:
		var pct: float = clampf(float(_available_funds) * 100.0 / float(_price), 0.0, 100.0)
		_progress.call("set_progress", pct, GREEN if _state == State.AFFORDABLE else AMBER, "")

func _on_buy_pressed() -> void:
	if _state != State.AFFORDABLE:
		return
	var body := "%s — %s credits." % [_title.text, _fmt(_price)]
	if _available_funds >= 0:
		body += " Balance after: %s credits." % _fmt(_available_funds - _price)
	_dialog.call("show_dialog", "Buy this land?", body, "Buy", "Cancel")

func _on_dialog_confirmed() -> void:
	purchase_requested.emit(_parcel_id)

static func _fmt(n: int) -> String:
	var neg := n < 0
	var s := str(absi(n))
	var out := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		out = s[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "," + out
	return ("-" if neg else "") + out
