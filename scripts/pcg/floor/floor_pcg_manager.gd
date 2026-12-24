class_name FloorPCGManager
extends "res://scripts/levels/Terrain.gd"
## 在现有地形系统中铺设实体地面、墙体和可跳穿的平台。

const Generator = preload("res://scripts/pcg/floor/floor_pcg.gd")
const Data = preload("res://scripts/pcg/floor/module_data.gd")
const Port = preload("res://scripts/pcg/floor/connector.gd")
const Placed = preload("res://scripts/pcg/floor/placed_module.gd")
const ConfigReader = preload("res://scripts/utils/ConfigLoader.gd")
## 使用独立的第六物理层。向下穿越平台时不影响地面和墙体。
const PLATFORM_LAYER := 6
const PLATFORM_MASK := 1 << (PLATFORM_LAYER - 1)

@export var module_library: Array[Data] = []
@export var seed: int = 6721
@export_range(1, 10000, 1, "or_greater") var target_count := 35
@export_range(1, 100, 1, "or_greater") var max_failures := 12
@export_range(16, 32, 2) var tile_size := 32
@export var generate_on_ready := true
@export var merge_collisions := false

var generator := Generator.new()
var records: Array[Placed] = []
var terrain_data := {}
var spawn_feet := Vector2i.ZERO
var bounds := Rect2i()


## 进入场景树时按开关生成，无参数、无返回值。
func _ready() -> void:
	if generate_on_ready:
		regenerate()


## 从现有角色配置读取跳跃参数，保留起跳和落点误差余量，无参数、无返回值。
func _configure_jump() -> void:
	var player: Dictionary = ConfigReader.read(Constants.GAMEPLAY)["player"]
	var speed := float(player.speed)
	var jump := absf(player.jump_force)
	var gravity := float(player.gravity)
	var rise := jump * jump / (2.0 * gravity)
	var flight := 2.0 * jump / gravity
	var discriminant := maxf(0.0, jump * jump - 4.0 * gravity * tile_size)
	var climb_time := (jump + sqrt(discriminant)) / gravity
	generator.max_rise = floori((rise - 4.0) / tile_size)
	generator.max_gap = floori((flight * speed - 16.0) / tile_size)
	generator.max_climb_shift = floori((climb_time * speed - 16.0) / tile_size)


## 使用检查器参数生成并重建三个图层，无参数，返回封口后的模块记录。
func regenerate() -> Array[Placed]:
	generator.module_library = module_library
	generator.max_failures = max_failures
	_configure_jump()
	records = generator.generate(seed, target_count)
	terrain_data = {"tile_size": tile_size, "ground": [], "walls": [], "platforms": []}
	bounds = Rect2i()
	spawn_feet = Vector2i.ZERO
	if not records.is_empty():
		_compile_terrain()
	# 复用原地形系统创建地面、墙体、图集和碰撞，三层重建时均会清空旧格子。
	super.build(terrain_data)
	_fill($Platforms, terrain_data.platforms, tile_size, PLATFORM_MASK,
		Color("#285461"), Color("#91dfc9"), null)
	if merge_collisions:
		merge_floor_collisions(terrain_data, records)
	return records


## 把世界格落脚面编译为原项目的矩形数组，记录出生点和场景像素边界，无参数、无返回值。
func _compile_terrain() -> void:
	var routes := generator.routes
	if routes.ready:
		terrain_data.ground = routes.ground
		terrain_data.walls = routes.walls
		terrain_data.platforms = routes.platforms
		var home := records[0].platforms[-1]
		spawn_feet = Vector2i(home.get_center().x, home.position.y) * tile_size
		bounds = Rect2i(routes.bounds.position * tile_size, routes.bounds.size * tile_size)
		return
	var size := generator.slot_size
	var area := Rect2i(Vector2i.ZERO, size)
	for item in records:
		var p := item.grid_position
		area = area.merge(Rect2i(p, size))
		for step in item.platforms:
			# 底边实体封口本身就是落脚面，不能叠加第二层碰撞。
			if step == item.platforms[-1] and item.sealed_connectors.has(Port.Direction.S):
				continue
			terrain_data.platforms.append([step.position.x, step.position.y, step.size.x, 1])
		for side in item.sealed_connectors:
			_cap(item, side)
		for side in item.interior_walls:
			_cap(item, side, true)
	var start := records[0].platforms[-1]
	spawn_feet = Vector2i(start.position.x * 2 + start.size.x, start.position.y * 2) * tile_size / 2
	bounds = Rect2i((area.position - Vector2i(1, 2)) * tile_size,
		(area.size + Vector2i(2, 3)) * tile_size)


## 按模块 item、方向 side 和内部隔墙标记 interior 输出封口矩形，无返回值。
func _cap(item: Placed, side: int, interior := false) -> void:
	var p := item.grid_position
	var size := generator.slot_size
	var kind := item.edges[side]
	var walls: Array = terrain_data.walls
	var ground: Array = terrain_data.ground
	match side:
		Port.Direction.S:
			# 下方楼梯未接通时，以两格厚的实体基座封底。
			ground.append([p.x, p.y + size.y - 1, size.x, 2 if not interior else 1])
		Port.Direction.N:
			# 顶层留出起跳净空，内部隔墙放在接缝处。
			walls.append([p.x, p.y - (1 if interior else 2), size.x, 1])
		Port.Direction.E, Port.Direction.W:
			var x := p.x + size.x if side == Port.Direction.E else p.x - 1
			var extra := 2 if item.sealed_connectors.has(Port.Direction.N) and not interior else 0
			var depth := 1 if item.sealed_connectors.has(Port.Direction.S) and not interior else 0
			if kind == Port.Type.DOOR:
				# 封死的门洞用地面色门槛和墙色门楣表示。
				walls.append([x, p.y - extra, 1, size.y - 1 + extra])
				ground.append([x, p.y + size.y - 1, 1, 1 + depth])
			else:
				walls.append([x, p.y - extra, 1, size.y + extra + depth])


## 接收格宽 size、碰撞层 mask、底色 base、边色 edge 和贴图 texture，返回原生地形图集。
func _make_tile_set(size: int, mask: int, base: Color, edge: Color, texture: Texture2D) -> TileSet:
	if mask != PLATFORM_MASK:
		return super._make_tile_set(size, mask, base, edge, texture)
	# 单向平台只占顶部薄条，碰撞面与方块顶面在同一整数格线上。
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var thick := size >> 2
	image.fill_rect(Rect2i(0, 0, size, thick), base)
	image.fill_rect(Rect2i(0, 0, size, 3), edge)
	var result := super._make_tile_set(size, mask, base, edge, ImageTexture.create_from_image(image))
	var atlas := result.get_source(0) as TileSetAtlasSource
	var tile := atlas.get_tile_data(Vector2i.ZERO, 0)
	var half := size * 0.5
	tile.set_collision_polygon_points(0, 0, PackedVector2Array([
		Vector2(-half, -half), Vector2(half, -half),
		Vector2(half, -half + thick), Vector2(-half, -half + thick)
	]))
	tile.set_collision_polygon_one_way(0, 0, true)
	return result


## 碰撞合并扩展点。接收地形字典和放置记录，默认使用图层自带的碰撞分区，无返回值。
func merge_floor_collisions(_data: Dictionary, _placements: Array[Placed]) -> void:
	pass
