extends CPUParticles2D


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	one_shot = true
	explosiveness = 1.0
	gravity = Vector2(0, 50)
	scale_amount_min=3
	scale_amount_max=5	
	damping_min=900
	damping_max=1200
	emitting=false
	var shrink_curve:= Curve.new()
	shrink_curve.add_point(Vector2(0.0,1.0))
	shrink_curve.add_point(Vector2(1.0,0.0))
	scale_amount_curve=shrink_curve


func configure(emit_direction:Vector2,spread_degrees:float,particle_amount:int,speed_min:float,speed_max:float,particle_lifetime:float,damp_min:float, damp_max:float) -> void:
	amount=particle_amount
	lifetime=particle_lifetime
	direction=emit_direction
	spread=spread_degrees
	initial_velocity_min=speed_min
	initial_velocity_max=speed_max
	damping_min=damp_min
	damping_max=damp_max

func play():
	emitting=true
	await get_tree().create_timer(lifetime+0.1).timeout
	queue_free()