class_name PlacedModule
extends RefCounted
## 单块地板的运行记录。方向列表以方向为索引，通过 edges[方向] 读取类型。

const Data = preload("res://scripts/pcg/floor/module_data.gd")

var module: Data
var module_id: String
## 模块左上角相对于起始模块左上角的整数格偏移。
var grid_position: Vector2i
var rotation: int
var edges: Array[int]
## 转为世界格坐标后的一组水平落脚面。
var platforms: Array[Rect2i] = []
var open_connectors: Array[int] = [0, 1, 2, 3]
var sealed_connectors: Array[int] = []
## 相邻的两面墙共用一段隔墙，只由后放置的一块持有。
var interior_walls: Array[int] = []


## 用预制数据 data、格位坐标 center、顺时针角度 degrees 和已旋转接口 sides 初始化，无返回值。
func _init(data: Data, center: Vector2i, degrees: int, sides: Array[int]) -> void:
	module = data
	module_id = data.id
	grid_position = center
	rotation = degrees
	edges = sides.duplicate()
