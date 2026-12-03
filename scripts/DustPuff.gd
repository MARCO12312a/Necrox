extends AnimatedSprite2D

@export var random_flip:bool=true
@export var max_lifetime:float=2

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	if random_flip:
		flip_h=randf()<0.5
		animation_finished.connect(queue_free)
		get_tree().create_timer(max_lifetime).timeout.connect(queue_free)
		play()


