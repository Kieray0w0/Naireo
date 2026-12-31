extends CharacterBody3D

var edge := CylinderShape3D.new()

func _ready() -> void:
	collision_layer = 4
	collision_mask = 3
	floor_snap_length = 0.22
	var hit := CollisionShape3D.new()
	hit.rotation.x = PI/2
	hit.shape = edge
	add_child(hit)

func resize(radius: float, half_depth: float) -> void:
	global_position.y += radius-edge.radius
	edge.radius = radius
	edge.height = half_depth*2

func _physics_process(dt: float) -> void:
	velocity = Vector3.DOWN * (maxf(0,-velocity.y)+19*dt)
	move_and_slide()
