extends WeaponData

class_name MeleeWeaponData

@export var swing_arc_degrees: float=90
@export var swing_duration: float=0.15
@export var windup_degrees: float=20
@export var windup_duration: float=0.05
@export var swing_scale: float=1.3
@export var base_scale: Vector2=Vector2.ZERO

@export var combo_reset_time: float=0.6
@export var thrust_distance: float= 24
@export var thrust_duration: float=0.1
@export var swing_damage: int=2
@export var thrust_damage: int=1

@export var self_knockback_force: float=80
@export var hitstop_duration: float = 0.06
@export var hitstop_scale: float=0.05

@export var strike_duration: float=0.08
@export var still_duration: float=0.15 

@export var lunge_force: float=220

@export var stun_duration: float=0.3

@export var thrust_cooldown:float=0.6
@export var attack_range: float = 40.0
@export var shake_trauma: float = 0.3
@export var input_buffer_time: float = 0.12
@export var thrust_hits: int = 3
@export var thrust_hit_interval: float = 0.07
@export var thrust_length: float = 56.0
@export var thrust_width: float = 16.0
@export var thrust_knockback_force: float = 200.0