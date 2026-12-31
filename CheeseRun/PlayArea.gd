extends RefCounted

const KITCHEN := Rect2(-108,-132,216,264)
const FACTORY := Rect2(108,-10,62,58)
const DOOR_MIN := 12.0
const DOOR_MAX := 24.0

static func keep_inside(pos: Vector3, margin: float) -> Vector3:
	# At the shared doorway the wheel may straddle both floor slabs.
	if pos.z >= DOOR_MIN+margin and pos.z <= DOOR_MAX-margin:
		pos.x = clampf(pos.x,KITCHEN.position.x+margin,FACTORY.end.x-margin)
	else:
		var room := FACTORY if pos.x>KITCHEN.end.x else KITCHEN
		pos.x = clampf(pos.x,room.position.x+margin,room.end.x-margin)
		pos.z = clampf(pos.z,room.position.y+margin,room.end.y-margin)
	return pos
