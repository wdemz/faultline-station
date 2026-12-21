# 交付说明 · 水下柱廊大殿 3D 场景

一张 650×276 的概念图 → 可导入引擎的 3D 场景。全流程可复现（`pipeline/` 为生成脚本）。

| 先看 | 文件 |
|---|---|
| 2.5D 变体最终画面（匹配 0.953） | `preview.png` |
| 与参考图逐像素对比 | `compare.png` |
| 全 3D 变体画面（匹配 0.648） | `preview_full3d.png` / `compare_full3d.png` |
| 场景结构 / 标定 / 灯光 / 用法 | `场景说明.md` |
| 踩坑与处理 | `异常记录.md` |
| 机读清单 | `assets_manifest.json` |

- **Godot 4.7**：`godot_project/`（2.5D）或 `godot_project_full3d/`（全 3D），打开即跑。
- **Unity / UE5 / Blender**：导入 `raw/cistern_full3d.glb`（17.8k 面）或 `raw/cistern_2_5d.glb`。
- 两个变体的 `.tscn` 都已从干净工程加载渲染验证（`verify_*.png`），材质与面数零丢失。
