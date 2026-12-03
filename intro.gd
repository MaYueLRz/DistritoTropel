extends Control

func _ready():
	$VideoStreamPlayer.finished.connect(ir_al_menu)

func _input(event):
	if event.is_pressed():
		ir_al_menu()

func ir_al_menu():
	set_process_input(false)
	get_tree().change_scene_to_file("res://Pantalla de inicio del juego.tscn")
	
