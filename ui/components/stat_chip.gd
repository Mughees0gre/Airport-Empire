extends PanelContainer
## Small display chip: optional icon glyph + field label + tabular-style value.
## Data fields follow docs/WORLD_DATA_API.md (AirportState): the integrator
## passes already-formatted values; money values should use the gold token.

@onready var _icon: Label = $HBox/Icon
@onready var _label: Label = $HBox/FieldLabel
@onready var _value: Label = $HBox/Value

func set_data(field_label: String, value_text: String, icon_text: String = "", value_color: Color = Color.WHITE) -> void:
	if icon_text.is_empty():
		_icon.visible = false
	else:
		_icon.text = icon_text
		_icon.visible = true
	_label.text = field_label
	_value.text = value_text
	_value.add_theme_color_override("font_color", value_color)

func set_value(value_text: String) -> void:
	_value.text = value_text

func set_value_color(c: Color) -> void:
	_value.add_theme_color_override("font_color", c)
