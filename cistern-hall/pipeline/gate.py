"""Quality gate: read the pipeline artefacts and print PASS / FAIL / INFO per
threshold, then exit non-zero if the *shipped* variant is off target.

    python scripts/gate.py                # 默认以变体 A 为交付主体
    python scripts/gate.py --variant b    # 以全 3D 变体为交付主体
    python scripts/gate.py --strict       # 两个变体都必须全过

阈值写死在下面；改这里就等于改验收标准。
"""
from __future__ import annotations

import argparse
import json
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "out")

MIN_ASSETS = 10
MAX_ASSET_TRIS = 20000
MAX_RESIDUAL_PX = 3.0
SCORE_TARGET = 0.80
COLOR_TARGET = 0.80
STRUCT_TARGET = 0.70


def load(name, sub="analysis"):
    p = os.path.join(OUT, sub, name)
    if not os.path.exists(p):
        return None
    with open(p, encoding="utf-8") as f:
        return json.load(f)


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--variant", choices=["a", "b"], default="a",
                    help="交付主体变体（决定哪些项算硬性失败）")
    ap.add_argument("--strict", action="store_true", help="两个变体都必须全过")
    args = ap.parse_args()

    rows = []

    def check(label, ok, detail, advisory=False):
        rows.append((label, bool(ok), detail, advisory))

    spec = load("scene_analysis.json")
    calib = load("calibration.json")
    b25 = load("build_report_2_5d.json")
    b3d = load("build_report_full3d.json")
    s25 = load("score_final.json", "renders")
    s3d = load("score_full3d.json", "renders")

    if spec:
        n = len(spec.get("assets", []))
        check(f"资产数 ≥ {MIN_ASSETS}", n >= MIN_ASSETS, f"{n} 个")
        check("UI 遮挡已登记", "occlusion_boxes" in spec.get("meta", {}),
              str(spec.get("meta", {}).get("occlusion_boxes")))
    else:
        check("解析文件存在", False, "缺少 out/analysis/scene_analysis.json")

    if calib:
        res = calib.get("max_residual_px")
        check(f"标定残差 ≤ {MAX_RESIDUAL_PX} px",
              res is not None and res <= MAX_RESIDUAL_PX, f"{res} px")
    else:
        check("标定文件存在", False,
              "缺少 out/analysis/calibration.json（可 --no-calib 复用旧值）")

    primary = "A 2.5D" if args.variant == "a" else "B 全3D"
    for tag, b in (("A 2.5D", b25), ("B 全3D", b3d)):
        if not b:
            continue
        adv = (tag != primary) and not args.strict
        worst = max(b.get("per_asset_tris", {"-": 0}).values() or [0])
        check(f"{tag} 单资产面数 ≤ {MAX_ASSET_TRIS}", worst <= MAX_ASSET_TRIS,
              f"最大 {worst}", adv)
        tot = b.get("totals", {}).get("triangles", 0)
        limit = b.get("budget", {}).get("scene_limit", 300000)
        check(f"{tag} 场景面数 ≤ {limit}", tot <= limit, f"{tot}", adv)

    for tag, s in (("A 2.5D", s25), ("B 全3D", s3d)):
        if not s:
            continue
        adv = (tag != primary) and not args.strict
        check(f"{tag} 综合匹配 ≥ {SCORE_TARGET}", s.get("overall", 0) >= SCORE_TARGET,
              f"{s.get('overall')}", adv)
        check(f"{tag} 色彩 ≥ {COLOR_TARGET}", s.get("color", 0) >= COLOR_TARGET,
              f"{s.get('color')}", adv)
        check(f"{tag} 结构 ≥ {STRUCT_TARGET}", s.get("structure", 0) >= STRUCT_TARGET,
              f"{s.get('structure')}", adv)

    width = max(len(r[0]) for r in rows) + 2
    print(f"{'检查项':<{width}}{'结果':<7}实测")
    print("-" * (width + 28))
    failed = 0
    for label, ok, detail, adv in rows:
        if adv:
            verdict = "INFO" if not ok else "PASS"
        else:
            verdict = "PASS" if ok else "FAIL"
            if not ok:
                failed += 1
        print(f"{label:<{width}}{verdict:<7}{detail}")
    print("-" * (width + 28))
    total = len(rows)
    print(f"交付主体：变体 {args.variant.upper()}"
          + ("（strict：两变体都要过）" if args.strict else "")
          + f" · {total - failed}/{total} 通过")
    if failed:
        print("未达标项见上表 FAIL；按 SKILL.md「匹配度不达标时的标准动作」处理。")
    return 0 if failed == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
