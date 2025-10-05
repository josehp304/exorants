extends Node3D

@export var object_scenes: Array[PackedScene] = []  # assign 6 different object scenes

var current_object: Node3D = null
var is_placing := false
var current_rotation := 0.0
var selected_object_index := 0

func _input(event):
	# Cycle through objects with number keys 1-6 and start placing immediately
	if event is InputEventKey and event.pressed:
		if event.keycode >= KEY_1 and event.keycode <= KEY_6:
			var index = event.keycode - KEY_1
			if index < object_scenes.size():
				# Clean up current object before switching
				if is_placing and current_object:
					current_object.queue_free()
					current_object = null
					is_placing = false
				
				selected_object_index = index
				print("Selected object: ", selected_object_index + 1)
				start_placing_object()
	
	# Rotate object with "R" key
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		if is_placing and current_object:
			rotate_object()
	
	# Left-click to confirm placement
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_placing:
			place_object()
	
	# Right-click to cancel placement
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		if is_placing:
			cancel_placing()

func _process(delta):
	if is_placing and current_object:
		move_object_to_mouse()

func start_placing_object():
	if selected_object_index >= object_scenes.size():
		return
	
	current_object = object_scenes[selected_object_index].instantiate()
	get_tree().get_current_scene().add_child(current_object)
	is_placing = true
	current_rotation = 0.0
	current_object.rotation.y = current_rotation

func rotate_object():
	current_rotation += deg_to_rad(90)  # rotate 90 degrees
	if current_rotation >= deg_to_rad(360):
		current_rotation = 0.0
	current_object.rotation.y = current_rotation

func move_object_to_mouse():
	var camera = get_viewport().get_camera_3d()
	var mouse_pos = get_viewport().get_mouse_position()
	var from = camera.project_ray_origin(mouse_pos)
	var to = from + camera.project_ray_normal(mouse_pos) * 1000
	
	var space_state = get_world_3d().direct_space_state
	var query = PhysicsRayQueryParameters3D.create(from, to)
	query.collision_mask = 1  # optional mask for ground layer
	
	var result = space_state.intersect_ray(query)
	if result:
		current_object.global_position = result.position.snapped(Vector3(1, 1, 1))  # snap to grid (optional)

func place_object():
	is_placing = false
	current_object = null

func cancel_placing():
	if current_object:
		current_object.queue_free()
	is_placing = false
	current_object = null
	current_rotation = 0.0
