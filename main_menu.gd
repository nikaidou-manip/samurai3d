extends Node2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass

# buat tombol start
func _on_start_pressed() -> void:
	get_tree().change_scene_to_file("res://main.tscn")

# buat tombol challenge (arena boss fight)
func _on_challenge_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/challenge.tscn")

# buat tombol setting
# func _on_settings_pressed() -> void:
	# get_tree().change_scene_to_file()

# buat tombol exit
func _on_exit_pressed() -> void:
	get_tree().quit()
