class_name EnemyGun
extends Resource

@export var gun_name: String = ""
@export var min_wave: int = 1
@export var weight: float = 1.0
@export var sprite: Texture2D
@export var sprite_scale: float = 2.0
@export var grip: Vector2 = Vector2.ZERO
@export var muzzle: Vector2 = Vector2.ZERO
@export var burst_count: int = 3
@export var burst_interval: float = 0.12
@export var spread_degrees: float = 6.0
@export var pellets: int = 1
@export var pellet_spread_degrees: float = 0.0
@export var magazine_size: int = 6
@export var reload_time: float = 1.4
@export var projectile_speed_multiplier: float = 1.0
@export var damage: int = 1
@export var telegraph_duration: float = 0.5
@export var attack_cooldown: float = 2.0
@export var shoot_sound: AudioStream
@export var shoot_pitch: float = 1.0
