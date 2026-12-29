extends PanelContainer
## Pill badge with a status tint. Colour never carries meaning alone:
## always pair the badge with its text label (set_status does both).

enum Kind { OK, WARN, BAD, INFO, LOCKED }

const KIND_COLORS: Dictionary = {
	Kind.OK: Color(0.2745, 0.7255, 0.4118),
	Kind.WARN: Color(0.9098, 0.6314, 0.2353),
	Kind.BAD: Color(0.8784, 0.3569, 0.3412),
	Kind.INFO: Color(0.3725, 0.6275, 0.9255),
	Kind.LOCKED: Color(0.5059, 0.5804, 0.702),
}

@onready var _label: Label = $Label

func set_status(text: String, kind: int = Kind.INFO) -> void:
	_label.text = text
	var col: Color = KIND_COLORS.get(kind, KIND_COLORS[Kind.INFO])
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.1059, 0.1647, 0.2784, 1.0)
	sb.border_color = col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 6.0
	add_theme_stylebox_override("panel", sb)
	_label.add_theme_color_override("font_color", col)

func clear_status() -> void:
	set_status("", Kind.INFO)
