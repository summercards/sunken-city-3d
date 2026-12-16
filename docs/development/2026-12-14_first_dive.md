# 从主泊位下水，收获第一条鱼

2026-12-14 · [主文档](../../GDD_V1.0.md#sea-dive) · [SEA-DIVE-R141、R142](../features/dive/spec.md#dive-first-catch) · [潜水账本](../features/dive/ledger.md) · [开场交还](../features/move/ledger.md)

[实录 24.88 秒](../../../sea-work/first-dive-1214/FirstDive.mp4) · [含第二次下潜和完整转场 30.67 秒](../../../sea-work/first-dive-1214/FirstDive-full.mp4) · [入水首屏](../../../sea-work/first-dive-1214/arrival.png) · [抬手特写](../../../sea-work/first-dive-1214/side_raise.png) · [命中](../../../sea-work/first-dive-1214/key_hit.png) · [游近](../../../sea-work/first-dive-1214/key_near.png) · [电包](../../../sea-work/first-dive-1214/bag.png)

## 玩家看到什么

- 按真实主泊位 `Arrival` 定位新旅人，交还后走 Main 的下潜入口。此次快照落在 D4，实际进入 `dive_home_seabed`，不是旧图 `zone1`。改前原有九只目标在默认镜头下均不可捕，最近的一条虽在范围内，投影却超出屏幕。没改主场景位置、入水安全点、镜头和海面玩法。
- 在主泊位下方固定水域增加 `reef_inlet` 青花鱼、`reef_sunbeam` 金鳞鲷、`reef_drift` 拟刺尾鲷各一条，首屏距玩家约 6.10、5.06、9.76 米。三条各有独立位置、选择、苏醒及领取记录。金鳞鲷反向游动，命中反应按物种复用。原六条普通鱼、三只奇异生物、声贝遗迹和 46 路景观路径保留。每种普通鱼日限由 2 调到 3，旧记录仍合法，不改存档结构。
- 第一格默认是飞鱼渔枪。低持时不跟随其他鱼来回摆动，点鱼或按 J 即抬手，泡泡飞出，命中后收势。X 收起后仍可直接捕捉。击晕后有 40 秒可取，点手形游近，按 G 或点击拾取才入包。反应期间和已到跟前时不抢先给另一条鱼画焦点。鱼名避开角色。大潮网、回声铃仍在第二、三格。1280×720 实拍内圈：海面背包 45 px，水下背包 45 px，渔枪、网、铃 46、46、45 px，手持工具仍为 74×74 逻辑热区。

## 道具与动作来源

`ledger_index.json` 路由到 [items 分账本](../../assets/registry/ledgers/items.json)，唯一新增 `SEA-ITEM-REEF-SPEARGUN-001`。沿用本项目海底道具契约，不新增背包物品或第四格。原泡泡环母版、模型和预制体保留。新[制作目录](../../art_source/items/tide_capture/v001/reef_speargun/)保存契约、原稿、动作和两个导出入口。所有候选、预览、录屏均在工程外；没有运行旧整组构建器。

- `author.py` 用海底珐琅模板副本制作飞鱼。首轮四视角检查后修正翼鳍、背纹、接色。[最终四视图](../../../sea-work/first-dive-1214/enamel/views.png)。`export.py` 重开已审原稿，只导出合并视觉件，4,892 三角面、一个网格、一个材质，无图像、骨架、脚本或碰撞。首份候选 Blender 退出 0，但二进制复读发现 `COLOR_0` 全白，检查退出 1，未接入。改为指定 `Enamel`，复导和 Godot 实测均确认单面组有六色。使用 [ItemRoot](../../godot/scenes/components/items/tide_capture/v001/reef_speargun.tscn) 的 `HoldAnchor` 和 `Tip`，原点、包围盒、挂点与视觉源一致。只接回本件的隔离导入设置及本机缓存，未回写编辑器主场景。
- `pose_source.py` 用 `capture_actions.blend` 的六个控制骨制作独立的 `flying_fish_actions.blend`，不覆盖七段共享动作。`sample_pose.py` 对比控制骨、静止矩阵、单位，重开采样，30 Hz，十通道。低持、预备、出手、收势分别 31、37、13、16 个样本。出手末帧与收势起始帧相同，循环闭合。`CaptureOutfit` 只对第一格选择这些轨道；游泳、碰撞、触地和结算权属不变。模型和动作的 SHA-256 见[模型清单](../../art_source/items/tide_capture/v001/reef_speargun/reef_speargun.manifest.json)和[动作中转](../../art_source/items/tide_capture/v001/reef_speargun/animation_transfer.json)。

## 真实入口与回归

均使用 `python3 scripts/run_verification.py`，在 Autoload 前隔离用户目录。下表批次位于 `sea-work/verification/20261214-<批次>/`，日志及 `report.json` 在批次根目录，截图在 `project/outputs/`。真实渲染为 Godot 4.7.2、Metal Forward+。表中各批次 `expected_errors` 均为空；除明确写出的断言失败，`unexpected_errors` 均为空。

| 批次 | 类型与入口 | 结果 | 退出码 |
| --- | --- | --- | --- |
| `164221-first-dive-before-42a8a7` | 实拍 `visual-first-dive`，改前定位 | 11 项，首屏无可捕焦点。只是基准，不是新功能验收 | 0 |
| `165811-first-dive-fish-3a40af`、`170236-first-dive-spacing-cbd666` | 实拍首屏 | 各 11 项，首版名字压住角色，调整错层和连线后复拍 | 各 0 |
| `175316-first-dive-enamel-2dcd19` | 隔离导入、实拍 `visual-capture-outfit`、首屏 | 导入成功，46、11 项；旧姿态偏高，另制动作 | 各 0 |
| `175827-first-dive-motion-340994` | 隔离导入、实拍装备、游向触地、捕捉与界面 | 导入成功，50、56、121、187 项 | 各 0 |
| `180308-first-dive-route-86dabf` | 实拍新旅程 | 71 项，双输入、近取、返航、复潜；据实拍调整近取时的焦点优先级 | 0 |
| `181057-first-dive-detail-2a9047` | 实拍 `visual-first-dive`、`visual-capture-outfit`、`visual-diver-touch`、`visual-reef-trip`、`visual-tide-interface` | 81、50、56、121、187 项。包含原网具交汇、铃谜题、满包拒绝、取消、唤醒、三种普通鱼各三条可收齐和超额存档拒绝 | 各 0 |
| `181314-first-dive-film-709cc6` | `FULL=1 visual-first-dive`，调整侧拍构图后录制 | 82 项，26 张命名 PNG、736 帧、10 个游戏音效 | 0 |
| `181314-first-dive-integration-c594dd` | 首次 11 入口集成 | `underwater-experience` 179 项中旧景观计数 1 项失败，其余 10 入口均退出 0 | 1 |
| `181646-first-dive-schools-fe270c` | 修订后 `underwater-experience`、`visual-underwater-experience` | 逻辑 179 项通过；实拍 534 项中环境光学 10 项失败，鱼群断言通过 | 0、1；组合 1 |
| `181844-first-dive-optics-control-8d5bd3` | 实拍 `visual-underwater-experience`，同一测试用 `--source-overlay` 换回改前潜水源码 | 同样 534 项中 10 项失败，全部 187 张 PNG 同名同字节 | 1 |
| `181822-first-dive-handoff-506d8e` | `onboarding`，无渲染 | 81 项，走完卧室、推门、交还；本轮补上原缺失的 SEA-MOVE-R52 验收行，不改角色移动代码 | 0 |
| `181844-first-dive-regression-a77c2f` | 无渲染 `dive-supplies`、`dive-control`、`underwater-experience`、`seabed-materials`、`home-seabed-keepsakes`、`dive-maps`、`dive-transition`、`sunroom-ambience` | 19、490、179、106、563、926、509、733 项 | 各 0 |
| 同上 | 真实渲染 `visual-home-single-fish`、`visual-sunroom-fish-schools`、`visual-dive-maps` | 46 路 828 个分档样本、154 项（六时刻 24,537 个鱼体样本静态接触 0）、938 项（11 张地图和返航截图）；本批 11 个入口全部通过 | 各 0，组合 0 |

### 首潜实录范围

标题空档开始，旅人登记后走正式跳过入口，交还控制时读取场景主泊位。首潜不传送、不手调镜头、不手动推进游泳和鱼类。按 J 捕青花鱼，按 X 收起后点击拟刺尾鲷，分别用 G、鼠标确认近取。两次都校验远处不能入包、点击标记后实际游动、手势结束才增加一份。上浮后检查人船位置、清空临时电包、回读潜水快照，按真实船位发起第二潜，金鳞鲷仍在，前两条不重生。只有复潜后的展示特写使用独立摄像机、隐藏 HUD；原相机保留选择和判定。另做五圈离散巡游复核：1,091、952、845 个样本，半径 0.85 米球体对静态环境无碰撞，最远 8.69、8.02、10.92 米，不等于连续时间或任意移动泊位的保证。

原片 736 帧。交付短片保留原帧 `[0,39)`、`[64,515)`、`[522,564)`、`[671,736)`，去掉部分黑幕等待与重复下潜，捕捉和拾取原速。597 帧，1280×720，24 fps，H.264/AAC，15,915,525 字节，SHA-256 `59e2ad34b144857b03b142d4cb1c7186c522cd5c24200378d872ea548e0c0be1`。十段 WAV 按实测帧号和音量混合，不是系统录音。两片完整解码退出 0；成片抽查 16 帧、十处音效解码波形与混音的相关系数均高于 0.9，峰值 −16.5 dB。未人工听音。

### 失败与未测范围

`test_underwater_experience.gd` 仍要求「46 条独立路径各一条鱼」，与 R139 冲突。改为逐路验证实际个体数、0/2 秒各鱼位移、46 路、17 种、442 群、4,188 尾，保留无碰撞、曲线、LOD 和像素断言。未更改 `FishPaths`、海底光照、镜头或粒子；主场景和观赏路径与开工快照 SHA-256 相同。

独立环境实拍的十条未登记失败为：家园 115 米灰样板、家园 10/20/41 米泡与尘六项、家园常规环境泡、家园水线焦散、旧 zone1 十米浮尘。对照批次验证改前潜水层也有相同失败。两版家园鱼显隐差均为 4,748 像素。未放宽光学门槛或增加白名单。退出警告包含导航半径取整、Control 锚点、无 2D 内容的 MSAA 和 ObjectDB 泄漏（首潜 31 个）；没有把警告计为零。本次未做全仓所有运行套件、性能、其他平台、手柄、触屏或最终人工美术验收。

### 登记与静态检查

开工时全仓检查退出 1，缺 SEA-MOVE-R52 对应行。补齐实际交还证据后，首轮 `check_feature_contracts.py --sync` 和无参数检查各退出 1：并行开场登记尚未完成，分别报告 8 和 9 项（后者含派生索引）。未把开场文件的指纹纳入潜水更新。待开场登记同步、核对相关源码仍与拍摄副本一致后，顺序重跑两条命令，均退出 0：49 个功能、1,354 项源资产、3,287 项运行资源，0 问题，51 个历史外部证据链接未核验。`check_placed_positions.py` 52 处 0 警告、`check_architecture.py` 25 项边界 0 问题、`git diff --check` 均退出 0。首潜记录的 17 个链接在本机逐条检查可用。

运行库存仅对照开工快照与验收副本更新 9 份已登记文件的指纹，另更新原装备关联、补 13 条新文件与原来未入表的相关测试及 UID；未批量刷新全仓哈希。潜水功能整体仍为部分实现。
