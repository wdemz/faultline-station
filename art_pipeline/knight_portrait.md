# 钟魂剑客

他曾替云上钟楼守夜。最后一次钟响后，他用断掉的钟绳把旧肩甲重新系好，带着耳边那一缕不肯熄灭的青火下了桥。银发下的旧伤、两道金绳和缺口长剑，是这段往事留在人物身上的线索。这是本次的美术设定，游戏对白与主线保持原样。

[立绘源图](knight_source/soul.png)经 58 色调色板处理为 [230 × 344 立绘](../assets/descent/player/knight_portrait.png)。封面、暂停和头像共用这一张图。动作由像素绘制脚本生成，肩部和骨盆分别带动围巾和燕尾，耳后火焰按世界方向向上卷动。侧身行礼时先抚胸，再从髋部俯身。

| 图集 | 排列 | 单格 | 脚底坐标 |
|---|---|---|---|
| [移动与交互](../assets/descent/player/knight.png) | 29 行，每行 24 帧 | 144 × 112 | 90, 104 |
| [剑招](../assets/descent/player/knight_strikes.png) | 15 列，每列 27 帧 | 264 × 150 | 110, 144 |
| [防御与蓄力](../assets/descent/player/knight_stances.png) | 7 列，每列 27 帧 | 264 × 150 | 110, 144 |

在项目根目录用 Node 22.15 以上和 Godot 4.7.2 重建。动作顺序见 [Knight.gd](../scripts/player/Knight.gd) 的 ROWS、STRIKES 和 STANCES。剑招命中落在从零开始的第 15 帧。最后一条命令输出 30 fps 预览序列，五连击按半速展示。

```powershell
node art_pipeline/build_knight.mjs
node art_pipeline/check_knight_attacks.mjs
godot --headless --script res://art_pipeline/prepare_knight_portrait.gd
godot --headless --import
godot --headless --script res://art_pipeline/soul_reel.gd
```

## 旧版骑士立绘存档

[暂停菜单实测](previews/knight-pause.png) · [新旧立绘](previews/knight-portrait-compare.png) · [新旧动作](previews/knight-motion-compare.png) · [明暗场景](previews/knight-contrast.png)

## 造型与生成

这次用内置 ImageGen 编辑旧版透明立绘。骑士从云上钟楼带走了一截换下来的钟绳，用它固定被砸凹的肩甲。两道斜绳和象牙盔顶的折裂是仅有的两处个人记号。它们是美术设定，未增加剧情事件或道具。侧脸露出紧闭的嘴和带倦意的眼窝，待机时眨眼，迎战时压眉，受击和躬身行礼时短暂闭眼。背面沿盔壳保留裂纹，让攀藤和横移帧也能辨认。

[原始透明图](knight_source/portrait.png)保存在 Godot 忽略的源文件目录。用[立绘处理脚本](prepare_knight_portrait.gd)按 640 × 360 暂停菜单里的实际绘制区域生成 [230 × 344 成品](../assets/descent/player/knight_portrait.png)，限定为 44 色和二值透明。原图保留，可重复构建，无需再次调用图像模型。

```powershell
godot --path . --headless --script res://art_pipeline/prepare_knight_portrait.gd
godot --path . --headless --import
```

[实机绘制脚本](build_knight.mjs)按原有骨架独立生成三张动作图集。肩绳、护手擦痕、膝甲凹痕和剑刃缺口跟随各自部件，披风补丁跟随布料折线。握点、牵手位置和第 15 帧的原剑光落点沿用既有动作轨迹。

## 立绘提示词原文

Edit the supplied original knight portrait into ONE finished full-body transparent pixel art pause menu sprite, tall 2:3 canvas. Keep the same adult athletic proportions, three-quarter view looking right, separated planted boots, stance, paired swept ivory temple wings, and one greatsword held diagonally down to the lower right with its point a little above the floor. Center the entire figure including sword with small clear margins. True transparent background, no vignette, no floor, no shadows outside the figure.

This is a weathered belfry climber. Lift the ivory brow visor high to expose a very readable warm tan human face, dark tousled short hair at the temples, weary hooded pale turquoise eye with heavy dark brow, tired lower lid, lean jaw with slight dark stubble and closed mouth. Restrained resolve, looking into the distance. Two personal details MUST be prominent: one dark jagged lightning-shaped fracture across the ivory helmet dome down to the brow, and exactly TWO parallel diagonal wraps of thick, fraying honey ochre braided bell rope binding a single small battered blue-black steel pauldron on the near shoulder (viewer's left). Remove the ornamental white shoulder feathers. Other shoulder is smaller. Short torn tuft of faded rust-red crest just behind helmet, shorter than the wings. Folded brick red scarf and very SHORT asymmetric split brick-red half cape behind one shoulder, torn ends blowing left ending at waist height, one dark sewn patch and pale stitches. Leave all legs clear. Replace the long tabard with a short split cloth at belt. Dark cold slate segmented half plate, one small cyan diamond on breastplate, flexible dark leather at waist, elbows and thighs, leather belt, steel vambraces and greaves. Grouped chips of bare metal on scraped knuckles and dented silver knee caps, oxidized brown edges and muddy boot toes. One practical two-handed straight broad greatsword about as long as 85 percent of his height in total, blade about one third chest width, dark steel flat with a tapered point, worn bright bevel with two visible small edge nicks, one small cyan stone at compact brass guard, leather grip. Keep equipment simple and visibly used.

High-end 1990s gothic fantasy game pixel art. Strong silhouette, deliberate visible SQUARE pixel clusters like a 220 by 330 native sprite enlarged with nearest neighbor, limited color ramps, hard-edged cel shadows and selective dark outlines. No airbrush, antialiasing, soft gradients, noise, glow, lettering, frame, loose accessories, long cloak, long plume, face mask or symbols.
