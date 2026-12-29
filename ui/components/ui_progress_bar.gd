extends VBoxContainer
## Labelled progress bar with a tintable fill (status colours stay on the
## fill, the value text stays in the caption — never colour alone).

const DEFAULT_TINT: Color = Color(0.1843, 0.4902, 0.8824)

@onready var _caption: Label = $Caption
@onready var _bar: ProgressBar = $Bar

func set_progress(pct: float, tint: Color = DEFAULT_TINT, caption: String = "") -> void:
	_bar.value = clampf(pct, 0.0, 100.0)
	var sb := _bar.get_theme_stylebox("fill").duplicate() as StyleBoxFlat
	if sb != null:
		sb.bg_color = tint
		_bar.add_theme_stylebox_override("fill", sb)
	_caption.text = caption
	_caption.visible = not caption.is_empty()

func get_value() -> float:
	return _bar.value
