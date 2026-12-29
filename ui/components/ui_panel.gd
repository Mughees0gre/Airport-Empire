extends PanelContainer
## Titled panel. Add integrator controls into get_content().

@onready var _title: Label = $Layout/Title
@onready var _content: VBoxContainer = $Layout/Content

func set_title(t: String) -> void:
	_title.text = t
	_title.visible = not t.is_empty()

func get_content() -> Container:
	return _content
