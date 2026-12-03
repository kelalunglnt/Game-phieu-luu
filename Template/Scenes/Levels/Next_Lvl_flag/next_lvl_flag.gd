extends Area2D


@export var next_scene: PackedScene


func load_next_scene():

    if next_scene != null:
        SceneTransitions.Scene_Change(next_scene)



func _on_body_entered(body: Node2D):

    if body.is_in_group("Player"):
        load_next_scene()












