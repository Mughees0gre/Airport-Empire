extends Button
## Standard action button. Normal/hover/pressed/disabled/focus styles come
## from res://ui/theme/ui_theme.tres. Minimum height 48 (touch target).

func _ready() -> void:
	if custom_minimum_size.y < 48.0:
		custom_minimum_size.y = 48.0

func set_action_text(t: String) -> void:
	text = t
