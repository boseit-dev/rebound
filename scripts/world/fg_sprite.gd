class_name FgSprite
extends Sprite2D
## Foreground silhouette that scrolls faster than the playfield (parallax > 1) for depth.

var base := Vector2.ZERO
var factor := 1.25


func _process(_delta: float) -> void:
	var cam := get_viewport().get_camera_2d()
	if cam:
		# horizontal only: vertical parallax lifted pieces off the floor line into the playfield
		position = Vector2(base.x + (base.x - cam.get_screen_center_position().x) * (factor - 1.0), base.y)
