class_name RoomArt
extends Node2D

const ROOM := preload("res://assets/img/lab_room.png")
const FRAME_SIZE := Vector2(1280, 720)


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://assets/img/room-liquid.gdshader")
	material = shader_material


func set_mixture(amount: float, color: Color) -> void:
	(material as ShaderMaterial).set_shader_parameter("fill", amount / 100.0)
	(material as ShaderMaterial).set_shader_parameter("liquid_color", color)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, FRAME_SIZE), UITheme.ROOM_BG)
	draw_texture(ROOM, ((FRAME_SIZE - ROOM.get_size()) * 0.5).floor())
