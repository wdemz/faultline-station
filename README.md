# 逐神终焉

一张以化神桥外的云上钟楼为起点的 2D 像素类银河城地图。天界和凡间由左向右，冥域由右向左。两段螺旋竖井连接三层。从冥域沿短梯返回后，查看紧闭的桥门即可完成序章。

## 运行

使用 Godot 4.7.2 导入本目录中的 `project.godot`，按 F5 或执行 `godot --path .` 从序章[云上钟楼](scenes/levels/SkyBelfry.tscn)的黄昏桥台开始。要直接试玩卡农舞者 Boss 战，打开 [Treasury.tscn](scenes/levels/Treasury.tscn) 按 F6。项目使用 Compatibility 渲染器，逻辑分辨率 640 × 360，默认窗口 1280 × 720。

| 按键 | 操作 |
| --- | --- |
| A / D | 左右移动 |
| 空格 | 云上钟楼可以在空中反复按空格续跳。其他区域拾取二段跳后可在空中再跳一次 |
| J | 向面朝方向攻击 |
| K | 解锁后向面朝方向冲刺，每次滞空可用一次 |
| W / S | 解锁后按住朝墙的 A 或 D，再按 W 上爬或 S 下滑 |
| W | 在门前出现提示时穿门、进入存档侧室或查看桥门 |
| M | 打开行进路线图，显示当前房间 |
| Esc | 暂停或继续。菜单还可保存、读档和退出 |

首次进入一个检查点会自动保存。死亡后回到当前区域的检查点或入口，恢复生命并保留已解锁的能力。重新开启游戏后，按 Esc 并选择 **读取存档** 恢复到存档所在区域。存档位于 `user://descent.json`。

## 房间与素材

| 区域 | 行进顺序 | 取景与色板 |
| --- | --- | --- |
| 天界 | 走廊 → 教堂 → 赐器室 → 医室 | 骨白旧石、褪金窗光、石缝和浮尘 |
| 凡间 | 长街 → 剧院 → 后台 → 钟表工坊 → 诊所 | 琥珀灯火、深木与冷蓝窗光 |
| 冥域 | 解剖剧场 → 踩碎裂石地板进入地窖 → 进入赌坊、斗兽场、祭坛、地窖组成的双向环路 | 血红与暗紫、错落铁链、少量绿火和飘散余烬 |

主房使用 640 × 360 的像素画。竖井和半圈平台使用 640 × 720，化神桥和结局用 840 × 360。场景由远景底板、中景道具和近景遮挡组成。九段廊道的贴图延伸进两侧房间，用当地的光色过渡。断拱廊、裂石栈道和剧院舞台都铺成了连续地面。走上解剖剧场的裂石地板会落入地窖，回桥短梯可以直接步行上下。在门前按 W 时，画面向门口收拢，再从抵达的位置展开。

地窖右端的藏货回廊通向赌坊左端。用 A / D 可沿冥域四个房间绕行，按 M 查看闭环路线。赌坊的小门通往回桥短梯。

在 Godot 打开 [天界走廊](scenes/levels/HeavenHall.tscn) 并按 F6 可单独试玩。按 W / S 上下台阶，在右侧出口按 W 进入通往教堂的白石回廊。在白石回廊左端按 W 可返回走廊。

上段竖井从天界淡金石壁过渡到长街的暖光，下段从诊所的青色灯光沉入冥域的暗红。踏步、扶手和侧梁沿同一条三维螺旋绕柱直达井底，并投影到 2D 关卡。上梯后按住 D 下行，按 A 往回走，到达井底后可横向移动到出口。

在 Godot 打开 [钟表工坊](scenes/levels/ClockWorkshop.tscn) 并按 F6 可直接试玩。沿平地走过钟表台，碰到修理锤即可拾取。靠近钟表台后方的大蓝窗，按 J 敲碎玻璃，再按 W 翻过窗框进入诊所。检查点和手动存档会保存锤子与玻璃的状态。

从黄昏桥台向左爬藤蔓或连续跳跃到达②平台。在②平台右缘向右跳，空中按住 W 抓绳。按住 D 荡向③平台，再按空格松手。走到④钟楼塔脚，按 J 敲响铜钟开启出口，再按 W 前往短梯。云上钟楼支持地图、检查点和暂停菜单存读档。旧版化神桥外的存档会载入新的桥台起点。

- 改房间位置、路线、地板和拾取点，编辑 `scripts/descent/DescentLayout.gd`。
- 打开 `scenes/levels/DescentParallaxPreview.tscn` 并按 F6 查看三层路线和各房间。用左右键查看路线接缝，用 Page Up / Page Down 切换预览。
- 视差贴图、原图对应关系和补绘记录见 [视差素材](assets/descent/parallax/README.md)。家具和柱脚跟随地面坐标，远处的井壁和空气中的微粒保留视差。
- 原版像素素材由 `art_pipeline/build_descent_art.py` 生成，补绘背景、石材和门洞由 `art_pipeline/build_descent_details.py` 整理。更新底图后运行 `python art_pipeline/repaint_descent_ground.py` 重建各房间、廊道、桥面、短梯和半圈平台的地面。此脚本依赖 Pillow 和 NumPy。剧院、诊所的地面底图由 `art_pipeline/build_descent_floors.py` 生成。
- 运行 `python art_pipeline/build_descent_passages.py` 可重建九段短廊。运行 `python art_pipeline/build_descent_thresholds.py` 可重建场景里的石阶、门槛和半圈平台栏杆。两个脚本均依赖 Pillow。
- 原始 CC0 素材与作者来源见 [素材来源](assets/descent/SOURCES.md)。

## 赐器室 · 卡农舞者

进入 [琴厅](scenes/levels/Treasury.tscn) 即开战。默认角色为骑士，开局站在舞者左侧的白键上。首个窗口持续 1.2 秒，按空格同时按 J 跳斩，剑挥到核心时计算命中。

- **引身**　每轮第 6 拍舞者转身亮出核心，累计命中 3 次进入变奏。站在她身边未亮的白键上至少一秒，还会触发引身带位，可用移动、跳跃或冲刺脱离。
- **变奏**　每 8 拍有 16 个音符，站在白键上可以安全穿过。随后亮相 3 秒，靠近并面向核心按 J。这个阶段累计命中 6 次，或完整避开 3 段旋律，即可进入邀舞。
- **合奏**　走到她伸出的手边，每 8 拍踩中标亮的白键。跳跃、冲刺或走开可退出，重新接触即可继续。完成尾声的 4 段合奏后，在白键上拾取宝石皇冠。回台座旁按 E 可合奏全曲，按 S 返回断拱廊。

使用 `godot --path . --headless --fixed-fps 60 --script res://tests/treasury_canon_test.gd` 测试直接开战、首次命中、三阶段交互和谢幕奖励。

## 骑士动作

骑士采用银甲和红披风的像素造型。脚底是所有动作的定位点，站立时含盔缨约 62 像素。身体碰撞框仍为 22 × 32，披风、盔缨和剑光不参与受伤判定。

- 按 J 出招后可以后退，出剑方向保持到收招。空中按 J 向下劈，钟下按 J 自动转向铜钟并向上敲击。剑光到达目标时才结算命中。
- 在藤蔓上松开 W 或 S 可停住，爬到顶端会自动翻上平台。荡绳时按空格放手。教堂按 W 抓绳，向右荡到墙沿后按住 W，再用 A / D 横移到拉杆前按 W。拉下拉杆后，在下层按 E 重新乘梯。
- 钟表工坊的锤子自动拾取。面向蓝窗按 J 挥锤，回到地面再按 W 翻窗。过门、抓绳、受击和死亡会中断当前挥击。

两张图集由 [像素绘制脚本](art_pipeline/build_knight.mjs) 生成。已有图集可直接运行，重绘时在项目根目录用 Node.js 22.15 或更高版本执行 `node art_pipeline/build_knight.mjs`。每行 12 帧，行序、脚底定位和动作选择见 [Knight.gd](scripts/player/Knight.gd)。常规动作使用 112 × 88 单元格，挥击使用 208 × 112 单元格。抓绳握点在脚底正上方 61 像素。

以下测试在独立运动场景或内存存档中运行。

```powershell
godot --path . --headless --fixed-fps 60 --script res://tests/knight_motion_test.gd
godot --path . --headless --fixed-fps 60 --script res://tests/knight_belfry_test.gd
godot --path . --headless --fixed-fps 60 --script res://tests/knight_interactions_test.gd
```

## Faultline Station 原型

在 Godot 打开 `scenes/levels/Level1.tscn` 并按 F6 运行原有废弃站区。该场景继续读取 `config/level1_config.json`，使用 `user://progress.json` 存档。

## 共用系统

- **能力**。继承 `AbilityComponent.gd`，在 `config/abilities_config.json` 中登记脚本、参数和 HUD 元数据，再在关卡 JSON 中放置对应拾取物。组件可通过 `tick` 更新内部状态，通过 `apply_motion` 接收当前输入并声明是否接管本帧运动。玩家从管理器构建已解锁组件，按组件优先级调用。
- **关卡**。编辑 `config/level1_config.json`。地面和墙壁各用一组 `[列, 行, 宽, 高]` 网格矩形，实体、检查点、区域和终点的位置用世界坐标。墙体与地面都阻挡角色，只有墙体可攀爬。
- **数值和按键**。编辑 `config/gameplay.json`，单个能力的数值在能力配置的 `params` 中。新增监听逻辑时可直接连接 `EventBus` 的信号。
- **存档字段**。在关卡快照与恢复逻辑中添加字段，并为缺失字段提供默认值。当前写入流程保留已加载字典中的其他字段。
- **美术**。可在各实体场景的 `Visual` 下替换几何图形；地形材质集中在 `Terrain.gd`，逻辑碰撞由场景形状或 TileSet 提供。

