# 2026-11-09 水下表面复用水上波场

[主文档中控](../../GDD_V1.0.md#sea-ocean) · [OCEAN 设计](../features/ocean/spec.md) · [OCEAN 账本](../features/ocean/ledger.md) · [模块契约](../architecture/module_contracts.md)

## 1. 目标与范围

用户反馈 55m 抬头画面太脏，希望参考明亮蓝海面动态波光和太阳高光。本轮先查工具与复用路径，不硬做第二套水面。范围只覆盖 SEA-OCEAN 水下表面表现和 A/B 验证，不改海面两套材质、CPU 浮力、Main、shore、布局、Air、Dive FSM、鱼群或120m/水下1m入水口径。

官方资产库已查阅：[BoujieMIT Asset Library #2070](https://godotengine.org/asset-library/asset/2070)。页面标注支持 Godot 4.1+并含 Snell/tools；本地已有相同基础，因此不下载、不安装。商业 4.7 方案不引入，项目不升级 Godot 4.6.3。

## 2. 复用审计结论

### 2.1 水上波场接口

`godot/shaders/ocean_waves.gdshaderinc` 现在提供显式时钟入口 `ocean_sample_at(p, clock)`，原 `ocean_sample(p)` 仍以 `u_time` wrapper 调用。该入口返回高度及 `dh/dx`、`dh/dz`，从而让水下表面与水上几何使用同一波场导数。波公式、`wave_scale` 语义、CPU 浮力和水上材质未改变。

### 2.2 水下共享 include

`godot/shaders/uw_surface_shared.gdshaderinc` 只作为水下适配层：

- 复用 `ocean_waves`、`wave_scale` 和既有 `large_wave_normals`；
- 法线纹理使用约28m尺度，实际居中坡度在 G/B 通道，R 均值约0.995，不把 R 当作 RG 法线；
- 两组 UV 双滚动采样，用于打散重复感，但不把纹理等值线直接切成纸片岛；
- 波脊来自 `ocean_sample_at(world.xz * vec2(.42,.82), clock*.55)` 的导数与正向阈值；
- 颜色是干净蓝底，浅白亮纹只加亮，不乘黑污纹；
- 太阳高光沿水上同导数过滤 exponential lobe，避免未过滤白噪声；不使用硬 Snell 圆窗；
- `underside_wave_light` 与 `underside_sun_light` 独立，供关闭动态波/太阳高光的基准与开启动态 A/B。

水下不直接套用水上原材质的岸线、SSR或深度吸收；`uw_surface_optics` 不再作为“新 surface 仍在调用”的技术口径。旧函数名的兼容历史不能替代新的共享 surface 复用契约。

### 2.3 Surface profile 与模块边界

Session 脱树前只读注入 `ocean_waves`、`wave_scale`、`large_wave_normals` 所需 profile。该 profile 不共享 liveMat，不修改 Main、shore、布局、Air 或 FSM；晚创建材质只消费显式输入，不回写水上状态。既有单 fogpass、140–190m 远景收口、泡/鱼、家园120m水深与水下1m入水保持不变。

## 3. A/B 与验证口径

先以 wave/sun 关闭态验证基础衰减和深度读法，再独立开启波光与太阳高光。这样避免把同 ROI 深度亮纹误算成动态波包，也不把波包失败误判为基础水下可见性失败。验证只签本专项包内的 headless 与 visual 结果，不外推到低端、长时、用户终审、完整物理折射或全局资源门禁。

最新专项包：

`D:/projects/sea-work/verification/20261109-183519-underwater-surface-packets-verified-0cd7f3`

- headless：179/0；
- visual：473/0；
- 结论：专项包验证通过，最终整合与录制尚未完成。

## 4. 失败历史与修正边界

以下历史保留，不改写为最终通过：

1. 初始夹具类型 Parse 失败；
2. shader helper 使用 `CAMERA_POSITION_WORLD`，发现其不是可用的全局变量，改为显式参数传入；
3. 法线切岛密集初版 visual 473/0，计数通过但目检不合格，保留该视觉否决；
4. 波包版 visual 473/2，原因是 shader 字符串过窄，并把同 ROI 的深度亮纹污染到波包判断；
5. 后续测试改为关闭 wave/sun 验证基准衰减，同时保留动态波与太阳的独立 A/B，不以基准通过掩盖动态表现待审。

## 5. 既有失败和未签范围

- 不借用旧 4834 签署作为本轮水下波面结论；
- 不把 headless 179/0 或 visual 473/0 外推为最终整合、录制或整工程通过；
- 不签低端设备、长时/连续性能、用户终审、完整物理折射或全局资源门禁；
- 不修改海面原波公式、CPU浮力、水上材质、Main、shore、布局、Air、FSM、泡/鱼和120m/水下1m边界。

## 6. 最终验收与动态预览

主批：`D:/sea-visual-check/verification/20261109-185449-underwater-surface-reuse-signed-6d7336/report.json`。原水上海面伴随回归：`D:/projects/sea-work/verification/20261109-185519-surface-wave-compatibility-683760/report.json`。

| 入口 | checks | failures | 环境 |
|---|---:|---:|---|
| visual-underwater-experience | 475 | 0 | Vulkan Forward+，92张专项PNG与72帧预览 |
| underwater-experience | 179 | 0 | headless |
| sunroom-underwater | 85 | 0 | headless |
| dive-control | 396 | 0 | headless |
| dive-maps | 338 | 0 | headless |
| dive-transition | 226 | 0 | headless |
| visual-dive-maps | 350 | 0 | 十图真实渲染 |
| ocean（--visual） | 148 | 0 | 原海面浮力/波场/尾迹/岸线实机回归 |
| 合计 | **2197** | **0** | 8入口均exit0/PASS、unexpected_errors=[] |

11份本轮运行与测试文件同签署副本逐字节一致。Godot4.6.3/Vulkan1.4/Forward+/RTX4060Ti，1280×800。未修改水上原波公式，`ocean_sample`仍以相同u_time运行原式，CPU浮力/船只导航及主场景未改。

### 6.1 55米仰视数据与目检

- 生产式机位XZ(0,-35)周围95个建筑记录，深度55m、72°FOV，另有XZ(-260,-260)开阔对照机位；不是把机位移到水面上冒充水下。
- 55m海面ROI mean luminance=0.433972，浅蓝亮纹占14.23%，其中71.46%位于太阳中心排除区之外，分布覆盖9个分区；近全白比例0。旧墨青脏斑改为干净蓝面和断续浅白波脊。
- 55m clock0→4实际变化385573像素（53.37%），mean_abs_rgb=0.09394；波光开关变化210469像素/peak0.49804，太阳高光开关231473像素/peak0.58431，均以相同日照强度独立测试，不用昼夜替代高光。
- FlatNormal非null中性纹理与真实GB纹理差分、恢复原纹理复拍、原水面开关、5/30/70/115m及灰实体深度衰减全部通过。衰减基准关闭移动亮纹与太阳，动态两项另行独立验；保留既有灰实体单调递减阈值。
- 逐图审阅20m clock2、55m clock0/2/4、70m仰视、wave-off、sun-off和第三人称预览首尾帧。初版纹理等值线产生纸片岛的做法被否决，最终波脊按既有海面波包坡度生成，没有恢复硬Snell圆盖。现有10条深度遮挡光柱继续使用，本次未新增光柱或宣称重现参考图全部体积光。

### 6.2 动态预览

`D:/projects/sea-work/outputs/underwater-surface-reuse-20261109/surface-motion.mp4`：1280×800、18fps、72帧、4秒，H264/yuv420p，约1.02MiB。来源为同一实机渲染器按固定表现时钟输出的55m第三人称帧序列，角色/楼体/鱼/气泡保留。不是AI视频，也不是玩家连续操控录像；只用于复核波光和高光实际运动。

### 6.3 全局门禁与未签范围

已运行`check_feature_contracts.py --sync`：exit1、69issues，43features/1037source assets/1422runtime hashes，主要资源hash漂移；有问题时派生索引不写，未批量重签未知资产。只读复查亦exit1、69issues；全局登记未通过，不称派生索引已成功同步。GDD与Ocean规格账本、模块契约、新记录均CRLF且无CRCRLF；限定diff --check通过。

本轮水面专项通过，不升级为全工程发布通过。低端GPU、长时性能、完整昼夜天气、用户美术终审、完整物理折射与全局资源门禁未签。参考图的光束数量/美术密度不作为已达到承诺；本轮交付重点是复用现有海面后的蓝色波光与太阳高光，最终由用户审阅。

交付目录：`D:/projects/sea-work/outputs/underwater-surface-reuse-20261109/`，含运动预览、20/55m实拍、波光/太阳独立关闭对照、原始报告与像素数据。上方FINAL PENDING为过程状态，当前以本节结果为准。

## 2026-12-03 潜水仰视水面优化

SEA-OCEAN-R52/R53：只收敛水下看到的海面背面。家园使用与天空/远雾同一个 `region_water_display`；旧海域的水面接入已有潜水员深度，与天空/远雾同用 `uw_gradient_display`。真实路径长度及掠视角只决定水面消退速度。保留现有屏幕雾、环境色、光束、海上材质、浮力、建筑、粒子及潜水交互。

高光集中在既有太阳经折射后的方向，并且随光照强度衰减，零日照关闭。共享波场用非等比弯曲采样打散成长短不一的波峰，仅在日光附近明显；继续复用现有法线、抗锯齿和 `elapsed`。两份独立背面材质使用同一适配器，调试面板原参数与存档默认值不变。

- Metal/Forward+ 同机位基线至新版：55m 亮波峰占比 13.55% → 0.94%，无近全白像素；仅开关波光作差，日光核心增亮采样占 21.93%，背光区为 0%。20m/55m 冻结时钟对照平均 RGB 差分别为 0.01474/0.01486。第三人称经同一真实渲染器输出 72 帧、18fps、4 秒动态预览 `sea-work/underwater-surface-20261203.mp4`。
- 两海域分别在 20m 白天与 40m 暮光，抽样 164–202m 掠视路径。显隐海面后平均 RGB 差最高 0.000026，保留 8 张显隐图，另目检第三人称、55m 波峰和暮光远端。原水面显隐、远黑盒、灰卡、头灯、光束和焦散回归仍由原专项记录。
- 第一次实拍的两项失败是旧共享调用字符串和旧版「高光铺开」阈值；第二次所有光学断言通过，唯一失败是旧清单只认 103 张，加入 8 张后修为 111 张。过程退出码均为 1，保留原始日志。
- 最终实窗 `visual-underwater-experience`：523/0，exit 0，Metal/Forward+，111 张专项 PNG 加 72 张动画帧；实拍目录 `sea-work/verification/20261203-150739-underside-dec03-final-7628d7/`，数值在 `project/outputs/underwater-experience-visual.json`。
- 无头回归：`underwater-surface-debug` 110/0、`underwater-experience` 179/0、`ocean` 147/0、`dive-maps` 909/0，退出码均 0；这一批不声称实际出图。路径 `sea-work/verification/20261203-150254-underside-dec03-regression-189eb6/`。
- 全库 `check_feature_contracts.py --sync` 与只读复查均 exit 1，661 项全是修改前检查已有问题；水面入口的运行清单哈希已定点更新，无新增问题。`water-params` exit 1，两套水上着色器各有相同 5 个船体/桨/接触运行参数未列入面板；这些着色器与检查器不在本次改动范围内，不一并调整。
- 未执行：其它 GPU 后端/低端设备、全时段和全地图画质遍历、正式主场景长时手操。不扩大本批验收范围。

## 2026-12-03 局部日光二次微调

按用户确认沿用上一版：不改网格、波纹尺度和远雾。只把原有折射日光内的波峰、高光和透光青色抬亮；用同一波包高度和坡度驱动中心透光起伏，不添加几何位移、第二套波场或新的体积光。

- 第一次实窗 `524/1`、exit 1：单像素增色量夹具混入白色镜面高光。终版分别关闭波峰和两项镜面亮度后按中心区域平均值复测：亮度差 +0.0793，绿红差 +0.1029，两秒间平均 RGB 差 0.0362；显示透光并非单纯白色高光在动。
- 55m 同机位整体峰值亮度 0.740 → 0.808，仍无近全白区域，家园/旧海域 20m 白天与 40m 暮光远雾色差和上一版一致。实窗 `visual-underwater-experience` 531/0、exit 0（Metal/Forward+，114 张 PNG 和 72 张动画帧）。目录 `sea-work/verification/20261203-153943-underside-dec03-sunlight-final-841b6a/`；4 秒预览 `sea-work/underwater-sunlight-20261203.mp4`。
- 无头回归 `underwater-surface-debug` 110/0、`ocean` 147/0，均 exit 0；修订夹具后生产代码未改。全库契约同步和只读复查均 exit 1（660 项均为已知项，无新增）；未测其他 GPU 后端和全图长时手操。

## 2026-12-03 连续主浪与分层波纹

用户在 28m 仰视反馈亮纹太碎，要求参考近处宽、远处细的分层，继续下潜约 30m 后仍保留同类水面。`uw_surface_shared.gdshaderinc` 的水面背面依次叠加弯曲的连续主浪、错相的短亮浪，以及既有波包和法线的小纹。受光由外至内分为青色透光、亮波峰、镜面峰光；稍远处适当放宽主浪波长，保留像素足迹滤除过细波纹。未调整雾色或密度、海面网格、昼夜、光束或水上波场。

- 终版 Metal/Forward+ `visual-underwater-experience` 541/0、exit 0：118 张专项 PNG 与 72 张第三人称帧。28m/58m 偏轴机位波光开关差分中，长亮段占波光采样像素 88.54%/79.24%，最长段分别为图宽 17.19%/12.03%；55m 强亮纹占画面验收区域 5.34%，背光区强波光差分为 0。20m 白天/40m 暮光的两海域远端色差与上一版一致。初版实窗也通过，但目检主浪偏等距，终版补短浪并打散宽度和间距。
- 证据 `sea-work/verification/20261203-160518-underside-dec03-layered-final-302541/`；预览 `sea-work/underwater-layered-waves-20261203.mp4`（固定时钟实拍，不是手操录屏）。无头 `underwater-surface-debug` 110/0、`ocean` 147/0，退出均为 0。全库契约同步和只读检查均 exit 1，660 项既有问题，无新增。未执行其他 GPU 后端、全时段与全部机位手操。

### 2026-12-03 回退分层波纹，定稿第一版波形 + 第二版颜色

用户验收分层版不合格（密度稀碎），随后的横向虚线、warp 正弦波带两版探索均被否（「面条/方块」「方向完全错了」）。按用户决定回退：保留**第一版的波纹形态**（折射日光附近细长、弯曲、断续游移的亮波峰），叠加**第二版的颜色**（`underside_sun_light` 0.80→1.05、随既有波包起伏的透射青光 `vec3(0.008,0.25,0.19)`、波峰混合增益 0.72→0.83）。两个快照逐文件 diff 证实第二版 = 第一版波形 + 颜色项，当前工作区与第二版快照完全一致。

- 恢复方式：从验收隔离快照逐文件恢复 `uw_surface_shared.gdshaderinc`、`uw_materials.gd`、`underwater_surface_params.gd`、`test_underwater_experience.gd`，非凭记忆重写；`sunroom_underwater_surface.gdshader`、`uw_ceiling.gdshader`、`uw_deco.gd` 自始至终未再改动。
- 终版 Metal/Forward+ `visual-underwater-experience` 531/0、exit 0；55m 同机位图、第三人称帧、透光对照与第二版原始实拍**逐字节一致**。证据 `sea-work/verification/20261203-163933-underside-dec03-v1wave-v2color-21ae6c/`；预览沿用 `sea-work/underwater-sunlight-20261203.mp4`。分层版（541/0）与两版探索的产出保留在各自快照目录备查，未进入工作区。

### 2026-12-03 深水水体提亮

用户反馈 60 米处远景水面/水体过深发黑，要求按阳光通透的青绿参考图调整颜色。仅改 `uw_water_color.gdshaderinc` 的共享水色梯度：深度衰减下限 `0.26→0.76`，深层顶色 `(0.018,0.20,0.34)→(0.02,0.90,1.0)`、底色 `(0.004,0.045,0.12)→(0.02,0.48,0.72)`，浅层同步提饱和。该梯度同时供家园雾/天空/粒子/海面背面远端与旧海域雾、天空使用；雾密度曲线、光柱、粒子、水面波纹、建筑与潜水规则均未改。

- 改前用户 47m 截图水体采样约 `#0d404d`–`#236472`，参考图中部约 `#09c4ea`；终版 60m 同机位约 `#1a97b9`，60m 上半幅平均亮度经两档试调由 0.412 提到 0.554、绿-红差 0.368→0.519，远端建筑自然融入亮青水色而非黑色剪影。
- 同机位 60m 平视远景加入 `test_underwater_experience.gd` 作为 `home-abyssal-city-60m` 与「远端不沉成深黑」门槛；亮底使旧「透射光比底色多 0.03 绿-红差」的绝对阈值失去余量，改为仍要求透光更亮（>0.03）且增量偏绿（>0.008），实测 0.0137。
- 终版 Metal/Forward+ `visual-underwater-experience` 534/0、exit 0（115 张 PNG）；旧海域 `visual-underwater-capture` 四机位套图与 `dive-maps` exit 0。
- 套图稳定性夹具修正：A/B 只隐藏 `deco` 直接子级时，深层鱼几何仍在动，提亮后有 30–108 个采样点越过 0.04 阈值；改为递归隐藏可见 `GeometryInstance3D` 后四机位 `static_changed_samples=0`。属夹具噪声，非渲染回归。
- 证据 `sea-work/verification/20261203-170232-underwater-bright-deep4-87fc23/`、`sea-work/verification/20261203-170742-underwater-bright-legacy2-e21984/`。未改水上水面、昼夜或水面波纹；未测其他 GPU 后端与全时段。

## 2026-12-03 远雾匹配自定义水面

SEA-DIVE-R87：自定义水面顶色 `#15D4FF`、底色 `#0AC9E1` 驱动远景背景、屏幕远雾和背面淡出目标。实体雾在 24–95 米渐进采用新色，下部保留暗青层次；不改雾量、粒子、光束、水面近处底色和波峰表现。用户保存文件与 Main 前后哈希一致，面板仍 48 项。

- `20261203-175004-tuned-far-fog-final-cdbc1b`：使用原配置只读副本，约 35.38 米观察深、日照 0.54，同机位同波相 A/B。`underwater-surface-debug` 116/0（逻辑），`visual-underwater-experience` 555/0（Metal Forward+、119 张 PNG），退出均 0。`project/outputs/underwater-experience-{home,zone1}-preset-far-fog-{before,after}.png` 为比较图。归一化 RGB 远景平均变化 0.0137／0.0186；旧海域近景壁面采样差为 0。
- 首轮出图退出 1：旧海域远景夹在近墙之间，过宽的取样框主要覆盖近墙；复查后按取景分开远景与近墙断言，不改渲染。未注入运行故障；未测其他 GPU、全部潜图及全天照明。
- 架构与差异空白检查退出 0。全库契约同步与只读复查均退出 1、各报告 662 项；本次新条款未报错，已对改前精确匹配的家园雾 shader 做定点登记，家园场景、天空和其他早已不匹配的登记未批量重签。

## 2026-12-03 中层水色保留到 60 米

SEA-DIVE-R88：按潜水深度而非视距，在约 43 米优先提亮远景下部的青蓝水色；60 米后平滑进入原深水色，72 米起恢复原配色。强日照下弱化提亮以保住透射亮纹层次。只改 `uw_water_color.gdshaderinc` 的远雾色，近雾、雾量、光束、波场、正式场景和用户预设不变。

- `20261203-180747-midwater-fog-final-c3334a`：使用原 P 面板预设副本；Metal Forward+ `visual-underwater-experience` 580/0，129 张 PNG，退出 0；`underwater-surface-debug` 116/0，退出 0。`project/outputs/underwater-experience-home-far-fog-depth-{43,60,66,72}m.png` 为家园同向实拍。固定视口的终端雾色亮度分别为 0.4227、0.3983、0.3694、0.3411，43/72 米的远端暗遮蔽物均融入同色背景。
- 首轮退出 1：满日照提亮一度压缩 55 米透射光的青色差；改为日照越强、附加提亮越弱后，透射青色差恢复至 0.0099，未放宽断言。本轮未注入预期故障；未遍历全部海域、全天照明和其他渲染后端。
- 全库契约同步与只读检查均退出 1；662 项与上一轮排序后的问题清单完全一致。架构和差异空白检查退出 0。
