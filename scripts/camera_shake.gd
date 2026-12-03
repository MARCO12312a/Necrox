extends Node

var trauma: float=0
@export var trauma_decay: float=1.6
@export var max_shake_offset:float=24


func add_trauma(amount:float):
	trauma=clamp(trauma+amount,0, 1)


func consume_shake(delta:float):
	if trauma<=0:
		return Vector2.ZERO
	var shake_amount: float=trauma*trauma
	var shake_offset:= Vector2(max_shake_offset*shake_amount*(randf()*2-1), max_shake_offset*shake_amount*(randf()*2-1))
	trauma=max(trauma-trauma_decay*delta,0)
	return shake_offset
