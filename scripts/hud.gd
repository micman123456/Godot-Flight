extends Control

@export var aircraft : Aircraft
@export var camera : Camera3D

@onready var lv_label = $VBoxContainer/lv
@onready var lift_label = $VBoxContainer/lift
@onready var lift_yaw_label = $VBoxContainer/lift_yaw
@onready var drag_label = $VBoxContainer/drag
@onready var drag_coe_label = $VBoxContainer/drag_coe
@onready var lift_coe_label = $VBoxContainer/lift_coe
@onready var thurst_label = $VBoxContainer/thrust

@onready var boresight = $Boresight
@onready var velocity = $VelocityMarker
@onready var throttle_container = $ThrottleContainer
@onready var AltSpeedContainer = $AltSpeedContainer
@onready var AltReadout = $AltSpeedContainer/AltReadout
@onready var Alt_Label = $AltSpeedContainer/AltReadout/Alt
@onready var SpdReadout = $AltSpeedContainer/SpeedReadout
@onready var Spd_Label = $AltSpeedContainer/SpeedReadout/Speed
@onready var Heading_Label = $HeadingLabel
@onready var throttle_meter = $ThrottleContainer/TickSmall
@onready var Auto_Throttle_Cont = $Auto_Throttle_Cont
@onready var Auto_Throttle_Label = $Auto_Throttle_Cont/Auto_Throttle_Label

@onready var Gear_Cont = $Gear_Cont
@onready var Gear_Cont_Label = $Gear_Cont/Gear_Label
@onready var Debug_Container = $Debug_Container

# Optional: add a Label named "GForce" under AltSpeedContainer in the scene to
# place it yourself. If it's missing, one is created under the speed readout.
var G_Label : Label
var compass_labels: Array[Label] = []
var current_heading_degrees: float = 0.0

var max_g_seen : float = 0.0
var min_g_seen : float = 0.0

const debug_item_count = 14
const HUD_GREEN = Color(0.184314, 0.968627, 0.156863, 1.0)
const COMPASS_POINTS = ["S", "SW", "W", "NW", "N", "NE", "E", "SE"]
const COMPASS_BEARINGS = [180.0, 225.0, 270.0, 315.0, 0.0, 45.0, 90.0, 135.0]
const COMPASS_LABEL_SPACING = 40.0

func _ready() -> void:
	create_debug()
	create_g_label()
	init_compass()

func _physics_process(delta: float) -> void:
	if aircraft:
		handle_hud_controls(delta)

		update_debug()
		update_g_label()
		Alt_Label.text = "%d" % int(aircraft.global_position.y)
		Spd_Label.text = "%d" % int(aircraft.forward_air_speed)
		update_primary_instruments()

		project_2D_elemnt(boresight,250,Vector2.ZERO)
		project_2D_elemnt(throttle_container,150,Vector2.ZERO)
		project_velocity(velocity)
		scale_throttle_meter(delta)
		queue_redraw()


func update_primary_instruments():
	var viewport_size = get_viewport_rect().size
	var center_y = viewport_size.y * 0.5
	var left_tape_x = viewport_size.x * 0.29
	var right_tape_x = viewport_size.x * 0.71
	var heading = get_aircraft_heading()
	current_heading_degrees = heading
	var rounded_heading = int(round(heading)) % 360

	AltReadout.position = Vector2(left_tape_x - AltReadout.size.x - 14.0, center_y - AltReadout.size.y * 0.5)
	SpdReadout.position = Vector2(right_tape_x + 14.0, center_y - SpdReadout.size.y * 0.5)
	Heading_Label.position = Vector2(0.0, 24.0)
	Heading_Label.size = Vector2(viewport_size.x, 24.0)
	Heading_Label.text = "HDG %03d°" % rounded_heading
	update_compass_labels(viewport_size.x * 0.5, heading)


func get_aircraft_heading() -> float:
	var forward = -aircraft.global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		return current_heading_degrees
	return fposmod(rad_to_deg(atan2(forward.x, -forward.z)), 360.0)


func update_compass_labels(center_x: float, heading: float) -> void:
	for i in range(compass_labels.size()):
		var difference = fposmod(COMPASS_BEARINGS[i] - heading + 180.0, 360.0) - 180.0
		var x_position = center_x + difference * COMPASS_LABEL_SPACING / 45.0
		compass_labels[i].position = Vector2(x_position - 20.0, 84.0)


func _draw():
	var hud_color = Color(0.184314, 0.968627, 0.156863, 0.8)
	var center_x = size.x * 0.5
	var center_y = size.y * 0.5
	# Compact compass tape across the top.
	var line : Line2D
	draw_line(Vector2(center_x - 160.0, 72.0), Vector2(center_x + 160.0, 72.0), hud_color, 1.0)
	for bearing in COMPASS_BEARINGS:
		var difference = fposmod(bearing - current_heading_degrees + 180.0, 360.0) - 180.0
		var x_position = center_x + difference * COMPASS_LABEL_SPACING / 45.0
		var tickLength = 5.0 if (int(bearing)%90==0) else 0.0
		var tickWidth = 3.0 if (bearing==0.0) else 1.0
		draw_line(Vector2(x_position, 72.0), Vector2(x_position, 80.0+tickLength), hud_color, tickWidth)
	# Side scales frame the altitude and speed readouts.
	for side in [-1, 1]:
		var x = size.x * (0.35 if side < 0 else 0.65)
		draw_line(Vector2(x, center_y - 112.0), Vector2(x, center_y + 112.0), hud_color, 1.0)
		for i in range(-5, 6):
			var y = center_y + i * 22.0
			var tick_length = 10.0 if i % 2 == 0 else 5.0
			var tick_direction = 1.0 if side < 0 else -1.0
			draw_line(Vector2(x, y), Vector2(x + tick_direction * tick_length, y), hud_color, 1.0)


func project_2D_elemnt(element: Node, distance: float, offset: Vector2) -> void:
	if not aircraft or not camera:
		return

	var forward = -aircraft.global_transform.basis.z.normalized()
	var element_world_pos = aircraft.global_position + forward * distance
	if camera.is_position_behind(element_world_pos):
		element.visible = false
		return

	element.position = camera.unproject_position(element_world_pos) + offset
	element.visible = true


func project_velocity(element:Node2D):
	if camera:
		var element_world_pos = aircraft.global_position + aircraft.linear_velocity
		var element_screen_pos = camera.unproject_position(element_world_pos)
		element.position = element_screen_pos
		element.visible = not camera.is_position_behind(element_world_pos)


func scale_throttle_meter(delta:float):
	var base_position = 119.5

	# for every 0.1 scale offset position 3 px
	var scaling_rate = 0.25
	var strength = 4.0
	var new_scale_y = clamp(aircraft.throttle_setting*strength, 0.0, 4.0)
	var new_position = base_position-base_position*new_scale_y*scaling_rate

	throttle_meter.scale.y = new_scale_y # lerp(throttle_meter.scale.y,new_scale,delta*2)
	throttle_meter.position.y = clamp(new_position,2,base_position)


func create_g_label():
	G_Label = SpdReadout.get_node_or_null("GForce") as Label
	if G_Label:
		return

	G_Label = Label.new()
	G_Label.name = "GForce"
	G_Label.text = "G 1.0"
	SpdReadout.add_child(G_Label)


func init_compass():
	for i in range(COMPASS_POINTS.size()):
		var l = Label.new()
		l.name = "%sLabel" % COMPASS_POINTS[i]
		l.text = COMPASS_POINTS[i]
		l.custom_minimum_size = Vector2(40.0, 24.0)
		l.size = Vector2(40.0, 24.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_color", HUD_GREEN)
		if (int(COMPASS_BEARINGS[i])%90==0):
			l.add_theme_font_size_override("font_size", 16)	
		else:
			l.add_theme_font_size_override("font_size", 12)		
		compass_labels.append(l)
		add_child(l)


func update_g_label():
	if not G_Label:
		return

	var g : float = aircraft.LocalGForce.y
	max_g_seen = maxf(max_g_seen, g)
	min_g_seen = minf(min_g_seen, g)

	G_Label.text = "G %.1f" % g

	# Warn when pulling past the aircraft's structural limits.
	if g > aircraft.glimit or g < aircraft.glimit_down:
		G_Label.modulate = Color.RED
	elif g > aircraft.glimit * 0.8 or g < aircraft.glimit_down * 0.8:
		G_Label.modulate = Color.YELLOW
	else:
		G_Label.modulate = Color.WHITE


func create_debug():
	if not Debug_Container:
		return

	for i in range(debug_item_count):
		var debug_label = Label.new()
		debug_label.text = "debug %d" % i
		Debug_Container.add_child(debug_label)

func update_debug():
	if not Debug_Container:
		return

	Debug_Container.get_child(0).text = "Linear Velocity: " + str(round(aircraft.linear_velocity))
	Debug_Container.get_child(1).text = "Local Velocity: " + str(round(aircraft.LocalVelocity))
	Debug_Container.get_child(2).text = "Local AVelocity: " + str(round(aircraft.LocalAngularVelocity))
	Debug_Container.get_child(3).text = "AOA: " + str(round(aircraft.AngleOfAttack))
	Debug_Container.get_child(4).text = "Drag " + str(round(aircraft.DragForce))
	Debug_Container.get_child(4).modulate = Color.RED
	Debug_Container.get_child(5).text = "Wing Lift " + str(round(aircraft.LiftForce))
	Debug_Container.get_child(6).text = "Yaw Lift " + str(round(aircraft.LiftForceYaw))
	Debug_Container.get_child(7).text = "Control Input: " + str(aircraft.control_input)
	Debug_Container.get_child(8).text = "Forward Airspeed: " + str(round(aircraft.forward_air_speed)) + " m/s"
	Debug_Container.get_child(9).text = "Sideslip: " + str(round(aircraft.AngleOfAttackYaw)) + " deg"
	Debug_Container.get_child(10).text = "Vertical Speed: " + str(round(aircraft.linear_velocity.y)) + " m/s"
	Debug_Container.get_child(11).text = "Throttle: " + str(round(aircraft.throttle_setting * 100.0)) + "%"
	#Debug_Container.get_child(12).text = "torque: " + str(round(aircraft.torque))
	Debug_Container.get_child(12).text = "glimit: " + str(round(aircraft.g_limit))
	Debug_Container.get_child(13).text = "gmax: " + str(round(aircraft.g_max))		
	#Debug_Container.get_child(13).text = "G (local): %s  max %.1f  min %.1f" % [
		#str(aircraft.LocalGForce.snappedf(0.1)), max_g_seen, min_g_seen
	#]

func handle_hud_controls(delta:float):
	if Input.is_action_just_pressed("toggle_debug_info"):
		Debug_Container.visible = !Debug_Container.visible
