extends Node

var sur_arcade := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sur_arcade = is_on_arcade()
	if sur_arcade:
		_adapter_controles()


func _process(_delta: float) -> void:
	manage_end_game()


func is_on_arcade() -> bool:
	return OS.get_executable_path().to_lower().contains("/home/prof/")

func manage_end_game() -> void:
	if is_on_arcade():
		if Input.is_action_pressed("hotkey") and Input.is_action_pressed("quit"):
			get_tree().quit()
	else:
		if Input.is_action_pressed("hotkey") and Input.is_action_just_pressed("quit"):
			get_tree().quit()

func _adapter_controles() -> void:
	var bouton_a := InputEventJoypadButton.new()
	bouton_a.device = -1
	bouton_a.button_index = JOY_BUTTON_Y
	if not InputMap.action_has_event(&"tir", bouton_a):
		InputMap.action_add_event(&"tir", bouton_a)

	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
