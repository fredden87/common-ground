extends Node3D
## Entry point: starts a city. The main menu (3.8) takes this over later.

func _ready() -> void:
	GameSession.new_game()
	print("[CommonGround] main ready")
