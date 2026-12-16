# 家园海底 · 找回景观鱼群

2026-12-14 · [SEA-DIVE-R139](../features/dive/spec.md#dive-scenic-schools) · [潜水账本](../features/dive/ledger.md)

## 原因与修复范围

单尾捕获的要求误用到了 `FishPaths`：46 个发射器仍在，但每条都成了 `count = 1`、`school_size = 1`。`ReefTrip` 的可捕目标另有自己的集合，观赏鱼不注册到该集合，不写声呐、瞄准、命中、拾取或存档。没有改角色、捕鱼逻辑、01/02、建筑、碰撞体或主场景。

以 `sea-work/verification/20261213-043814-dayfinal-2417c4/project` 为参照，而非只含前 25 路的 Git 版本。先比对除数量、群规模和注释外的内容，再恢复这些字段；恢复时 SHA-256 与日光版 `9ee594be4ba5048ec9f51ee77b352550f30aa9032cbeaf6bd384b4e377395c85` 相同。`JadeRing`、`EmeraldCanopy` 仍用默认群规模 12。

| 水域 | 路线 | 小群 | 鱼数 |
| --- | ---: | ---: | ---: |
| 入水、水柱与原街区 | 25 | 298 | 2,339 |
| 沙床、珊瑚及沿街 | 12 | 78 | 992 |
| 屋顶双旋、立面与海龟窗带 | 9 | 66 | 857 |
| 合计（17 种） | 46 | 442 | 4,188 |

非循环路线允许在端点淡出，4,188 是装配总数，不是相机同时应看到的数量。保留 `visual-home-single-fish` 旧入口，改验每尾可见鱼只计入一个距离档、每路能看到多尾，而非强制每条路只有一尾。区域测试逐条检查 0 秒和 2 秒的位移，路径水深计入群心偏移。原区域测试的鱼群镜头已被电车遮挡，改从南街广场拍摄。

## 旧鱼带与现有街区

首次恢复的 3.7 秒实拍中，MainStreet 8、NorthLoop 19、KingfishBroad 1、GobyShallows 11、MarketCoral 2，共 41 个未淡出鱼体与当前几何相交。扩到 24 个时刻后，EmeraldCanopy 和 TetraLane 也有接触；更密的游动取样另发现 CanopyDrift 擦到基座。命中来源包括斜电车、阳光房基座、北侧住宅与屋顶花园外墙。

- 用已装配碰撞体取得 40 层净空栅格，在最大连通水域上用三维 A* 找可行通道。四条原求解器线路不能在小范围内整体平移通过；只对 `MainStreet`、`NorthLoop`、`KingfishBroad`、`EmeraldCanopy` 调整曲线。主街从楼外拐过基座，南街环线留在电车外侧，银鲹绕过车底，翠绿鱼流从上方经过。没有运行旧场景生成器。
- 另 42 条曲线数据与日光版一致。其中 `TetraLane`、`GobyShallows`、`MarketCoral`、`CanopyDrift` 使用原有 `center_offset` 平移鱼带；`LowerStreet`、`AngelfishCourt`、`MidwaterShoal` 只在保守余量检查发现过近，也留出净空。最终发射器节点除这七个偏移外与日光版一致，分群、鱼种、游速、种子、体型不变。
- 不给 4,188 尾鱼增加逐帧物理查询。隔离复核按至多 0.12 米步长取 44,602 个曲线截面，整群包络疑似接触时再对个体偏移、漂移和鱼身余量细查；同时对全路六时刻及 11 条重点路线约每 0.35 秒的未淡出鱼用半径 0.2 米球查询静态层 1，802,281 个位置样本零接触。这是离散抽样，不是连续时间的无交叠证明。工程外 `home-shoals-1214/survey/godot/src/trial.gd` 与 `run_probe.py` 用 `FORMAL=1 FULL=1 SURVEY=trial` 复查正式文件，候选曲线不注入。常规 `visual-sunroom-fish-schools` 保留六时刻回归并用同一颗球命中基座三角面作正对照。旧 `_probe_fish_sweep.gd` 的宽球诊断同步计入群心偏移，未用它代替个体检查。

## 可见性与受光

两个实拍探针都只开关当前发射器，冻结游动与光学时钟并按机位刷新水深，避免把旁边的异色鱼带也算进去。颜色判据还是主色占比至少 20%、主色至少 40 像素、饱和度保持率至少 55%。单路测量后仍有两处浅层金色被冲白。只让观赏版落日蝶鱼和金花鮨启用 `gold_scales`，在浅水收敛鳞面反射，不写自发光，不改太阳、头灯、鱼鳍、眼和深水。共享着色器默认关闭此项，独立可捕鱼沿用原参数。最终 SunsetShoal 的饱和度保持率由 54% 到 60%，SaffronWindows 由 49% 到 57%。

## 实测与故障记录

所有 Godot 批次经 `scripts/run_verification.py` 隔离用户数据。证据目录为 `sea-work/verification/20261214-<下列批次>/`，含 `report.json` 与各入口日志。真实渲染为 Godot 4.7.2 / Metal Forward+。预期故障：无。下列红项均为实际诊断结果，不按通过计；最终批次无预期或非预期脚本错误。

| 批次 | 观察与处理 | 退出码 |
| --- | --- | ---: |
| `120924-shoal-light-e913ee`、`121113-shoal-spacing-8ded45` | 初次受光 65 帧、黑底 6 图；氛围逻辑 733 项 | 各 0 |
| `121231-shoal-visibility-fae7d3` | 分档 828 次通过；实拍 153 项、6 失败（5 路接触及汇总），46 路都能成像 | 0 / 1，整批 1 |
| `122719-shoal-survey-e57606`、`122800-shoal-colliders-70cc2b` | 首版诊断禁用整树使静态体失效，零接触结果作废。改为仅停处理回调，正对照命中并复现原问题 | 各 0 |
| `123058-shoal-sweep-07ce6b`、`123336-shoal-channels-15b542` | 只读包络扫描、空间栅格采集，非验收 | 各 0 |
| `123708-shoal-bends-83a541`、`123806-shoal-fit-edc1cd`、`131008-shoal-formal-sweep-48197f` | 首个候选仍有 26 个基座接触样本；修正后候选及正式场景复测均为零 | 1 / 0 / 0 |
| `132601-shoal-clearance-fixed-994f27`、`132703-shoal-region-e3b2d9` | 受阻路线修正后的专项、区域集成各通过；人工看图发现旧区域镜头对墙，随后更换 | 各 0 |
| `132828-shoal-palette-43f68a`、`132936-shoal-single-palette-fdf244` | 暖色首次 43 项中 7 失败；单路校正后 2 失败。第二批的两个区域入口均为 0 | 两批均 1 |
| `133126-shoal-gold-test-525108`、`133211-shoal-amber-test-08d26b`、`133312-shoal-reflect-test-c7afb6` | 只改腹色、整鱼染色、反光候选分别余 2 / 2 / 1 项失败，未采用 | 各 1 |
| `133457-shoal-gold-compare-56d2eb`、`133541-shoal-sheen-compare-4aa53f`、`133617-shoal-gilt-compare-fdf694` | 工程外同机位材质对照，仅代表采样完成，选取只改浅层鳞面的方案 | 各 0 |

### 正式结果

- `133809-shoal-final-art-f3f6f9`：`sunroom-ambience` 733 项（无头逻辑）；`visual-home-single-fish` 46 路 × 6 时刻 × 3 距离，共 828 组真实分档计数；`visual-sunroom-fish-schools` 154 项，46/46 路独立像素差均通过，最少 735 像素，24,537 个鱼体位置零接触，7 个玩家机位均出图。`visual-sunroom-fish-color` 43 项，21 条暖色路线，主色占比最低 27%、饱和度保持率最低 56%。`visual-tideward` 40 帧，发现巨藻遮住第七镜头，调整拍摄机位。各入口与整批均为 0。截图：`project/outputs/_probe_fish_schools/` 103 张及 `_probe_fish_color/` 46 张。
- `133943-shoal-final-region-351679`：无头 `sunroom-underwater` 131、`sunroom-collision` 1,254 项；`visual-sunroom-underwater` 175 项，`project/outputs/sunroom-underwater-*.png` 共 20 张。`visual-tideward` 27 栋可进入、40 帧及 6 张黑底对照在 `home-shoals-1214/preview/review/`。日光 / 头灯 / 全关峰值：LagoonGold 0.439 / 1.000 / 0；SouthClown 1.000 / 0.675 / 0。各入口与整批均为 0。
- `134031-shoal-film-753a0b`：`visual-tideward` 退出 0。`sea-work/home-shoals-1214/HomeShoals.mp4`，1280 × 720、24 fps、960 帧、40 秒、H.264 无声。00:00 入水，00:04 小丑鱼，00:09 与 00:15 屋顶内外旋，00:21 蝶鱼与海龟，00:26 南街电车，00:31 沙床珊瑚，00:35 屋顶蝶鱼。逐文件核对帧号和尺寸；FFmpeg 编码和完整解码退出 0，未丢帧或重复帧，复看 `decoded-shots.jpg` 的 24 张抽帧。编码器有 JPEG 像素格式与无硬件色彩转换提示，无解码错误。视频 SHA-256 `b6ba1b0d8f4a4426cf626d14372f538062f5c2ed9db1e3eb0f2af39e0fae2ba8`。

### 复验

```sh
export SEA_WORK_ROOT="$PWD/../sea-work"
export GODOT=/Applications/Godot.app/Contents/MacOS/Godot
python3 scripts/run_verification.py --timeout 480 sunroom-ambience visual-home-single-fish visual-sunroom-fish-schools visual-sunroom-fish-color
python3 scripts/run_verification.py --timeout 480 sunroom-underwater sunroom-collision visual-sunroom-underwater
SHOALS_FILM=1 TIDE_SAMPLE=1 TIDE_OUT="$SEA_WORK_ROOT/home-shoals-review" python3 scripts/run_verification.py --timeout 420 visual-tideward
SHOALS_FILM=1 TIDE_FILM=1 TIDE_OUT="$SEA_WORK_ROOT/home-shoals-reel" python3 scripts/run_verification.py --timeout 600 visual-tideward
```

`python3 scripts/check_feature_contracts.py --sync` 和无参检查均退出 0：49 个功能、1,353 个源资产、3,266 个运行资源指纹，0 个问题。另有 51 条外部历史证据链接未做事后可达性验证。

只更新当前清单中本次核实的两个指纹：`fish_paths.tscn` 60,619 字节，SHA-256 `31f2723c9a3e0570151a6ee6008162803f4a5a55a3786a8a8fe9f9c6324c3227`；`test_sunroom_underwater_region.gd` 22,587 字节，SHA-256 `c6860b062aedae6f684575d60ba5bed1ec35740c2a4e294891aabc34f10b796b`。未替换历史证据。`python3 scripts/check_placed_positions.py` 退出 0，52 处、0 警告。

未执行：实际帧率基准、连续时间跨群碰撞穷举、其他海域和已交接的游向/捕捉/Boss 专项。24 fps 为录制步长，不代表运行性能。独立的旧副本全目录搜索曾因超时停止；所需配置已通过指定快照和逐字段比较核实。
