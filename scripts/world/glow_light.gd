class_name GlowLight
extends Sprite2D
## Cheap stand-in for PointLight2D: an additive glow sprite drawn behind its owner.
## Real 2D lights redraw every item they touch in the Compatibility renderer, which
## dropped the web build to about 1 fps on the painted city.

const STRENGTH := 0.45 # an additive glow reads stronger than a light, which only scales lit colours

var color := Color.WHITE:
	set(v):
		color = v
		_apply()
var energy := 1.0:
	set(v):
		energy = v
		_apply()


func _init() -> void:
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = m
	show_behind_parent = true


func _apply() -> void:
	var k := energy * STRENGTH
	modulate = Color(color.r * k, color.g * k, color.b * k, 1.0)
