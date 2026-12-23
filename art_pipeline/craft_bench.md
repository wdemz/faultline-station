# 逐神终焉 · 合成台工坊

在 Godot 4.7.2 中打开 [CraftPreview.tscn](CraftPreview.tscn)，按 F6。也可以在工程根目录运行 `godot --path . res://art_pipeline/CraftPreview.tscn`。预览使用游戏中的合成台绘制代码，原料按当前配方配齐，背包只存在于内存。

| 工坊按键 | 用途 |
| --- | --- |
| W / S | 切换配方 |
| Q | 在成品和各原料间切换。图标改动会作用于使用该物品的所有配方 |
| ↑ / ↓，← / → | 选择、调节参数。前三项调整整张合成台的布局 |
| 空格 | 试听当前成品。音高按 MIDI 音符编号设置，调节时自动试听 |
| Tab | 隐藏或显示工具面板，核对完整界面 |
| R | 撤回到本次打开或上次保存时的设置 |
| Ctrl + S | 保存到 [craft_bench.json](../config/craft_bench.json)。若磁盘文件已被外部修改，先重开工坊 |

## 新增一件可合成物品

1. 在 [progression_items.json](../config/progression_items.json) 的 `items` 数组末尾添加物品。使用唯一的英文 ID。读取旧存档时，新物品的持有量默认为 0。行记交易和道具使用效果由各自系统控制。
2. 在 [craft_bench.json](../config/craft_bench.json) 的 `recipes` 末尾追加配方。保留前三项的顺序，分别对应行记里的法师、游侠、药剂。成品图鉴会将药剂排到第一位，超过三行会滚动。左下角有三个可拖动的材料格，材料种类超过三种时用 A / D 或在材料区滚动滚轮翻页。
3. 重新运行工坊，按 W 跳到末条。新 ID 会生成固定的对称纹章。切到「纹章种子」变换花纹，也可在「图标轮廓」选现有造型，再调色相和音高。保存后重启游戏。若要画专有轮廓，在 [CraftArt.gd](../scripts/journey/CraftArt.gd) 里增加 15 列像素矩阵，并在 [CraftPreview.gd](CraftPreview.gd) 的 SHAPES 和 LABELS 里登记。
4. 在游戏中按 B 打开背包，选任一合成行，按 E 进入。工坊预览会自动摆好配方，正式游戏中需要手动放入原料，按住槽内图标上下拖动调整件数。每个配方的材料种类和数量组合应唯一，投料顺序不限。按 E 尝试合成，检查碰撞音效，再把成品拖到左下角背包或按 E 收起。

[CraftFusion.gd](../scripts/journey/CraftFusion.gd) 中的 DRAW_BACK、IMPACT、END 分别控制材料分开、碰撞发声、开放拾取的时点，单位为秒。动画使用配方的物品图标和材质色，按原料格数自动分配轨迹。

以下两行分别是物品和配方示例，未加入正式数据。

```json
{"id":"cloud_seal","name":"云纹章","weight":0.1,"base_value":0,"is_tradeable":false}
```

```json
{"product":"cloud_seal","materials":{"ore":1,"herb":2,"wood":3},"tag":"印记","description":"刻着浮云纹路的薄片。"}
```

- 配方支持 1 至 3 种不同原料，每种数量为 1 至 99 的整数。成品与原料 ID 应不同。单一原料恰好需要两件时分成两格。物品名宜用 2 至 5 个汉字，说明控制在 26 个汉字以内。行记背包当前可排 15 件不同物品。
- 法师和游侠沿用 [法师资源](../progression/data/mage_recipe.tres) 和 [游侠资源](../progression/data/ranger_recipe.tres)。带 `source` 的条目从资源读取原料与产物。带 `role` 的条目会检查是否已拥有印记或已解锁相应职业。普通配方省略这两个字段。
- 工坊保存图标、音高和布局。配方用量、物品数据请在对应文件里编辑。图标的 `tint` 为材质中间色，程序生成明暗两阶。六种手绘轮廓和种子纹章均为整数像素，无需导入贴图。

## 验证

在工程目录用 `godot --path . --headless --fixed-fps 60 --script res://tests/craft_bench_test.gd`。去掉 `--headless` 并在命令末尾加 `-- --capture`，会在 `.godot` 写出 `craft-bench-*.png` 和三段 WAV。测试按原版三条配方断言，新增正式内容后需要同步更新配方数量和测试数据。
