"""在隔离主场景逐区下潜、游动并返船。仅检查组件挂载，不验证真实拾取、入包或结算。"""

import argparse
import os
from pathlib import Path
import shutil
import sys


ZONES = ("w1", "s1", "e1", "n1")
CHECK = "visual-coast-roundtrip"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("zones", nargs="*", type=str.lower, help="按指定顺序检查，默认 w1 s1 e1 n1")
    parser.add_argument("--require-pickups", action="store_true",
                        help="每区至少挂有材料、收藏品、宝箱或 ReefTrip 采集点之一，否则返回非零")
    parser.add_argument("--frames", type=Path, help="输出连续实机帧到新目录，每区单独编号，30 帧/秒")
    args = parser.parse_args()
    zones = args.zones or ZONES
    if set(zones).difference(ZONES) or len(set(zones)) != len(zones):
        parser.error("仅支持 w1 s1 e1 n1，每区只传一次")

    # 以项目目录为准，兼容从技能镜像调用。
    roots = [Path.cwd(), *Path(__file__).resolve().parents]
    root = next((p for p in roots if (p / "scripts/run_verification.py").is_file()), None)
    if root is None:
        parser.error("请在游戏项目根目录运行")
    sys.path.insert(0, str(root / "scripts"))
    import run_verification as verify

    # 仅给本进程注册检查。项目和存档隔离、退出码、日志和报告仍由统一验证器管理。
    isolate = verify.isolated_project
    log = None

    def with_probe(run_dir, **kwargs):
        nonlocal log
        project, user = isolate(run_dir, **kwargs)
        if project != run_dir / "project" or not user.startswith("sea-verification/"):
            raise RuntimeError("未获得隔离工程和存档")
        shutil.copyfile(Path(__file__).with_suffix(".gd"), project / "tests/coast_roundtrip.gd")
        log = run_dir / (CHECK + ".log")
        return project, user

    verify.isolated_project = with_probe
    verify.TESTS[CHECK] = ("tests/coast_roundtrip.gd", rf"\[roundtrip\] returns={len(zones)} failures=0")
    os.environ["SEA_ROUNDTRIP_ZONES"] = ",".join(zones)
    os.environ["SEA_ROUNDTRIP_PICKUPS"] = "1" if args.require_pickups else "0"
    if args.frames:
        dest = args.frames.resolve()
        if root / "godot" in dest.parents:
            parser.error("录像应保存在运行工程外")
        try:
            dest.mkdir(parents=True, exist_ok=False)
        except OSError as exc:
            parser.error(str(exc))
        os.environ["SEA_ROUNDTRIP_FRAMES"] = str(dest)
    else:
        os.environ.pop("SEA_ROUNDTRIP_FRAMES", None)
    mac_app = Path("/Applications/Godot.app/Contents/MacOS/Godot")
    if mac_app.is_file() and not shutil.which("godot"):
        os.environ.setdefault("GODOT", str(mac_app))
    label = "coast-main-pickups" if args.require_pickups else "coast-main-roundtrip"
    sys.argv = [sys.argv[0], CHECK, "--label", label, "--timeout", "380"]
    code = verify.main()
    if log and log.is_file():
        for line in log.read_text(encoding="utf-8", errors="replace").splitlines():
            if line.startswith("[roundtrip]"):
                print(line)
    return code


if __name__ == "__main__":
    raise SystemExit(main())
