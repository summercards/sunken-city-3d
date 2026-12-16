# 家园海底：游向修复与单次命中 · 2026-12-13

[潜水 R136–R138](../features/dive/spec.md#dive-simple-catch) · [潜水账本](../features/dive/ledger.md) · [移动账本 R34、R35](../features/move/ledger.md) · [实机短片](../../../sea-work/easy-dive/SimpleReefAndSwim.mp4) · [成片抽帧](../../../sea-work/easy-dive/film-preview.jpg)

## 玩家操作

空手点家园可捕生物，或对准按 **J**，直接使用泡泡环。点空水仍是游过去。**1 / 2 / 3** 可切换环、网、铃，**X** 收起。三者都只需命中一次，不要求先安抚、破壳或换工具。命中时发出区别于出手、入包的提示音，各目标独立闪圈，生物停在命中点。点远处手形标记先靠近，在身边再次点标记、点拾取或按 **G** 才入包。

- 环、网、铃分别为 14 / 10.5 / 17 米，出手 0.38 / 0.52 / 0.34 秒。`ReefTrip` 在出手期间和命中时复核目标、射程、遮挡和资源日。超距或主动取消不消耗目标，空手未成功出手不自动装备。
- 环和铃击晕单只，未取 40 秒后苏醒。网住不自行苏醒。以普通鱼为主目标时，网口还可覆盖半径 3.6 米（扩网后 5 米）内同样可达、未被遮挡的普通鱼；以实网覆盖数为准。逐只在 1.95 米内拾取，不远程发奖。
- `ReefEncounter` 只对表现子节点做 0.64 秒反应：青花鱼快速摆身，金鳞鲷低头侧翻，拟刺尾鲷翻滚，灯笼兔鱼仰头，螺壳河豚鼓起，极光狮鬃水母收伞。普通鱼吻端为局部 −Z，和兔鱼相反；用点积验证不是抬头。动作不挪动声呐和拾取点。
- 实拍发现名称挡住水母眼睛、普通鱼身上压着手形。`ReefGuide` 按静态体型投影把大型生物的标签和手形引到侧面，普通鱼手形错开鱼身；绘制与 `ReefSalvage.point_at` 共用 `badge_position`。空手能点水母伞部，伞外测试点不选中水母。标记与活鱼重叠时按屏幕距离选取，保留补给与拾取输入。
- `DiveSession` 仍只在家园装配 `ReefTrip`。六条普通鱼、三只奇异生物、一个三声贝遗迹，共十个声呐站点。家园不生成、追踪或奖励鲸鳐，不触发攻击、潮冲或额外扣氧。`SEA-CHAR-CORAL-LEVIATHAN-001` 仍为独立可用组件，未删除模型、未改手摆主场景，也未在 01、02 或其他海域新增 Boss。海面钓鱼不变。
- 声贝仍用回声铃解谜，珍珠近取。正式结算沿用 `DiveSession.settle_reef`、Inventory 和本潜次八格电包。实测七条鱼和一颗珍珠共八件，两条金鳞鲷合堆，占七格；另用独立电包验证第八格可装、第九种拒绝，不给玩家补造物品。验证了库存拒绝可重试、重复领取被拒、同资源日重建仅恢复未领目标。

## 游向：复现与修复

俯仰越过 90° 后，上一帧的接触或持具姿态分解成欧拉角可能带出 180° 偏航。原动作只重写 X、Z，继承了错误的 Y。现在水平朝向只由控制器驱动根节点；`SwimmingAction` 将碰撞后真实速度的垂直比例还原为俯仰，每帧重建完整躯干 `Transform3D`，面罩随实际运动抬头。`CaptureOutfit` 在当帧基础姿态上做局部叠加，不移动胶囊。另将真正松键滑行和零输入的导航区分开：保留对齐视角按 S 的倒蹼，点击路线或自动上浮不继承倒游。

`visual-diver-touch` 在家园持环连续走七段，每段 71 帧、60 Hz。逐帧量躯干方向跳变，每段末 19 帧以实际位移与躯干 +Y、面罩 +Z 的最小点积检查方向。原阈值不变：躯干 > 0.94，面罩 > 0.80，最大单帧转角 < 35°。另验主动倒蹼、点击接管、自动上浮首帧退出倒游及后续向上游，接触与交互动作不驱动胶囊。

| 输入段 | 修复前最大转角 | 修复后最大转角 | 修复后躯干 / 面罩最小点积 |
| --- | ---: | ---: | ---: |
| 斜潜 | 160.04° | 4.29° | 0.995 / 0.969 |
| 斜潜转平游 | 179.68° | 1.78° | 0.996 / 0.964 |
| 右游 | 4.02° | 4.02° | 0.997 / 0.964 |
| 急转向左 | 21.30° | 21.30° | 0.996 / 0.964 |
| 上游 | 3.77° | 3.69° | 0.993 / 0.894 |
| 垂直下潜 | 161.08° | 13.02° | 0.959 / 0.998 |
| 垂直下潜转平游 | 179.58° | 4.41° | 0.997 / 0.963 |

最后一段躯干点积原为 −0.999，意味着恢复水平时几乎完全朝反方向。修复后全段最大转角发生在主动左右反转，非下潜复位。对照见[原始日志](../../../sea-work/verification/20261213-214550-easy-heading-before-946451/visual-diver-touch.log)和[持具复验日志](../../../sea-work/verification/20261213-231439-simple-heading-centered-69f10f/visual-diver-touch.log)。

## 验证与故障记录

所有 Godot 用例经 `scripts/run_verification.py` 在 Autoload 前隔离用户数据。Godot 4.7.2，实渲使用 Metal 4.0 / Forward+ / Apple M6。下列批次均在工程相邻 `sea-work/verification/`，各含 `report.json` 和同名用例日志。检查数不与渲染样本数混加。

### 复现和中间批次

| 批次 | 结果、退出码和处置 |
| --- | --- |
| `20261213-214550-easy-heading-before-946451` | 实渲 `visual-diver-touch` 53 项中 12 项失败，exit 1，含俯冲翻转、面罩偏离、点击后仍倒游。 |
| `20261213-215807-easy-heading-fix-539cf7`、`20261213-215950-easy-swim-364f1e` | 首轮实渲游姿 53、装备 41；无头控制 490、水下体验 179，均 exit 0。 |
| `20261213-222013-easy-reef-handoff-f41d8e` | 实渲捕鱼 104、界面 103、游姿 53、装备 41，无头补给 19，均 exit 0。目检发现遮挡，后续补做侧标及伞部点选。 |
| `20261213-222212-easy-dive-regression-613aed` | 批次 exit 1。无头 `dive-transition` 308 项中 2 项失败；无头控制 490、体验 179、地图 926、材料 106、收藏品 563、实渲控制 518、观赏鱼 828 样本均 exit 0。 |
| `20261213-222944-reef-shallow-probe-51e4b8` | 无头过场 309 项中 2 项失败，exit 1，确认旧地图暂停上浮未立即解暂停并冻结、等待返回收幕超时。 |
| `20261213-223242-reef-shallow-recheck-484cd7` | 修正测试起点后，无头过场 509、实渲过场 412，均 exit 0。两图返航收幕、全闭、开幕见 [returns.jpg](../../../sea-work/verification/20261213-223242-reef-shallow-recheck-484cd7/returns.jpg)。 |

过场失败原因：`test_dive_transition.gd` 把两图统一放在水面下 3 米，旧图 `neon_garden_quarter` 不允许该高度。物理帧实测深度从 3.00 到 5.92 再到 6.037 米，位置夹限产生 −175.2 m/s 的假下潜速度，越过 6 米即时返航边界。仅修测试：旧图取自身 `MOVE_MAX_Y`，家园仍为水面下 3 米；等待三个物理帧，并增加静止和允许立即上浮的前置断言。未放宽原收幕断言或改生产门禁。见[诊断日志](../../../sea-work/verification/20261213-222944-reef-shallow-probe-51e4b8/dive-transition.log)。

### 最终专项与集成

| 批次 / 模式 | 入口与实际结果 | 退出码 |
| --- | --- | --- |
| [230511 · 实渲](../../../sea-work/verification/20261213-230511-simple-ui-swim-film-a87a55/report.json) | `visual-tide-interface` 107 项，键鼠、空水导航、实际拾取、侧标、水母伞部、低氧补给、暂停、丢弃确认及三档窗口。`visual-diver-touch` 56 项也通过，但侧拍首版裁头，下行另录。 | 各 0 |
| [230747 · 实渲与无头](../../../sea-work/verification/20261213-230747-simple-reef-film-a0ec5a/report.json) | 实渲 `visual-reef-trip` 106 项、`visual-capture-outfit` 41 项；无头 `dive-supplies` 19 项，含返航重潜后本潜次装备清空。 | 各 0 |
| [231439 · 实渲](../../../sea-work/verification/20261213-231439-simple-heading-centered-69f10f/report.json) | `visual-diver-touch` 56 项。录像机位固定 43°、跟随胶囊中心，取帧后恢复输入相机。重录的 497 帧用于成片。五个专项按最终版本计 329 项。 | 0 |
| [231451 · 无头](../../../sea-work/verification/20261213-231451-simple-dive-final-ce0c35/report.json) | `dive-control` 490、`underwater-experience` 179、`dive-maps` 926、`seabed-materials` 106、`home-seabed-keepsakes` 563、`dive-transition` 509。 | 各 0 |
| [231451 · 实渲](../../../sea-work/verification/20261213-231451-simple-dive-final-ce0c35/report.json) | `visual-dive-control` 518、`visual-dive-transition` 412；`visual-home-single-fish` 46 路 × 6 时刻 × 3 距离 = 828 个 MultiMesh 样本，每路最多一尾，不是 828 张截图。九项集成共 3703 项断言另加 828 个样本。 | 各 0，批次 0 |

所有批次登记的预期引擎错误均为 0。前三个失败批次的非预期项分别为 12、2、2 条断言；最终各入口 `passed`、`completion_marker` 均为真，预期、非预期错误及断言失败均为 0。库存拒绝、取消、重复领、过场加载失败回退为测试主动覆盖的业务分支。部分日志仍有导航区域边界同步、`agent_radius` 体素取整、Control 锚点尺寸和 ObjectDB 退出泄漏警告，未视为无警告，也未增加错误豁免。

**取证位置**：各批次截图位于 `project/outputs/`。231439 的 `touch_*.png` 和 [连续游姿抽帧](../../../sea-work/verification/20261213-231439-simple-heading-centered-69f10f/heading.jpg)；230747 的 `capture_tool_*.png`、`capture_front_*.png`；231451 的 `dive-control-*.png`、`dive-transition-*.png` 和[控制与两图返航拼图](../../../sea-work/verification/20261213-231451-simple-dive-final-ce0c35/swim-and-returns.jpg)。全闭帧为设计内黑幕。

### 录像及复验方法

从工程根目录设置 `GODOT` 指向本机 Godot 可执行文件。下例 `OUT` 取工程外新的可写路径，两个全帧用例不能共用帧目录。

```sh
FULL=1 WILD_OUT="$OUT/ui" python3 scripts/run_verification.py visual-tide-interface --label simple-ui --timeout 340
FULL=1 WILD_OUT="$OUT/reef" python3 scripts/run_verification.py visual-reef-trip visual-capture-outfit dive-supplies --label simple-reef --timeout 420
FULL=1 python3 scripts/run_verification.py visual-diver-touch --label simple-heading-centered --timeout 310
python3 scripts/run_verification.py dive-control underwater-experience dive-maps seabed-materials home-seabed-keepsakes visual-home-single-fish visual-dive-control dive-transition visual-dive-transition --label simple-dive-final --timeout 420
```

本次 `OUT` 为工程相邻 `sea-work/easy-dive`。UI 632 帧、24 条音效；捕鱼 1660 帧、57 条音效。原图：[空手出环后](../../../sea-work/easy-dive/ui/frames/00140.jpg) · [伞部点选](../../../sea-work/easy-dive/ui/frames/00296.jpg) · [一网双鱼](../../../sea-work/easy-dive/reef/frames/00074.jpg) · [河豚鼓起](../../../sea-work/easy-dive/reef/frames/00395.jpg) · [水母收伞](../../../sea-work/easy-dive/reef/frames/00531.jpg)。

- `SimpleReefAndSwim.mp4`：1280×720，H.264，60 fps，1557 帧，25.95 秒，单声道 AAC。0–8.28 秒为连续 497 帧持具游向；8.28–14.28 秒为界面 121–264 帧，真实视口点鱼、点击侧标、控制器寻路、近取入包；之后按鱼种剪入捕鱼片段。测试指定机位与各段起点，不是手操游遍海域。前段为静音侧拍，后段保留游戏提示音，字幕仅用于录像。24 Hz 的捕鱼和 UI 帧按原速重复呈现，不插值生成动作。
- 按 `cues.txt` 的帧号和音量混入 14 次游戏 WAV。FFmpeg 双流整片解码 exit 0，抽查 20 帧；将解码音轨转回 22050 Hz，与原 WAV 起段逐个对齐，14 处相对剪辑时间表偏移均为 0 个采样。见同目录 `edit.json`、`decode.log`、`cue-alignment.json`；未做主观试听。成片 SHA-256：`18fbd3876e29f37d4fab06b704017e29eace0932a1751d4a495744a68683fffc`。
- 未验手柄、手机触屏、所有体型和帧率组合、逐海域人工游玩或其他海域 Boss 装配。未变更正式存档、海面钓鱼和网页原型。

### 文件与登记

运行清单仅定向登记 `dive_map_hud.gd`、`capture_outfit.gd`、`expedition/reef_{encounter,guide,trip,salvage}.gd` 与 `test_tide_interface.gd` 七个已有条目，保留原 AssetID、组件状态及相邻 UID。其余本轮关键脚本以此表留证，不扩建资产目录。

| 相对 `godot/` | 字节 | SHA-256 |
| --- | ---: | --- |
| `src/player/animation/swimming_action.gd` | 4898 | `343f8025de703d66e3ed1b90d1fd277f271c6b0400d92bb2e4d9c97fbc53bffa` |
| `src/diving/dive_runtime_controller.gd` | 31992 | `57a4f8ca6bd06c91502097239afa2f2e86232bf46adeb6cca6cb736a2adf20b8` |
| `tests/test_diver_touch.gd` | 8959 | `cffcf38f06219fe845e1ffd3fab3b005262d908bd00897eaf6c113867bad7892` |
| `tests/test_reef_trip.gd` | 16610 | `108b9a3b6c8147583b34a878cf28de6944573750d676c58cae4f4b0b895cb225` |
| `tests/test_dive_transition.gd` | 49264 | `3a2a771fd8860c0135ab86c0ba49f88bd3e70f45f4b77b0bd2caa215132d32f8` |

## 全仓检查

- `python3 scripts/check_feature_contracts.py --sync`：exit 1，22 项。已有问题阻止写回，未改写主文档摘要或派生索引。随后 `python3 scripts/check_feature_contracts.py`：exit 1，23 项（`UI-NOTEBOOK-001` 源哈希、21 项运行哈希、派生索引过期），另有 51 条外部证据未核验提示。以 [开工基线](../../../sea-work/easy-dive/baseline/contracts.log) 的 33 项逐条比对，当前失败均已存在，新增 0；不将并行工作区减少的条目计为本轮修复。见[对照](../../../sea-work/easy-dive/validation/gate-comparison.json)和[正式日志](../../../sea-work/easy-dive/validation/contracts.log)。
- 潜水 138 条、移动 51 条设计与账本 ID 集合相符。两本账本新增章节之前的字节均保留。七项登记逐文件核对大小与 SHA-256，其余清单内容与本次登记前一致。
- `python3 scripts/check_placed_positions.py`：exit 0，52 个建筑、0 警告。`godot/scenes/main.tscn` 在工作树和暂存区均无差异，未用清单的既有哈希偏差推断位置错误。相关跟踪文件 `git diff --check` 通过，另核对未跟踪脚本与本文的行尾和链接。
