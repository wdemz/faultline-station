extends Area2D
## 剑奖励拾取物：纯收集，不解锁能力。走近即拾取。

const SWORD := preload("res://assets/descent/items/sword.png")
var item_id := "relic_sword"

func _ready() -> void:
	$Visual.texture = SWORD
	body_entered.connect(_collect)

func _collect(_body: Node2D) -> void:
	EventBus.item_collected.emit(item_id)
	queue_free()
