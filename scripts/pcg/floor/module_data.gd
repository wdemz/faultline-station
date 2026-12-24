class_name ModuleData
extends Resource
## 一种可复用的地板预制件，生成期间只读。

const Port = preload("res://scripts/pcg/floor/connector.gd")

@export var id: String
@export var scene: PackedScene
## 原始朝向的宽度和高度，单位为格。
@export var size := Vector2i(4, 4)
## 每个方向最多一条接口，省略的方向按墙处理。
@export var connectors: Array[Port] = []
## 仅当外观、尺寸、接口均四向等价时勾选。
@export var rotation_symmetric := false
## 只允许落脚面朝上的朝向。竖着绘制的模块可只勾选九十度。
@export_flags("0°", "90°", "180°", "270°") var rotation_mask := 1
@export_range(0.01, 100.0, 0.01, "or_greater") var weight := 1.0


## 检查配置，无参数。返回首个错误说明，合法时返回空字符串。
func validation_error() -> String:
	if id.strip_edges().is_empty() or scene == null or not scene.can_instantiate():
		return "必须填写模块编号并指定有效的预制场景"
	if size.x <= 0 or size.y <= 0 or not is_finite(weight) or weight <= 0.0:
		return "尺寸和权重必须为正数"
	if rotation_mask < 1 or rotation_mask > 15 or (rotation_symmetric and (rotation_mask & 1) == 0):
		return "请指定可用朝向，四向对称时需包含零度"
	var seen := {}
	for port in connectors:
		if port == null or port.direction not in Port.Direction.values() or port.type not in Port.Type.values():
			return "接口为空或枚举值无效"
		if seen.has(port.direction):
			return "同一方向不能有多个接口"
		seen[port.direction] = true
	if rotation_symmetric:
		var edges := edges_for(0)
		if size.x != size.y or edges.count(edges[0]) != 4:
			return "四向对称要求正方形且四边接口相同"
	return ""


## 输入顺时针角度 degrees，返回旋转后的网格尺寸。
func size_for(degrees: int) -> Vector2i:
	return size if degrees % 180 == 0 else Vector2i(size.y, size.x)


## 输入顺时针角度 degrees，返回按北、东、南、西排列的接口类型表。
func edges_for(degrees: int) -> Array[int]:
	var wall := Port.Type.WALL
	var edges: Array[int] = [wall, wall, wall, wall]
	for port in connectors:
		var side := int(port.direction)
		if not rotation_symmetric:
			side = Port.rotate_side(side, degrees)
		edges[side] = port.type
	return edges
