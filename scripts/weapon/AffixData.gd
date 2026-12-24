class_name AffixData
extends Resource
## 每次抽中词条都创建独立资源。范围保留模板原值，value 保存本次掷出的加成。

@export var id: String = ""
@export var name_cn: String = ""
@export var stat_key: String = "attack"
@export var value_range: Vector2 = Vector2.ZERO
@export_range(0, 10000, 1, "or_greater") var rarity_weight: int = 1
@export var value: float = 0.0
