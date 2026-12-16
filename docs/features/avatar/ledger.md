# SEA-AVATAR · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-avatar) · [功能设计](spec.md)

```json
{
  "feature_id": "SEA-AVATAR",
  "status": "implemented",
  "owner": "AvatarProfile / AvatarCatalog / AvatarSession",
  "code_paths": [
    "godot/src/avatar",
    "godot/assets/data/avatar_catalog.json",
    "godot/assets/textures/avatar",
    "godot/shaders/avatar_limb.gdshader",
    "art_source/characters/avatar/v002/rig_contract.json",
    "art_source/characters/avatar/v003/customization_contract.json",
    "art_source/characters/avatar/v005/shape_contract.json",
    "art_source/characters/avatar/v006/shoulder_contract.json",
    "godot/shaders/avatar_eye.gdshader",
    "godot/shaders/avatar_mouth.gdshader"
  ],
  "verification": [
    "onboarding",
    "keyboard-entry",
    "first-days",
    "avatar-graphic",
    "visual-avatar-graphic",
    "visual-avatar-shoulders",
    "avatar-customization",
    "visual-avatar-customization",
    "avatar",
    "avatar-restart",
    "visual-avatar",
    "avatar-proportions",
    "visual-avatar-proportions",
    "avatar-skinning",
    "visual-avatar-skinning",
    "npc-appearance",
    "npc-integration",
    "visual-npc-release"
  ]
}
```

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-AVATAR-R01 | 独立所有者与深拷贝草稿；查询、取消、写失败回滚均通过 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R02 | 姓名1–12字、非法字符拒绝；空白Enter不跳过，保持输入焦点 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R03 | 9类23槽位147选项、9连续参数；原稳定ID和旧档保留，目录解析和三分辨率真实UI通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R04 | 按用户图冻结比例，功能根与碰撞资源保持；肩肘髋膝及手部求解按共同尺寸表适配，移动/获物动作当前回归 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R05 | 旋转/正面/随机搭配接口；真实旋转与结束归零通过 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R06 | 旅人证后退、保存失败提示/回滚/重试与原子磁盘读回通过 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R07 | 根v4独立profile1、旧缺记录迁移、坏档恢复前拒绝、跨进程恢复通过 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R08 | 暂停菜单真实重开与取消；保留位置、进度并保存整局 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R09 | DIY引用与扩展元数据跨进程往返；当前仅预留引用端口 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R10 | 未来未知ID保留并默认展示；扩展字段不丢失 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R11 | 共享视觉/圆体/滚动，三分辨率真实键鼠37项与无输入穿透通过 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R12 | 独立隔离专项、跨进程、动作回归与原生渲染分别记录；设备边界见交付 | [本轮交付与实测](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R13 | 用户原图/人工标点/六项实测比例、同高同角度/正面/侧面自行目视；历史六项最大偏差1.68%；当前用户最新轮廓由R22与v005契约取代默认，最新投影13项通过 | [本轮比例追加验收](../../development/2026-11-02_avatar_and_arrival.md) |
| SEA-AVATAR-R14 | 21骨骼与4张连续封闭网格；80项骨骼专项/92项原生渲染、0–120°截面、单骨GPU变形、原动作及保存回归通过 | [本轮交付](../../development/2026-11-02_avatar_limb_skinning.md) |
| SEA-AVATAR-R15 | 红晕/雀斑/胡茬真实透明贴图，曲面偏移专项与真实画面通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R16 | 4轮廓/头大小/眼距及9参数持久化；旧6参数显式补默认、坏数据拒绝、整局保存恢复通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R17 | 14发型/12眼形/5胡子、刘海/发饰和发型DIY；极值组合、尾根接触与真三视图通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R18 | 分类子页、滑杆、撤销重做、对照、镜头及新增头横宽/臂粗/腿长的三分辨率真实输入通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R19 | 最终3559项混合/动作/密集130姿势及真实物件检测通过；原生三视图/三分辨率另列，未执行项在交付内 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R20 | 12眼形粗线条图集、6情绪/眨眼/视线，GPU实际像素变化和48连续帧验收通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R21 | 实际上臂中心线平直、肩袖/腰胯/腿根接触；连续蒙皮与六动作、真实物件/帽子净空通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R22 | 按最新红线做饱满躯干、低胯短腿；头横宽/臂粗/腿长独立滑杆、旧6参数迁移与实际网格验证通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R23 | 16种嘴型1024×1024透明图集、情绪切帧/开合；所有款式真实渲染和原ID保存通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R24 | 礼帽/渔夫帽挂点下移0.028m、针织帽0.018m；帽下发型/眉眼镜与正侧背当前目视通过 | [最新交付与实测](../../development/2026-11-03_avatar_shape_and_mouth.md) |
| SEA-AVATAR-R25 | 实际蒙皮肩根按红线内收至标准胖体间距0.28937m、降低至0.74125m；肩袖/上胸/腋下修顺，当前4303断言和真三视图/六动作及保存回归通过 | [最新交付与实测](../../development/2026-11-03_avatar_low_shoulders.md) |

| SEA-AVATAR-R26 | 保持最新低肩/饱满躯干/短腿基体与9项参数、147选项ID；优化低饱和配色、布料条纹/袖口/袜口分区与粗糙度、自然呼吸/重心/步伐/换装微反馈、平滑转身；手帐步骤排版与淡入，不缩放按钮扰乱点击热区 | 当前实际网格/密集动作、三视图、三分辨率UI与保存回归；本轮证据见下 |

## 2026-11-04 · 新旅程角色与界面深化

- 不推翻用户已确认的 v006 低肩、内收肩根、饱满衣摆和短腿轮廓，不动碰撞/功能根/骨架绑定。体型仍由既有9个连续参数和4种轮廓定制；本轮不是重新制作 Blender 模型。
- 低饱和海沫青绿、暖杏、焦糖栗棕、深海藏青、帆布米白；原目录稳定ID和旧档兼容不变。布料边缘与条纹柔化，皮肤/头发减少塑料高光；仍以当前真实场景光照验收。
- 待机增加小幅呼吸、重心与环顾，走路增加轻微反向头/身摆动与膝部反馈；换装微反应仅是表现，不写玩法。旋转使用最短角插值，退出后局部yaw归零、世界朝向不变。
- 捏人使用旅人档案布局、三步进度、选中描边、色块、分类子页和滚动；保留撤销/重做/按住对照、随机、参数复原和保存失败重试。页切换与面板淡入不移动点击热区。
- 修复子页滚动跨分类残留、分类重选落到旧子页、按钮最小宽度挤出纸张等真实输入问题，1280×800 / 1600×1000 / 1920×1080分别检查。
- 对照肩位契约的基体/四肢当前仍合规；不是声称全参数笛卡尔积与所有未来服装均无穿模。历史原图六项≤5%不用于新低肩形体：当前肩跨/脸宽投影约9.16%相对偏差落在后续肩位契约允许区间，13项当前投影检查通过，不冒称全部≤5%。
- 最终接受证据共21入口/5675断言（包含相关开场/玩法回归），具体目录与各项数量见[新旅程本轮记录](../onboarding/ledger.md)。角色密集实际网格3559项与原生GUI368项分别exit0，三分辨率/三视图自行目视完成。
- 资产仅对白名单、已核验前身定点登记。标题旧哈希为HEAD文件CRLF版本；HUD旧哈希追溯到33845e7213提交CRLF版本，落后HEAD仅既有屋顶牧场目的地一行，审阅后保留previous并登记当前值。无关场景/天空/zones问题不刷新。

## 维护入口

唯一详细规则以本目录spec.md为准。代码通过已登记目录和公开端口接入，新增内容保留稳定ID；变更后执行本页verification入口，再同步主文档。

## 未执行项

设备/触摸/手柄/真实断电与发行包未验；已按用户要求完成自行比例和画面验收。未来DIY绘图不在本次端口预留实现内。未修改用户实际存档。

## 2026-11-05 · 整体放大 50%（SCALE = 1.5）

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-AVATAR-R27 | 已实现；`avatar_dimensions.gd` 单一常量 `SCALE = 1.5`，骨骼关节/体型因子/蒙皮剖面/获物/划船间隙全部读取，头部与躯干等局部缩放子节点保持参考尺寸不二次相乘；胶囊与导航半径按可达性契约保持 0.22 m / 1.30 m，不随 `SCALE` 放大 | 站立发顶 1.869 m、礼帽 2.050 m、肩 1.240 m、头心 1.650 m；`avatar`/`avatar-skinning`/`avatar-proportions`/`avatar-graphic`/`avatar-customization`/`character-motor` 全部 exit0。已知限制：礼帽 + 头大 1.12 = 2.154 m 穿 2.06 m 门楣 9.4 cm。[本轮交付](../../development/2026-11-05_character_scale_150.md) |

放大胶囊的失败尝试已记录，不再作为方案：把胶囊与导航 agent 半径改为 0.33/1.95 时 `surface` 的
「木桥连接可达」失败、`landing-markers` 3 项失败；回退后与 `SCALE=1.0` 对照完全一致。

本轮资产登记（逐条审阅，不批量刷新）：`characters.json` 四条角色资产保留 `previous_source_sha256`
并进位版本，新增 `scale_contract`；`v002/rig_contract.json` 的 21 骨静止坐标按 1.5 重算并标注
参考/运行两套尺度；`v006/shoulder_contract.json` 追加 `runtime_scale`；运行资源清单刷新本轮 10 个
文件；源索引重建（含失序修正）。未刷新项：ORF 装配源、`ocean_sky.tres`、`poster_atlas.png.import`、
`test_sunken_city.gd`、`walk_action.gd`、`bootstrap/main.gd`（后者叠着键盘控制轮未提交改动）。
全局门禁由改前 21 项降到 7 项，0 项与本次承接条款相关；因仍有上述范围外项，`--sync` 未写入派生
索引，本轮不宣称全工程通过门禁。

## 2026-11-07 NPC 角色复用接口承接

在R27后追加 [SEA-AVATAR-R28](spec.md#2026-11-07-npc-复用角色外观接口追加)，保留旧header/JSON顺序、R01–R27与历史，status维持 `implemented`，不升级verified。NPC/Shop天台范围已交付不等于玩家外观全系统或全产品验收。

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-AVATAR-R28 | 已实现NpcActor→Character.apply_avatar复用：七套独立profile、明确skin及九morphs、七个distinct职业配件；实际材质/形体/蒙皮动作与重配清理专项通过，玩家profile不提交不污染。保持1.5尺度、碰撞/导航与原动画owner；真实渲染自动专项通过，剩余人工图审/设备等另待 | 最新221054 npc-appearance2469/0；214439正式integration668/0与visual381/0均exit0/PASS，日志/边界见下，不冒签14图全人工审阅 |

### 当前消费接口与表现所有权

- [npcs.json](../../../godot/assets/data/npc/npcs.json)为七套静态外观输入；[NpcActor](../../../godot/src/npc/npc_actor.gd)加入场景树后 `configure(row)`，构造独立 `_npc_profile`（含Catalog归一化appearance / morphs），调用[Character.apply_avatar](../../../godot/src/player/character.gd)。不查询或写玩家AvatarProfile、不把NPC外观存进玩家profile。
- `appearance_report()`提供局部profile深副本、实际geometry / accessories / animation / root_scale / body_scale；`accessory_metrics()`只读度量，`clear_accessories()`及重配清理属于本实例生命周期，不累加旧挂点。
- [npc_accessories.gd](../../../godot/src/npc/npc_accessories.gd)消费同一SCALE及形体挂点：牵线signal_spool、叶脉seed_pouch、回声diving_goggle、榫口joint_pencil、灯芯lantern_badge、花序petal_visor、货架stock_clip，共七个不同职业配件ID。七套独立profile不等于七种独占肤色；专项明确检七种轮廓/发型/衣色与至少四肤色。
- 继续复用Character / AvatarVisual / Skeleton3D / Skin与既有动作采样；NPC只切set_walking等公开动作端口，不另写动画，不改SCALE=1.5或胶囊/导航0.22m / 1.30m，不改玩家挎包。程序源不冒称Blender/GLB交付；职业、关系、world路线与存档owner仍在[SEA-RESIDENT](../resident/spec.md)。

### 已执行证据与人工审阅边界

| 证据 / 日志 | 实测结果 | 覆盖与限制 |
|---|---|---|
| [221054最新报告](../../../../sea-work/verification/20261107-221054-npc-final-regression-bc8a22/report.json) / [npc-appearance.log](../../../../sea-work/verification/20261107-221054-npc-final-regression-bc8a22/npc-appearance.log) | npc-appearance2469 checks / 0 failures，exit0/PASS；整批11项全部PASS/exit0、unexpected_errors空 | 七外观/肤色与morph实际生效、七配件、原骨骼动作、清理/查询副本及玩家profile隔离；headless，不替代真实图审 |
| [214439正式天台报告](../../../../sea-work/verification/20261107-214439-npc-rooftop-delivery-f2b50f/report.json) / [npc-integration.log](../../../../sea-work/verification/20261107-214439-npc-rooftop-delivery-f2b50f/npc-integration.log) | integration668/0，exit0/PASS；同报告save618/0、seed408/0、restart202/0 | 正式Main装配/NPC操作及重启玩家profile隔离，不借用旧住所版PASS |
| 同报告 / [visual-npc-release.log](../../../../sea-work/verification/20261107-214439-npc-rooftop-delivery-f2b50f/visual-npc-release.log) | visual-npc-release381/0，exit0/PASS；Forward+ / RTX4060Ti，实际1600×1000 | 正式真实渲染14PNG，自动断言通过不等于14图人工全部签署；不是另一个visual-npc-appearance入口的本轮通过 |

214439五项总2277/0、全部PASS/exit0、completion_marker=true、unexpected_errors=[]；完整命令、head/working_tree、隔离数据与project快照见report。主线程既有记录只实际目检seven-residents、flower-purchase、story-choice三图，确认七人原天台草地/形象配件、花店购买和剧情；其余11图（含七张单人）仍待人工审阅，[逐图链接与签署边界](../../development/2026-11-07_npc_performance_fix.md#8-最终天台运行签署与14图清单)。本次文档线程未另作目检，不声称全部配件/动作视角已人工验收。

NPC当前无物理住房、UI“暂驻天台”，住房source封存且deferred用户暂停，不借本条签住房完成。保留本账本既有设备/触摸/手柄/断电/发行包及未来DIY未验，R27已知门楣限制亦不移除；剩余图审、全组合外观/动作及完整美术验收不能用2469/0或381/0一概代签。本次未跑global sync/最终门禁，留主线程统一完成。

## 2026-11-20 旅人发型重制

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-AVATAR-R29 | 正式角色及捏人已接入 14 款连续网格。28 组造型及发量极值检查通过，档案兼容与 NPC 复用回归通过。 | [交付与复验](../../development/2026-11-20_avatar_hair_remodel.md) |

## 2026-11-20 按发束走向重塑

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-AVATAR-R30 | 14 款已接入更新的发束造型。真实三视图、斜前及斜后、梳向两端与捏人操作通过，动作净空、存档和居民共享外观回归通过。 | [本轮对照和验证](../../development/2026-11-20_avatar_hair_flow.md) |

## 2026-12-11 导入发型模型替换程序化头发

在 R30 后追加 [SEA-AVATAR-R31](spec.md#2026-12-11-导入发型模型替换程序化头发)，保留旧 header/JSON 顺序、R01–R30 与历史，status 维持 `implemented`，不升级 verified。导入发型及其验证通过不等于玩家外观全系统或全产品验收。

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-AVATAR-R31 | 已实现：14 款程序化头发退役，7 款导入模型按六自由度（零旋转）落座，网格顶点未改；换色机制、滑杆、帽子行为与居民复用全部承接。七款逐款正侧背实拍已目检 | 213252 六项逻辑全 PASS；212551 / 213930 三项实拍全 PASS；见下 |

### 当前消费接口与表现所有权

- [avatar_hair_models.gd](../../../godot/src/avatar/avatar_hair_models.gd) 拥有拟合参数读取与落座变换：`seat_for()` 只做「绕模型空间头心缩放 + 平移」，`transform_for()` 在其上叠加 ≥ 1 的滑杆拉伸。全部数值来自 [hair_fit.json](../../../godot/assets/models/avatar/hair/hair_fit.json)，运行时不再生成任何头发几何。
- [avatar_hair.gd](../../../godot/src/avatar/avatar_hair.gd) 拥有材质与挂点：每网格一个材质，`albedo_color` 取目录发色并保留顶点色乘算；戴帽时换成 [avatar_hair.gdshader](../../../godot/shaders/avatar_hair.gdshader)，同 `base_color` 参数名、同顶点色乘算，目录发色对两条路径一致。
- 帽子裁剪阈值取自挂载后实测的帽檐下沿（头部空间 fedora 0.1742 / bucket 0.1607 / beanie 0.1095），与 `head_size` 和体型无关。这恢复旧程序化头发「压平发顶、取消丸子与辫子」的行为，且同样不动顶点。
- 三项滑杆改为整体拉伸：长度拉竖直方向，蓬松度与梳向拉左右方向，**前后方向不拉伸**。因子恒 ≥ 1 且绕头心缩放，`q² = Σ(kᵢpᵢ/Rᵢ)²` 每项只增不减，所以拉伸后不可能比拟合座位更靠近颅骨。
- 居民侧仍由 [NpcActor](../../../godot/src/npc/npc_actor.gd) 经 `Character.apply_avatar` 复用同一套模型与材质；[npcs.json](../../../godot/assets/data/npc/npcs.json) 七人款式重排且互不相同，咖啡师改用 `low_braid`。

### 已执行证据与人工审阅边界

| 证据 / 日志 | 实测结果 | 覆盖与限制 |
|---|---|---|
| [213252 报告](../../../../sea-work/verification/20261211-213252-hair-final-3-83a903/report.json) | avatar-customization 3558/0、npc-appearance 2469/0、avatar 185/0、avatar-restart 8/0、avatar-graphic 389/0、onboarding 38/0，六项全 PASS/exit 0，unexpected_errors 空 | 穿颅、两套眼区判据、进衣、7 款 × 9 组滑杆极值、源指纹、存档跨进程恢复；headless，不替代真实图审 |
| [212551 捏人实拍](../../../../sea-work/verification/20261211-212551-hair-hatclip4-e9da9c/report.json) | visual-avatar-customization 354/0，exit 0 | 七款三视图、帽檐净空、捏人真实输入；本轮已逐款目检 |
| [213930 居民与角色实拍](../../../../sea-work/verification/20261211-213930-hair-visual-final-e8c1ba/report.json) | visual-npc-appearance 241 PNG / 0 失败、visual-avatar 49/0，均 exit 0 | 七人正侧背合照与单人图；已目检正面与背面合照 |

### 未验与已知缺口

- **帽檐外侧露发**：这些发型在帽檐高度本身比帽檐宽（实测半径 0.39–0.515，帽檐外沿 0.31 / 0.34），裁剪只能去掉帽檐以上部分。要消除必须改网格或改戴法，两者都超出「只允许轴向拉伸、不改网格点」的约束，本轮不做。NPC 伞线与花序最明显。
- **`fringe` 槽位失效**：字段与存档保留（删掉会破坏既有存档），但编辑器中该组按钮已无效果。
- **三款实心模型未接入**：g2 碎发 / g4 蓬松短碎发 / g9 波浪长发内部实心，只靠轴向缩放加平移无法正常戴上。
- 全部发色 × 配件 × 帽子组合未逐一目检；发行包与其他设备未执行。

本条不借上述 PASS 签全产品验收，也不改变既有设备/触摸/手柄/断电/发行包与未来 DIY 的未验状态。登记完成后复跑全量契约检查：头发相关条目全部转绿 —— `SEA-CHAR-HAIR-001: source hash drift`、`runtime hash drift: godot/src/avatar/avatar_hair.gd` / `godot/assets/data/avatar_catalog.json` / `godot/assets/data/npc/npcs.json` 四项消失，`source index differs from asset ledger` 未出现。问题总数 37 → 33，运行时资源 3145 → 3155。剩余 33 项全为既有基线（`SEA-SCENE-SUNROOM-UNDERWATER-REGION`、`UI-NOTEBOOK-001` 与约 30 项其他运行时哈希漂移），本轮不动。

## 2026-12-12 发型贴合颅骨

在 R31 之内追加实施记录，不新增条款 ID：落座只解决「摆到头上」，源模型是在比本项目更圆的头型上做的，贴住处只有几处、其余全部浮空（实测最薄 q = 1.00、最厚 q = 2.25），开口壳下缘还会从侧面露出内壁。R31 要求视觉上贴合，故补一层逐顶点位移。status 仍维持 `implemented`，不升级 verified。

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-AVATAR-R31 | 已实现：新增 [avatar_hair_conform.gd](../../../godot/src/avatar/avatar_hair_conform.gd) 离线求解逐顶点位移，由 [avatar_hair.gdshader](../../../godot/shaders/avatar_hair.gdshader) 施加；源 GLB 顶点坐标未动，源指纹继续成立。七款贴合后逐款正侧背实拍已目检 | 000340 六项逻辑全 PASS；000043 / 000605 三项实拍全 PASS；见下 |

### 当前消费接口与表现所有权

- [avatar_hair_conform.gd](../../../godot/src/avatar/avatar_hair_conform.gd) 拥有贴合位移：`deltas()` 按款求解并缓存，`mesh_for()` 返回**顶点坐标逐字复制自源 GLB**、仅在 UV / UV2 里带上位移的网格。着色器里的 `conform_strength` 设为 0 即完全还原拟合座位。
- 位移只走平滑包络：每个顶点保留自己相对拉普拉斯平滑包络的偏移，发刺、辫节与丸子形状随主体移动而不被压扁。下缘收得更紧以闭合开口壳；颈部以下不处理（垂过头骨的辫子不是浮空头发，径向拉回会把它拽进头里）。
- **独立部件跟随主壳做刚体平移**：丸子与辫尾取它所接触主壳局部位移的平均值，整体平移、形状不变。实测把它们直接拉向颅骨会让 `side_bun` 的丸子陷进包住它的主壳里消失（q 被拉到 1.03）。
- 每个顶点事后过护栏：不入颅（q ≥ 1.03）、不进两套眼区判据、不越脸部净空线；无法同时满足时退回拟合座位（求解器已证明该位置合法）。
- [avatar_hair.gd](../../../godot/src/avatar/avatar_hair.gd) 现在**恒用**着色器材质（不再按帽子切换两条路径），裁剪面在无帽时停放在头外；`base_color` 参数名与顶点色乘算不变，目录发色照旧驱动。

### 已执行证据与人工审阅边界

| 证据 / 日志 | 实测结果 | 覆盖与限制 |
|---|---|---|
| [000340 报告](../../../../sea-work/verification/20261212-000340-hair-conform-final-15f9e7/report.json) | avatar-customization 3558/0、npc-appearance 2469/0、avatar 185/0、avatar-restart 8/0、avatar-graphic 389/0、onboarding 38/0，六项全 PASS/exit 0 | 穿颅、两套眼区判据、进衣、7 款 × 9 组滑杆极值、源指纹、拓扑、存档跨进程恢复；headless，不替代真实图审 |
| [000043 捏人实拍](../../../../sea-work/verification/20261212-000043-hair-conform-4-7bbc6f/report.json) | visual-avatar-customization 354/0，exit 0 | 七款三视图；本轮已逐款目检，丸子饱满、辫子完整 |
| [000605 居民与角色实拍](../../../../sea-work/verification/20261212-000605-hair-conform-visual-ed78e7/report.json) | visual-npc-appearance 241 PNG / 0 失败、visual-avatar 49/0，均 exit 0 | 七人正侧背合照与单人图；已目检正面合照 |
| 位移审计（`_probe_conform_where.gd`） | 源顶点坐标逐字相同（worst = 0.000000000）；`side_bun` 丸子随主壳平移 5.5 cm 保持形状，`twin_buns` 两丸子不再被压扁 | 逐连通部件报告位移量与最差顶点；一次性探针，未登记进账本 |

### 未验与已知缺口

- **帽檐外侧露发仍在**：贴合把主体收到颅骨，但发型在帽檐高度仍比帽檐宽，裁剪只去掉帽檐以上部分。NPC 伞线与花序最明显。
- **`fringe` 槽位仍失效**：字段与存档保留，编辑器中该组按钮无效果。
- **三款实心模型仍未接入**：g2 / g4 / g9 内部实心，只靠轴向缩放加平移无法正常戴上。
- `spiky` 背面下缘仍有一道折痕，`top_braid` 的辫子与主壳相连、被径向收缩后略细；两者都未再调。
- 全部发色 × 配件 × 帽子组合未逐一目检；发行包与其他设备未执行。

本条不借上述 PASS 签全产品验收。登记到 v006 后复跑全量契约检查：头发相关条目仍全部转绿，问题总数保持 33（既有基线），运行时资源 3155 → 3156。

## 2026-12-12 耳位与翻面修复

上一轮贴合把主体收到颅骨上，暴露了两个此前被浮空掩盖的缺陷，都不是新做法的问题，而是贴合到位之后才看得见。status 仍维持 `implemented`。

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-AVATAR-R31 | 已修复：贴合位移加位移场平滑、「护栏 ↔ 翻面修复」交替收敛，并把耳朵纳入障碍物；新增 56 项 `hair_conform` 断言把这三件事固定住 | 125511 六项逻辑全 PASS（avatar-customization 3614/0）；125812 三项实拍全 PASS |

### 两个缺陷与修法

**① 脸颊上的深色尖楔。** 逐顶点位移在「下缘强拉」与「主体收缩」交界处梯度太陡，一个角走了几毫米、邻居没动，把三角面折翻了；`cull_disabled` 下翻面会渲染背面，于是在皮肤上显出一块深色楔子。`side_part` 8 个、`top_braid` 20 个（最差点积 −0.999，彻底翻转）。

修法是三件事叠加：位移场先做 6 遍邻域平滑（平滑的是位移不是网格，邻居一起走就不会折）；护栏与翻面修复**交替**收敛——只做一遍时，护栏把顶点往座位拉、邻居保留位移，那个差就是折面的来源；最后一道 settle 让仍然折面的角**整体交还位移**，回到未经改动的基准三角，而基准网格本来就没有折面。7 款翻面全部归零。

**② 耳朵戳出头发。** 头部不只有椭球：`avatar_visual.gd` 还给每只耳朵放了皮肤块（中心 `(±0.249, −0.016, 0)`，半径 `(0.044, 0.062, 0.042)`）。落座时头发在耳朵外面，把耳朵盖住；贴到颅骨就变成耳朵从头发里拱出来，那一圈头发边缘读作贴在脸颊上的深色缺口。现在 `_legal()` 把两只耳朵也当障碍物（`EAR_CLEARANCE = 1.06`）。头发本来就有顶点落在耳朵内部——那正是「头发盖住耳朵」的表现——所以断言写成**不得新增**，不是归零。

### 同时调整的两个参数

- `Q_FLOOR` 从 1.03 改为 **0.9851**，对齐拟合座位自身的契约（`q² ≥ 0.97`）。更严的下限与座位矛盾：座位里本来就有 q = 0.985–0.999 的顶点，把它们按住不动而邻居照走，正是折面的成因。
- `FAR_FADE_LO` 从 2.30 提前到 **1.55**。`side_part` 后脑上方有一撮按设计翘出颅骨的发绺（q 1.8–2.25），淡出起点太晚等于放手不管，收缩把它压成一块与主体脱开的平板。

### 已执行证据

| 证据 / 日志 | 实测结果 | 覆盖与限制 |
|---|---|---|
| [125511 报告](../../../../sea-work/verification/20261212-125511-hair-ear-final2-41cf8d/report.json) | avatar-customization **3614**/0（新增 56 项 `hair_conform`）、npc-appearance 2469/0、avatar 185/0、avatar-restart 8/0、avatar-graphic 389/0、onboarding 38/0 | 穿颅、两套眼区、耳内不新增、翻面为零、贴合确实收紧、源顶点坐标不变、UV 通道存在 |
| [125812 实拍](../../../../sea-work/verification/20261212-125812-hair-ear-visual-5d1fba/report.json) | visual-avatar-customization 354/0、visual-avatar 49/0、visual-npc-appearance 241 PNG/0 | 七款三视图、居民正侧背合照；已目检耳位与后脑 |

### 未验与已知缺口

- `spiky` 背面下缘、`top_braid` 辫子偏细仍在，未再调。
- 帽檐外侧仍露发（贴合收的是主体，帽檐高度的头发本身比帽檐宽）。
- `fringe` 槽位失效、三款实心模型未接入。
- 全部发色 × 配件 × 帽子组合未逐一目检；发行包与其他设备未执行。
- `visual-avatar-customization` 里 `held compare previews original without mutating draft` 在 124317 这一轮偶发红过一次，重跑即绿，与发型无关。

## 2026-12-13 · 首次回乡登记

| 对应设计条款 | 当前实施状态 | 实测入口 |
|---|---|---|
| SEA-AVATAR-R32 | `AvatarSession.first_save` 仅用于初次提交，失败时档案与首程回退、保留预览和重试焦点。改名或换装不修改首程。原角色外观和姓名用于甲板镜头及来信。 | `keyboard-entry`、`avatar`、`avatar-restart`、`visual-avatar` |

[隔离报告、实拍、失败修复与未测范围](../../development/2026-12-13_homecoming.md)。仅承接本轮条款，不升级整个功能的验收状态。

## 2026-12-14 · 掌腕、脚踝与鞋面

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-AVATAR-R33 | `SEA-CHAR-RIG-001` v008：环中心对齐、按成形曲面求法线，鞋侧方向先在顶点求值。21 骨，双手接物偏差各 0.93 mm；气瓶降低至肩胛下。 | `avatar-skinning` 88/0、实拍 102/0、`avatar-customization` 3614/0、`npc-appearance` 2469/0、`rowing-fit` 102175/0；[记录](../../development/2026-12-14_morning.md) |

## 2026-12-15 · 肩袖与末端随体型衔接

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-AVATAR-R34 | AVATAR v009、RIG v009、SHAPE v006。肩点与上胸共用形体参数，独立 Skin 过渡肩袖和末端粗细，衣裤封口；脚标记和脚蹼绕踝转动，腿长独立。保留原骨架、档案、胶囊与握持点。 | 蒙皮 416/0、实拍 430/0、捏人 3614/0、居民 2469/0、划船 102175/0。最终三批退出 0、无预期故障或非预期错误；手机、手柄及全排列未测，未代替用户美术签收。[实拍、失败修复和范围](../../development/2026-12-15_avatar_body.md) |

## 2026-12-15 · 一体身体重制

| 条款 | 实施 | 核验 |
| --- | --- | --- |
| SEA-AVATAR-R35 | AVATAR v010、RIG v010、SHAPE v007。一个身体网格、一个索引曲面、一个 Skin；3202 点、6400 面。肩髋共边，腰胯和掌脚连续；旧衣身、骨盆节点仅用于查询。 | 蒙皮 597/0、实拍 611/0、捏人 3614/0、居民 2469/0、划船 102175/0、调整后钓鱼实拍 68/0，均退出 0。另 minimal-skiff 离泊失败并超时 124，R34 对照复现。未测手机、手柄、全排列和独立攀爬全流程。[实拍与失败记录](../../development/2026-12-15_avatar_unified.md) |

## 2026-12-15 · 一顶帽子一款发型

| 条款 | 实施 | 核验 |
| --- | --- | --- |
| SEA-AVATAR-R36 | HAIR v008、AVATAR v011、UI-AVATAR v006。三种帽型各带一款独立发型，取代 R31 戴帽裁切。保留普通七款模型、发色、捏发和存档；随潜水显隐切换。 | 捏人 3921/0（含 42 组帽发）、图形 389/0、居民复测 2491/0、真实渲染捏人 379/0、居民 241 PNG、潜水触碰 56/0，均退出 0。初版漏针织帽翻边、居民旧捏发断言失败已分别修正复验；未测手机、手柄和全配色排列。[实拍、各项退出码与失败记录](../../development/2026-12-15_avatar_hat_hair.md) |

## 2026-12-16 · 帽型与佩戴

| 条款 | 实施 | 核验 |
|---|---|---|
| SEA-AVATAR-R37 | AVATAR v012、HAIR v009、NPC-ACCESSORIES v002。帽冠、檐边、内衬共用闭合网格，96 处发根依帽口落座，小花的帽饰沿前檐重新排布。 | 捏人 3939/0（42 组帽发）、图形 389/0、居民 2491/0；实拍捏人 395/0、居民 241 PNG、潜水 56/0、图形 458/0；五项集成及隔离导入复验均退出 0。初次脚本编译、射线及发根索引误判已修复，未测手机、手柄、全配色。[各轮退出码与实拍](../../development/2026-12-16_avatar_hat_fit.md) |
