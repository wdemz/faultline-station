# 逐神终焉

### 雾桥风铃 · 三界穿行

Windows 版在 `output/雾桥风铃/逐神终焉-雾桥风铃.exe`。同目录有 30.5 秒带原声的实机剪辑、18 张截图和游玩说明。

封面按 **F7**，再按一次 **W** 跳到最后一排，用 A / D 切换「天界 → 凡间」和「凡间 → 冥域」，Enter 确认。想从门前开始，可以在医室或诊所的竖井入口按 W。沿螺旋按 D 下行、按 A 折返。到达底层平地后，上段往右去长街，下段往左去解剖剧场，按 W 过门。

窗外的云海、高架水道、雨港和冥域远桥随镜头移动。每段楼梯有五串风铃，靠近时会鸣响，停下半秒后面向铃铛按 J 可以再次敲响。末段的微光指向出口。两首区域配乐随高度交叉淡入，折返时能听到前一界的旋律。

使用 Godot 4.7.2 运行 `--headless --fixed-fps 60 --script res://tests/realm_crossing_test.gd`，验证两条路线、半圈平台往返、铃声触发、配乐切换和试玩分档。录制时去掉 `--headless`，加上 `--write-movie .godot/crossing.avi`，并在命令末尾加 `-- --capture` 另存关键帧。

### 三界流光 · 场景与动态光影

Windows 版在 `output/三界流光/逐神终焉-三界流光.exe`，同目录有 15 秒无声实机视频、24 张截图和游玩说明。在封面按 **F7**，推荐依次前往「走廊」「长街」「祭坛」。跑动和跳跃落地会带动附近的灯，天界的浅水、凡间的雨地和冥域的石板各有不同的反光和落脚效果。

三界共用蓝紫暗部、暖色高光和黄铜灯架。天界有游鱼与玫瑰窗投影，凡间有渡船、钟摆和后台光束，冥域有随人物靠近而变亮的火盆。战斗开始时环境装饰会淡下去。环境层位于角色与战斗提示下方，不参与碰撞。

Godot 4.7.2 使用 `--fixed-fps 60 --script res://tests/realm_motion_test.gd` 检查六处场景的移动、地表、落地、灯光和残留粒子。加 `-- --capture` 时以每秒 30 张输出 450 张画面到 `.godot/trireel/`。使用 `tests/realm_details_test.gd` 配合同样的录制参数检查回廊、后台和地窖等 12 个视角。

### 潮钟回响 · 钟门之后

在封面按 **F7** 或点击「场景试玩」，用 WASD、方向键或鼠标选择地点，按 Enter 或点击进入。Esc 可返回封面。试玩会使用独立的 `user://descent-preview.json`，新的试玩会共用此槽位。选「继续旅程」仍读取主线 `user://descent.json`。短梯试玩预置了三尾金鱼，桥门试玩预置了十二件圣器。

短梯的十级踏板会随脚步发声，回桥时钟面按已唤醒的圣器数量亮起。游戏内的圣器图案与行记的「圣器回响」页相同。金色表示可唤醒，青色表示已收录。进入天界后可以从走廊按 F 挑战水中旧影，也可以向右进入教堂。

用 Godot 4.7.2 加 `--fixed-fps 60 --script res://tests/scene_select_test.gd` 验证试玩、过门和分档。用 `--fixed-fps 60 --script res://tests/realm_light_test.gd -- --capture` 重拍后续区域实机画面，输出在 `.godot/journey-light-*.png`。

《十二回响》从化神桥外的云上钟楼开始。穿过天界、凡间与冥域，再沿短梯返回。用黎明罗盘开启桥门，在王座、镜和剑之间选择结局。收集和职业挑战均为可选内容。

## 运行

使用 Godot 4.7.2 导入本目录中的 `project.godot`，按 F5 或执行 `godot --path .` 从序章[云上钟楼](scenes/levels/SkyBelfry.tscn)的黄昏桥台开始。要直接试玩卡农舞者 Boss 战，打开 [Treasury.tscn](scenes/levels/Treasury.tscn) 按 F6。项目使用 Compatibility 渲染器，逻辑分辨率 640 × 360，默认窗口 1280 × 720。

| 按键 | 操作 |
| --- | --- |
| A / D | 左右移动 |
| 空格 | 云上钟楼可以在空中反复按空格续跳。其他区域拾取二段跳后可在空中再跳一次 |
| J | 地面逐次按出五式普攻，空中按下跳斩 |
| U | 地面一键大剑五连击，可在 J 普攻中提前输入 |
| I | 地面按住蓄力，松开重斩，最多蓄三阶 |
| L | 地面按住架剑格挡，精准格挡后按 J 反击 |
| K | 解锁后向面朝方向冲刺，每次滞空可用一次 |
| W / S | 解锁后按住朝墙的 A 或 D，再按 W 上爬或 S 下滑 |
| W | 在门前出现提示时穿门、进入存档侧室或查看桥门 |
| F | 靠近金色光点唤醒圣器，或在已唤醒的圣器旁打开仪式页 |
| B / Tab | 打开行记。A / D 翻页，W / S 选行，E 确认，X 卖出。也可鼠标点击，右键出售 |
| Y | 黎明罗盘。站稳后可传送到已到达的区域入口，回响战、仪式和琴厅内不可使用 |
| Q / R / T / G | 职业攻击、护体、加速、绝技。战斗技能用于回响挑战，琴厅保留原有节奏战规则 |
| H / V | 太阳爆发 / 快速使用露水药剂 |
| F5 | 手动存档 |
| C | 听引魂鱼小满说话。在钟楼里可询问走失金鱼的位置。战斗和琴厅中小满会暂时离开 |
| M | 打开路线图。在钟楼按空格切换登塔路线和全境地图。图中按 B 查阅圣器，按 Y 打开黎明罗盘 |
| Esc | 暂停或继续。可保存、读档、调整设置、返回封面或退出。选择读档、返回或退出后再按一次确认 |

在封面按 W / S 和 Enter 选择继续旅程、新的旅程或操作指南。首次进入检查点、唤醒圣器、完成仪式和战胜第十三席会自动保存。死亡后回到当前区域的检查点或入口，恢复生命并保留已解锁的能力。按 Esc 也可读档。沿用当前横版工程的 `user://descent.json`，有旧档时开启新旅程会在同目录先备份为 `descent.before-new-时间戳.json`。旧版横版存档按所在区域补开沿途罗盘地点。

## 十二回响

先在云上钟楼向左找藤蔓，攀至塔顶敲响铜钟。通过短梯后，在天界走廊找到第一处金色光点。靠近按 F 挑战水中旧影。红线合拢时可面向敌人按 L 弹反，紫光需跳开。离开战场可以重试。战斗中保存会保留背包、生命和技能冷却，再读档时未结束的挑战从头开始。

- **背包**　每间房首次唤醒圣器可得 6 份材料和 10 银币。行记的交易行可买卖材料和药剂。两株药草调制一瓶药剂，可恢复两格生命。圣器页可重读回响。解剖剧场的回响在地窖内。
- **职业**　矿石 3 份加药草 2 份合成法师印记，木材 3 份加药草 2 份合成游侠印记。在存档点或已唤醒的圣器旁（琴厅除外），从职业页休息至夜晚，再选择对应仪式并静止 8 秒。移动、攻击、受伤或换房会中断，印记保留。职业可切换，共享技能冷却，骑士和彼岸骑士的基础动作继续保留。
- **神格**　每枚新圣器推进一天。三职业齐备成为半神，冥域祭坛会给出太阳神印记。第 12 至 14 夜静止 12 秒可成神，死亡后神力消退，返还印记。时间停在第 14 夜，仍可补做仪式。
- **实战**　奔跑消耗耐力，停步恢复，法力持续回复。骑士的 G 战斗复苏恢复两格生命，法师和游侠的 G 能冻结回响敌人。剧院开幕时命中越多，导演的紫光越宽，按 W 合幕可压制。工坊的金甲可用蓄力或 Q 击碎。诊所的幸存者会削弱斗兽场看守。
- **回桥**　赐器室、诊所、祭坛的三件神器分别提高回蓝、生命上限和职业攻击。与黎明罗盘合鸣后，剑结局会改变。集齐十二件圣器，桥心可按 F 挑战第十三席。击破三阶段后再走向剑，有一段额外尾声。进入任一结局房间后仍可回头，靠近中央再按 W 确认。

物品定义、职业印记配方、仪式资源和耐力法力组件来自旧版《逐神终焉》地图工程。当前版本按单人横版路线适配，使用 2D 实时回响战和事件推进的十四日历，未接入旧版六大陆多人模拟与其存档。系统代码见 [scripts/journey](scripts/journey)，原始配方见 [progression/data](progression/data)。

封面和暂停菜单都能打开游戏设置。W / S 选择，A / D 调整总音量、探索音乐、显示模式和随行偏好，Esc 保存到 `user://preferences.cfg`。探索音乐在进入琴厅时淡出。三段循环配乐和操作音效由 [belfry_score.py](art_pipeline/belfry_score.py) 合成，重建需要 NumPy 和 SoundFile。项目保留原内部名称 Faultline Station，Windows 的进度仍在 `%APPDATA%\Godot\app_userdata\Faultline Station`。

运行 `godot --path . --disable-vsync --fixed-fps 60 --script res://tests/presentation_test.gd -- --capture` 可验证设置、地图、暂停、随行、战斗和返回封面并输出截图。测试时建议将 APPDATA 指向项目的 `.godot/qa-profile`，隔离偏好文件。

运行 `godot --path . --headless --fixed-fps 60 --script res://tests/journey_test.gd` 可在内存存档中检查封面、行记、战斗、职业仪式、十二处交互、隐藏挑战和三条结局。去掉 `--headless` 并在命令末尾添加 `-- --capture` 可输出实机截图到 `.godot`。

## 斗兽场 · 裂隙看守

从赌坊向右穿过铁栅廊，或从祭坛向左穿过裂石栈道。在斗兽场中央的金色光点按 F 挑战看守。若已在诊所唤醒稀释圣水，看守的生命从 22 降为 19，开场也会认出归人灯。胜利后获得闸门钥，自动保存。途经此地可以直接通过。

想先试试手感，在游戏封面按 **F6**，再按 **F** 开战。练习中按 F6 重置，Esc 菜单可返回封面。练习不会写入主线存档。也可直接运行 [WardenPractice.tscn](scenes/levels/WardenPractice.tscn)。

| 动作 | 应对 |
| --- | --- |
| 看守收拳，地上亮起红线 | 正面按住 L 可挡。白线合拢时按 L 可弹反，再按 J 追击。也可跳过，或绕到背后。 |
| 单手拉链，金线跟随脚步 | 靠近看守，让青色菱形出现在它头顶。听到锁扣声、金线转紫后，往侧面跑出范围。铁闸能困住看守，扣除 4 点生命，留下 1.6 秒的追击时间。跳跃和格挡都躲不开落闸。 |
| 半血后胸锁裂开，双拳举起 | 靠近看守，站在两枚青色标记之间继续进攻，或在白线合拢前起跳。单跳即可越过紫焰。 |

用 `godot --path . --headless --fixed-fps 60 --script res://tests/warden_test.gd` 验证无伤通关、受击、存档、重试和练习入口。角色分层图由 [build_warden.py](art_pipeline/build_warden.py) 绘制，需要 Pillow。三段机械音由 [warden_score.py](art_pipeline/warden_score.py) 合成。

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

**登塔**　灵魂骑士从黄昏桥台出发。按 A 随引魂鱼向左，靠近藤蔓按住 W 上西台。走到右侧灯旁，按 D 和空格向右跳，在空中按住 W 抓绳。按住 D 荡向东台，再按空格松手。东台的藤蔓直达钟楼，靠近铜钟按 J 敲响，再走到钟下按 W 前往短梯。落回桥台时，按 E 可回到已激活的最高平台，生命值不变。旧版桥外存档仍从桥台起步。

**练剑（可选）**　从起点往右走，面向旧影按 J，引出一次无伤回击。按住 L 格挡，或等两条白线合拢时按 L 弹反。第一次挡住可得 5 银币，之后仍能练习。

**采药（可选）**　跳上桥台和东台的小石架，分别按 F 采药。按 B 打开行记，在背包页选「调制露水药剂」按 E，受伤后按 V 使用。两株药草各可采一次，采集和首次格挡自动保存。

**三尾归潮（可选）**　海退到天上，小满要找回三条走散的鱼。按 M 查看它们的位置。绕过旧影走到桥台右端，在西台的灯左侧连续跳起，再去钟楼长廊左端。靠近金鱼就会带它归队，每尾都会自动保存。集齐后得到 12 银币，奖励只领一次。敲钟会把云海唤回，已归队的金鱼会跟随云鲸。进门前还能折返寻找，三条都回家后，在短梯按 C 听小满的后续对白。

封面和云上钟楼共用暮色与蓝潮两套光色。云鲸、布旗、门洞、云阶涟漪和鱼群由 [BelfryTide.gd](scripts/levels/BelfryTide.gd)、[SkyWhale.gd](scripts/levels/SkyWhale.gd) 和 [BelfryShoal.gd](scripts/levels/BelfryShoal.gd) 绘制。运行 `node art_pipeline/tide_audio.mjs` 可重新合成鲸鸣与续跳声。

运行 `godot --path . --fixed-fps 60 --script res://tests/returning_shoal_test.gd -- --capture` 可用正常移动、跳跃和攀爬输入检查完整寻鱼路线、空中存档、敲钟、重载和过门，截图保存到 `.godot/guide-shoal-*.png`。

运行 `godot --path . --headless --fixed-fps 60 --script res://tests/belfry_guide_test.gd` 可检查陪练、采药与制药、平台回返、存档恢复及进入天界走廊。

- 改房间位置、路线、地板和拾取点，编辑 `scripts/descent/DescentLayout.gd`。
- 打开 `scenes/levels/DescentParallaxPreview.tscn` 并按 F6 查看三层路线和各房间。用左右键查看路线接缝，用 Page Up / Page Down 切换预览。
- 视差贴图、原图对应关系和补绘记录见 [视差素材](assets/descent/parallax/README.md)。家具和柱脚跟随地面坐标，远处的井壁和空气中的微粒保留视差。
- 原版像素素材由 `art_pipeline/build_descent_art.py` 生成，补绘背景、石材和门洞由 `art_pipeline/build_descent_details.py` 整理。更新底图后运行 `python art_pipeline/repaint_descent_ground.py` 重建各房间、廊道、桥面、短梯和半圈平台的地面。此脚本依赖 Pillow 和 NumPy。剧院、诊所的地面底图由 `art_pipeline/build_descent_floors.py` 生成。
- 运行 `python art_pipeline/build_descent_passages.py` 可重建九段短廊。运行 `python art_pipeline/build_descent_thresholds.py` 可重建场景里的石阶、门槛和半圈平台栏杆。两个脚本均依赖 Pillow。
- 原始 CC0 素材与作者来源见 [素材来源](assets/descent/SOURCES.md)。

## 赐器室 · 卡农舞者

在 Godot 打开 [琴厅](scenes/levels/Treasury.tscn) 按 F6，骑士会站在舞者左侧的白键上。她是弦歌之神留下的执念。舞步、预警音和反击窗口共用[原创钢琴曲《未落的终音》](scripts/descent/TreasuryCanonScore.gd)的节拍，G 小调，每分钟 80 拍。

- **跳斩**　开场的金色齿轮会亮 1.2 秒。面向她，同时按空格和 J。错过也可以等下一轮第 6 拍。前三格可以用跳斩或迎击后的追击打掉。
- **慢刀与快刀**　低音起，舞者提膝展臂，两拍后沉身横扫。她会跃起半转，在高音响起一拍后压低身姿返扫。红线标出她锁定的路径，线条合拢、手边闪白时按空格跳过。解锁冲刺后也能按 K 穿过。想反击就稍早按 J，让剑在她出手前的闪光中或低扫碰到你之前命中。她会收招、放低齿轮，趁机站在地面按 J 追击。
- **引身**　在她身边未亮的白键上停留一秒，她会引你转身。移动、跳跃或冲刺可脱离。连续踩错黑键时，她会先鞠躬，再踏响那枚琴键。低扫、错音和音符分别扣除最大生命值的 6%、5% 和 4%，都不会致命。
- **架剑**　面向舞者，低扫将至时按 L。弹反成功时金色菱形亮起，舞者会放低齿轮。半秒内按 J 可直接接重劈。持续按住 L 可以挡住正面的低扫和音符。踩错琴键仍会受罚。
- **变奏**　三段各有 16 步，舞者从左侧、右侧和交错路线起舞，在滑步间穿插大跳和换向半转。站在白键上避开音符，或按 J 击散。舞者在每段末尾放低齿轮 3 秒，面向她按 J 连击、按 U 或蓄力重斩。普通命中扣一格，满蓄最多扣四格，完整避开一段扣两格。伤害最多结算到当前阶段结束。
- **邀舞**　九格清空后，舞者会收势跪坐。靠近按 E 交谈，再按 E 推进。中途离开可以续谈，存档也会保留停战与对白进度。对话结束后，走近她伸出的手，每 8 拍踩中标亮的白键。尽早落脚并停步，骑士会抚胸致意、并步、托腰，引舞者从臂下转身。踩得晚会缩短舞步，跳跃、冲刺或走开可退出，重新牵手即可继续。
- **谢幕**　合奏 4 段后，两人会相向行礼。回到白键上拾取宝石皇冠。回台座旁按 E 可重奏 40 小节全曲，按 S 返回断拱廊。

共舞时，两人按 80 BPM 的同一拍点换重心。骑士先向前迈步，再交叉收脚，抬臂引舞者转身，最后屈膝托住她。滑步、托举和下腰共用牵手姿势，抬臂的终点也是转身的起点。反向播放抬臂和邀舞帧即可放手。

使用 `godot --path . --headless --fixed-fps 60 --script res://tests/treasury_canon_test.gd` 测试快慢刀、跳斩、迎击、两条通关路线、战后续谈、共舞中途退出与重进、逐帧牵手误差和谢幕奖励。

## 骑士动作

按 Esc 查看[暂停菜单](art_pipeline/previews/knight-pause.png)里的[全身立绘](assets/descent/player/knight_portrait.png)。骑士掀起象牙翼盔的面甲，露出压低的眉峰和疲惫的眼睛。盔顶那道折裂一直延伸到眉沿。他把云上钟楼换下的旧钟绳绕了两圈，绑住凹陷的肩甲。背对镜头爬藤时，仍能认出盔裂和肩上两道斜绳。

暗钢胸甲下露出软腰封，肘、髋和膝弯留出活动空间。手套指节和膝甲磨出亮边，靴头沾泥。褪红的分叉短披风缝过一块深色补丁，攀爬、翻窗和共舞时收向背侧。青晶保留在胸前和护手，剑刃上有两处格挡缺口。实体剑从握点到剑尖的投影缩短 14%，最宽处的半宽从 8 像素减至 5.5 像素。命中时剑光延伸到原来的剑尖轨迹。

所有姿势按脚底定位，含盔翼站高约 96 像素，与卡农舞者相近。身体碰撞框仍为 22 × 32，披风、盔缨和剑光不参与受伤判定。

[立绘前后对照](art_pipeline/previews/knight-portrait-compare.png) · [同帧动作对照](art_pipeline/previews/knight-motion-compare.png) · [动作慢放](art_pipeline/previews/knight-compare.gif) · [天界与冥域剪影](art_pipeline/previews/knight-contrast.png)。慢放按图集帧序比较两版造型，实际出招节奏以游戏为准。[旧版实机录像](art_pipeline/previews/knight-showcase.mp4)和[旧版循环](art_pipeline/previews/knight-loop.gif)保留作历史参考。

- **奔跑**　平地一个完整步幅为 97.6 像素，默认移速下每 0.4 秒循环 24 帧。起跑从站姿进入，刹停按当前落脚相位选帧。楼梯使用更短的 64 像素步幅。
- **J 普攻**　依次为横斩、上挑、突刺、低扫、重劈。每招 0.45 秒，最后 0.16 秒可提前按一次 J，收招后 0.30 秒内也可接下一招。出招时能以 24% 移速前后调整位置，方向保持到收招。长按 J 不会自动重复。空中按 J 跳斩，钟下按 J 转向铜钟并向上敲击。
- **U 五连**　可单独按一次，也可在任一普攻中按 U 接入。左右交替横切，回身迈步，上挑举剑，最后提膝跃起劈落。五段各用 21、18、16、23、40 个物理帧，每段独立命中一次。动作节奏参考 [Woden21《大剑五连击》](https://www.bilibili.com/video/BV1aEqHBgEtx/)，姿势与剑光由本项目生成。
- **I 蓄力**　按住时站定，头顶三颗菱形依次点亮。0.45、0.90、1.35 秒分别达到一、二、三阶。松开时挥出重斩，未到一阶、第一阶、第二阶和满蓄分别造成 1、2、3、4 倍基础伤害。
- **L 格挡**　按住防御正面攻击，A / D 转身。抬剑后的前 0.15 秒内接住攻击可触发弹反，随后 0.50 秒内按 J 可接重劈。连续抬剑间隔不到 0.35 秒时只能普通格挡。背后受击不受保护。
- **衔接**　普攻和五连的剑光命中帧过后，可按住 I 或 L 取消收招。起跳或使用已解锁的冲刺可中止五连和蓄力。可试试 J → J → U，在想收住的那一击按住 L。
- **收招**　蓄势时屈膝后坐，后脚蹬地带动腰胯，肩甲和剑随后转出。普通挥击回到同一持剑姿势，连续五击沿用上一击的脚位。站定后收剑，起跑时用前四帧收剑。切入格挡或蓄力时，最后三帧随势动作和新状态并行。
- **受击**　骑士按击退方向后仰、抬脚，短暂失衡后重新屈膝站稳。琴厅的 0.14 秒受击提示也从冲击帧开始，不追加硬直。
- **攀爬**　抓藤和抓墙先伸手，再屈膝贴稳。原有 24 帧中，0–2 帧够取，3–5 帧抓稳，6–7 帧静挂，8–23 帧按实际位移每 40 像素循环一次，下爬反播。藤蔓上松开 W 或 S 停住，爬到顶端自动翻上平台。荡绳时按空格放手。脱离后落地按下落速度屈膝，持续约 8 个物理帧。
- **教堂与工坊**　教堂按 W 抓绳，向右荡到墙沿后按住 W，再用 A / D 沿石块横移到拉杆前按 W。拉下拉杆后，在下层按 E 重新乘梯。钟表工坊的锤子自动拾取。面向蓝窗按 J 上步挥锤，回到地面再按 W 翻窗。翻窗约 0.56 秒，撑过窗台后切换场景，在诊所落地起身。过门、抓绳、受击和死亡会中断当前挥击。

三张图集均可直接运行。用 Node.js 22.15 或更新版本执行 `node art_pipeline/build_knight.mjs` 重绘，执行 `node art_pipeline/check_knight_attacks.mjs` 检查关节可达范围、剑刃离地和连续动作交接。对应源文件为[像素绘制](art_pipeline/build_knight.mjs)、[奔跑步态](art_pipeline/knight_run.mjs)、[战斗姿势](art_pipeline/knight_attacks.mjs)和[立绘生成记录](art_pipeline/knight_portrait.md)。

| 图集 | 排列 | 单元尺寸 | 单元内脚底坐标 |
| --- | --- | --- | --- |
| [移动和交互](assets/descent/player/knight.png) | 29 行，每行 24 帧 | 144 × 112 | (90, 104) |
| [攻击](assets/descent/player/knight_strikes.png) | 15 列，每列 27 帧 | 264 × 150 | (110, 144) |
| [蓄势、格挡和收剑](assets/descent/player/knight_stances.png) | 7 列，每列 27 帧 | 264 × 150 | (110, 144) |

动作行列顺序与帧选择见 [Knight.gd](scripts/player/Knight.gd)。攻击图集从 0 开始计数，第 15 帧与物理命中同步。抓绳握点在脚底正上方 61 像素。

[舞姿脚本](art_pipeline/knight_ballroom.mjs) 随图集生成 [逐帧手位](assets/descent/player/knight_gloves.json)。[双人舞](scripts/descent/TreasuryDuet.gd) 用琴曲的同一拍点选择骑士帧和舞者姿势，舞者的手臂按手套位置弯曲。

[攀爬、受击和交互姿势](art_pipeline/knight_motion.mjs)也由同一生成脚本绘制。重新导入后，可用带图形渲染的 Godot 输出[挥击和受击](art_pipeline/previews/knight-force.png)、[攀爬和翻窗](art_pipeline/previews/knight-grips.png)、[双人舞](art_pipeline/previews/knight-duet.png)、[移动与跳跃](art_pipeline/previews/knight-stride.png)、[五连与架剑](art_pipeline/previews/knight-swordplay.png)和[明暗对照](art_pipeline/previews/knight-contrast.png)。明暗对照按 640 × 360 分别取天界走廊和冥域斗兽场的远景底板，使用骑士着色器和各自的区域反光色。

```powershell
node art_pipeline/build_knight.mjs
node art_pipeline/check_knight_attacks.mjs
godot --path . --headless --script res://art_pipeline/prepare_knight_portrait.gd
godot --path . --headless --import
godot --path . --fixed-fps 60 --script res://art_pipeline/preview_knight.gd
```

以下测试在独立运动场景或内存存档中运行，覆盖正背向与倒置受击、跑动收剑、格挡衔接、墙面预抓、藤蔓静挂与落地、双向横移、不同高度的撑窗位置和室内落地。共舞测试见上方「赐器室 · 卡农舞者」。

```powershell
godot --path . --headless --fixed-fps 60 --script res://tests/knight_motion_test.gd
godot --path . --headless --fixed-fps 60 --script res://tests/knight_combo_test.gd
godot --path . --headless --fixed-fps 60 --script res://tests/knight_greatsword_test.gd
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

