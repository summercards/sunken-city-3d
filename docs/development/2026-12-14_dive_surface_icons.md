# 潜水图标与海面一致

2026-12-14 · [SEA-DIVE-R140](../features/dive/spec.md#dive-surface-icons) · [潜水账本](../features/dive/ledger.md)

[同倍率对照](../../../sea-work/dive-icons-1214/IconCompare.png) · [海面原图](../../../sea-work/dive-icons-1214/after/surface.png) · [下潜原图](../../../sea-work/dive-icons-1214/after/swim.png) · [选网前后](../../../sea-work/dive-icons-1214/NetCompare.jpg) · [电包前后](../../../sea-work/dive-icons-1214/BagCompare.jpg)

## 视觉基准与输入

同一正式 Main 中，先展开海面菜单，移开鼠标并释放背包焦点，待画面稳定后抓图；收起菜单，再从海面下潜。两张原图均为 1280×720，逻辑画布均为 1600×900。海面菜单和水下 HUD 的父节点缩放不同，直接比较按钮矩形会低估旧版差距。

- 常态圆底以海面 `launcher_icon.gd` 的 68 单位直径、42 单位剪影框为准。`DiveMapHUD` 把海面缩放除以潜水根节点缩放，只影响绘制。该窗口下直径为 68 × 0.9 × 0.8 ≈ 49 px；原水下背包约 58 px，三工具约 73 px。对 PNG 中线实测奶油内圈，两侧内边间距：海面背包 45 px，水下背包 45 px，环、网、铃分别 46、46、45 px。测试容差 2 px，实测最大差 1 px。
- 工具青绿底、选中暖金底，悬停给出键位；场景拾取和补给标记用 30 单位圆底和 19 单位剪影。氧气表沿用海面体力条的轨道尺寸和正常颜色，保留深度、发现数与 30% 橙、15% 红两档提示。[28% 提醒](../../../sea-work/dive-icons-1214/after/frames/21_oxygen_warning.jpg)和 [12% 危急](../../../sea-work/dive-icons-1214/after/frames/22_low_oxygen.jpg)均显示氧气瓶数量和 H 操作。没有改动耗氧或提示音阈值。
- 点击矩形保持原局部尺寸：环、网、铃 74×74，其余圆钮 60×60，上浮 135×52，当前动作 190×60。用视口鼠标事件点击头灯左沿内 2 个画布单位，位置在新圆外，照明状态仍成功切换。场景标记沿用原投影位置和 34 单位命中判定。没有修改导航、捕鱼、鱼群、库存、海面界面、01/02 地图内容或主场景。
- `tide_icons` 通过 `illustrated_icons` 复用海面 `action_bag.png` 和 `action_hand.png`，两图指纹与既有清单相符。`UI-ACTION-HANDDRAWN-001` 仍为 `pending_provider_terms_review`，字体沿用 `UI-FONT-LXGW975YUAN-SC-700`。没有新增贴图或 AssetID。只为与改前登记和最终实拍副本逐一核对过的 `dive_map_hud.gd`、`expedition/reef_guide.gd`、`ui/tide_{button,catch,icons,ink,paper}.gd` 和 `tests/test_tide_interface.gd` 更新运行清单指纹、字节数和验证引用。

## 验证与证据

全部 Godot 入口经 `scripts/run_verification.py` 隔离工程和用户数据，日志与 `report.json` 位于 `sea-work/verification/20261214-<批次>/`。真实渲染使用 Godot 4.7.2、Metal Forward+；下表预期故障与非预期脚本错误均为零。

| 批次 | 类型与入口 | 结果 | 入口退出码 |
| --- | --- | --- | --- |
| `151223-icons-before-d62774` | 实拍 `visual-tide-interface`，旧版 | 107 项，28 张状态图 | 0 |
| `153048-icon-scale-8d3e5d` | 实拍 `visual-tide-interface`，同画布海面参考 | 109 项 | 0 |
| `153722-icons-preview-dc518f` | 实拍 `visual-tide-interface`，第一版 | 179 项；复核后移开数量标、减轻小字、缩短悬停文案 | 0 |
| `154411-icons-match-9b55a3` | 实拍 `visual-tide-interface`，最终版 | 186 项；`sea-work/dive-icons-1214/after/` 下 5 张原始 PNG 和 `frames/` 中 29 张状态图 | 0 |
| `160036-icons-integration-cab127` | 无渲染 `seabed-materials`、`home-seabed-keepsakes`、`dive-maps`、`dive-transition` | 依次 106、563、926、508 项 | 各 0 |
| `160036-icons-integration-cab127` | 实拍 `visual-dive-maps` | 938 项，`project/outputs/dive-map-*.png` 共 11 张（旧九图、家园、返回海面）；旧图不显示家园专用工具 | 0 |

专项以真实按钮和键鼠事件覆盖切换工具、点选、生物命中后游近再取、开箱、用瓶、暂停耗氧、丢弃确认与撤销、恢复和深处上浮。三个窗口均验证九个常驻圆钮的边界、绘制直径和原热区。960×540 和 1280×720 按原尺寸成像；1024×768 窗口按比例留边，游戏纹理为 1024×576。未实测手柄、触屏或性能。

改动前同批另跑的 `visual-quick-tools` 未通过。尽管引擎退出 0 并打印 259 项零失败，`test_quick_tools.gd:239` 访问了不存在的 `Boat.route`，`:457` 调用了不存在的 `Boat.sail_to_point`，预期错误 0、非预期脚本错误 2，组合批次退出 1。未改船或放宽检查；尺寸依据来自潜水专项进入水下前的海面实拍。潜水运行仍有导航半径体素取整、异锚点覆盖尺寸和退出时 ObjectDB 残留警告，改前已有。

## 实机录像与复查

[潜水操作录像，27.08 秒](../../../sea-work/dive-icons-1214/DiveIcons.mp4) · [录像抽帧](../../../sea-work/dive-icons-1214/film/film-review.jpg) · [各地图实拍](../../../sea-work/dive-icons-1214/after/map-review.jpg)

`160446-icons-film-6cf211`：`FULL=1`，`WILD_OUT` 指向工程外新目录，使用 `python3 scripts/run_verification.py --label icons-film --timeout 480 visual-tide-interface`。真实渲染 186 项、0 失败，预期与非预期错误均 0，退出 0。650 帧连续，1280×720、24 fps，H.264 + AAC，按 `frames/cues.txt` 的帧号与分贝混入 24 次游戏提示音。FFmpeg 完整解码音视频退出 0，抽看 12 帧，未作人工听音。镜头与机位由用例分段控制，青花鱼实际拾取，其余七格为隔离演示数据；低氧由用例设置，开箱、用瓶与库存扣除走正式逻辑。

`check_architecture.py`（25 个独立服务）、`check_placed_positions.py`（52 个结构、0 警告）和 `git diff --check` 均退出 0。潜水设计与账本各 140 个条款，逐项对应；八份脚本与实录副本一致。全仓 `check_feature_contracts.py --sync` 及随后无参数检查均退出 1，未写入派生索引。改前 12 项，复查剩 11 项，均在改前列表中：`SEA-MOVE-R52` 缺账本行，另有 10 个非本次改动的运行资源指纹不符（主入口、角色、房间、引导及相关测试、贴图和抓图工具）。另有 51 条工程外证据链接未核验。未代改其他功能或刷新这些指纹。两次检查及改前日志见 `sea-work/dive-icons-1214/contracts-{sync,check,before}.log`。
