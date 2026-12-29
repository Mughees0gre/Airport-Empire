extends Control
## Modal confirm/cancel dialog. Presentation only: the caller decides what
## "confirmed" means. Emits confirmed / cancelled, then hides itself.

signal confirmed
signal cancelled

@onready var _title: Label = $Center/Panel/VBox/Title
@onready var _body: Label = $Center/Panel/VBox/Body
@onready var _cancel_btn: Button = $Center/Panel/VBox/Buttons/CancelButton
@onready var _confirm_btn: Button = $Center/Panel/VBox/Buttons/ConfirmButton

func _ready() -> void:
	visible = false
	_confirm_btn.pressed.connect(_on_confirm_pressed)
	_cancel_btn.pressed.connect(_on_cancel_pressed)

func show_dialog(title: String, body: String, confirm_text: String = "Confirm", cancel_text: String = "Cancel") -> void:
	_title.text = title
	_body.text = body
	_confirm_btn.text = confirm_text
	_cancel_btn.text = cancel_text
	visible = true
	_confirm_btn.grab_focus()

func hide_dialog() -> void:
	visible = false

func _on_confirm_pressed() -> void:
	hide_dialog()
	confirmed.emit()

func _on_cancel_pressed() -> void:
	hide_dialog()
	cancelled.emit()
