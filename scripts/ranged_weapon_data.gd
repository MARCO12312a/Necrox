extends WeaponData
class_name RangedWeaponData

@export var proyectile_speed: float=500
@export var fire_rate: float=0.3
@export var bullet_scene: PackedScene
@export var muzzle_offset:float=20.0
@export var spread_degrees: float=0
@export var base_scale:Vector2=Vector2.ONE
@export var move_slow: float=0.0
@export var move_slow_time: float=0.2
@export var hitstop_duration: float=0.03
@export var hitstop_scale: float=0.1
@export var shake_trauma:float=0.1
@export var automatic: bool=true
@export var magazine_size: int=10
@export var max_reserve: int=-1
@export var reload_time: float=1.0
@export var sprite: Texture2D
@export var sprite_scale: float = 3.0
@export var grip: Vector2 = Vector2.ZERO
@export var muzzle_rise: float = 0.0
@export var pellets: int = 1
@export var pellet_spread_degrees: float = 0.0
@export var speed_variation: float = 0.0
@export var burst_count: int = 1
@export var burst_interval: float = 0.06
@export var shoot_sound: AudioStream
@export var shoot_pitch: float = 1.0
@export var eject_casing: bool = true
@export var muzzle_fx: bool = true
