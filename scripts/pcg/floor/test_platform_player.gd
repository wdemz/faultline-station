extends Node2D
## 仅在试玩场景内绑定已有角色，不改动主关卡和存档。

const Manager = preload("res://scripts/pcg/floor/floor_pcg_manager.gd")

@onready var terrain := $Terrain as Manager
@onready var player := $Player as CharacterBody2D


## 设置角色出生点和跟随相机，启用独立的平台碰撞层，无参数、无返回值。
func _ready() -> void:
	reset_player()


## 重新生成或试玩时将角色移到起点并刷新相机边界，无参数、无返回值。
func reset_player() -> void:
	place_player(Vector2(terrain.spawn_feet))


## 输入地形本地坐标中的脚底位置 feet，复位角色与相机，不修改地图的常规出生点，无返回值。
func place_player(feet: Vector2) -> void:
	if terrain.records.is_empty():
		player.set_physics_process(false)
		return
	var camera := player.get_node("Camera2D") as Camera2D
	camera.limit_left = terrain.bounds.position.x
	camera.limit_right = terrain.bounds.end.x
	camera.limit_top = terrain.bounds.position.y
	camera.limit_bottom = terrain.bounds.end.y
	camera.offset = Vector2.ZERO
	player.collision_mask |= terrain.PLATFORM_MASK
	$Player.respawn(terrain.to_global(feet) - Vector2(0, $Player.body_half_height()))
	camera.reset_smoothing()
	camera.force_update_scroll()


## 按住向下时仅让本角色穿过单向平台，松开后恢复。参数为本物理帧秒数，无返回值。
func _physics_process(_delta: float) -> void:
	player.set_collision_mask_value(Manager.PLATFORM_LAYER, not Input.is_action_pressed("move_down"))
