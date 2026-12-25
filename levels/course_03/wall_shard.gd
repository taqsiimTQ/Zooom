@tool
extends StaticBody3D
## One fixed piece of the cracked wall.

const Builder = preload("res://levels/course_03/shard_builder.gd")

@export var polygon: PackedVector2Array
@export var thickness := 1.0
@export var face_material: Material
@export var edge_material: Material

func _ready() -> void:
	Builder.build(self, polygon, thickness, face_material, edge_material)
