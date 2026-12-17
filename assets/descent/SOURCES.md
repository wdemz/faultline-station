# 逐神终焉素材来源

| 作者 | 素材 | 授权 | 工程用法 |
| --- | --- | --- | --- |
| rubberduck | [Pixel Art Castle Tileset](https://opengameart.org/content/pixel-art-castle-tileset) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 裁切凹凸石砖、柱面、锁链、烛台、门和木梁。按三个区域的材质亮度重配色，嵌入房间和地形图块。 |
| Jetrel | [castle platformer](https://opengameart.org/node/6874) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 从第二层室内视差图裁切吊灯，去底色后重配色，布置在真域赌坊。 |
| Luis Zuno (ansimuz) | [Gothicvania Town](https://opengameart.org/content/gothicvania-town) | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 将远处屋顶、房屋、街灯、招牌、木箱和铁窗重配色后用于长街门厅、后台通道和铁栅廊。源图为 `source/town-*.png`。 |

下载的源图位于 `source/`。本工程的像素素材脚本负责合成房间、光影、远景和过渡建筑。上表所用图像均采用 CC0，可用于商业作品和二次加工。

## 骑士立绘

暂停菜单的[骑士全身像](player/knight_portrait.png)由内置 image_gen 生成，保留原始透明通道。游戏中的像素动画由[绘制脚本](../../art_pipeline/build_knight.mjs)逐帧生成。

<details>
<summary>立绘生成提示词</summary>

```text
Use case: stylized-concept
Asset type: transparent full-body hero illustration for the pause screen of a gothic 2D side-scrolling fantasy game, one original knight.
Primary request: Design an original melancholy, commanding knight of a ruined celestial bell tower. A tall and lean fully enclosed figure, elegantly elongated legs, broad pointed shoulders, narrow waist. Calm and imposing, standing upright in a dramatic three-quarter view facing towards the RIGHT side of the image. Head slightly bowed to the right, one relaxed lowered gauntlet holds an elegant long straight silver sword pointing diagonally down to the lower RIGHT, tip close to the ground. Other hand empty. Both feet visible. Strong silhouette, grounded asymmetrical stance.
Design: angular midnight blue-black plate, crisp cool silver edge lights, articulated overlapping blade-shaped pauldrons, old brass edging on the pauldrons and belt, one small icy turquoise elongated diamond cathedral-window gem at the breast. Unique closed, sleek beaked armet with a swept brass feather fin at the temple, single very narrow luminous turquoise slit looking right in the black faceplate. No skin or face. A long wind-swept forked scarlet horsehair crest streams LEFT from crown, deep carmine scarf, heavy crimson cape rippling to the left with a torn, forked, gold-trimmed hem. Slim split tabard. Keep ornamentation selective, large legible color blocks and clean negative shapes. Silver sword has a bright cyan central line and an antique gold wing-shaped guard.
Style: high-end hand-inked dark fantasy action manhwa key art with painterly gouache cel shading, expressive angular graphic brush shadows, sharp rim highlights, deep indigo reflected light and glowing cyan accents, very restrained warm glints, strong contrast and refined draftsmanship. Beautiful readable silhouette at small scale. No photorealism, no 3D, no chibi.
Composition: portrait 2:3, use full canvas height with small clear padding above crest and below boots. Fit ALL cape, crest, sword and both feet within frame. Character is the sole subject on true transparent alpha, no ground, no shadows outside the character, no particles, no scenery, no lines or frame or writing or logos. No wings, horns or floating objects.
```

</details>

