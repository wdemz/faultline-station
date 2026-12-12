extends StaticBody2D
## 可击破宝箱：受击后开盖，盖子留在后缘铰链上不脱落，掉落剑奖励。

const Constants = preload("res://scripts/utils/Constants.gd")
const CLOSED := preload("res://assets/descent/items/chest_closed.png")
const OPEN := preload("res://assets/descent/items/chest_open.png")
const SWORD_PICKUP := preload("res://scenes/items/SwordPickup.tscn")

const CLOSED_HEIGHT := 38  # 关闭态贴图高度(px)，用于开合态底边对齐
const OPEN_HEIGHT := 56    # 开启态贴图高度(px)：盖子掀起+光效，比关闭态高

var health := 1        # 受击血量：1 击即开启
var opened := false    # 是否已开启（开启后不再受击、不重复掉奖励）

@onready var sprite: Sprite2D = $Sprite

func _ready() -> void:
	# 只保留敌人层供玩家挥砍判定命中；不占地面层，玩家可直接穿过、不被阻挡
	collision_layer = Constants.ENEMY
	collision_mask = 0

## 玩家攻击命中时调用，切换到打开态并掉落剑奖励。
func take_damage(_amount: int) -> void:
	if opened:
		return
	opened = true
	sprite.texture = OPEN
	# 开启态画布更高(56px)，上移 18px 让箱体底边与关闭态贴地对齐
	sprite.offset.y = CLOSED_HEIGHT - OPEN_HEIGHT
	var reward := SWORD_PICKUP.instantiate()
	reward.position = global_position + Vector2(0.0, -24.0)
	get_parent().add_child(reward)
