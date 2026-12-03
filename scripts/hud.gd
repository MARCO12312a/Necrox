extends CanvasLayer
@onready var health_label: Label = $HealthLabel

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass


func set_health_node(health_node: Node) -> void:
	health_node.health_changed.connect(on_health_changed)

func on_health_changed(new_health: int) -> void:
	health_label.text = "Vida:" +str(new_health)
