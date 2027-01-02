# SEA-ASSET · 美术组件生产与登记 · 独立账本

[主文档中控](../../../GDD_V1.0.md#sea-asset) · [功能文档](spec.md)

## 登记头

以下为本功能状态的唯一编辑源；主文档状态摘要与机器索引由工具读取本页汇总。`partial` 不代表失败，`planned` 不代表已有实现。

```json
{
  "feature_id": "SEA-ASSET",
  "status": "partial",
  "owner": "制作源负责人 / 各域资产账本",
  "code_paths": [
    "art_source",
    "assets/registry",
    "tools/blender",
    "godot/src/building_attachments",
    "godot/data/building_attachments/catalog_v1.json",
    "godot/scenes/components/facilities/building_attachments/v002",
    "godot/tools/build_attachment_library.gd",
    "godot/tests/test_building_attachments.gd",
    "godot/tests/test_building_attachments_library.gd",
    "godot/tests/test_building_attachments_visual.gd",
    "tools/apply_water_layer.py"
  ],
  "verification": [
    "building-construction",
    "visual-building-construction",
    "gift-kiosk-interior",
    "visual-gift-kiosk-interior",
    "gift-kiosk",
    "visual-gift-kiosk",
    "water-layer",
    "submerged-neighborhood",
    "visual-submerged-neighborhood",
    "reference-skiff",
    "visual-reference-skiff",
    "structure",
    "decorations",
    "visual-decorations",
    "visual-plot-shipping",
    "visual-home-lighting",
    "visual-kit-uv",
    "building-kit",
    "floating-shop",
    "sea-supply",
    "fishery-environment",
    "visual-fishery-environment",
    "sunroom-underwater",
    "visual-sunroom-underwater",
    "building-attachments",
    "build-attachment-library",
    "verify-attachment-library",
    "visual-building-attachments",
    "coffehouse-import",
    "visual-coffehouse"
  ]
}
```

## 2026-10-28 黄白木船与双桨

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ASSET-R28 | 12组件/44实例、12独立包、公共PaletteUV及四视图通过；已接入正式Boat，参考商业权属pending | 源级46589检查、11697面/22888三角面，优化导出22695三角面；新船专项、实景、灯光及装饰回归见[交付记录](../../development/2026-10-28_reference_skiff.md)。全世界surface/selftest有1+4项既有失败，新旧Boat单文件对照一致，不记为全通过。 |

## 2026-11-03 顶层牧场接入（SEA-ASSET-R41 · v004 运行侧）

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R41 · v004 运行接入 | v004 已按 02b 完成「优化另存 → 独立重开 → 逐组件导出」，45 个组件各自一份稳定 GLB（`godot/assets/models/facilities/rooftop_ranch/components/<key>/<key>.glb`），持久优化件在 `art_source/scenes/ocean_rooftop_farm/v004/export/v004/*_optimized.blend`，源 Blend／组件包／公共色板哈希前后不变。Godot 侧建 45 个稳定组件 PackedScene 与总成 `godot/scenes/facilities/rooftop_ranch.tscn`，以「顶层牧场」接入 `main.tscn`。**本轮修掉一个真实缺陷**：组件 GLB 自带 StandardMaterial3D，若不在 `.tscn` 里序列化 `surface_material_override`，游戏内整栋楼是纯白无材质（首次实拍已复现）。现按 GLB 语义名（`SEA_Matte`／`SEA_Metal`／`SEA_Gloss`／`SEA_Emission`）逐 surface 写入公共色板材质覆盖，实拍确认混凝土灰、深色哑光消防梯、蓝色窗、绿草皮均正确。三角面优化 10498 → 10492（仅 `stair_landing_open` 去掉 1 个零面积面，其余零变化）。 | 导出清单 `art_source/scenes/ocean_rooftop_farm/v004/export/v004/export_manifest.json`；导入材质绑定 `godot/tools/rooftop_ranch_palette_import.gd`；实拍 `godot/outputs/rooftop_ranch_{sea,boarding,roof}.png`。**pending**：资产登记表（`register_v004.py` 尚未执行，账本行仍按上一节 pending 口径）、商业授权、用户最终美术验收。 |

## 设计承接与实施条目

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ASSET-R01 | 部分实现，按下方边界核验 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |
| SEA-ASSET-R02 | 部分实现，按下方边界核验 | 当前代码入口与本轮验证记录；不以历史通过签署本条完成 |
| SEA-ASSET-R03 | 部分实现；太阳能花屋按源级验收和运行接入分别登记 | 本套源验证通过；Godot 接入和参考图授权仍 pending，见本次制作记录 |
| SEA-ASSET-R04 | 本批完成，存量不追溯改写 | 当前风格源 v003：36 种组件、255 个 Collection Instance；建筑和花草分别归类，36 个独立包重开验证；v001/v002 保留 |
| SEA-ASSET-R05 | 本批完成 | 64 色公共 PNG、JSON 色名表；共享四材质角色，逐面 UV 非零面积、同格安全区验证 |
| SEA-ASSET-R06 | 本批完成源级验证，运行期 pending | 当前 v003 保留 v001 建筑真实倒角，重做圆润花叶；保存重开及四视图验证，见 v003 制作记录 |
| SEA-ASSET-R07 | 本批完成 | 工程内 .agents/skills/sea-scene-component-authoring/SKILL.md；路由场景分账本、登记 38 个新 AssetID |
| SEA-ASSET-R08 | 历史 v002 源级完成；当前 v003 不满足该预算 | 保存文件依赖图实测：整场景 1947 多边形 / 2999 三角面；平台 8.6×8.2 米，前方 6.85×1.20 米净空无陈设侵入 |
| SEA-ASSET-R09 | v003 风格源已制作，验证证据见修订记录 | 基于 v001 实际文件派生；31 项几何与摆位锁定，重做 5 项花叶组件；公共 PNG 与原版源哈希不变 |
| SEA-ASSET-R10 | 本批源级验证通过；Godot pending | 30 组件、142 Collection Instance；30 独立包重开，17690 母版面 UV 核验；见本轮制作记录 |
| SEA-ASSET-R11 | v004 源级验证通过；Godot 与商业授权 pending | 48 组件、340 Collection Instance；48 独立包重开，14629 母版面 UV 核验；整场景 208140 三角面；见 v004 制作记录 |
| SEA-ASSET-R12 | 本批源级完成；Godot 接入 pending | 38 组件、267 实例、38 独立包；14964 母版面 UV 核验；整场景 58966 多边形 / 108572 三角面；见热带花屋制作记录 |
| SEA-ASSET-R13 | v003 源级与六视图验证通过；Godot 与用户美术验收 pending | 49 组件、592 实例；49 独立包重开，46275 母版面 PaletteUV 核验；前平台、左侧双列桥、窗洞、太阳能板尺寸和花朵朝向检查通过；见 v003 制作记录 |
| SEA-ASSET-R14 | v001 源级与五视图通过；Godot 和用户美术验收 pending | 22 组件、414 实例；22 独立包重开，26416 母版面 UV 核验；七层窗湾、蓝灰立柱、屋顶净空、花朵朝向通过；见 bloom_lower_building 制作记录 |
| SEA-ASSET-R15 | v0.1 参照导出与几何回放验证通过；未执行游戏替换 | 17 个海面单元、6 类远景楼体、74 类附属构件；97 独立文件重开；249052 背景实例唯一归属、精确矩阵回放；源运行文件哈希不变；见本轮参照库记录 |
| SEA-ASSET-R16 | v0.2 中文设施归类与命名统一完成，源级验证通过 | 97 部件、5 设施总成、2 总览重开；中文 name、英文 asset_key/文件名逐条核对；海上/海下几何面积和包围盒验证；既有源和运行输入哈希保持；见本轮归类记录 |
| SEA-ASSET-R17 | v0.3 源级拆分完成并验证，未改游戏运行资源 | 绞盘打捞台新增独立设施 AssetID；木屋港湾部件/木屋总成/六设施总览更新，4 源重开与集合检查；拆分几何覆盖保持，见本轮拆分记录 |
| SEA-ASSET-R18 | 已备份并正式接入，专项与真实渲染通过 | 0.1 快照逐文件哈希核对；49 独立组件与优化源，703920→688342 三角面；529 实机几何检查、30 条航路、种植点/点击/经营/自检通过；见太阳能木屋接入记录 |
| SEA-ASSET-R19 | v004 源级、正式接入与真实渲染通过 | 46组件159实例，4独立分区文件；34772面UV核验，46独立包重开；104实机检查及46组件独立加载通过，surface/click/management/selftest本轮通过；见v004记录 |
| SEA-ASSET-R20 | v005 源级、接入与真实渲染通过 | 47组件163实例、4分区重开；37486面UV核验；112实景检查、259组件检查、30航路503检查、537自检通过；见v005记录 |
| SEA-ASSET-R21 | v006上下部分均正式接入，实景与专项通过 | 海上45组件161实例；海下22组件导出、19组件298实例使用；67组件独立加载、468实景检查、30航路503检查和537自检通过；见v006记录 |
| SEA-ASSET-R22 | v007源与模型专项接入通过；综合自检2项未通过 | 49组件160实例，71组件415独立检查、472实景检查和30航路503检查通过；原输入/旧色板保护，见[v007记录](../../development/2026-10-26_solar_cabin_v007.md) |
| SEA-ASSET-R23 | 已建立分类路由；未核验资产保持 pending | ledger_index.json 与7个独立类型分账本；[框架交付记录](../../development/2026-10-27_modular_framework.md) |
| SEA-ASSET-R24 | 运行组件拆分及账本完成；旧建筑合并网格内未辨识的陈设仍标待语义拆分 | 独立建筑包装13个、原植物组件42种、太阳房活动家具25实例、荷叶24实例、飞鸟/鱼群/鲸组件；见本轮记录 |
| SEA-ASSET-R25 | 基座放大与落水贴合已接入；专项通过，跨功能失败项经基线对照归为既有 | 海下白色基座顶板 11.20×12.42 → 16.24×17.77（X1.450/Z1.431），顶面四边各超出上层建筑0.40；平台下移0.30、板底水面+0.04、基座顶面与板底齐平；704实景检查与装饰/组件/最小循环检查通过，[记录](../../development/2026-10-27_solar_cabin_base_scale_and_waterline.md) |
| SEA-ASSET-R41 | 当前目标为 v003，48组件/895实例/48独立包；稳定 `SEA-SCENE-ORF2-*` ID 沿用，主源为 `art_source/scenes/ocean_rooftop_farm/v003/ocean_rooftop_farm_v003.blend`；v002 源与哈希基线不改；源验证文档状态先保持 pending，Godot/碰撞/导航/授权/最终美术验收仍 pending | 已通过 MCP 完成并保存：厚外挑无草水泥边台49.6×33.6×0.65米、深凹窗/宽主柱/三种破损窗、坡顶高差、不均苔藓；粗杆0.18–0.2米，金属 metallic 0.15/roughness 0.82；消防梯仅45–60米上三层6段及下挂残梯，屋顶入口删除共面桥面并以59.97米承接板边对边连接。登记门禁要求 `source_verification.json` 与 `skill_verification.json` 均 passed 且主源哈希匹配；脚本为 `tools/blender/ocean_rooftop_farm/register_v003.py`。 |

## 资源与调用入口

2026-10-30 SEA-ASSET-R02/R03/R23：`SEA-CHAR-RECEIVE-001`登记至索引解析的characters分账本，源为本项目已有节点动画体系内的`item_receive.gd`，包含原创抬举收包动作与挎包；运行专项与真实渲染通过，旧角色整体来源登记仍pending，作物源级未执行项保留。仅登记本次新源哈希，不刷新未知历史哈希。[交付与证据](../../development/2026-10-30_harvest_receive_animation.md)。

2026-10-28：SEA-ASSET-R01/R02/R03新增原创卡通十字波纹`SEA-VFX-WATER-CROSS-RIPPLE-001`，经总索引登记在vfx分账本。矢量/2048px源、512px线性蒙版、运行引用与授权分开记录；[当前制作与验证](../../development/2026-10-28_cartoon_cross_ripple.md)。

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ASSET-R29 | 六栋独立源/优化/GLB/PackedScene已制作；源级与实景专项验证，参考权属pending | [本轮交付](../../development/2026-10-28_submerged_neighborhood.md)、[材质序列化](../../development/2026-10-29_submerged_buildings_main_placement.md)；逐栋880/784/636/438/496/716三角面，公共色板、逐面UV和六独立包重开通过；优化清理为零减面，未以三角化冒充减面；六栋调色板材质已从运行期脚本改为PackedScene内序列化覆盖，并由专项断言盯着；阳光房57个组件的同类运行期上色尚未序列化 |

- [art_source](../../../art_source)
- [assets/registry](../../../assets/registry)
- [tools/blender](../../../tools/blender)

资产记录见 [资产总入口](../../../assets/registry/README.md)。共用资产按 AssetID 引用；未取得生产 AssetID 的旧运行资源通过路径定位并标注补登，不自动认定正式资产验收完成。

## 当前接口清单

以下是拆分时的代码事实快照，便于定位公开命令、查询和事件；不等于允许直接访问所有内部字段。变更接口时同步本页与功能文档。

规划功能尚无正式接口实现。

## 验证记录

入口：`python3 scripts/check_feature_contracts.py`。

本轮实测结果统一见 [工程拆分记录](../../development/2026-10-23_feature_split.md)，该记录标明每项测试、退出码、日志与未执行项。历史验证不自动升级为本次通过。与本功能目标相关但未被现有测试覆盖的条款仍保持待核验。

- 2026-10-23 验证：主文档、条款承接、路径与资产结构检查通过。 尚无本功能独立运行验收，不将结构通过视为玩法完成。

## 遗留与下一步

场景分账本现567行；两类职责登记已完成，运行接入、授权、新职责全子树验收和旧检查覆盖漏洞仍待完成。资产行数不代表独立建筑数量。

## 变更记录

- 2026-10-23：从主文档和现有工程建立本功能独立文档、账本与代码入口；目标设计完整保留，未修改玩法数值。

## 太阳能花屋源级交付（2026-10-23）

- [场景目录与打开方法](../../../art_source/scenes/README.md)；[组件计划](../../../art_source/scenes/solar_flower_house/v001/component_plan.json)；[公共色板](../../../art_source/shared/palettes/sea_cozy_8x8_512.png)。
- AssetID 前缀 `SEA-SCENE-SOLAR-`，装配 `SEA-SCENE-SOLAR-FLOWER-HOUSE`，色板 `SEA-PALETTE-COZY-64`。38 条新记录通过总索引路由到场景分账本；旧 43 条源行不改。
- [本次制作记录](../../development/2026-10-23_solar_flower_house.md)与[结构化源级验证证据](../../development/2026-10-23_solar_flower_house_verification.json)。
- 当前未接入 Godot，没有替换游戏建筑、碰撞、导航或正式 TSCN。参考图商业授权待核验。

- 2026-10-24：本批 Blender 源验证与 Skill 校验通过（退出码 0）；工程契约同步及检查退出码 1，唯一错误为任务外 `godot/assets/materials/water.tres` 的既有运行哈希漂移。未修改该哈希；SEA-ASSET 主文档状态仍为“部分实现”。

## 太阳能花屋 v002 简约低面数修订（2026-10-24）

- 用户追加要求：花叶更饱满，风格更简约，所有面数 <=3000，木平台更大。按更严格的全场景三角面口径执行。
- v002 低面数源：[v002 母版](../../../art_source/scenes/solar_flower_house/v002/solar_flower_house.blend)，[实测预算](../../../art_source/scenes/solar_flower_house/v002/geometry_budget.json)。总实例展开后 1947 多边形、2999 三角面；母版单算为 822 多边形，不用该较小数字宣称整场景预算。
- 平台由约 7.4×6.6 米扩大到 8.6×8.2 米（名义面积增加约 44%），保持房屋尺度；前方连续净空检查通过。仅视觉源净空，尚未制作 Godot 碰撞或导航。
- v002 套件引用的 28 组件和装配沿用原 AssetID 更新到 v002，previous_sources 保留 v001 路径和哈希；8 个未复用旧组件仍保留登记。公共色板不改。
- [修订记录](../../development/2026-10-24_solar_flower_house_lowpoly.md)与[验证证据](../../development/2026-10-24_solar_flower_house_lowpoly_verification.json)。

- v002 本轮验证：Blender 源、实例展开预算、平台净空、独立包、UV 与真实渲染通过（退出码 0）；工程契约同步/检查仍仅因既有 water.tres 哈希漂移退出 1，未覆盖任务外记录。

## 太阳能花屋 v003 第一版风格修订（2026-10-24）

- 最新要求是先在第一版上调整色彩和花朵，参照用户新提供的游戏截图。直接打开 v001 派生 v003，未从 v002 回拼，也未运行 v001 全屋构建器。
- [当前风格母版](../../../art_source/scenes/solar_flower_house/v003/solar_flower_house.blend)，[范围锁定](../../../art_source/scenes/solar_flower_house/v003/scope_lock.json)，[配色映射](../../../art_source/scenes/solar_flower_house/v003/style_mapping.json)。
- 保留 30 项建筑组件及棕榈的几何和原始摆位；重做叶簇、藤叶、粉花、白花、黄花 5 项组件。米白/浅薄荷墙面、暖橙木色、粉白五瓣花与宽圆叶片，材质改为偏哑光。
- 当前为 36 组件、255 实例的风格源。3000 三角面优化暂缓，v002 的 2999 三角面结果仅属于 v002，不转用作本版验收结论；加大平台也仍保留在 v002。
- [本次修订记录](../../development/2026-10-24_solar_flower_house_style.md)与[验证证据](../../development/2026-10-24_solar_flower_house_style_verification.json)。Godot 接入仍 pending。

- v003 工程契约同步/检查退出 1：任务外 water.tres 哈希漂移，以及 README.md 指向尚缺失的网页目录迁移文档。未更新这些资源哈希或修改其他任务的文档；详细输出见本次验证记录。

## WorkBuddy 技能安装（2026-10-24）

- SEA-ASSET-R07：技能已安装至用户级 ~/.workbuddy/skills/sea-scene-component-authoring，工程镜像位于 .workbuddy/skills/sea-scene-component-authoring。
- 附带原始 8×8 公共色板 PNG、颜色 JSON 和 asset_manifest.json；PNG 哈希与原登记一致，不修改工作色板或资产哈希。
- 同步入口 .workbuddy/tools/sync_sea_scene_skill.py 连跑两次退出 0；逐文件 SHA-256 校验及漂移负向断言通过。详见 docs/development/2026-10-24_workbuddy_scene_skill.md。

## 参考图错层花屋码头（2026-10-24）

- 用户要求按附件完整还原，不接受自行简化和布局偏差；船不制作。首个简化候选已撤出交付，按附件重新制作 `pastel_flower_harbor/v001`。
- [完整 Blender 源](../../../art_source/scenes/pastel_flower_harbor/v001/pastel_flower_harbor.blend)；[本轮制作记录](../../development/2026-10-24_pastel_flower_harbor.md)；[结构化验证记录](../../development/2026-10-24_pastel_flower_harbor_verification.json)。
- 30 组件、142 实例，其中花草实例 67；建筑与花草分离。完整实例求值合计 146514 多边形 / 269760 三角面；当前请求未指定低面数上限。
- `SEA-SCENE-PFH-` 前缀，共 31 条新记录通过总索引路由到场景分账本；公共色板及已有太阳能花屋源不覆盖。源索引从分账本派生。
- 仅 Blender 源级交付；未接入 Godot，碰撞、导航、运行性能与参考图商业使用权 pending。

- 本批最终结果：源级验证及四视图渲染退出 0；工程契约同步/检查退出 1，仅有既有 water.tres 哈希漂移，未修改任务外哈希。参考图还原已目视核对，未声明像素级零偏差或用户美术验收通过。

## 太阳能花屋 v004 按新附件重做（2026-10-24）

- 用户提供新的等距截图要求高还原建模。新附件的层数、体量、栈桥拓扑与渔船都与 v001–v003 不同，故在 `v004/` 独立建版；v001–v003 及其源哈希、v002 的 3000 面结论、公共色板均不修改。
- [v004 母版](../../../art_source/scenes/solar_flower_house/v004/solar_flower_house.blend)；[冻结组件计划](../../../art_source/scenes/solar_flower_house/v004/component_plan.json)（48 项组件、23 族、栏杆族以 `infill` 变体轴拆实心女儿墙与通透栏杆）；[制作记录](../../development/2026-10-24_solar_flower_house_v004.md)与[验证证据](../../development/2026-10-24_solar_flower_house_v004_verification.json)。
- 源级实测：48 组件、340 实例、母版 14629 面，全部逐面 PaletteUV 有面积且落在单格安全区；48 个独立包全部重开通过；整场景展开 116541 多边形 / 208140 三角面。本轮按用户要求以高还原为目标，不设面数上限。
- 未接入 Godot，没有替换游戏建筑、碰撞、导航或正式 TSCN。参考图商业授权与四视图目视美术验收仍 pending；花朵密度、屋檐花带、渔船尺度与栈桩密度与参考图仍有差距，继续打磨项。

## 饱满卡通热带花屋（2026-10-24）

- 按当前附件独立制作 [tropical_flower_house/v001](../../../art_source/scenes/tropical_flower_house/v001/tropical_flower_house.blend)，旧花屋套件与公共色板保持原样。
- 建筑与设施 32 种、花草 6 种，267 个 Collection Instance；38 个独立包全部保存重开，原点、集合偏移、材质与每面 PaletteUV 检查通过。共用 `SEA-PALETTE-COZY-64`，无植物焊接入建筑。
- 保留实体倒角、宽厚叶片、圆瓣花和主要比例；重复铺板降为单段实体倒角，小叶使用较少分段。完整求值场景由中间版本 141076 三角面减少至 108572（约 23.0%），不以母版面数代替场景规模。
- [制作记录](../../development/2026-10-24_tropical_flower_house.md)与[结构化验证](../../development/2026-10-24_tropical_flower_house_verification.json)。全景、近景、俯视及建筑分离图为真实 Blender 渲染；用户最终美术验收未代签。
- 通过总索引登记 `SEA-SCENE-TFH-` 38 组件及 1 条装配记录。Godot 接入、运行性能、碰撞/导航与参考图商业授权 pending。

- 热带花屋最终验证：Blender 三个步骤均退出 0；工程契约同步及检查均退出 0，0 问题。没有用历史测试结果替代当前实测。

## 阳光繁花小屋独立制作与比例修订（2026-10-25）

- SEA-ASSET-R13：[v002 Blender 源](../../../art_source/scenes/sunny_bloom_retreat/v002/sunny_bloom_retreat.blend)，[组件与打开说明](../../../art_source/scenes/sunny_bloom_retreat/README.md)。本次附件独立从零制作，v001 是本任务自身的早期候选，保留不覆盖。
- 用户要求两处后柱都补：完成后侧白墙柱与棚架后柱；建筑竖向收紧 8%，调整前廊侧墙和斜顶封墙、窄木铺板、双列栈桥与入口陈设。
- 45 组件、490 实例；45 独立包重开与 40211 母版面 PaletteUV 校验通过；全景、建筑单独、近景、俯视、后侧结构五视图已渲染并目视核对。实例展开为 352554 多边形 / 662504 三角面，未声明低面数验收通过。
- [制作记录](../../development/2026-10-25_sunny_bloom_retreat.md)与[结构化证据](../../development/2026-10-25_sunny_bloom_retreat_verification.json)。46 条本套 AssetID 记录通过总索引路由登记；其他资产和公共色板哈希不重算。
- Blender 构建、源级验证与登记退出码均为 0；Godot 接入、碰撞、导航、运行性能、商业授权及用户最终美术验收仍 pending。

## 阳光繁花小屋 v003 参考图修订（2026-10-25）

- SEA-ASSET-R13：当前 [v003 源](../../../art_source/scenes/sunny_bloom_retreat/v003/sunny_bloom_retreat.blend)，v001/v002 保留。仅沿本任务自身版本修改。
- 按用户标线补齐全宽前平台：前增补面积 14.4 平方米，双列栈桥 X=-2.05/-0.82，右侧保留活动区；家具留在房前和右侧。后墙柱及棚柱保留，棚架采用三根立柱加墙面锚点。
- 一扇侧面宽窗、一扇正面窄窗和一扇上层小窗；窗洞与实际墙壳射线复核。两块太阳能板白框为 1.38×1.85×0.14 米。14 朵花面朝上或斜上方，倾角和花瓣转角分别变化。
- 49 组件 / 592 实例，374100 多边形 / 703920 三角面；49 独立包及 46275 母版面 UV 检查通过。全景、建筑单独、近景、俯视、后侧结构、前庭六视图完成。
- [制作记录](../../development/2026-10-25_sunny_bloom_retreat_v003.md) / [验证证据](../../development/2026-10-25_sunny_bloom_retreat_v003_verification.json)。构建、源验证、登记退出码 0；Godot 接入、碰撞、导航、性能、参考图商业授权及用户美术验收 pending。

## 独立下半建筑 bloom_lower_building（2026-10-25）

- SEA-ASSET-R14：[v001 独立模型](../../../art_source/scenes/bloom_lower_building/v001/bloom_lower_building.blend)。按本轮新附件独立制作，未改动或拼接上半小屋。
- 七层楼体，长立面三组凹凸窗湾，蓝灰柱与天蓝柱箍，厚白楼层边沿，32 块浅杏屋顶砖；花草独立集合，中央屋顶留空。未展示的背面按同一结构规律补全，属于推定设计。
- 22 组件 / 414 实例，526306 多边形 / 976564 三角面；22 独立包重开和五视图检查完成。
- [制作记录](../../development/2026-10-25_bloom_lower_building_v001.md) / [验证证据](../../development/2026-10-25_bloom_lower_building_v001_verification.json)。构建、源级验证、登记退出码 0；运行接入、碰撞、性能、参考图商业授权和用户美术验收 pending。

## 游戏现状建筑 v0.1 替换参照（2026-10-25）

- [参照库索引](../../../art_source/scenes/runtime_building_reference/v001/README.md)，[制作与验证记录](../../development/2026-10-25_runtime_building_reference_v01.md)。
- 账本逐行标注 `playable_surface`、`background_building_component`、`background_detail_component`；重复远景不按每处摆放生成新母版。
- 原始 GLB、TSCN、环境烘焙文件保持不变；这是运行现状反向转存，材质/合并边界仍以旧资产为准，未宣称恢复历史参数化源或通过 Godot 视觉替换验收。

## 建筑参照库中文归类 v0.2（2026-10-25）

- [中文资产账本](../../../art_source/scenes/runtime_building_reference/v002/资产账本.md)；[打开入口](../../../art_source/scenes/runtime_building_reference/v002/README.md)。
- 五设施分别以“设施名字-海上区域 / 设施名字-海下基座”显示；英文资产名与文件名一致，中文名称与分账本一致。原运行资源路径保持来源追溯，v0.1 仍保留。
- [验证记录](../../development/2026-10-25_runtime_building_reference_v02.md)。

## 绞盘打捞台独立设施 v0.3（2026-10-25）

- [本版入口](../../../art_source/scenes/runtime_building_reference/v003/README.md)；[中文资产账本](../../../art_source/scenes/runtime_building_reference/v003/资产账本.md)。
- 太阳能木屋和绞盘打捞台分别为两个设施，绞盘平台已从木屋港湾部件移除；各自包含海上区域/海下基座。
- [拆分与验证记录](../../development/2026-10-25_runtime_building_reference_v03.md)。

## 太阳能木屋正式接入（2026-10-25）

- [接入与备份说明](../../development/2026-10-25_solar_cabin_integration.md)；[Blender 当前装配](../../../art_source/scenes/sunny_bloom_retreat/v003/export/v001/placement/solar_cabin/solar_cabin_v1.0.blend)。
- 用户指定 sunny_bloom_retreat/v003，海上部分按源比例统一 1.15 倍接入；海下基座及独立绞盘台保留。原源哈希不变，优化文件另存。
- 源级完成状态与本次运行验证证据分开记录，参考图授权状态沿用原登记。

## 太阳能木屋 v004 模型修订（2026-10-25）

- [本轮记录](../../development/2026-10-25_solar_cabin_v004.md)；[当前制作源](../../../art_source/scenes/sunny_bloom_retreat/v004/sunny_bloom_retreat.blend)。
- 新版海上四分区与海下原基座分别管理，右侧太阳伞休闲区保留，桥入口和梯子顶端清空。

## 太阳能木屋 v005（2026-10-25）

- [本轮记录](../../development/2026-10-25_solar_cabin_v005.md)；[当前制作源](../../../art_source/scenes/sunny_bloom_retreat/v005/sunny_bloom_retreat.blend)。
- 承重轴续柱、前低后高；阳光房右移；厚底板、延长桥、边绳和挂胎。旧版及0.1备份保留。

## 太阳能木屋 v006 / 新七层海下基座（2026-10-26）

- [本轮记录](../../development/2026-10-26_solar_cabin_v006.md)；[源与总装入口](../../../art_source/scenes/sunny_bloom_retreat/v006/README.md)。
- 木地板、去帆布、伞区避让、花缩小；海下基座已用新七层楼体替换。SEA-ASSET-R14原制作源保持，接入状态以本记录为准。

## 太阳能木屋v007：用户手改接续（2026-10-26）

[新版源入口](../../../art_source/scenes/sunny_bloom_retreat/v007/README.md)；[交付记录](../../development/2026-10-26_solar_cabin_v007.md)。保留用户布局，木板错落、低饱和配色、绳端连接与基座暖米白已接入。源/组件/实景/航路通过；综合自检535通过2失败单列，不代签全工程通过。

2026-10-27 框架收尾：运行13组专项通过，架构边界0问题；最终契约门禁唯一失败为并行修改 water.tres 的运行哈希漂移，未批量接受。详见[最终门禁记录](../../development/2026-10-27_modular_framework.md#最终静态门禁与并发边界)。

## 2026-10-27 场景组件细分与动物恢复

见[本轮交付与验证记录](../../development/2026-10-27_scene_component_split.md)及[组件分类目录](../../../assets/registry/SCENE_COMPONENTS.md)。运行验证与素材授权分别登记；交互请求端口不代表玩家摆放编辑器已实现。

最终补验：decorations 1589项通过；visual-decorations 1592项通过（包含独立实例、真实鱼群近景和正常上浮环境恢复）。surface 503项/30航线、自检537项通过；静态契约32功能/426源资产/317运行哈希0问题。旧水下网页同机位测试缺基准未执行，单列在本轮记录。

## 2026-10-27 开始画面UI资产

`UI-TITLE-SEA-001` 在 `assets/registry/ledgers/ui.json` 独立登记，使用 `UI-FONT-LXGW975YUAN-SC-700`；源为程序化排字布局，参考图仅作风格依据。新增源索引记录，不批量接受历史哈希漂移。[交付记录](../../development/2026-10-27_minimum_loop_and_title.md)。

2026-10-27 22:20 继续任务复核：当前开始页与最小循环真实渲染通过；全局契约检查中鱼群、鲸鱼两项源哈希漂移，保留原基线并记为待核验。详见[当前工作区复验](../../development/2026-10-27_minimum_loop_and_title.md#继续任务后的当前工作区复验2220)。

2026-10-27：新增独立木板平台 SEA-FARM-CULTIVATION-DECK 与木框土格 SEA-FARM-SOIL-CELL；复用 SEA-SCENE-SBR-COOLER 固定码头出货交互，原授权 pending 保留。[交付记录](../../development/2026-10-27_plot_shipping_loop.md)。

## 2026-10-28 薄木板与暖木色

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R26 | v008源与正式组件接入，当前专项通过 | [制作与验证](../../development/2026-10-28_thin_cabin_and_dayparts.md)，49组件、160实例；主板0.22米、板顶1.38、板底1.16；色板与旧源分别保留 |

## 2026-10-28 家园箱子与夜灯修复

SEA-ASSET-R02/R03/R24：通过总索引定位场景分账本，只修正SEA-SCENE-SBR-COOLER的运行时实例路径/位置/验证证据；保留源、GLB、AssetID与授权pending，未刷新任何资源哈希。

[交付记录](../../development/2026-10-28_home_lighting_recovery.md)。

## 2026-10-28 绞盘打捞台顶点色回填

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R27 | 已实现；`SEA-REF-FACILITY-SALVAGE-STATION` 运行时 GLB 顶点色回填 18808/18852（99.77%），几何/材质/节点未改 | `visual-salvage` 修前/修后同机位真实渲染对照；`assets/registry/ledgers/scenes.json` 的 `runtime_sha256` 与 `runtime_patch_log` |

来源未变：Blender 源、`source_sha256`、AssetID、授权 pending 全部保留。
运行时哈希只更新这一个文件，未批量刷新。

[本轮记录](../../development/2026-10-28_dock_seed_weather_asset_fix.md)。

## 2026-10-29 通用建造木板

SEA-ASSET-R02/R03：通过ledger_index登记原创程序几何SEA-BUILDING-WOOD-DECK，稳定预制体godot/scenes/buildables/wood_deck.tscn；引用现有SEA-FARM-SOIL-CELL，不改旧木面、美术源与许可。仅更新本轮items.json及新增木板源/场景资源哈希。[交付](../../development/2026-10-28_building_delivery.md)。

## 2026-10-29 作物独立资产域

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R30 | 已实现：`ledgers/crops.json` 建立 crops 域，生菜/番茄/南瓜各一行主记录；12 个阶段 GLB 入运行清单，制作源在 `art_source/crops/<id>/v001` | `structure` 契约检查 + [本轮记录](../../development/2026-10-29_crop_formalization.md) |

授权：三品种为本工程程序化自建，`license` 记 `project_authored_procedural_geometry`，不冒用外部来源。
源级「保存后重开 + 四视图渲染」尚未执行，阶段保持 `runtime_component_verified`，不写成已验收。
本域只新增记录，未刷新任何既有资产哈希。

## 2026-10-29 电线杆与花移出甲板

| 对应设计条款 | 实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R31 | 已实现；实景前后对照、几何边界与属性逐字节复核通过 | [板底与电线杆摆位](../../development/2026-10-29_deck_draft_pole_placement.md) |

SEA-ASSET-R31后续：上段杆身底端直接延长并移除旧下段32三角形，工具与备份见[本轮记录](../../development/2026-10-29_deck_draft_pole_placement.md)。真实渲染15项通过，已查看整根杆截图；功能契约同步/无参检查与架构检查均通过。

## 2026-10-30 模块化海上建造套件

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R32 | 已实现并接入；22件母版/独立包/GLB/PackedScene逐件登记，源重开/四视图/UV面积单格通过；PaletteUV唯一UV0及材质角色563项、22件正式世界建成和卡片真实鼠标/渲染通过 | [本轮记录](../../development/2026-10-30_modular_building_kit.md)及[机器证据](../../development/2026-10-30_modular_building_verification.json) |

独立来源为项目程序化自建，授权记`project_authored_procedural_geometry`；现有公共色板保持原归属。源级与游戏级结果分别登记，尚未通过的项不标记验收完成。

## 2026-10-30 巨手托举纪念品灯塔

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ASSET-R33 | `liberty_lighthouse/v001` Blender母版、30独立组件包和四视图已完成；源级几何/UV/尺寸/原点检查通过；Godot、碰撞、导航、商业授权与用户最终美术验收pending | [制作与验收记录](../../development/2026-10-30_liberty_lighthouse.md)；55实例、48539母版面逐面检查、68759展开多边形/132596三角面；装配总高约25.4米。雨棚已归一为局部底部中心、世界下缘3.50米，甲板上净高约2.26米。巨手轮廓、雨棚环绕/招牌关系、真实开洞、锈蚀与透镜可见性仍需后续美术打磨，不代签最终美术验收。 |

2026-10-30组件UV修复（R32）：默认UVMap已从全部22源组件删除，PaletteUV为唯一活动/渲染层并导出为TEXCOORD_0；GLB保留四种SEA材质语义槽，KitVisual严格绑定共享材质，不再将丢失角色静默当Matte。`visual-kit-uv`563项/0失败，已查看全22件及浮台/油灯/花盆/风车近景。[修复与证据](../../development/2026-10-30_modular_building_kit.md)。

## 2026-10-30 海上悬浮商铺

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R34 | Blender MCP制作39组件、250实例，建筑/植物分离；39独立包已逐个重开，130283母版面PaletteUV/原点/恒等变换检查通过；真实多视图与源登记见记录。Godot、碰撞、导航、性能、参考图商业授权和用户最终美术验收pending。 | [制作记录](../../development/2026-10-30_floating_shop.md)、[机器证据](../../development/2026-10-30_floating_shop_verification.json)、[母版](../../../art_source/scenes/floating_shop/v001/floating_shop.blend) |

套件归建筑 `building/structure`，海上区域；植物组件归 `upgrade_attachment/plants` 并隶属同一设施。分账本经 `ledger_index.json` 的 `domains.scenes` 路由，`SEA-SCENE-FSH-` 共40条（39组件＋1装配），没有接受任务外哈希漂移。展开全实例为340075多边形/671437三角面，本次没有低面数预算，尚未作游戏优化。

### 海上悬浮商铺v002：加宽平台与正面入口

SEA-ASSET-R34当前源为[v002](../../../art_source/scenes/floating_shop/v002/floating_shop.blend)，v001保留。环廊宽3米（原1.2米的2.5倍），护栏开口约3.43米，门前1.95米连续通路几何检查无障碍；邮筒/售货装置移让、门槛压平。39组件/248实例，39独立包及130283母版面PaletteUV复验通过；展开339061多边形/669345三角面。40条原AssetID更新至v002并保留source_history，未新建重复主记录；Godot接入/运行通行/碰撞/导航/性能/商业授权及最终用户美术验收pending。[修订记录](../../development/2026-10-30_floating_shop_v002.md)、[机器证据](../../development/2026-10-30_floating_shop_v002_verification.json)。

## 2026-10-30 海上悬浮商铺接入 main

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R35 | v002 已导出运行 GLB（4 个材质角色合一、669345 三角面、50.4MB、无内嵌贴图），预制体 4 条 `surface_material_override` 序列化到 tscn；`main.tscn` 的 `World/SeaStructures/floating_shop` 摆放在阳光房主体中心正南 50 米，甲板顶面 = 水面 +0.26 米；`main._water_shapes()` 已接入 `World/SeaStructures`，浮店中心判为阻挡水域。行走/泊位/商店交互/参考图商业授权/用户最终美术验收 pending。 | `floating-shop` 21 项 0 失败、`visual-floating-shop` 三视图，[接入记录](../../development/2026-10-30_floating_shop_runtime.md)、[导出清单](../../../art_source/scenes/floating_shop/v002/export/v001/export_manifest.json) |

## 2026-10-31 海上悬浮商铺 v003：4:3矩形建筑替换

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R34 | v003 源级已完成：32组件/273实例/371母版网格、32独立包全部保存重开、63248母版面 PaletteUV 通过；底座 20.010×15.010 米、主体 12×9 米、封闭立面零门窗；v001/v002 源保留。16 个被取消的旧组件标 `historical_source_retained`，不计入当前装配 | [v003 制作与收尾记录](../../development/2026-10-31_floating_shop_v003.md)、[机器证据](../../development/2026-10-31_floating_shop_v003_verification.json)、[母版](../../../art_source/scenes/floating_shop/v003/floating_shop.blend) |
| SEA-ASSET-R35 | v003 已接入稳定运行 GLB：32组件/273实例烘成 4 个材质角色的单一网格，429474 三角面、32447188 字节、无内嵌贴图；预制体序列化四材质覆盖（Gloss 当时改为不透明釉面，后由 R37 改回透明玻璃）。按阳光房标准改 0.22 米实板（板顶水面 +0.26 米、板底 +0.04 米），水面阻挡按新矩形几何派生并覆盖四角。`floating-shop` / `visual-floating-shop` 当期 0 失败（零售细修后为 37 / 16 项）。行走/泊位/商店交互已由本轮 SEA-ASSET-R36 接入（见下）；参考图商业授权与用户最终美术验收仍 pending | [导出清单](../../../art_source/scenes/floating_shop/v003/export/v001/export_manifest.json)、[优化清单](../../../art_source/scenes/floating_shop/v003/export/v001/optimization_manifest.json)、[装配清单](../../../art_source/scenes/floating_shop/v003/asset_manifest.json) |

分账本登记同步：33 条 FSH 行为 v003 现状（24 更新含装配行、9 新增 AssetID），16 条标历史保留；`current_source_index.json` 由账本重建为 562 条，`runtime_resource_inventory.json` 6 条浮店运行资源逐条刷新哈希。运行时材质实际外链暖木色板 `sea_cabin_timber_8x8_512.png`，catalog 与组件 manifest 里残留的 `sea_cozy_8x8_512.png` 已按只读探针证据纠正；不重跑已验收产物。

同族建筑尺度基准（底层净高 4.866335 米、层高 5.086335 米、楼板 0.22 米、主柱 0.5175 米、平台板宽 0.893551 米、门框参照 3.070845 米）已写入[项目场景 skill 尺寸说明](../../../.agents/skills/sea-scene-component-authoring/references/building-scale.md)及其[机器表](../../../.agents/skills/sea-scene-component-authoring/references/building_scale.json)，由 `building-scale-reference` 探针从正式阳光房 v008 运行装配量取；不改阳光房本身。

## 2026-10-31 浮店承担最小区块职责

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R36 | 已实现；预制体根脚本换为 `src/world/sea_supply_zone.gd`（继承 ZoneScene），甲板按 20×15 名义甲板派生四条环廊行走矩形，封闭主体内部无行走矩形；`Visual` 下四个材质角色网格不再各自派生阻挡（覆写 `_ensure_blockers`），阻挡只由根下覆盖整栋建筑的 `Blockers` 提供；结构物不带 Plants/StaticBatch。`floating-shop` 32 项、`sea-supply` 37 项均 0 失败。 | [接入记录](../../development/2026-10-31_sea_supply_station.md) |

## 2026-10-31 浮店零售细修：摆件 / 广告牌 / 玻璃 / 店内装饰灯

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R37 | 已实现并接入：32→44 组件、273→296 实例、429474→520185 三角面（立体字重做并再放大 1.5 倍后）。正面 4 个玻璃橱窗（窗带 0.56–4.30 米）替换 4 块实墙板，Gloss 恢复透明；`sign_gifts` / `sign_drinks` 与 `sign_panel` 同带；明信片架/邮筒/售货机/冷藏箱在环廊外侧避开 3.2 米开口；店内 4 组货架 + 瓶 + 礼盒、4 盏吊灯 + 串灯均在窗带内。门仍为 0、主体内部仍不可走、外壳尺寸与摆放未动。`floating-shop` 37 项、`sea-supply` 37 项、`visual-floating-shop` 16 项均 0 失败。 | [零售细修记录](../../development/2026-10-31_floating_shop_retail_detail.md)、[装配清单](../../../art_source/scenes/floating_shop/v003/asset_manifest.json)、[导出清单](../../../art_source/scenes/floating_shop/v003/export/v001/export_manifest.json) |

## 2026-10-31 广告牌立体字：更粗更大更厚、三色、一块歪挂

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R37 | 三块广告牌的立体字重做：逐字挤出 0.10 米、圆角 0.027 米（原只有 0.007 / 0.0025，等于贴纸）；字号 SEA SUPPLY 0.62、GIFTS 0.66、COLD DRINKS 两行 0.74 / 0.30。三块牌各有主色：深蓝 / 红 / 青绿，其中红与青绿为本轮新增。排版按实测字宽逐字定位，允许超出奶黄面板；侧牌在 `max_width` 内**等比**缩放，绝不做单轴压扁（压扁会把笔画拉细，正是"不够饱满"的来源）。COLD DRINKS 绕 Y 轴右倾 3.2°。随后整组再放大 1.5 倍（挤深 0.12 米、字号 0.93/0.99/0.80/0.17），三块牌实测文字包围盒首尾相接不重叠，牌角图标缩至 0.74 倍让位而非删除。侧牌面板由 3.02 米加宽到 3.30 米给字腾地方，仍在 12 米墙 3.2 米空档内。外壳、尺寸、摆放、水线一律未动。`floating-shop` 37 项、`sea-supply` 37 项、`visual-floating-shop` 16 项均 0 失败。 | [零售细修记录](../../development/2026-10-31_floating_shop_retail_detail.md)、[装配清单](../../../art_source/scenes/floating_shop/v003/asset_manifest.json) |

## 2026-11-02 野外渔场

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R38 | 12组件/78实例、12独立Blend包、32301源级检查及skill验证器12包通过；原源不变、独立优化/12独立GLB与PackedScene、39逻辑/43真实渲染通过，13条资产已登记（参考授权pending） | [本轮交付](../../development/2026-11-02_wild_fishery.md)；fishery-environment / visual-fishery-environment |

## 渔场复用鱼群修订（2026-11-02）

| 对应设计条款 | 当前实施状态 | 证据 / 验证要求 |
|---|---|---|
| SEA-ASSET-R39 | 正式设施64实例与独立彩色鱼群20条已接入；不改Blender制作源，旧定制鱼登记退出装配，鱼群复用同一AssetID | fishery-environment / visual-fishery-production；[交付](../../development/2026-11-02_fishery_production.md) |
| SEA-ASSET-R40 | 两类职责文档与资产登记完成，运行完整验收pending：567行含building_class，水上322／水下129／非建筑／范围外null 116；两个派生视图只引用AssetID。独立太阳能花屋总成角色改entity，BLB基座兼容角色与TSCN对齐part；基座／底框／水下舱件独立归水下观赏 | [两类入口](../../../assets/registry/BUILDING_CLASSES.md)、[职责规范](../../standards/水层分类与空间职责.md)、[本轮证据](../../development/2026-11-02_building_two_class_contract.md)。旧water_layer保留装配兼容，不是额外职责类；源／运行哈希及制作阶段未改。旧water-layer覆盖缺口、浮店空间故障及跨水线源分段继续pending |


## 2026-11-02 海上建筑清点与账本审计（当前实测）

SEA-ASSET-R15/R16/R17/R24/R33–R40：海上用途计入surface与amphibious，共339条资产行；正式场景8条设施总成对应7个地点（打捞台／野外渔场同址升级），另4套建筑源未接入、13种可建结构另计。太阳能花屋完整源误标part、BLB基座账本entity与TSCN part不一致、水层规范表与工具的LHL／种植件／家具例外不一致，均登记待修；不改分类、源、场景或哈希。浮店位置及水线旧问题本轮再次复现：floating-shop 41项5失败、sea-supply 37项8失败；water-layer 104项及真实截图脚本16项虽全绿，存在漏检，不能据此签当前可用／美术验收。原历史通过保留为历史事实，以本次审计说明当前边界。详见[清单、问题与当前验证](../../development/2026-11-02_surface_building_inventory_audit.md)。

## 2026-11-02 建筑职责两类整理（最新口径）

本轮按用户最新要求，把建筑职责收为水上功能／水下观赏两类，基座明确只观赏。新增主字段building_class与两类AssetID视图；旧amphibious／backdrop只作为历史装配／显示描述。前次审计S03完整花屋误标、S04基座角色不一致、S05规范表冲突已在本轮登记及文档层修正；S01浮店和S02运行检查漏洞未通过本轮文档整理冒充修复。实际源模型分段／标高及完整运行职责仍pending。

详见[本轮整理、静态校验与未执行项](../../development/2026-11-02_building_two_class_contract.md)。

范围补充：本轮仅海上主场景；“水下”只指该场景的观赏楼与基座。独立海底／潜水场景另行处理，不按本契约撤销其功能。43项未确认海上归属的独立塔区参考组件不进入两类视图；范围外不等于第三类建筑。

本轮最终静态验收：同步／复核均0问题；8项非法声明拒绝用例及海底范围排除用例通过，322／129两视图互斥完整。源／运行路径、哈希、阶段、授权保持；2377个运行／源支持文件未变。未运行Godot或真实渲染，新职责运行完整验收仍pending。[结果](../../development/2026-11-02_building_two_class_contract.md)。

## 2026-11-02 Skill尺寸基准取整（R06/R07）

已将一位小数的新制作基准直接写入项目sea-scene-component-authoring的SKILL.md：净高4.9米、层高5.1米、柱截面0.5米、楼板0.2米、门外包围3.1×1.8米，倒角与板缝用厘米一位小数。项目与用户级Skill及两份尺寸附件同步；原实测、模型、运行水线与资产哈希保持。适用范围与拼接套件／独立海底例外已写明。[本轮记录](../../development/2026-11-02_skill_building_baseline_rounding.md)。

本轮Skill校验：项目／用户副本quick_validate均退出0，三文件逐字节一致；原历史测量保持。功能契约sync及复核已执行，但被并发R41缺承接及main.gd运行哈希漂移阻断，未据此覆盖他人条款或刷新哈希，详见本轮记录。

## 并发计划条款承接补齐（2026-11-02）

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R41 | v003 已完成制作、独立重开与登记；48组件/895实例，稳定 `SEA-SCENE-ORF2-*` ID 沿用，v002 源与哈希基线保持不变。源级166项零失败、48组件包技能验证全部passed，主源哈希匹配后已更新49条主记录并保留previous_sources。Godot/碰撞/导航/商业授权/用户最终美术验收仍 pending | 主源 `art_source/scenes/ocean_rooftop_farm/v003/ocean_rooftop_farm_v003.blend`；验证目录 `D:/projects/sea-work/ocean_rooftop_farm/v003/`；登记脚本 `tools/blender/ocean_rooftop_farm/register_v003.py`。已通过 MCP 完成并保存厚外挑无草水泥边台、深凹窗/宽主柱/三种破损窗、坡顶高差、不均苔藓、粗杆及低金属材质修订；消防梯仅保留45–60米上三层6段和下挂残梯，屋顶入口采用59.97米承接板边对边连接。 |
| SEA-ASSET-R41 · v004 | pending：已准备45组件 catalog 与两组四状态升级元数据，但尚未登记。移除 `bed`/`field`/`cabbage`/`seedling`/`tomato`/`greenhouse`/`tank` 七类；历史作物、菜床、农田记录不删除、不刷新哈希；旧 greenhouse/tank 保留 v003 源路径并待标记 `superseded_by`。主源为 `art_source/scenes/ocean_rooftop_farm/v004/ocean_rooftop_farm_v004.blend`；四个状态各自独立包，socket 共底心 Z=60.05，默认 `unbuilt`，`game_logic_pending`；基础建筑不含四态，预期独立 `SEA-SCENE-ORF2-BASE-BUILDING` 且不计catalog，主总成仍 `SEA-SCENE-ORF2-ASSEMBLY`。已清除范围为屋顶菜畦/作物/主屋顶6太阳能，保留上层露台2太阳能。登记套件预计45包＋主总成＋base building=47条；执行脚本默认只预检，不执行登记。 | 执行门禁：`D:/projects/sea-work/ocean_rooftop_farm/v004/source_verification.json` 与 `skill_verification.json` 必须均 `passed`，主源及每包哈希必须匹配；严格校验当前账本与来源索引待替换49条旧源哈希，漂移即报错不掩盖。`ledger_index` 与 `current_source_index` 分开维护，保留非本任务索引行和 `previous_sources`。当前 v004 登记、Godot/碰撞/导航/升级逻辑/商业授权/用户最终美术验收均 pending。 |

## 2026-11-02 共用风格与水层差异路由（R06/R07/R40）

已在同一场景Skill增加先判building_class的流程，水上／水下各自加载一份差异附件，水下明确复用共用尺寸／比例／倒角／色板而不另复制数值。水线偏移移入水上差异；水下无碰撞／阻挡／行走／功能／岸线。项目与用户级五文件同步，独立海底场景排除；未修改资产、模型或运行场景。[本轮记录](../../development/2026-11-02_skill_water_class_branches.md)。

## 2026-11-02 水下街景十栋（当前实测）

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R42 | 源级完成：`submerged_street/v001` 十栋独立纯景观建筑，10 组件计划冻结后才建几何；11 行账本（10 栋 + 1 条 reference_only 装配）登记为 `building_class=underwater`、`stage=source_verified_runtime_integration_pending`。风格基准取自海下基座逐面实测（米白 82.3%／深蓝玻璃 7.2%／无近黑）；整包实测象牙 76.4%、近黑 3.6%、合计 11696 三角面，逐栋 ≤ 预算。Blender 内自检 0 失败（逐面 UV 面积与单格安全区、单层 PaletteUV、三角色材质无自发光、底心原点与恒等变换、无近黑大面、无共面 z-fighting）。10 独立包重开复核并导出无内嵌贴图 GLB。 | [交付、缺陷清单与门禁](../../development/2026-11-02_submerged_street.md)；`sea-work/submerged_street_v001/selfcheck_report.json`。**pending**：Godot PackedScene 与 main.tscn 摆位、碰撞/岸线审查、水下真实渲染、双拱商标与参考授权、用户美术验收 |
| SEA-ASSET-R43 | 接入与返工完成：十栋已在 `main.tscn` 的 `World/UnderwaterStreet`，专项 `test_submerged_street.gd` 476 项断言 0 失败（headless 与真实渲染各一次），已登记进 `run_verification.py`。高度改为屋顶对齐水面；按接入后真实观感返工 9 处（屋面光板补屋顶设备、底层窗与门共面渲染成黑块、桥底梁跨断口悬空、塌落桥面无支撑、瓦砾浮在水中、路牌取景斜视、街面人视装不下、渲染无海床、材质覆盖层级错位）。新增渲染像素级黑块断言后又抓出普通公寓门一处，修完最差一张纯黑占比 0.077%。三角面 12518，象牙 77.5%／近黑 3.4%。 | [交付与返工记录](../../development/2026-11-03_submerged_street_integration.md)；`sea-work/submerged_street_v001/selfcheck_report.json`、`godot/outputs/submerged-street-*.png`。**pending**：街区互穿阻挡是否加视觉碰撞、最终水下后期（雾／焦散）观感、双拱商标与参考授权、用户美术验收 |


## 2026-11-04 霓虹花园街区 Blender 制作与源级验收

| 对应设计条款 | 当前实施状态 | 证据 / 未执行项 |
|---|---|---|
| SEA-ASSET-R44 | Blender 源级完成并验收：46组件、639实例，三栋主建筑为6／7／5层；46独立包均保存重开。8896项检查0失败，44439个母版面逐面 PaletteUV 合规；Skill验证器按sea 8×8及已登记印刷图例外适配，母版＋46包共47份全部通过。7张真实Cycles验收图已目视检查；image-2八幅广告图集、圆润厚字、独立花草及概括破损已交付。登记48行（46组件＋总成＋图集），主建筑above_water，植物／图集不承担建筑空间职责 | [交付与证据](../../development/2026-11-04_neon_garden_quarter.md)；[母版](../../../art_source/scenes/neon_garden_quarter/v001/neon_garden_quarter.blend)。Godot导出接入、碰撞／导航／泊位、性能优化、商业参考授权与用户最终美术验收pending；未修改正式TSCN |


R44全局同步：已执行sync与无参复核，分别退出1／1；ORF旧源、zones／ocean_sky／zone1运行哈希与zones内容ID差异阻断，派生功能索引因此未更新。本套件源级验收通过，不以刷新任务外哈希掩盖全局失败。详见本轮交付记录。


## 2026-11-05 霓虹花园街区 v002 结构返工

| 对应设计条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R45 | v002 Blender 源级验收完成。9.6 米菜园桥接两楼，右楼实墙、楼板和屋顶同弧。挂架定位、落地灯笼、严重缺墙断板和裂分地坪已完成。50 组件／439 实例，17909 项重开检查与 33 项结构检查零失败。Skill 验证覆盖母版与 50 包，10 张 Cycles 实图复核。51 条 v002 主记录，3 条历史组件，复用原图集。 | [本轮交付](../../development/2026-11-05_neon_garden_quarter_v002.md) · [母版](../../../art_source/scenes/neon_garden_quarter/v002/neon_garden_quarter.blend)。Godot、碰撞、导航、泊位、商业授权 pending。 |


## 2026-11-05 霓虹花园街区 v003

| 对应条款 | 当前实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R46 | v003 已接入。右楼右移 12 米，菜园桥跨约 21.6 米且使用实体双坡。50 组件与 506 实例通过 Blender 重开、结构和 02b 导入验收。源级专项与真实游戏专项均通过，参考图商业授权 pending。 | [本轮交付](../../development/2026-11-05_neon_garden_quarter_v003.md) |

## 2026-11-05 家园外围残楼围挡（白盒 → 运行接入）

| 对应设计条款 | 当前实施状态 | 证据 / 未执行项 |
|---|---|---|
| SEA-ASSET-R47 | **源级 + 运行接入均已完成。** 46 组件（2 条 L 形转角残楼 + 每边 11 个 20 米件）、48 个围合实例，四边按「转角腿 10 + 11×20 + 转角腿 10 = 240」整除铺满；类型轮转 house_pair 14／single_house 15／forest_band 15／corner 2。三角面 130178、1943 个网格对象、单件最大 4908。46 个独立包保存重开通过；46 个 GLB 无内嵌贴图，导出三角面与源逐件相等。**口径变更三次**：150 → 90 → 240（最后一次按用户红框截图反推：红框 854×698 px，用围挡外接与霓虹花园 x=156 两点校准得 0.33 米/px，红框约 282 米宽、右界落在 x≈+150，霓虹花园恰在框外，故取 240 米见方）。旧尺寸产物已全部删除，仓库不留历史版本。**已修的 5 处真实缺陷**：① 转角对角漏水（只覆盖两腿）；② 倾斜绕底心旋转致整栋悬空（改按最低顶点压回水面）；③ 顶板不随墙顶破口下沉、悬空成托盘；④ 楼梯间坐在已塌的顶板上；⑤ **对角补块按单一朝向手工摆，母版转到需镜像的两个对角时整个落进可活动范围** —— 上一版 90 米时被运行期专项抓到 2 条矩形侵入圈内，本版直接删除该补块。**源级断言** 17635 项 0 失败（含内侧越界零几何、四边两高程 16 米无缺口、逐面 UV 安全区、单一材质、整栋不悬空、独立包重开）。**运行期专项** `sea-barrier` 通过：46 个包装可独立加载、材质落在真实 MeshInstance3D、48 个实例在主场景、每条矩形有实际尺寸、无矩形压进 240 圈内、四边每 0.5 米采样连续、进深 8 米处仍实心、**从圈内做四邻域连通搜索出不去**（0.5 米缝为步长）、`_is_open_water` 圈内开阔／圈外被挡。挡船走既有 `_collect_water_shapes` 入口（`World/SeaStructures` 下带 `rebuild_blockers` 的节点），未新建并行通道。 | 源 `art_source/scenes/sea_barrier/v001/sea_barrier.blend`；包装 `godot/scenes/components/barrier/`（46 个）；总装 `godot/scenes/world/sea_barrier.tscn`；运行 GLB `godot/assets/models/barrier/`；材质 `godot/assets/materials/barrier/matte.tres`；脚本 `godot/src/world/sea_barrier{,_component}.gd`；专项 `godot/tests/test_sea_barrier.gd`（`python3 scripts/run_verification.py sea-barrier`）；渲染 `sea-work/sea_barrier/v001/renders/` 9 张。**岸线自动生效**：围挡跨水线，走 `World/SeaStructures` 的轮廓种子那条路（与浮店同一套），实测墙内侧 1 米处距线 1.99 米、圈心 58.16 米，白波纹正常。**已接受的后果（用户 2026-11-05 决定「先封死、不看航路」）**：霓虹花园在 x=156、落在 240 墙外，所有往返它的航路断开 —— `surface` 航路数 42→30，其中 9 条涉及霓虹花园的航路由 `test_surface_movement.gd` 的 `SEALED_OFF` 显式登记为预期不可达，其余航路仍要求有解。另：相机 `zoom_max` 190 米不变，从家园中心看不到 240 米外的墙，必须开船靠近。**上述「封死」结论已于当日晚间失效，见本行末尾。****2026-11-05 晚 · 已从 main.tscn 摘除（用户要求）**：只删 `godot/scenes/main.tscn` 里我当初插入的 1 条 `ext_resource`（`36_barrier`）与 1 个节点（`World/SeaStructures/sea_barrier`），diff **0 增 3 删**，其余逐字节未动；资产、Blender 源、46 个组件包装、46 个 GLB、46 行登记（`maintenance_status` 仍为 `source_verified_runtime_pending`，与「源已验、运行未接入」现状一致）、98 行运行哈希全部保留，随时可重挂。**连带收尾三件**：① `test_surface_movement.gd` 的 `SEALED_OFF` 清空，霓虹花园重新可达；② 同文件「不可达目标不退回穿岸直线」原用 `1000,1000` 当不可达目标，探针实测该点 `is_open_water=true`、`segment_clear=false`、`plan_route_to` 返回 3 点（绕开家园建筑即可达），此前能通过只是**靠围挡封住海面**，属假前提，已改为真正的不可达目标 `(0,0)`（岸上，`is_open_water=false`，返回 0 点）；③ `test_sea_barrier.gd` 与 `capture_sea_barrier.gd` 改为「未挂载则降级/跳过」，重挂后断言与抓图自动恢复。**验证**：`sea-barrier` PASS（7012 项，包装与总装独立加载仍全验）、`visual-sea-barrier` PASS（跳过抓图）、`minimum-loop` PASS、`water-layer` PASS；`surface` 剩 2 项存量失败（上岸高度与地面一致、种植物件是独立场景 `home_plot`），另有 4 项（木桥连接可达、走回后执行上船、再次点击泊位回船、船未靠泊不能远程上岸）出现在 21:19–21:21，对应他人正在改的 `boat.gd`（21:19:28）、`character.gd`（21:21:23）、`character_motor.gd`（21:19:26），与摘除无关（21:18 同代码仅 3 项）。 |


## 2026-11-05 共享植被制作规范（设计交付）

| 对应设计条款 | 当前实施状态 | 证据 / 未执行项 |
|---|---|---|
| SEA-ASSET-R49 | 统一制作协议与迁移方法已文档化；没有新建生产资产，没有修改已有源/运行哈希。风权重制作、LOD、共享材质/导出器及新资产验收均 pending。 | [制作规范](../../standards/植被视效制作规范.md)、[评估方案](../ambient/vegetation_visual_plan.md)、[开发记录](../../development/2026-11-05_vegetation_visual_plan.md)。静态审计确认阳光房叶簇 5280 面、农场草 325 面、苔片 75 面，均无 COLOR/UV2；这是原始网格统计，不是全场运行性能。 |


## 2026-11-05 霓虹花园街区五组件拆分

| 条款 ID | 当前实施 | 证据 |
|---|---|---|
| SEA-ASSET-R48 | v004 五件独立 Blend 和 PackedScene 已接入。506 个叶实例保留原姿态并唯一归属。场景分账新增五个 AssetID，原总成升级到 v004。 | [交付与验收](../../development/2026-11-05_neon_garden_quarter_v004.md) |

## 2026-11-05 围栏内沉没旧城（Blender 源级）

| 对应设计条款 | 当前实施状态 | 证据 / 未执行项 |
|---|---|---|
| SEA-ASSET-R50 | 在活跃Blender MCP会话完成 `sunken_city/v001` 原始源：46定义、260实例，其中20种单栋建筑37实例；100块24×24米地板铺满240×240米，中央只禁新增建筑、不漏地板。按商铺/住宅巷/运河/车站前庭组织疏密，新增两种实际断腰/侧倒建筑和5栋倾斜沉降实例；道路、高架、车辆、电线、设施及独立海藻苔片齐备。主源与46独立包保存重开通过，1,325,000项源级检查0失败；1,323,711/1,323,711母版面PaletteUV有面积/安全格通过，母版+46包技能验证通过；180条地坪共边0逻辑缝/0重叠。47条源资产登记，纯水下观赏。 | [制作、返工、尺度与证据](../../development/2026-11-05_sunken_city.md) · [完整主源](../../../art_source/scenes/sunken_city/v001/sunken_city_v001.blend)。完整布局4,941,390三角面，为高保真原始源，游戏优化/LOD、GLB/PackedScene、Godot水下渲染、运行职责、商业参考授权及用户美术验收pending；未改正式TSCN或存档。全工程sync退出1（旧ORF源及3运行哈希漂移），无参数复核退出1（同4项+派生索引过期），不批量接受任务外哈希。 |

## 2026-11-05 沉没旧城 v002 红框补景与道路横卧

| 对应条款 | 当前实施状态 | 证据 / 待完成 |
|---|---|---|
| SEA-ASSET-R50 · v002 | 10处红框完成分组补景，新增116实例；50定义/376实例，整楼实例40（原37+3栋道路横卧）。新增4类低设施，三栋横卧楼复用原单栋母版。原46组件几何/UV/材质、100地板及原37栋楼姿态锁定不变，仅8个原街边设施按清单挪开。705项局部锁定/接地检查、1,330,632项源级检查0失败；1,329,047/1,329,047母版面UV通过；总源与50独立包重开及技能全部passed。51条当前源记录升级，47条保留v001 previous_sources。 | [本轮补景与验收](../../development/2026-11-05_sunken_city_v002.md) · [v002主源](../../../art_source/scenes/sunken_city/v002/sunken_city_v002.blend)。5,300,284三角面原始布局，Godot/LOD性能/商业参考权属/用户最终美术验收pending；v001文件原样保留，未改正式TSCN。 |

## 2026-11-05 沉没旧城 v003 起伏地形与弯曲断桥

| 对应条款 | 当前实施状态 | 证据 / 待完成 |
|---|---|---|
| SEA-ASSET-R50 · v003 | 50当前组件/388实例/40整楼，100块地坪保持全XY覆盖；4.8米下沉街坊与24米缓坡，路面/运河坡岸和既有设施联动高程。从旧桥第二段端头接出26米半径曲线，名义15米真实断口，新加两辆电车，总3辆。1061项坡地/高架专项、1,336,821项源级检查0失败；总源与50独立包重开/技能全部passed。预算不增加，丁字口/运河收口保留v002历史退役，当前50＋总成升级v003，两旧定义不删。 | [地形、轨道、验收和范围](../../development/2026-11-05_sunken_city_v003.md) · [v003主源](../../../art_source/scenes/sunken_city/v003/sunken_city_v003.blend)。5,367,916三角面原始布局，Godot/LOD性能/实际水下渲染/商业授权/用户最终美术验收pending。v001/v002文件原样保留，未改正式TSCN。 |


## 2026-11-05 柔软草皮 v002 与独立分账

| 对应设计条款 | 当前实施 | 证据与边界 |
|---|---|---|
| SEA-ASSET-R51 | 两个独立面片载体与一张Image-2 RGBA图集按独立AssetID登记到vegetation域，消费者为阳光房。18三角面草簇、8三角面苔藓；两份独立优化源重开，GLB保留COLOR_0/UV0且不嵌图。生成结果权利条款未专项审查、用户审美验收pending。 | [交付](../../development/2026-11-05_vegetation_soft_cards.md)；[独立资产账本](../../../assets/registry/ledgers/vegetation.json)；v001已退役，不冒充正式交付。 |


## 2026-11-05 室内房间 bedroom/v001

| 对应设计条款 | 当前实施 | 证据与边界 |
|---|---|---|
| SEA-ASSET-R52 | 13 个组件包（7 壳体 + 5 家具 + 门框门扇）7888 三角面，逐包独立 `.blend`、逐件 GLB 无内嵌贴图、组件 PackedScene 走公共色盘材质绑定；源级断言含 UV 单格内区、包围盒有限、家具原点贴地且对中、壳体房间尺度（5.32 米外包、墙高 2.75、后墙窗洞、前墙门洞）。登记 SEA-SCENE-BDR-001..013，运行资源哈希独立核验。 | [交付](../../development/2026-11-05_bedroom_room.md) · [组件计划](../../../art_source/rooms/bedroom/v001/component_plan.json)。房间灯/行走面/碰撞/镜头归 SEA-ROOM 的正式 TSCN；家具目录扩展、LOD、真实手柄与超宽屏构图 pending。 |


## 2026-11-05 v003宽叶草地和贴图草堆资产

| 对应设计条款 | 当前实施 | 证据 |
|---|---|---|
| SEA-ASSET-R51 | 草簇沿用SEA-VEG-GRASS-SOFT升v003并保留v002源历史；新增SEA-VEG-MOUND-SOFT（252三角面）及SEA-TEX-VEGETATION-MEADOW-ATLAS（2048RGBA）。苔藓保持，vegetation分账本现5份唯一记录。两份独立优化源已重开，GLB无内嵌贴图、UV/权重保真；两个正式区域真实渲染与性能通过。生成结果条款专项审查、用户审美验收pending。 | [交付与维护](../../development/2026-11-05_vegetation_meadow.md)；[资产主记录](../../../assets/registry/ledgers/vegetation.json) |


## 2026-11-05 ProtonScatter第三方试用资产登记

| 对应条款 | 当前实施 | 证据与边界 |
|---|---|---|
| SEA-ASSET-R51 | 3个上游示例GLB及1份可编辑试刷预设逐件登记至vegetation独立账本，source为真实上游GLB/本地预设，不伪造Blender母版。素材来源、固定提交、哈希、绑定方式、试用消费者与证据可追溯。 | [交付](../../development/2026-11-05_proton_scatter_trial.md)；阶段trial_verified_production_pending，素材发行审查与统一时钟接入待做；插件和试刷目录排除发行。 |

## 2026-11-05 沉没旧城 v003 Godot正式导入

| 对应条款 | 当前实施状态 | 证据 / 待完成 |
|---|---|---|
| SEA-ASSET-R50 · Godot导入 | 50组件均执行02b清理、持久优化另存重开、无图GLB及稳定PackedScene；源/色板52份哈希保持，2,565,218→2,565,204母版三角仅减14(0.000546%)，完整布局5,367,885三角，不宣称大幅减面。四机位保真对照通过；三个公共色板角色逐surface序列化。51当前源行登记运行/优化/GLB/Prefab/证据，两退役v002保持。用户确认恢复原水下根高度后，最终33338结构/124真实渲染/1239水层/141最小循环全部0失败，正式import退出0。 | [02b流程、缺陷修正与最终证据](../../development/2026-11-05_sunken_city_godot_import.md) · [正式总装](../../../godot/scenes/world/sunken_city.tscn)。近水屋顶可见，深层道路/断桥在当前海水下几乎不可辨，隔水可读性、LOD/帧率/显存、商业参考权属及用户美术验收pending；无水诊断不冒充正式效果。全工程静态sync退出1(3处任务外哈希漂移)，无参复核退出1(同3处+派生索引过期)，未刷新任务外哈希。 |

## 2026-11-05 沉没旧城 v004 统一限高浅水版

| 对应条款 | 当前实施 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R50 | 以v003最高59.6591835米÷4固定统一上限14.9147959米，18建筑减层或断高残墙，2低楼及30非建筑保持。50组件/388实例，新主源/50独立包/优化文件重开通过；5744项独立限高、低楼与非建筑字节、姿态及接地0失败。母版三角981626→981616，运行布局2460631面；四机位保真通过。旧源全保留，v003完整运行ZIP归档。 | [制作、公式、运行与回退证据](../../development/2026-11-05_sunken_city_v004.md)。最终import及33916结构/182真实渲染/1191水层/141生活循环全部退出0。51当前v004运行记录及73条inventory已更新，51份v003完整历史保留；参考商业权属、LOD/设备性能与用户美术终审仍pending。全工程sync因5处任务外哈希退出1，无参复核另含派生索引共6项，SCITY本轮无错误，未刷新他人哈希；不把设计减层计作自动优化。 |

## 2026-11-06 沉没旧城 v005 连续海床、鱼群与海鸥

| 对应条款 | 当前实施 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R50 | v005撤下外围40个edge_ramp，恢复原50组件/388实例；新增Terrain3D四region海床与三组程序化鱼群/两组海鸥运行装饰。v004 Blend、公共色板和50组件GLB/优化源受保护；v005登记新增海床与fauna记录。 | [v005制作与验收](../../development/2026-11-06_sunken_city_v005.md)。主源/50包/388结构/水层/海床/鱼鸥真实水面验收通过；LOD/性能、商业参考权属和用户终审pending。 |

## 2026-11-06 印刷面图集改为无损

| 对应条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R53 | 霓虹花园 `poster_atlas.png`（2048²）已按用户「以近景效果为主」改为 `compress/mode=0` 无损，`mipmaps/generate=true` 保留，`detect_3d/compress_to=0` 锁定。已用 `godot --headless --path godot --import` 重导入：日志确认只重导入该文件一个，`[remap]` 由 `path.s3tc` 改回 `path`，缓存生成 `.ctex` 7.93 MB（原 `.s3tc.ctex` 2.80 MB 变为无引用残留）。全量 `git status` 比对确认**无任何其他文件被改写**。运行清单 `poster_atlas.png.import` 一条同步为 985 B / `7f7d04ee…`。代价：显存约 2.8 MB → 约 10.5 MB（含 mipmap），本条明确接受。 | [本轮核实、重导入与 core 实跑](../../development/2026-11-06_doc_drift_sweep.md)；core 8 入口中 `visual-sunken-city`、`visual-crops` 真实渲染均 exit 0，换格式未引入崩溃 |

## 2026-11-06 植被资产在设施中的编辑入口

| 条款 ID | 实施状态 | 证据 |
|---|---|---|
| SEA-ASSET-R51 | 正式草皮、苔藓、草堆及原花草复用既有 AssetID。14 个草堆各有稳定的场景实例 ID，分区和单株摆位由设施场景保存。ProtonScatter 预览场景的运行哈希与移动验证已更新，仍为预览阶段。 | [独立植被账本](../../../assets/registry/ledgers/vegetation.json) · [设施编辑与验证](../../development/2026-11-06_vegetation_facility_editing.md) |

## 2026-11-06 五米建筑十组件与建筑 UI 登记

| 条款 ID | 实施状态 | 证据与边界 |
|---|---|---|
| SEA-ASSET-R54 | 源重开/PaletteUV、GLB静态及本轮正式游戏/真实渲染均通过；十件已由主线程签署并精确晋升 `runtime_integrated_verified`。十个唯一AssetID、独立manifest、来源投影及content_index保持同步；旧v001源资产与尺寸不改。 | [机器签署](../../development/2026-11-06_building_5m_verification.json)绑定本批全部运行文件哈希；最终222059 release-signed共13项全PASS/exit0，其中12专项2965 checks/0 failures，另`building-scale-reference`62 rows/0 failures独立记数。源报告30项组件检查/12份重开文件、UV坏岛0、123份保护文件未变；十GLB合计41972三角面、无内嵌图片。用户美术偏好、低端GPU/任意规模测试不由本轮签署覆盖。 |

本批登记路径：`godot/assets/models/building_kit/<id>/<id>.glb`、`godot/scenes/buildables/kit/<id>.tscn`、`godot/assets/data/building_kit_5m.json`；十件ID与条款见本功能规范R54。四个UI脚本 `building_book` / `recipe_card` / `recipe_thumbnail` / `demolition_tool` 已携原 `.uid` 移入 `godot/src/building/ui/`，inventory移除旧路径、保留asset关联；新增同目录 `building_view.gd` 与 `building_progress_presenter.gd`。本次仅登记已有迁移成果，不重写并行功能代码。

初次登记历史（非最终验收阶段）：专属工具 `tools/register_building_5m.py` 当时先校验现存源证据与冻结代码哈希，再精确写入十件及路径迁移；旧 `tools/register_building_kit.py` 仅修正KNOWN中的三条已搬路径，未执行旧脚本。代码仅更新已审阅的building域15个脚本哈希，main/导航/玩家/其他资产不刷新，未知漂移保持报红。该初次登记阶段未运行Godot或全局sync，亦未修改building/ui/save文档及GDD；不是对最终任务的描述。后续Godot真实渲染、release签署及主线程全局检查分别见下段与[完整任务交付](../../development/2026-11-06_building_5m_and_ui.md)。

最终签署依据已更新为 `D:/projects/sea-work/verification/20261106-222059-building-5m-release-signed-2a186b/report.json`：13项全PASS/exit0，12专项2965 checks/0 failures，另现场Sunroom对Catalog高度守卫`building-scale-reference`62 rows/0 failures。主线程通过 `tools/register_building_5m.py --promote-verified docs/development/2026-11-06_building_5m_verification.json --write` 绑定新机器签署，仅处理本批十件与已审阅运行资源；本次文档更新不执行该命令、不改registry。最终白名单20个代码文件与222059隔离副本完全一致，包含单个`ground_space.gd`适配；最新机器汇总44项`signed_source_comparison`均`matches_signed=true`，已确认新release副本；213331先签仍保留为历史，不混淆批次。不重算main、水材质、动物源等并行未知变更；上段15文件仅初次登记历史。


## 2026-11-07 参考图海上礼品商亭

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R55 | 源级、02b和Godot正式接入完成：47组件/379实例；母版与47包重开、446047源检查、140981三角GLB独立审计、四镜头优化保真通过；48唯一资产登记 | [本轮记录](../../development/2026-11-07_gift_kiosk.md)。最终gift-kiosk 7129/0、真实渲染53/0、水层1594/0，均exit0；四语义角色、共享色板、无内嵌图片，无水下建筑基座。商业参考权属、用户最终美术与低端性能pending。 |

## 2026-11-07 观赏小鱼多海域摆位复用

| 对应条款 | 实施状态 | 证据与边界 |
|---|---|---|
| SEA-ASSET-R50 | 新增独立摆位资产 `SEA-DECO-SCENIC-SEA-FISH`，10群98条，复用阳光房现有程序化鱼体与PackedScene，不新增模型、不伪造Blender优化。 | [开发记录](../../development/2026-11-07_scenic_fish_distribution.md)。限定逻辑/图像断言成立，完整runner因退出错误未通过，登记 `source_scene_registered_runtime_final_pending`；共享鱼源旧hash不刷新，商业授权仍pending。 |


## 2026-11-07 礼品商亭室内可见性补充

| 对应条款 | 实施状态 | 证据与边界 |
|---|---|---|
| SEA-ASSET-R55 | 复用已验收的47组件/379实例和室内货架商品；正式设施场景仅增量标记78个顶部根并挂表现控制器。进入时使用本实例临时消隐材质，完全离开后原引用恢复；Blender源、优化文件、GLB及公共色板不改。 | [屋顶消隐开发记录](../../development/2026-11-07_gift_kiosk_roof_reveal.md)，行为归SEA-WORLD-R25。原商业参考权属和美术终审pending保持。 |


礼品商亭屋顶追加签署：本轮正式场景中78顶部根、98surface与3临时材质通过实际GPU渲染及角色进出测试，外部关闭后恢复原引用；五个相关专项共7706/0且全部exit0/runner PASS。只更新商亭与其新表现文件登记，不重算Main等并行未知哈希。全世界water-layer的住所111条失败另列于[最终实测](../../development/2026-11-07_gift_kiosk_roof_reveal.md#最终实测结果)。

## 2026-11-07 NPC、住所、花卉资产与内容登记

| 对应条款 | 本轮实施 | 验证边界 |
|---|---|---|
| SEA-ASSET-R56 | 新增9条characters：共用Actor、七职业双配件源库、七职业变体；复用Avatar/AvatarRig，14个配件根按职业双件登记。唯一SRC-AssetID及独立manifest回链；不复制外观主表。 | source_registered_runtime_visual_pending；只核源、哈希、选择器和复用关系。未写art_source/characters/npc，不覆盖appearance成果，不代签运行/视觉/用户验收。 |
| SEA-ASSET-R57 | 新增12条scenes（港口1＋七房7＋shell1＋材质3）、3条crops；scenes 902→914，characters 8→17，crops 3→6，全域930→954。港口amphibious/entity，七房及shell为surface/part，均above_water；三材质none/none且building_class=null。 | 真实房屋作者入口godot/src/residence/author_scenes.py，三花共用flower_view.gd；Godot程序/TSCN/TRES是正式源，不伪造Blend/GLB。旧Kit和前三作物源/哈希/许可保持。未执行生成器、Godot或渲染。 |
| SEA-ASSET-R58 | 对齐24个item ID（新增8）、6作物、roster 7、events 25、requests 7、dialogues真实npc_id 7、residences 7、shops 2。新增events/requests索引入口。运行清单1255→1317：62新增路径、2个现有数据表定点更新，共64记录；62路径含原未登记的inventory/crop_catalog/harvest_visual三个已审阅脚本。 | dialogues的ids=[]仅是检查器对id的空投影，primary_ids保存七人真键并标pending_checker_only_supports_id；主线程需扩展主键能力或另登记有id的collection，本轮不改规则数据。Main及混合save四文件、任务外水/鱼/浮店/zones哈希不刷新。 |

### 本轮工具与失败历史交接

- 入口：`python -X utf8 tools/register_npc_assets.py`默认只读，`--write`显式写；写前核JSON及源文件并发快照，既有资产行及非白名单inventory逐字段保持。source index只投影已存哈希。
- 首次读取register_npc_assets.py返回不存在，故核对avatar先例后新增工具，不是旧脚本执行失败；预检/写入/幂等复核均exit0，复核new_asset_ids与runtime_updated_paths均为空。apply_water_layer --dry-run：0 rows updated、policy_changed=False、stale_views=[]，未执行全量分类写入。
- 10:33登记前契约exit1：43 features / 930 source assets / 1255 runtime hashes / 20 issues。shop-modules未注册、鱼群source漂移、13个runtime漂移、items/crops/zones/dialogues四表ID漂移、派生feature_index过期。本轮只修有授权的登记项。
- 前序他线程报告住所water-layer 111失败、观赏鱼完整runner退出错误；本轮未重跑，不以静态登记冒充修复，不借用他线程历史PASS签当前文件或商业参考许可。
- save_game.gd与save_schema.gd的当前diff同时含NPC/SEA-SUNROOM；和main.gd/main.tscn一样保留原基线。已审阅白名单仅items/crops JSON、inventory.exchange、crop_catalog整数产量规范化、harvest_visual三花成熟切花复制。

### 本轮实测契约结果（10:41 首次／10:42 追加复核）

`check_feature_contracts.py --sync` exit1，14 issues；无参check exit1，15 issues。均43 features / 954 source assets / 1317 runtime hashes。本轮GDD与docs/generated/feature_index.json执行前后SHA完全一致（CONTROL_FILES_UNCHANGED=True），未写主文档或未知派生状态；新增R56/R57/R58承接一致。本轮新资产未报告重复ID、错误域、manifest回链、source index或水层错误，不代表全工程PASS。

无参check精确剩余15项（sync不检查最后一项，故14）：

```text
FAIL: SEA-SHOP: unknown verification shop-modules
FAIL: SEA-DECO-ANIMAL-FISH-SCHOOL: source hash drift
FAIL: runtime hash drift: godot/assets/data/zones.json
FAIL: runtime hash drift: godot/assets/materials/water.tres
FAIL: runtime hash drift: godot/scenes/main.tscn
FAIL: runtime hash drift: godot/scenes/zones/zone1_home_harbor.tscn
FAIL: runtime hash drift: godot/src/bootstrap/main.gd
FAIL: runtime hash drift: godot/src/core/play_scope.gd
FAIL: runtime hash drift: godot/src/navigation/walk_area.gd
FAIL: runtime hash drift: godot/src/player/actor_controller.gd
FAIL: runtime hash drift: godot/src/player/character.gd
FAIL: runtime hash drift: godot/src/save/save_game.gd
FAIL: runtime hash drift: godot/src/save/save_schema.gd
FAIL: content ID drift/duplicate godot/assets/data/zones.json
FAIL: derived feature index stale; use --sync
```

10:42追加记录后最终check再次exit1：43 features / 954 source assets / 1317 runtime hashes / **16 issues**。较10:41列表新增一项并行漂移：`FAIL: runtime hash drift: godot/assets/materials/sunken_city/seabed_material.tres`。未修改或刷新该记录；最新结果为上述15项加此1项，不能以10:41旧结果替代。

新增AssetID清单（24条；SourceID逐条为SRC-加同一AssetID）：

```text
SEA-CHAR-NPC-ACTOR-001
SEA-CHAR-NPC-ACCESSORIES-001
SEA-CHAR-NPC-LUO-YAN
SEA-CHAR-NPC-MU-HE
SEA-CHAR-NPC-JI-CHEN
SEA-CHAR-NPC-NAN-ZHI
SEA-CHAR-NPC-BAI-SHI
SEA-CHAR-NPC-HUA-YI
SEA-CHAR-NPC-BAO-HE
SEA-SCENE-RESIDENCE-HARBOR
SEA-SCENE-RESIDENCE-SHELL
SEA-SCENE-RESIDENCE-DOCK-WORKSHOP
SEA-SCENE-RESIDENCE-SUNROOM-GREENHOUSE
SEA-SCENE-RESIDENCE-SALVAGE-CABIN
SEA-SCENE-RESIDENCE-BUILDER-LOFT
SEA-SCENE-RESIDENCE-LANTERN-ARCHIVE
SEA-SCENE-RESIDENCE-FLOWER-SHOP
SEA-SCENE-RESIDENCE-GENERAL-STORE
SEA-SCENE-RESIDENCE-MATERIAL-WOOD
SEA-SCENE-RESIDENCE-MATERIAL-LINEN
SEA-SCENE-RESIDENCE-MATERIAL-TEAL
SEA-CROP-FLOWER-BLUE
SEA-CROP-FLOWER-SUN
SEA-CROP-FLOWER-CORAL
```


## 2026-11-07 礼品商亭室内陈设扩展

| 对应条款 | 实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R57 | 已由活跃Blender MCP制作11母版、112新实例及17复用陈设；三色地砖102片，柜台/收银/陈列/包装柜/坐凳/装饰画/挂钟/壁灯。独立源包重开、PaletteUV和优化/GLB审计通过；Godot导入与实景验收进行中。 | [本轮制作与验收](../../development/2026-11-07_gift_kiosk_interior.md)；未完成运行验收前不晋升正式可用。原商业参考权属与用户美术终审pending保持。 |


SEA-ASSET-R57本轮最终签署：11源包重开、82259源检查、26484次面UV检查及17696三角GLB独立审计通过；优化前后17696→17696（清理执行且零冗余，无虚报减面），五镜头最大RGB RMS0.007303/255。最终185311的室内349/0、实拍28/0、商亭7129/0、屋顶364/0全部exit0/runner PASS；12唯一资产、46份运行资源定向登记。商业参考权属/用户美术接受仍pending；全世界住所水层111条及其它并行全局哈希/内容问题单列，[最终交付](../../development/2026-11-07_gift_kiosk_interior.md#最终运行与实景签署)。

## 2026-11-07 NPC本轮修复定点重签交接（11:31）

承接本轮SEA-ASSET-R56/R57/R58，不覆盖以上历史结果，不新增AssetID或晋升runtime/visual阶段。

- 住所作者源和resident_harbor.tscn：将当前`landing_id = "main"`反向还原为旧`resident_harbor_main`后，LF SHA分别精确匹配旧基线`4c48fc06c27cd674a82cf252e67d77b6ee352e6876da74cb9f1b31f0b821d284`与`e06608d32e379e96355af81bc15330f7193b9ffdc25839240d5aac31f472c1b7`，证明仅此单行。作者源新SHA为`782b5ab3d0fc27a47c7386d07da35a3cb0bf305b87ae5fd22a9ac7b6867c041c`，港口场景新SHA为`c49bb6c063d3d8aecc638164cce2fb58ffe62ef24ef42ba52d6e1d9c02a249ad`。
- 重签9条住所源主记录，保留previous_source_sha256；同步12份本轮住所manifest（其中三材质manifest仅更新相关作者源引用，不改材质源hash），每个变化的manifest源/文件hash保留previous字段。source index由当前全部账本投影，不重算未触记录。
- 仅重签4条运行记录：resident_harbor.tscn、core/play_scope.gd、shop/shop_panel.gd、ui/hud.gd。play_scope的git diff仅追加resident_harbor；商店面板审阅同帧事件去重和打开帧拦截；HUD审阅shop_query/shop_buy与tree_entered一次性装配。保留旧hash，HUD既有previous进一步留入hash_history；status均为registered_npc_round_runtime_verification_pending。
- 补登1条此前缺失的ui/pocket_service.gd，仅消费shop_name/caption委托快照。当前resident_harbor.gd的resolve_anchor别名/route、NPC严格JSON decode/日期校验/请求来源规则、inventory.exchange原子提交及花卉路径的已登记hash已匹配，不重复刷新。主线程报告NPC规则655项及角色/花卉专项通过，本次仅记录此报告，不代签最终合批或重跑专项。
- dialogues table已按主线程要求改为`primary_key=npc_id`与7个真实ids，删除primary_ids及id_validation_status旧pending说明；zones仅同步实际9个ID（含resident_harbor），未改zones源数据或runtime hash。此前R58中空ids的临时方案由本次替代；检查器主键能力由主线程负责。
- 新增`tools/reconcile_npc_round_hashes.py`，默认只读、显式--write；仅接受本次已审阅冻结指纹，反向证明单行旧hash，写前检查并发快照，断言非目标账本行与非白名单运行记录不变。未执行原register_npc_assets.py，未签任何其他制作工具。预检、写入、幂等复核exit0；第二次预检所有变更列表为空。
- 本轮无新增AssetID，任务内24资产的唯一ID及runtime/visual pending均保持。当前全域966源资产（较上次954增加的12条为并行登记，未改），runtime1360→1361仅补pocket一条。

11:27重签前无参check exit1：43 features / 966 source assets / 1360 runtime hashes / 29 issues（比主线程提到sync28多派生索引过期）。11:31重签后无参check exit1：43 features / 966 source assets / 1361 runtime hashes / **16 issues**。本次未运行sync，不改GDD、检查器或派生feature_index。精确剩余输出：

```text
FAIL: SEA-SHOP: unknown verification shop-modules
FAIL: SEA-DECO-ANIMAL-FISH-SCHOOL: source hash drift
FAIL: runtime hash drift: godot/assets/data/zones.json
FAIL: runtime hash drift: godot/assets/materials/sunken_city/seabed_material.tres
FAIL: runtime hash drift: godot/assets/materials/water.tres
FAIL: runtime hash drift: godot/assets/materials/world_env.tres
FAIL: runtime hash drift: godot/scenes/main.tscn
FAIL: runtime hash drift: godot/scenes/zones/zone1_home_harbor.tscn
FAIL: runtime hash drift: godot/src/bootstrap/main.gd
FAIL: runtime hash drift: godot/src/navigation/walk_area.gd
FAIL: runtime hash drift: godot/src/player/actor_controller.gd
FAIL: runtime hash drift: godot/src/player/character.gd
FAIL: runtime hash drift: godot/src/save/save_game.gd
FAIL: runtime hash drift: godot/src/save/save_schema.gd
FAIL: content ID drift/duplicate godot/assets/data/npc/dialogues.json
FAIL: derived feature index stale; use --sync
```

最后两类依赖主线程primary_key支持与最终合批；其余14项为本轮未获整文件签署的未知/并行记录。未刷新Main/save/water/world、zones或共享鱼源hash，不声明全工程PASS。

## 2026-11-07 阳光房独立水下区域登记（独立场景已验）

| 对应条款 | 实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R59 | 已定向登记唯一总成SEA-SCENE-SUNROOM-UNDERWATER-REGION、manifest、source index与精确分类规则；source_paths含新增lamp shader共6文件，并补六新runtime，未重建building_views或刷新旧hash。阶段standalone_runtime_verified_provenance_and_production_pending、production_route_integrated=false。旧城GLB与旧v005导出50/50哈希一致、source50/50一致、optimized文件50/50存在，但未重开不签新02b | 父线程tools/register_sunroom_underwater_region.py以--evidence `D:/projects/sea-work/verification/20261107-205426-sunroom-underwater-signed-2fa2bb/report.json` --write写入；专项67/0、真实89/0均exit0/PASS，11真实视角已由父线程目检。[最终交付与登记](../../development/2026-11-07_sunroom_underwater_region.md)。原始来源、源级完整审阅、完整优化复用/02b签署、性能、商业权属及用户美术验收仍pending。原海床/旧城/base/9maps/catalog哈希不变；Main仅有并行NPC删除resident_harbor两块差异，不声称整文件未变。minimum-loop147/1 open shop保留FAIL，未做因果回退；全局sync/check待父线程补填，不签全工程通过。 |

## 2026-11-07 阳光房水下 r2 复用与登记（已独立验收，产品未接入）

初填时三个专项及登记均pending，225915为中间实测批；最终232826-signed独立专项与回归已签署。v002定向登记已成功写入（仅4JSON、15源/17runtime含2tests，backup/回滚及old history保留），第二次dry-run为0项变更。登记头、R59旧签署及历史重复R57保留，不新增AssetID或条款。

| 对应条款 | 当前实施状态 | 当前证据 / 待登记边界 |
|---|---|---|
| SEA-ASSET-R60 | 唯一总成SEA-SCENE-SUNROOM-UNDERWATER-REGION拟升级v002，总源15=原6＋atmosphere场景/脚本/collision三文件＋palette/beam/particles/sky/fog/color include六文件；统一WaterFogPass与局部色彩/透明自雾替代旧环境雾，16steps光束、local env/sky/material均resource_local_to_scene，758proxy/85uniqueMeshes/3115351instanceTriangles精确碰撞；physicsrun缓存99、visual158（同精确Basis key因启动浮点拆分而不同，各角色数量/assemblies/triangles一致）；无新Blend/优化源/GLB、不重复登记旧件，50城市源GLB不动 | 最终232826-signed：sunroom-underwater78/0、sunroom-collision264/0、visual118/0，新区域460/0；dive-maps302/0、modules31/0回归333/0，总793/0全PASS/exit0、无unexpected。远雾像素max0.0078431517/0.0039215982/0.0039215982均<0.025，射光开关lit_samples5365>150。v002白名单工具已写入成功，仅4JSON、15源/17runtime含2tests，backup/回滚及old history保留，无旧GLB导出；第二次dry-run为0项变更，不把旧6文件登记当r2完成。原9图/旧城/base/海床/原GLB70保护项最终核对70/70保持；toplevel/位置范围深度不变，本任务不改Main。Main 可能被并行修改，不要求 Main 字节不变。setup1834.253ms/load256.285ms仅单次、不签FPS；低端/连续运行、来源rights/完整02b和产品接入仍pending，production_route_integrated=false。[15文件及实测记录](../../development/2026-11-07_sunroom_underwater_art_r2.md)。 |

最终报告：`D:/projects/sea-work/verification/20261107-232826-sunroom-art-r2-signed-5f3e30/report.json`。verification关联三项新区域＋dive-maps/modules，最终793/0运行签署已完成；225915仅过程历史。定向登记实际写成功、4JSON事务备份/回滚信息、70保护项与sync/check真实output由父线程补入开发记录第8节，不编造成功。本次只改docs，不改登记JSON、不运行命令或registry。


## 2026-11-08 水下建筑封闭（v006 限高版 / v008 高楼版）

| 对应条款 | 实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R61 | 20 栋 `sunken_city` 建筑组件补封盖后另存 `v006`，GLB 原地覆盖运行时路径（`.import`、50 个包装场景、实例变换均未动）；另从未限高的 `v003` 生成本轮 `v008` 封闭高楼 20 栋，导出到新目录 `godot/assets/models/scenery/sunken_city_tall/` 并新增 20 个包装 `godot/scenes/components/scenery/sunken_city_tall/*.tscn`。v003 源与其 v003 运行时导出未改 | Blender 独立重开审计两套均 `passed=True problems=0`（面数只增不减、包围盒三轴不变、材质槽不变、GLB 面数与网格一致、无内嵌贴图）：`art_source/scenes/sunken_city/v006/seal_report.json`、`v008/seal_report.json`。17 栋处理到 `boundary_edges=0` 且 `nonmanifold_edges=0`（水密）；`frame_construction` 原本水密；`collapsed_residence`/`fallen_hall` 是废墟块堆（13 万+ 边界边），保留原状并明确未封闭。`sunken-city` PASS 33928/0；`water-layer` PASS。[交付记录](../../development/2026-11-08_sealed_buildings_and_canyon_ring.md) |

边界：封闭判据是「网格水密」，即闭合流形曲面几何上不可穿过；不以碰撞体挡人代替。封盖面沿用相邻面的材质槽与 PaletteUV 格，未新增材质或贴图。`v003` 仅作几何来源，`v008` 组件按 2.0 倍引用时的层高/朝向仍是参考位，待用户手摆后更新。参考图商业权属仍 pending，未宣称原创授权通过。

## 2026-11-09 B1109A 当前实施项

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R62 | 源级登记完成：`bld_20261109_a/v001` 共 49 件组件、92 个实例、1 个总成，登记 50 行；量尺 8.6×8.2 米，floor pitch 5.1 米、slab 0.2 米、clear height 4.9 米。主源 source verification 通过（1321844 checks、exit 0、49 包独立重开），全实例展开 390194 三角面 / 204526 多边形；visual review 已按主源 SHA 签署。植物四件为 `building_class=null` / `none/none`，其余为 `above_water` / `surface/part`，总成为 `above_water` / `surface/entity`。组件与总成 manifest 已补齐，source index 与两类 building view 从存储记录派生，其他旧行及哈希保持。仅 source；未做 Godot、GLB、02b、运行、碰撞、导航、商业授权和用户验收。无新纹理登记。 | [B1109A 登记记录](../../development/2026-11-09_bld_20261109_a.md)；主源 `art_source/scenes/bld_20261109_a/v001/bld_20261109_a.blend`；报告 `D:/projects/sea-work/bld_20261109_a/v001/source_verification.json`、`visual_review.json`。 |

## 2026-11-09f B1109A 返工候选（未验收）

- 沿用 R62 与50条稳定AssetID，不把v002/v003另登记成重复资产。v003仅候选，不提升分账本主源/阶段，不改Godot。
- 实际164次切槽/开孔，20条具体附着关系；独立槽孔探针4,440点和20附着对零错误；49包重开、1,338,419项技术检查零错误，但总体`passed=false`/exit2。
- 全场景扫描1,006网格实例／505,515总对，3,097对三角面相交（524跨组件），且尚未证明全场景闭合包含与共面；不以植物交叠解释全部刚性问题。
- 返工派工单要求v001原位迭代与92实例摆位锁定；候选的部分实际位移及4隅石+4托架不满足其8+8要求。当前未完成，保留v001/v002与候选，详见[本轮失败与未完边界](../../development/2026-11-09_bld_20261109_a.md)。

## 2026-11-09 B1109A 低面数优化衍生源

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R62 | 新增未登记的 `v004_lowpoly` 衍生源：49 个组件、92 个实例。按用户要求删除一楼及瓶罐/告示/菜单/侧面广告 3D 字体，保留上方主招牌；一楼砖缝、格栅、库存细件优先简化；空调外机与细碎圆件改为方形/低边数结构；上层屋顶、小屋、主招牌、篷面和植物主轮廓保留。母版 7694 三角面，依赖图展开 **9736 三角面 / 9736 多边形**，49/49 独立组件包重开，低面数专项 `lowpoly_verification.json` 0 errors。仅为性能候选，不替换 R62 主源，不改 Godot；接缝、运行、碰撞、导航、泊位、商业授权和最终美术验收仍 pending。详见[低面数制作记录](../../development/2026-11-09_bld_20261109_a_lowpoly.md)。 |

## 2026-11-09 编号001水上普通建筑游戏接入

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R62 | 编号 `001` 作为新增普通水上建筑接入：稳定 AssetID `SEA-SCENE-WATER-BUILDING-001`，`category=building`、`building_class=above_water`、`water_layer=surface/entity`。使用 `v004_lowpoly` 源，49组件/92实例，源展开9736三角面；导出运行GLB独立重开成功，633网格、9527三角面、3材质角色、0内嵌图片。新增稳定包装 `godot/scenes/facilities/water_building_001.tscn`，新增 `World/SeaStructures/water_building_001`，参考位为水上商店东侧 `(165.07135, 1.12, 143.89136)`，位置台账已登记；不拥有商店交互或生产，只声明视觉与水面阻挡。`check_placed_positions.py` 3结构/0失败/0警告。Godot正式重新导入未执行（当前机器未发现Godot可执行文件，GLB `.import`待生成），故 runtime/collision/user acceptance/commercial rights 仍 pending；不刷新既有69项工程哈希漂移。详见[游戏接入记录](../../development/2026-11-09_bld_20261109_a_game_integration.md)。 |

## 2026-11-10 两份专用 Blender 模型组件集合存放

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R63 | 承接 SEA-ASSET-R49；两份 Blender 集合已完成 source-only 归档与源级验证：植被库98 AssetID/98 Collection/332网格/149036 triangles/80328 polygons，最终 SHA-256 `8703643aaae74e092401d97660621f9f9c70929e14cb11321055247657f4f407`；种植库8原资产ID/34 Collection/459网格/13364 triangles/11000 polygons，最终 SHA-256 `dbd4a94c125d775de639e5e14e76d87c1887c4815e6a2bd7fe975e5aee4e6249`。真实场景名为 `01_组件总览_只摆实例` 与 `02_组件母版_按AssetID追加`，均有 `AssetMark`；展示缩放不写回母版，未接入源单独标注。`source_verification.json` 最终9047 checks/0 failures、`passed=true`，保护109项原生来源输入与230项计划输入。`register.py --write` 已实际成功，`registration.json` 记录106个原AssetID仅新增 `library_refs`（`scenes=97`、`crops=6`、`vegetation=3`），旧 source/hash/stage/runtime 字段、主记录数量及 `current_source_index` 均未变，不重复登记库成员。8个四视图PNG已完成Cycles生成，两个overview与植被top已实际审阅；土框/平台白模材质提取问题已修，矩阵口径、sRGB→linear和共用色板引用已统一，但不把8图所有细节写成全目视通过。用户美术终审、性能、Godot运行接入仍 pending。 | [最终归档记录](../../development/2026-11-10_botanical_collection_libraries.md)；[最终源验证](../../../../sea-work/botanical_libraries/v001/source_verification.json)；[登记结果](../../../../sea-work/botanical_libraries/v001/registration.json)；[最终提取报告](../../../../sea-work/verification/20261110-095851-botanical-final-8de438/report.json)。全库 `contracts_sync.log` 与 `contracts_check.log` 均因既有 `SEA-SCENE-WATER-BUILDING-001` manifest 缺 `asset_ledger` 的 KeyError exit1，未发生同步写入；不以日志末尾 shell 状态冒称全库 check 通过。 |

## 2026-11-10 植物命名与三形态模型范围（SEA-ASSET-R64）

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R64 | v002 模型交付、源验证、登记审计与预览已完成，登记不新增 AssetID 主记录。植被 98 种×3=294 模型；种植 6 种×3=18 模型，共312个模型。中文名为管理名，不作物种鉴定；每种 small/medium/large 均通过叶、分枝、花蕾、果实等适用器官的拓扑、数量或展开变化验证，非整体缩放。藤蔓采用 `top_center_attachment`，其余为 `bottom_center`；无季节；纯植物不含盆/土/平台/手持。v001 原作物四阶段与原主 source 保留，不被 v002 覆盖。棕榈羽叶密度、柑橘/番茄果梗、花冠花蕾接枝、瓜果连藤与 XY 底心修正已包含在最终源。 | 植被源 `art_source/vegetation/libraries/v002/vegetation_library.blend`：7093/0、325114 triangles、164044 polygons、SHA-256 `eb3341d9b3c380701231e5dcfea5073f36fc320429d3e3cf918ce491a7531199`；种植源 `art_source/crops/libraries/v002/planting_library.blend`：1921/0、13276 triangles、7382 polygons（manifest meshes 汇总）、SHA-256 `8831430d18cb7a8d92166b407cb926c360e22109f2f8a0601796450d5665d15d`。两库源验证合计9014/0；`D:/projects/sea-work/botanical_growth/v002/delivery_audit.json` 为2077/0，覆盖104个计划成员、旧字段/v001 refs保护、R64账本追加与29图。登记 `registration.json` 已写入104个原AssetID的 v002 refs（scenes=95、crops=6、vegetation=3），主记录新增0、index不变；`changed_asset_ids=6`仅表示最终作物 hash 刷新。全库 contracts sync/check 均因旧 `SEA-SCENE-WATER-BUILDING-001` manifest 缺 `asset_ledger` 于 line 232 KeyError、exit1，未写同步；运行接入、性能与用户审美仍按边界保留。 |

## 2026-11-10 编号002水上普通建筑制作、体量修订与正式接入

| 对应设计条款 | 当前实施状态 | 证据 / 未验边界 |
|---|---|---|
| SEA-ASSET-R65 | 已完成v003制作与运行接入：28组件/167实例，18现有树冠仅改体积位置，113母版网格顶点和拓扑与v002一致、非树冠149实例矩阵零变化；整栋10342三角面/6293多边形。源与色板哈希不变，28独立包及持久优化源重开，逐组件GLB无内嵌图片，28稳定组件包装和总成已写入正式main。新增29行主登记，23 above_water/6植物null，运行状态为 `runtime_integrated_user_art_review_pending`；运行资源清单只登记本次88个文件，不将旧v001整栋GLB签为当前运行资源。 | 当前真实runner：002结构/材质/矩阵/面数1441/0，四视图12/0，水层1794/0，邻店7129/0，最小流程112/0，全部exit0；28导入配置image0/LODfalse、公共暖木色板三角色。完整路径与SHA、曾出现的白模/矩阵转置问题及修复见[开发记录](../../development/2026-11-10_water_building_002.md)；专项与登记证据在工程外 `sea-work/water_building_002/v003`。用户美术终审、商业授权、全局接缝穷举、性能和专门绕002的端到端航线仍pending。 |

001登记补正：新增身份匹配的独立manifest，修复旧 `component_plan.json` 缺 `asset_ledger` 的回链错误；未改001或B1109A源路径/哈希。001包装只补 `activity_role=navigation_only`，位置和模型不变；当前水层专项通过不升级001独立运行验收状态。形体计划0超限/1项面数占比跳过；33反例与1正例自测符合预期。最终全工程契约sync exit1/69项、check exit1/70项：8项旧source哈希漂移、61项runtime哈希漂移，无参检查另有1项派生功能索引stale；不批量刷新旧哈希。002定向登记、面数、材质与运行检查均通过，不能冒称全库已绿。


## 2026-11-10 菜园桥装饰件退出走域遮挡

| 对应设计条款 | 当前实施状态 | 证据 / 未验边界 |
|---|---|---|
| SEA-ASSET-R66 | 霓虹花园 `garden_bridge.tscn` 的 106 个装饰件（herb 52 / cabbage 30 / tomato 15 / trellis 5 / vine 2 / flowers 2）补 `metadata/visual_only = true`；桥面 `garden_bridge`、土面 `roof_soil`、菜床 `crop_bed`、路牌与支架保留几何身份。渲染与收获交互不变，只退出 `DerivedWalkArea` 的遮挡判定与 `BlockerSet` 的水面派生。 | 派生复检：菜园桥走域 47.5→67.4 m²、岛 15→8、悬空 47.9%→3.9%、主岛占 86%。模块由 Blender 导出脚本产出，重跑导出需在模板里一并写入 visual_only，否则会覆盖本轮标记；本轮只改产物未改导出脚本，已在该条 spec 中写明此边界。 |

## 2026-11-10 霓虹花园检修梯浮台（手工建 Godot 场景，非 Blender 管线）

| 对应设计条款 | 当前实施状态 | 证据 / 未验边界 |
|---|---|---|
| SEA-ASSET-R67 | 新增 `SEA-SCENE-NGQ-054 v001`：`godot/scenes/components/facilities/neon_garden_quarter/stair_foot.tscn`，23 个网格（甲板 1 / 横梁 3 / 浮筒 4 / 直梯 15：两侧立杆 + 13 级踏板按 0.27 m 分布）。甲板上表面正好落在水面 `y = 1.12`，直梯顶到 `4.83`，与 `WalkLeftFloat` 走域同高。整套为手工建的 Godot 场景，**没有 Blender 源、没有 GLB、不进 `art_source/scenes/neon_garden_quarter` 的组件目录**，所以未向 NGQ 组件目录（当前最大编号 046）登记 manifest，不以管线口径声称已制作完成。节点标 `metadata/visual_only = true`，不参与 `BlockerSet` 水面派生。 | `neon-roof-access` 41 项含「甲板上表面 1.12 ±0.05」「造型贴攀爬竖线 < 0.45 m」「浮台所在水面不挡船」；`visual-blockers` 复跑 zone3（霓虹街区）`rects=40 空=0 漏=0.5%`，与本轮前一致，浮台未新增阻挡矩形。编号 054 在当前 NGQ 占位中空闲（最大 046），无冲突。用户美术终审、性能、是否补 Blender 源仍 pending。 |

## 2026-11-10 参数楼房工坊候选资产规则（SEA-ASSET-R68）

| 对应条款 | 当前实施状态 | 证据 / 未验边界 |
|---|---|---|
| SEA-ASSET-R68 | implemented_pending_acceptance；两个工坊样例已按 SEA-ASSET 唯一路由定向登记为 `SEA-SCENE-WORKSHOP-SAMPLE-001` / `SEA-SCENE-WORKSHOP-SAMPLE-002`，正式主记录与当前源索引均已回链；每楼候选保留 recipe、静态 TSCN、catalog snapshot、candidate manifest、ledger 五件。 | `assets/registry/manifests/sea-scene-workshop-sample-001.json`、`sea-scene-workshop-sample-002.json`；正式源为 `art_source/scenes/building_workshop/v001/workshop_sample_001/` 与 `workshop_sample_002/`；每楼5件候选文件。`runtime_path=null`，不接主场景，不宣称运行资产已接入。 |
| SEA-ASSET-R68a | implemented_pending_acceptance；工坊候选明确为 project-authored native Godot 参数化来源，不伪造 Blender/GLB/02b 链；catalog 内部10组件ID仅为当前 scope 稳定 key，不拆成独立正式主记录。真实 UV 共享色板、8px safe inset、Native 圆角、`partial_source_style` 与三空间 profile 作为工程边界记录。 | `godot/src/workshop/`、`godot/data/workshop/`、`godot/scenes/tools/building_workshop.tscn`；规则/深度/视觉/样例专项见 [工坊账本](../workshop/ledger.md)。正式世界/导航接入、性能、用户美术终验和无 stairs 的全楼可达仍 pending。 |

## 2026-11-10 22:45 编辑器工坊候选与正式登记隔离（R68 / R68a 补充）

本节追加承接现行编辑器主目标，不删除上节两个sample登记与原生来源历史，不新增AssetID，不改原source/timing身份或任何资产JSON。对应 [SEA-WORKSHOP-R13–R18](../workshop/spec.md) 与 [编辑器体系记录](../../development/2026-11-10_building_workshop_editor.md)。

| 对应条款 | 当前实施状态 | 证据 / 未验边界 |
|---|---|---|
| SEA-ASSET-R68 | implemented_pending_acceptance；编辑器楼房候选根为 `res://scenes/workshop_buildings/<building_id>/revision_NNNN/`，五件仍为recipe/TSCN/catalog_snapshot/candidate_manifest/ledger；`authoring_context=editor`、`noMain=true`、`formal_registry_written=false` 区分生产环境和正式登记。`user://building_workshop_editor/recovery.json` 只是草稿恢复，不是正式源、候选登记或游戏存档 | 最新 `D:/projects/sea-work/verification/20261111-003009-editor-workshop-deliver-4b9df3/project/outputs/workshop_editor_report.json`：两revision五件、recipe/catalog往返、静态重载、hash与旧revision保护通过；EditorStore实际building目录仍是下划线 `revision_NNNN`。正式资产登记、runtime_path与主场景接入不因编辑器通过自动改变 |
| SEA-ASSET-R68 | implemented_pending_acceptance；单槽模块两件候选输出 `res://scenes/components/workshop_modules/<building_id>/<slot_id>/revisionNNNN/component.tscn`、`component_manifest.json`；记录source_slot/source_component、building、实际bounds/pivot/轴向/hash。模块revision实际无下划线，独立componentID不是正式AssetID，不连带改变原组件或其他槽 | `catalog_adapter.gd` 的真实editor-workshop证据已通过：单槽component导出/reload、真正独立prefab替换及全局多尺寸不兼容拒绝；不重写原source/timing或已登记来源，不自动正式入库 |
| SEA-ASSET-R68 | 现行登记边界：候选 `ledger.json` 不是仓库正式账本；用户确认使用工具产物后才经register工具和SEA-ASSET唯一路由正式登记，不后台自动入库/替换主场景 | 当前 `tools/workshop/register_samples.py` 为两个sample专用，不宣称任意楼/模块自动登记已实现；`SEA-SCENE-WORKSHOP-SAMPLE-001`、`SEA-SCENE-WORKSHOP-SAMPLE-002` 两个原主记录保留，`runtime_path=null` 不变，新增主记录0 |
| SEA-ASSET-R68a | 原生程序构件仍为native/project-authored与 `partial_source_style`，共享色板/UV/圆角不等于完整美术终验或Blender/02b链 | 复杂根系贴墙、墙面苔、楼梯与正式导航/全楼可达、用户美术终审和性能仍pending/未支持，不因编辑器入口或runtime专项PASS升级 |

运行版报告 `D:/projects/sea-work/verification/20261110-224023-workshop-game-acceptance-00ec43/report.json` 已实际读取：integration25/0（日志）、integration/visual均exit0/PASS且unexpected为空，只证明运行版域。最新编辑器 `editor-workshop` 已真实通过：`D:/projects/sea-work/verification/20261111-003009-editor-workshop-deliver-4b9df3/report.json` exit0/passed=true，inner report 327 checks/0 failures；真实--editor无Main/Autoload且仅启用plugin，屏幕重建恢复快照/catalog/未应用输入/UI dirty，四张真实截图已审阅。完整插件卸载重载、跨进程恢复、美术、性能及正式入库仍不代签。全库contracts sync/check仍exit1：sync为75 issues、check为77 issues，日志实际source hash drift=8、runtime hash drift=66；另有SEA-ASSET条款集合问题与派生索引问题。本轮不批量刷新旧hash，不修他人SEA-ASSET-R67。

## 2026-11-13 资产、账本与验收证据深审（未修复）

承接现行资产身份/来源/运行接入/水密/登记/验证条款，保留全部旧记录。基线94ec42e0，1073唯一主AssetID及manifest主回链存在；1510运行记录路径存在，但不是完整正式闭包。主源8条真实漂移；运行123真实漂移、308旧文本CRLF基线、32GLB二进制归一化误放行，不能把后二者混为文本行尾或431全当真实内容变更。469相关路径字节均等HEAD，非本轮本地弄脏。

R01哈希checker对二进制CRLF替换；R02水密passed未纳入boundary/nonmanifold（v006仅15/20、v008仅18/20满足两项0）；R03模板残留当前身份/GLB/prefab/manifest不齐；R04正式牧场45GLB未列运行清单；R05真实漂移仍verified；R06许可820含pending/106沿旧来源是待审，不等同已侵权。R07–R19列分类词表、派生索引、条款ID、未知ID、当前口径、可携证据、日志回链、门禁与元数据。全部逐项方案/验收见[审计记录](../../development/2026-11-13_engine_deep_audit.md)及工程外issues.json。

本轮不重开全部Blend、不重导/替换资产、不改用户位置、不补造权属、不批量刷新SHA、不清理事务备份；所有修复和逐项批准仍待实施。全局初查exit1/499 issues，源/运行漂移与条款/链接/索引混合，不冒称499玩法bug。

## 2026-11-14 B4 发行闭包与许可边界承接

新增只读`scripts/audit_release_closure.py`，要求实际PCK、closure JSON和发行根目录，检查显式资源映射、GDExtension/外置库、字体/插件许可文件及pending/unknown；缺输入返回UNEXECUTED/exit2，不用include_filter误报发行通过。纯Python正反例纳入tooling87/87。当前没有实际Windows/Web发行闭包输入，未改变任何AssetID、license字段、源/运行SHA或事务副本；许可820 pending与R18 `.r2-*` 文件仍按待裁决政策保留，登记头不升级。

## 2026-11-14 B3/B4 资产证据与发行未闭合收尾

承接SEA-ASSET-R01/R02/R03/R23的身份、阶段与授权分列要求，并回链[审计收尾](../../development/2026-11-13_engine_deep_audit.md#2026-11-14-b3b4-文档收尾与最新工程外证据)及[质量账本](../quality/ledger.md)。本节只追加已有证据，不签全库资产健康，也不改任何登记JSON或登记头。

- B3已有10逻辑入口及management双profile各exit0，治理31/31、架构25/0、摆位6/0、diff-check exit0；这些结果不抵消资产条款/历史与工程外链接/运行资源漂移等全局阻断。最近实跑契约仍sync535/check536 issues、均exit1，本次不运行checker或sync，不批量更新hash/派生索引。
- 最新工程外`/Users/zyq/work/sea-work/b4-validation-closeout-20261114/b4-validation-summary.{md,json}`记录tooling87/87、材质10份登记/51文件、Q04六入口均exit0。Q03只证明共享SunnyPalette槽位子集，不能替代逐件资产/全部渲染验收；D05只读闭包工具的`release-closure-no-input.json`为**UNEXECUTED/exit2**，没有实际PCK、closure及发行根，未签全资源/外置库/字体插件许可闭包。A08无真实采样输入同为UNEXECUTED/exit2，协议通过不签长期释放。
- quick-tools尺寸夹具修复已有266/0；最新收集首轮quick102/2、engine1及room engine124均保留FAIL，无改动独立quick266/0、room复测engine0/runner0也不覆盖首轮。gift首轮合批runner1而自身engine0、53/0、30PNG；用户补充后续独立视觉通过，但本次所读摘要未附该独立report/退出码，不虚填或以早批room/gift/workshop exit0记录代替后续报告。不得以局部视觉通过自动提升资产阶段/许可。
- 当前重置矩阵已另有124724及124828–124832批：unit0/0、五seed engine-9/runner1预期SIGKILL、五recover0/0；只签进程中断恢复，不签物理断电或发行设备可靠性，详见审计和quality分层记录。

B4仍未完成真实发行包、许可裁决、设备/跨平台及长期矩阵，审计无B5；登记头原状态保留，不升级verified。R06许可pending继续待审，既有计数不在本次重新盘点或晋升；R18四份`.r2-*`事务文件不删除、不覆盖主表、不擅自裁决归档政策。AssetID、source/runtime哈希、license、源/GLB/材质/场景与用户摆位均不由本次修改；未启动Godot、runner或导出。

## 2026-11-16 建筑外挂32类型／96状态源计划冻结

本轮全文核号最大R68（含R68a），新增R69–R73，不覆盖R31/R50或修历史重复R57；登记头及正式资产分账本保持。源计划[building_attachments/v001/component_plan.json](../../../art_source/scenes/building_attachments/v001/component_plan.json)是计划与source records，不是scenes主记录；新目录在检查父目录后按用户明确授权创建。

| 对应设计条款 | 当前实施状态 | 当前事实 / 未验边界 |
|---|---|---|
| SEA-ASSET-R69 | implemented_pending_current_verification | 实读catalog并冻结准确32个type/name、四族各8子族、每type三态共96项；32个planned_key唯一、asset_id=null，formal_records_written=0。逐项尺寸/底心名义bounds/挂载/碰撞/三态/参考齐备，静态JSON对照成功只签计划一致，不签实际96模型合格或正式登记。 |
| SEA-ASSET-R70 | implemented_pending_current_verification | 八招牌style与原创粗字源码已存在，24字符白名单、保输入及预算拒绝有实现；r6前轴-Z观察F镜像真实失败，双面/正向/可读性仍blocked。不是TextMesh运行字，不用旧商亭字体/mesh代签。 |
| SEA-ASSET-R71 | implemented_pending_current_verification | 冻结SF-B、低面1段例外、四solar角色/暖木PaletteUV及1800/长文3500/字128硬上限；三态几何损伤仅本套件授权覆盖旧禁止损伤风格。每part真实1%..10%收分、线性变径、实际倒角/UV/预算和自定义尖锥等尚pending，不把metadata数值当已验。 |
| SEA-ASSET-R72 | implemented_pending_current_verification | 11份native脚本+catalog真实SHA、3份项目轮廓参考计划真实SHA已写source_records/reference_sources；旧mesh不复用。逐part native JSON真实截面、missing_sectors与contacts接缝尚pending，未造source_parts值；Blender另代理衍生，derive_pending，native代码是作者源，不是原生Blender创作。商业法务仍pending。 |
| SEA-ASSET-R73 | implemented_pending_current_verification | 三态静态库及候选六件路径已计划，scriptfree/256层逐part代理/水下显式false/不派生世界职责已定；r6库96项不是合格交付，独立重载、曲面闭合、当前editor、碰撞与全子树无功能均须新证据。正式runtime_path=null，无正式AssetID/主场景接入，不写资产或运行清单。 |

实读同一r6外层报告 `/Users/zyq/work/sea-work/verification/20261116-032945-attachments-frozen-r6-1b18e2/report.json`：核心 **7712项/10失败、exit1、passed=false**；构建 **96 records、inner passed=true/exit0但9条脚本错误、outer passed=false**；真实视觉 **484/0、exit0但13条unexpected、passed=false**。失败包含卫星碟/锥顶水塔/蘑菇帽三态闭合与typed Array proxy，及F镜像文字；仍blocked，未目检新图或以图存在签通过。editor任务交接时尚未hook/执行，不引用旧房屋1453/0。本任务不启动引擎、Blender、runner、contracts或style checker，不改登记头/registry/runtime清单/源索引/memory；本次只写sourceplan、设计和[开发记录](../../development/2026-11-16_building_attachments.md)。并行修复不自动更新本冻结SHA或推翻r6原失败，主线程另行追加当前证据。

## 2026-11-16 v002正式制作库与派生源当前签署

本节覆盖上节当前pending/未登记结论，不改v001冻结计划、r6与中间失败历史或source_blend目录；登记头仍partial。本次只读已完成报告/32登记现状，不修改registry。

| 对应设计条款 | 当前实施状态 | 当前证据 / 未签范围 |
|---|---|---|
| SEA-ASSET-R69 | implemented_verified_in_scope | 32type×3=96状态，scenes已32个SEA-SCENE-BAT-*唯一主记录、source index32new；源路径为32派生blend并回链原始native，分类furnishing/building_class=null、none/none。tools/apply_water_layer.py:FAMILIES前缀策略防误归水上建筑；是资产分类辅助脚本，不是新增world职责。 |
| SEA-ASSET-R70 | implemented_verified_in_scope | 八招牌框式/块式/灯泡边饰、原创粗stroke+carrier，保原字符串；A–Z/0–9/空格/.-!&24字符，中文/小写明确拒绝保输入不upper/丢字。core98样本=96+2改字，旧镜像修复有当前数值/视觉证据；独立字近背板取舍及用户美术终审未签。 |
| SEA-ASSET-R71 | implemented_verified_in_scope | 96默认140..1204三角面，总45376，221 surfaces、逐件2..4mesh/surfaces；glyph128/default1800/long3500保持。普通box3.5%/rod4.8%真实收分；功能cone rho1、round/glyph bevel0与embedded_support三组局部例外已在spec及v002补充正式注明，不能说100%符合旧禁止overlap或所有硬边倒角。full contacts/style pending。 |
| SEA-ASSET-R72 | implemented_verified_in_scope | v002派生32blend/96交换GLB、1577可编辑part，总览重开96 Collection Instance/0 localMesh；重开exit0 passed=true、90752面UV最小512px²/16安全边/32跨度、96无image/texture，max normal error0.0001999679≤0.0003，CPU四图完成无GPU。native为作者/runtime权威，GLB仅视觉交换，legal/art及完整接缝/风格未签。 |
| SEA-ASSET-R73 | implemented_verified_in_scope | 已实际复制静态native Godot96场景到v002制作库，r10b库12103/0含96冷加载+96user重存重载，322生产文件hash不变；core11122/0、editor328/0等同批通过。stage=authoring_library_integrated_art_review_pending_not_world_installed，初审313 runtime目标只代表当时定点清单，后续librarytest/runner/policy由主线程追加；不是生产世界安装。 |

最终同工程串行报告 `/Users/zyq/work/sea-work/verification/20261116-064110-attachments-production-library-r10b-c8e894/report.json`：库12103/0、core11122/0、editor328/0、旧装配78/0、房屋1453/0，import/各项exit0、completion=true、unexpected=[]、source_consistent=true；核心NaN负例JSON警告如实保留，不称零warnings。core96默认合计441碰撞代理、15默认开碰撞状态；12physics case人物0.22/1.3撞实体、脚间可通，细管空腔为小胶囊非人物。水下true拒绝，无Walk/shore/boat/dive/正式Main职责。GUI自动非人工、首视口、gizmo未测。

视觉原生r9c `/Users/zyq/work/sea-work/verification/20261116-052700-attachments-v2-support-r9c-a4e161/report.json` 为507/0、131PNG，八个悬空bug由v2修闭；source重开原报告 `/Users/zyq/work/sea-work/building_attachments_source/v002/reopen_validation_final.json`。衍生源manifest的pending登记是历史时点，不能改其来源身份或以当前登记伪称原生Blender创作/商业clear。`geometry.require_connection` embedded_support的真实witness只partial，局部字背carrier/少量连接轴有意嵌入重叠，与宿主普通12mm净空不同；完整contacts/style/用户美术审查保pending，见[当前范围覆盖](../../../art_source/scenes/building_attachments/v002/delivery_validation.json)。实际draw以visual captures逐项记录，不把2..4surface等同Main draw/FPS。

[交付HTML](../../../outputs/building_attachments_review_20261116/index.html)、[审阅ZIP](../../../outputs/building_attachments_review_20261116.zip)（20352407 bytes）、[源资产ZIP](../../../outputs/building_attachments_assets_v002.zip)（8992971 bytes）；32准确中文目录/使用步骤已追加spec和[开发记录](../../development/2026-11-16_building_attachments.md)。本任务不改code/registry/Blender、不运行contracts/引擎；全库门禁待主线程真实sync/check，不再把488/489历史值写成当前结果。

### 主线程最终定点登记与全库结果

本轮当前315个唯一runtime目标SHA/bytes一致（初313含runner，另补正式库测试及分类策略两路径），32个新主记录和32个source index新增准确，96静态场景及322件制作库原始文件入前出后保持；其他资产/source/runtime记录不重签。登记头补齐native模块、catalog、静态库、构建器、三项测试与职责策略code_paths及四个实际验证入口；world登记外挂Editor入口。

最终真实全库sync **489 issues / exit1**、check **490 issues / exit1**，46 features、1105 source assets、1873 runtime hashes。421项运行漂移、14项源漂移、51断链及历史资产条款集合/派生索引保留；本轮 `store.gd` 候选输出根 `scenes/workshop_attachments` 在首次另存前不存在，被通用res引用扫描计为缺资源。未凭空创建空目录掩盖扫描边界，候选存储已通过真实成功/失败/防链接验收。本轮32 BAT项无分类/重复身份/来源回链错误，不能据此宣称全库绿。

日志与退出码 `/Users/zyq/work/sea-work/building_attachments_release/contracts_{sync,check}.log`、`contracts_results.json`，交付页列同样边界。主线程目检原生v2八张组件墙及支撑关键近景，原八项悬空缺陷已在可见范围闭合；完整contacts/style/用户艺术和许可仍pending。共享色盘/材质、Main与房屋8件冻结内核无本轮改变，未提交推送。

## 2026-11-19 海上屋顶街机维修铺

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R74 | Blender v001 源级机检通过，41 组件与 355 实例（含 284 砖块），一楼陈设与二楼卧室独立可编辑，355 条实例动作在第 241 帧对齐静态装配 | 41 个独立包及优化副本已重开，41 个暂存 GLB 无嵌图且保留 UV；9 张实渲染及逐砖组装 MP4 已输出。42 条源记录（含总成 `SEA-SCENE-RAC`）写场景分账本。不改 Godot/Main；游戏净空、泊位、碰撞、最终美术审阅和参考商业授权 pending。[交付记录](../../development/2026-11-19_rooftop_arcade.md)。 |

R74 动画修订 `vertical_setdown_v2`：固定正交机位、平面位置/最终姿态/尺寸不变、仅 Z 轴缓降。355 件×241 帧共 85,555 个实例帧样本无异常；第 241 帧全数到位。静态摆位、组件几何、41 个独立包及其交换 GLB 指纹保持不变；仅同步总成源与动画相关派生清单。新预览按 24 fps 全帧输出。

R74 当前修订 `offscreen_airdrop_v3`：355 件均取消显示/隐藏关键帧，从正交画框上沿之外连续垂直入画；起点最小画框裕量 0.16 m，122,475 个实例帧样本无异常，第 345 帧全数对齐。静态摆位、组件几何、41 个独立包及 GLB 指纹保持不变。实渲染 345 帧，24 fps MP4 已完整解码复核。

R74 v4 `spring_drop_v4`：355 件以画外加速落入、接触后两次衰减回弹取代缓降静止，首次回弹 0.062–0.148 m、第二次 19%。78,810 个实例帧样本及逐段子帧曲线复检通过，第 222 帧全数对齐。静态摆位、组件几何、41 个独立包及交换 GLB 指纹未改。

## 海上屋顶街机维修铺 · Godot 接入

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R75 | 原始母版及组件未改；独立优化副本导出 41 个稳定组件，正式总装包含 355 个实例。 | [逐件导出清单](../../../art_source/scenes/rooftop_arcade/v001/export/v001/runtime_export_manifest.json) · [运行证据](../../development/2026-11-19_rooftop_arcade_runtime.md)。参考图商业权属、用户美术终审仍 pending。 |


## 2026-11-19 最小入口原生平台与斜坡组件

| 对应设计条款 | 当前实施状态 | 证据 / 边界 |
|---|---|---|
| SEA-ASSET-R76 | 最小入口范围内已实现并验证；既有功能条款状态不变 | 已定点更新场景分账本、源索引、水上视图及运行清单；独立组件的导入、接合、碰撞和真实渲染通过。 [开发与证据](../../development/2026-11-19_minimal_main.md)。 |


## 2026-11-19 最小海面入口：海上 3C

| 对应设计条款 | 当前实施与证据 |
|---|---|
| SEA-ASSET-R77 | 现有木船主记录追加白盒消费与实测，场景运行清单定点更新；模型与源未改。现有船的 CRLF 记录经提交内容复核，旧摘要保留追溯。 |

[开发与验证](../../development/2026-11-19_minimal_sea_3c.md)。


## 2026-11-19 现成划桨复用与固定木块补充

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R78 | 附原生组件计划、manifest、分账、源索引及水上分类；船模仍沿原 AssetID。 |

[开发与复验](../../development/2026-11-19_minimal_sea_3c.md#补充复验现成划桨与海面木块)。

## 2026-11-20 角色头发资产换版

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R79 | 原创 Godot 参数网格已换版为 v003，继续使用 SEA-CHAR-HAIR-001。主体单款 1400–2064 三角面。定点更新角色分账本、来源索引及运行清单。 |

[制作与验证](../../development/2026-11-20_avatar_hair_remodel.md)。

## 2026-11-20 发束走向资产换版

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R80 | v004 继续使用原 AssetID。主体 2772–3556 三角面，单网格、单材质面。更新角色分账、资产清单、来源索引和运行清单。 |

[本轮对照和验证](../../development/2026-11-20_avatar_hair_flow.md)。

## 2026-11-20 阳光房 Blender 结构与动画

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R81 | 原路径已更新。50 份可见母版、128 个实例，落装与伞风各有独立可播放场景。Blender 重开 64,618 项断言全过，范围为制作源。运行模型与场景接入待独立验证。[修改与证据](../../development/2026-11-20_sunroom_blender_structure.md)。 |

## 2026-11-21 建筑组装动画资产标准

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R82 | 阳光房已接入 1.6，`construction` 约 7.47 秒，显式调用。太阳伞 `wind` 4 秒常驻循环。新版 16 件 GLB 及独立包装沿原色板，落装直接取 Blender 源关键帧。每栋建筑配套动画已列为交付要求，其他建筑覆盖待逐栋盘点与补齐，播放契机待玩法确定。[Godot 接入与实测](../../development/2026-11-21_sunroom_godot_animation.md)。 |

## 2026-11-23 建造目录组件的分件制作

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R83 | 十件五米部件已重开 Blender 派生文件并导出 v003，保留原色板、包围盒、安装基准及 AssetID。Godot 预制体已接入新模型。全目录 35 个配方共 427 个可动画部件，登记剪辑名、时长、触发和证据。[逐件结果及实拍](../../development/2026-11-23_building_construction.md)。 |

## 2026-11-23 制造区码头外观

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R84 | Blender 重开检查六块长向铺板，v002 GLB 含 17 个网格部件。Godot 远景、护舷近景实拍及完工剪辑已验证。 [交付及验证](../../development/2026-11-23_workshop_dock.md)。 |

正式使用 v003，三块长向宽板与普通平台同规格，14 个独立网格，完工剪辑 2.689 秒。码头专项 49/0，真实渲染 51/0，均退出 0。[交付及验证](../../development/2026-11-23_workshop_dock.md)。

## 2026-11-23 起始种植区与四轮胎护舷

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R85 | v004 Blender 重开导出 24 个网格，Godot 实测成品尺寸、排距和 2.885 秒逐件完工动画，已渲染全景及近景。 [交付和验证](../../development/2026-11-23_workshop_dock.md#起始种植区与四轮胎护舷)。 |

## 2026-11-23 海上屋顶牧场双形态

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R86 | `SEA-SCENE-ORF7-ASSEMBLY` v007 已通过 Blender 源验收，登记 36 个可独立打开的组件包与 1 个总成。总时间线 300 帧，另有 8 段区域修复和 1 段独立落装。36 包重开 11,537 项、总成重开 304,262 项，退出码均为 0。已查看破损、修复后、落装、完工及设施近景。正式接入、角色与船只碰撞、净空、运行性能和商业参考授权待验。[交付与证据](../../development/2026-11-23_rooftop_restoration.md)。 |

## 2026-11-23 海上屋顶牧场近景深化

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R87 | `SEA-SCENE-ORF7-ASSEMBLY` 当前为 v008。破损态保留固定接板、前沿通路及三条支路，五处内侧塌陷继续独立修复。小屋采用 7° 斜置及 7° 实体屋面坡度，深化退进门廊、缺口露砖、烟囱和瓦面。重开 38 个独立组件包通过 13,807 项，总成通过 388,875 项，均退出 0。已核四材质、公共色板和六个关键帧的路线支撑与净空。Godot 接入及运行性能待验。[交付与证据](../../development/2026-11-23_rooftop_restoration_v008.md)。 |

## 2026-11-23 屋顶小屋檐口与外墙构件

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R88 | `SEA-SCENE-ORF7-ASSEMBLY` v009 已重做方檐、嵌入窗、排水及梯子，并为破损态提供断檐、破窗、断管和带承台的受损梯。总成重开及 300 帧共 396,720 项通过，43 个组件包重开共 16,392 项通过，均退出 0。已核正面与斜侧实拍、四材质和共享色板。Godot 接入、梯子碰撞及实际攀爬待验。[交付与证据](../../development/2026-11-23_rooftop_restoration_v009.md)。 |

## 2026-11-23 屋顶小屋大块嵌砖与分件接入

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R89 | v010 完成 13 块大块嵌砖，使用三套邻近色，单块独立归位。46 个独立 Blender 组件包重开。小屋 20 个独立 GLB、20 个包装场景、41 个正式实例接入顶层牧场。Godot 实拍覆盖开场、安装和完工。[交付与证据](../../development/2026-11-23_rooftop_restoration_v010.md)。 |

## 2026-11-23 顶层牧场整套正式资产

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R90 | v010 全套通过 Blender 优化副本重开及逐件导出。46 个 GLB、46 个独立场景和 390 个实例已装入正式顶层牧场，四个材质角色统一使用暖木色板。完成九段游戏动画，破损、修好、落装和完工均有实窗截图。商业参考授权仍待核验。[交付与证据](../../development/2026-11-23_rooftop_ranch_full.md)。 |

## 2026-11-24 顶层牧场主楼结构深化

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R91 | v011 制作源和八个结构组件包已重开复核。八件分开导入，正式总装共 50 种组件、453 个实例。Blender 同机位检查柱网、转角、错缝实砖和四种破损窗跨，Godot 复测色板和近景。商业参考授权待核验。[交付与证据](../../development/2026-11-24_rooftop_ranch_structure.md)。 |

## 2026-11-24 顶层牧场错缝地砖与温室石基

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R92 | 15 处使用七块石砖构成的错缝铺面。温室石基与门槛随底座落装。v012 总装与两个独立源包通过 Blender 重开，两件分别导出和导入，实窗核对砖缝、石基和入口花圃。 [交付与证据](../../development/2026-11-24_rooftop_ranch_roof_joints.md)。 |

## 2026-11-24 顶层牧场破损态野生植被

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R93 | v013 新增 537 处实例，复用三个已有资产 ID。Blender 重开查验外链贴图、底部落点和八区清理，游戏复用正式植被批次材料。 [交付与证据](../../development/2026-11-24_rooftop_ranch_wild_growth.md)。 |

## 2026-11-24 顶层牧场下沉及水下七层

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R94 | v014 增加七层、674 个水下独立构件实例。七层的断裂分布不同。十个新版本 Blender 组件包重开，逐件导出并接入正式场景，水下侧的九种组件归观赏职责。[交付与证据](../../development/2026-11-24_rooftop_ranch_submerged.md)。 |

## 2026-11-24 海上小镇隧道楼层区01

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R95 | `SEA-SCENE-TFL1-ASSEMBLY` v001 已通过 Blender MCP 制作和源级重开。登记 50 个可编辑组件包、266 个总装实例，50 个视觉 GLB 从优化副本逐件导出。`construction` 为 1–205 帧、24 fps，末帧逐件归位。另有室内剖面可审阅。商业参考授权、正式场景摆放、碰撞和泊位实测待验。[交付与证据](../../development/2026-11-24_tunnel_floor_01.md)。 |

## 2026-11-24 隧道楼层区01左前翼楼和招牌

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R96 | `SEA-SCENE-TFL1-ASSEMBLY` 推进到 v002。左前翼楼补件套组有 6 个独立组件，蓝色站牌和红色屋顶牌沿用原 AssetID 换版。8 个组件重开与 GLB 导出通过，总装有 56 个组件母版和 315 个实例。保留原有 264 个非标牌实例的位姿及时间点，新增实例在原 205 帧内归位。Image-2 无访问权限，牌面交付为手制可编辑几何。Godot 装配与空间实测待验。[换版与证据](../../development/2026-11-24_tunnel_floor_01_west_wing.md)。 |

## 2026-11-24 隧道楼层区01翼楼临轨摆位

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R97 | v003 在 Blender 将翼楼移至原蓝白棚前、铁轨左侧。50 个实例随翼楼和站牌调整，262 个实例沿用 v002 摆位。三件墙体换版重开及 GLB 导出通过，新增一件复用入口承台。总装 56 个组件母版、316 个实例，205 帧完工姿态和五处棚前踏面采样通过。Godot 装配和运行通行待验。[制作与验证](../../development/2026-11-24_tunnel_floor_01_trackside.md)。 |

## 2026-11-24 隧道楼层区01二楼步行与水线

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R98 | v004 补齐两岸砌石基座和铁路路基，二楼步道与抬高后的木码头同层。四件新增组件和铁路组件重开及 GLB 导出通过，338 个实例沿用 1–205 帧落装时间线。23 处踏面有支撑，钢轨部分浸水，三个泊位标记随码头移动。Godot 装配与实际上下船待验。[制作与验证](../../development/2026-11-24_tunnel_floor_01_flooded_street.md)。 |

## 2026-11-24 隧道楼层区01沉水一楼

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R99 | v006 保留二楼水线与架空铁轨，恢复开放的一楼街道。8 个街景源包重开，65 个视觉 GLB、132 个包装场景和 415 个实例接入小镇，默认展示完工态。正式 Main 的上下船、二楼踏面、落装和水层检查通过。[制作与验证](../../development/2026-11-24_tunnel_floor_01_submerged_ground.md)。 |

## 2026-11-24 隧道楼层区01独立接入

SEA-ASSET-R99 的 v006 资产和装配场景沿用，正式引用移到 Main 的海上设施层。小镇白盒记录为规划参考。检查覆盖 415 个组件实例、水下观赏职责、二楼水线、船岸交接和落装动画。[交付与验证](../../development/2026-11-24_tunnel_floor_01_independent.md)。

| SEA-ASSET-R100 | v006 Godot 增量装配保留一楼原砖，补 23 块无碰撞外圈沉水地砖和 12 面无碰撞下层观赏墙。块体按多尺寸、轻微倾斜和略低标高排列，未覆盖 Blender 源。导入、实窗和水层专项退出 0。[交付与验证](../../development/2026-11-24_tunnel_floor_01_lower_repairs.md)。 |

## 2026-11-24 隧道楼层区01下层修补

SEA-ASSET-R100 复用 v006 的地砖、墙体视觉 GLB 和公共色板，在 Godot 独立场景增量装配 23 块一楼补洞与外圈沉水地砖、12 面下层墙体。补件保留视觉独立性和无碰撞职责。Blender MCP 直连未启用，本轮不覆盖 Blender 源，沿用已验 v006 组件包。[交付与验证](../../development/2026-11-24_tunnel_floor_01_lower_repairs.md)。

## 2026-11-25 隧道楼层区01轨道返程小楼梯

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R101 | `SEA-SCENE-TFL1-RAIL-ACCESS-STAIR` v007 已完成独立 Blender 源重开、优化副本导出和 Godot 实窗检查。两个实例共用视觉资源，各自拥有角色实体和导航，随总装时间线落装。[交付与实测](../../development/2026-11-25_tunnel_rail_access_stair.md)。 |

## 2026-11-26 海上建筑制作与组装动画规范

SEA-ASSET-R82、R83、R95、R99–R101 的制作要求已补入海上场景组件制作规范。新增建筑组装动画附件，记录独立落装目标、完工局部变换、从上方错峰落位、显式播放与验收。隧道楼层区01的外观基准、沉水街层和轨道矮梯作为制作案例。[规范变更记录](../../development/2026-11-26_sea_building_authoring_skill.md)。

## 2026-11-27 海上小镇隧道楼层区03

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R107 | `SEA-SCENE-TFL3-ASSEMBLY` v001 在 Blender MCP 完成。43 个组件源逐包重开并导出 43 个视觉 GLB。总装 496 个落装实例在 `construction` 第 217 帧归位，首层和二层可在独立剖视场景内查看。母版重开核对 18,209 项，0 项失败。正式 Godot 摆放、碰撞、通行及泊位待验。[交付与验证](../../development/2026-11-27_tunnel_floor_03.md)。 |


## 2026-11-27 废墟楼栋底座模块 v001

| 对应设计条款 | 当前实施状态 | 证据 / 待核验 |
|---|---|---|
| SEA-ASSET-R04/R05/R06/R40 | Blender 源级制作完成；正式资产登记、Godot 接入与运行验收 pending | `art_source/scenes/ruined_floor_building/v001/ruined_floor_building_v001.blend`、`sea-work/ruined_floor_building_v001/component_plan.json`、`component_instances.json`、`docs/development/2026-11-27_ruined_floor_building.md`；参考尺寸约18×22×24m，建筑/设施/植物分集合，碰撞职责未接入 |

## 2026-11-28 小镇建筑05制作源登记

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R01 | `SEA-SCENE-WATER-BUILDING-005` 收录合体母版和两份独立 Blender 原档。水上为商住楼与临水平台，水下为五层观赏底座。两部分共用 Z=0 的装配原点。 |
| SEA-ASSET-R02 | 总成和两个组件各有唯一 AssetID，场景分账本记录源路径、原档版本、SHA-256 和双向的总成／组件关系。 |
| SEA-ASSET-R03 | 三份 Blender 文件已重开核对网格、PaletteUV 和水线接口；合体母版保留 36 组水上落装，并以一组播放五层水下底座落装。项目公共色板转换、正式 Godot 接入和商业参考授权待验。[制作源与验收记录](../../development/2026-11-28_town_building_05.md)。 |

## 2026-11-29 小镇建筑05 运行时接入

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R01 | 新增 `godot/assets/models/facilities/water_building_005/` 两件 GLB（水上 54.85 MB / 610,452 三角面，水下 0.24 MB / 4,122 三角面）与包装场景 `godot/scenes/facilities/water_building_005.tscn`，源仍在 `art_source/scenes/water_building_005/v001/`，三件以 AssetID 关联。 |
| SEA-ASSET-R02 | 总成、水上、水下三条主记录改为 `runtime_integrated_user_art_review_pending`，各带 runtime_path、`runtime_sha256`、包围盒与实际网格数；两条组件记录保留 `parent_asset_id` 回指总成。 |
| SEA-ASSET-R03 | 本次只声明「导入 + 预制体加载 + 实拍」通过。船体航线、用户美术验收、商业参考授权、性能实测仍列 pending，未随导入一并标为完成。[交付记录](../../development/2026-11-29_town_building_005_runtime.md)。 |
| SEA-ASSET-R05 | 源内嵌的「海巷小镇 · 8×8 色板」另存为独立公共色板 `sea_town_waterbuilding_8x8_512.png`（512²、8×8、最近邻、不生成 MipMap），未并入既有 cozy/timber/muted 三块色板。导出时抽样 108,564 个 UV 环，0 个越出单格安全区；三个 GLB 均不含 images/textures。 |

## 2026-11-29 巨手灯塔／海风公寓／潮痕旧楼 下线

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R01 | 移除三个场景套件的全部源与登记：`art_source/scenes/liberty_lighthouse/v001/`（66 文件 / 5.4 MB，`SEA-SCENE-LHL-*` 31 条）与 `art_source/scenes/building_workshop/v001/workshop_sample_001 / 002/`（各 5 文件，`SEA-SCENE-WORKSHOP-SAMPLE-001` / `-002` 2 条）。场景分账本 1285 → 1252 条，源索引 1329 → 1252 条，水上分类视图 824 → 792、水下 238 → 237。 |
| SEA-ASSET-R03 | 三项均为源级，从未进过 `main.tscn`、无 GLB、无包装场景、无 `godot/src` 引用，游戏运行不含其任何网格；下线后不动房间、泊位、行走面与存档。 |
| SEA-ASSET-R04 | 同步下线工坊样例夹具：删 `godot/data/workshop/samples/workshop_sample_001、002.recipe.json` 与 `godot/tools/export_workshop_samples.gd`（其 `SAMPLE_IDS` 只认这两个 ID 并断言 rectangle/L、3 层、damage 0/0.45，无样例则必然跑挂）。工坊默认配方 `workshop_default_*.recipe.json` 四份保留。 |
| SEA-ASSET-R05 | 未触碰共享色板与共用材质：灯塔引用的 `SEA-PALETTE-COZY-64` 仍被多个套件使用，已核实保留在账本中，本次不删。 |
| — | 用户确认以 git 作为回滚手段，不保留本地备份副本。既有基线未变：`check_placed_positions.py` 仍报 sea_supply、water_building_001 两项旧偏差，`check_feature_contracts.py` 仍 664 项基线问题。 |

## 2026-11-29 三套花屋关系核查与主角家定位

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R02 | 核实 `solar_flower_house`（`SEA-SCENE-SOLAR-FLOWER-HOUSE`，v001–v004）、`tropical_flower_house`（`SEA-SCENE-TFH-ASSEMBLY`）、`pastel_flower_harbor`（`SEA-SCENE-PFH-ASSEMBLY`）三者是**同一太阳能水上小屋主题的三个独立套件**，各持独立 AssetID 族，互相无 `parent_asset_id`，不构成版本链。共用点仅为视觉语言与外链色板 `SEA-PALETTE-COZY-64`。 |
| SEA-ASSET-R03 | 主角家定位为 `SEA-SCENE-SBR-ASSEMBLY`「太阳能木屋-海上区域」v008，经 `main.tscn → World/Zones/Zone1HomeHarbor → zone1_home_harbor.tscn → solar_cabin.tscn` 挂载，房间入口 `Facilities/RoomDoor` 通往 `World/Interior` 的 `scenes/rooms/bedroom.tscn`。实拍 `godot/outputs/home_zone1.png`。 |
| — | 修正统计口径缺陷：旧清单只解析 `main.tscn` 直接引用，漏掉「区块内再挂设施」这一层，把已在场景的太阳能木屋误判为「已导入」。新增 `sea-work/tmp/reach_scenes.py` 递归解析，实测 565 个可达场景、0 缺失；已接入 16 → 18。同时把自拟名「晴天花憩居」改回账本正式名，组件级硬编码 1062 改实时统计（当前 1029）。[核查记录](../../development/2026-11-29_flower_house_variants_and_player_home.md)。 |
| SEA-ASSET-R06 | 未做三套花屋与主角家的同机位像素级比对；「视觉同源」结论依据三张 `reference.png` 内容与制作记录措辞，不构成美术验收。 |

## 2026-11-30 建筑单位命名与账本一一对应

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R02 | 48 个建筑单位全部绑定唯一主 AssetID，显示名取该条目账本 `name` 原文，不再另起别名。校验脚本 `sea-work/tmp/building_units.py` 在生成前逐条比对 `scenes.json`，ID 不存在或重复即报错退出（本次 48/48 通过）。[对照表](building_names.md) |
| SEA-ASSET-R01 | 底座若账本没有独立总装条目（只有 part），显示名派生为「<水上母栋账本名> · <水下部分>」，并在对照表标「派生」+ 给出代表件原名与真实 part 件数。当前 7 条属于此类：屋顶牧场·水下七层、礼品商亭·水下基座、隧道楼层区01·沉水一楼、旧海上驿站·水下侧、太阳能花屋参考装配·水下侧、清新错层花屋码头·水下侧、饱满卡通热带花屋·水下侧。 |
| SEA-ASSET-R03 | 依账本修正清单里三处与账本不符的版本：隧道楼层区01 由 `v007` 改为账本整栋版本 `v006`（v007 只增补「轨道返程小楼梯」）；沉没之都整座由 `v008` 改为主装配 `v005`（v008 是 20 栋封闭大尺寸变体，另记）；太阳能木屋海下基座由 `v003` 改为 `v002`。 |
| — | 缩略图索引由「按名字」改为「按 AssetID」，改名不再掉图；页面 48 卡片 / 48 图 / 48 ID 全部齐备，0 缺图。不计入正式建筑的 6 类改为按 ID 前缀实时统计（99 / 33 / 46 / 13 / 1 / 1），不再硬编码。 |

## 2026-11-30 命名格式统一与资产主页

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R02 | 账本 `name` 做格式统一，**只改符号与空格、不改语义**：分隔符统一为 ` · `（前后各一空格），下划线与中文间连字符不再作分隔（`太阳能木屋-海上区域`→`太阳能木屋 · 海上区域`、`沉没旧城_统一限高浅水版`→`沉没旧城 · 统一限高浅水版`），中文与数字之间加空格（`小镇建筑05`→`小镇建筑 05`）。共 26 条，逐条对照见 [building_names.md](building_names.md)。 |
| SEA-ASSET-R03 | 改名前已确认 `name` 不是任何程序的主键（资产解析、位置台账、契约检查全部走 `asset_id`），改名不影响运行与校验。 |
| — | 展示主页收敛为单一文件 `outputs/building_assets.html`（含搜索、状态筛选、区块跳转、点图放大、命名对照折叠表）；两份日期后缀旧页移入 `outputs/_archive_building_pages/` 保留不删。旧生成脚本 `make_units_page.py`、`copy_thumbnails.py` 由 `make_assets_page.py` 取代并删除，避免两套按名字索引的映射再次分叉。 |
| SEA-ASSET-R06 | 6 张 Blender 源级缩略图（640×480）居中裁为 640×400，与场景实拍图统一 8:5；卡片备注限制两行，网格高度对齐。 |

## 2026-11-30 水上普通建筑 002 下线

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R01 | 移除 `SEA-SCENE-WATER-BUILDING-002` 及 28 条组件（共 29 条）：源 `art_source/scenes/water_building_002/`（164 文件 / 10 MB）、运行件 `godot/assets/models/facilities/water_building_002/`、包装场景 `godot/scenes/facilities/water_building_002.tscn`、29 个组件场景 `godot/scenes/components/facilities/water_building_002/`、船壳碰撞 `water_building_002_hull_collision.scn`、实例数据 `assets/data/water_building_002_instances.json`。场景分账本 1252 → 1223 条，源索引同步，水上分类视图 792 → 769。 |
| SEA-ASSET-R03 | 这是一栋**已接入**建筑，与 11-29 下线的三项（源级）不同，必须同步处理运行时依赖：主场景 `World/SeaStructures/water_building_002` 实例与 `ext_resource` 已移除；`placed_positions.md` 对应行删除（45 → 44 个结构）；专用测试 `test_water_building_002.gd` 与其截图工具 `capture_water_building_002.gd` 一并删除；`scripts/run_verification.py` 去掉 `water-building-002` 与 `visual-water-building-002` 两个注册项。 |
| SEA-ASSET-R04 | 测试引用清理：`test_formal_facility_berths.gd` 的泊位扫掠列表去掉 002（该断言原本验证"船壳在 002 处被挡住"，建筑已不存在即无意义）；`test_town_tunnel_03.gd` 去掉"隐藏前景 landmark"的截图前处理（原节点已不存在，保留会 get_node 报错）。未放宽任何断言判定条件，只删已无对象的检查。 |
| — | 校验：主场景 headless 加载无缺失引用；实拍 `godot/outputs/after002.png` 确认原位置已成空水面，相邻 001 与 005 完好；`check_placed_positions.py` 45→44 结构，仍只有 sea_supply、water_building_001 两项既有偏差，0 新增。[交付记录](../../development/2026-11-30_remove_water_building_002.md)。 |

## 2026-11-30 三套花屋现状核查

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R03 | 核查 `SEA-SCENE-SOLAR-FLOWER-HOUSE`(v004/72 条)、`SEA-SCENE-TFH-ASSEMBLY`(v001/39 条)、`SEA-SCENE-PFH-ASSEMBLY`(v001/31 条)：三套 stage 均为 `source_verified_runtime_pending`，`runtime_path` 与 `prefab` 皆为空，源哈希与账本一致，组件包完整（48/38/30 个，均含 blend），源级验证 `passed: true`。 |
| SEA-ASSET-R04 | 四步缺口一致：①`tools/blender/<suite>/` 只有 build/verify/finalize/register，**无任何 `export_scene.gltf` 调用**；②`godot/assets/materials/` 下无对应目录；③无 PackedScene；④`license` 均为 `pending_user_reference_rights_review`。`SEA-PALETTE-COZY-64` 已在运行时存在且被 `building_kit`/`submerged_neighborhood`/`reference_skiff` 引用，材质可复用。 |
| SEA-ASSET-R05 | 记录三处数据不一致：太阳能花屋 v004 的 `asset_manifest.json` 缺 `metrics`（面数仅在 2026-10-24 验证记录）；`pastel_flower_harbor/v002` 仅剩 `component_plan.json` 草稿无 blend；`SEA-PALETTE-COZY-64` 账本 stage 仍是 `source_verified_runtime_pending` 但运行时文件与引用已存在，状态字段滞后。[核查记录](../../development/2026-11-30_three_flower_house_status.md)。 |
| — | 三套均未排入接入计划（`GDD_V1.0.md` / `开发计划_V1.0.md` 无引用，功能 spec 只有制作条款 R08–R12）。接入成本由高到低：清新错层花屋码头 269,760 三角面 > 太阳能花屋（未测） > 饱满卡通热带花屋 108,572 三角面。 |

## 2026-11-30 三套花屋按太阳房基准统一窗与栏杆

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R05 | 以 `sunny_bloom_retreat/v008` 实测反推窗与栏杆基准（标准文档只覆盖层高/板厚/柱粗/倒角，未覆盖这两类）：玻璃 0.035 / 框料 0.08×0.14 / 窗棂 0.010 / 独立窗台板 0.20 厚出挑 0.03 / 栏杆柱 0.14×0.14×0.90 带柱帽 0.18×0.18×0.06 / 梁厚小于柱宽 / 下坎距地 0.12。判据来自 `probe_window_rail.py`、`probe_wall_rail.py`、`probe_loose.py` 的松散块拆解。[规格检查与执行记录](../../development/2026-11-30_flower_house_spec_audit.md)。 |
| SEA-ASSET-R06 | 修正精确落在 6 个组件：`SOLAR-WINDOW-CROSS`、`SOLAR-WINDOW-LOUVER`、`SOLAR-RAILING-OPEN`、`TFH-WINDOW`、`PFH-WINDOW`、`PFH-RAIL`。其余 110 个组件的 `geometry_fingerprint` 逐一重算后与改动前完全一致，未借机改动其它几何。 |
| SEA-ASSET-R03 | 三套 `verify_source.py` 均 `passed: true, errors: 0`；组件包重导 48/38/30 全部完成；manifest、catalog、场景分账本三处 `source_sha256` 与 `geometry_fingerprint` 已同步。`check_feature_contracts.py` 664 项，与改动前同数。 |
| — | 面数增量：太阳能 +1,498 多边形；热带 108,572 → 111,948 展开三角面；清新码头 269,760 → 274,840。增量来自窗由「整片背板」改为「四边框＋玻璃＋窗棂＋窗台板」、栏杆由 4 块增为 6 块，非倒角段数变化。 |
| — | 三套仍为 `source_verified_runtime_pending`：无 GLB、无包装场景、无运行时材质、授权 pending。本轮只做规格统一，未推进接入。圆窗 `SOLAR-PORTHOLE`、`SOLAR-PARAPET`、`SOLAR-PARAPET-POST`、`SOLAR-HANDRAIL-WIRE` 不在本次范围（非标准矩形窗/立柱栏杆，需单独定基准）。 |

## 2026-11-30 三套花屋导入游戏

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R03 | `SEA-SCENE-SOLAR-FLOWER-HOUSE`(v004)、`SEA-SCENE-TFH-ASSEMBLY`(v001)、`SEA-SCENE-PFH-ASSEMBLY`(v001) 由 `source_verified_runtime_pending` 推进到 `runtime_verified`：`runtime_path` 指向 `godot/assets/models/facilities/<key>/<key>.glb`，`prefab` 指向 `godot/scenes/facilities/<key>.tscn`，三处（manifest / 账本 / catalog）哈希同步。[交付记录](../../development/2026-11-30_flower_houses_import.md)。 |
| SEA-ASSET-R04 | 导出取「参考装配」场景而非「组件母版」：三套的零件原点都叠在原点，成品由集合实例摆位组成，必须递归展开实例并把世界矩阵烘进网格。三角面 221,932 / 111,948 / 274,840，后两者与源级验证记录逐位吻合。UV 抽检 39,165 / 19,758 / 48,504 个 loop 全部落在 PaletteUV 格内。 |
| SEA-ASSET-R05 | 材质不另造色板：三套源内嵌 `SEA_公共色板_8x8` 与运行时 `sea_cozy_8x8_512.png` 逐字节相同（SHA-256 `6906f728…`），直接引用 `SEA-PALETTE-COZY-64` 运行副本；按 glTF 材质名映射 matte/gloss/metal/emission 四角色，覆盖写在真正的 MeshInstance3D（`Visual/<key>/body`）上。 |
| SEA-ASSET-R01 | 契约检查处理：`zones.json` 追加三个区块身份行后需同步 `content_index.json` 的 `ids`（`--sync` 只在零 issue 时才写，必须手动改）；`main.tscn` 与 `zones.json` 两处有意修改的哈希按约定移入 `previous_sha256` 并写 `audit_note`；新增 17 条运行时资源登记。另修掉两处既有不一致：`current_source_index.json` 仍含前几轮删除的 62 条（LHL 31 + 工坊样例 2 + 002 29），且顺序与校验器遍历序分叉 → 用校验器自身构建结果重写；`--sync` 在非零 issue 时不写 `docs/generated/feature_index.json`，按其计算结果直接落盘。最终 **662 项**（改动前 664，差值来自上述两处修正，非新增失败）。 |
| SEA-ASSET-R06 | 三套 `license` 仍为 `pending_user_reference_rights_review`，本轮未改变。船体碰撞为按甲板足迹 0.95 倍估算，未做开船实测；未接行走面、泊位与交互。 |
| — | 摆位为带入口参考位，登记在 `docs/features/world/placed_positions.md` 与 `godot/assets/data/zones.json`，以用户主场景手摆为唯一真值。水面阻挡 23 / 18 / 9 个矩形，三套之间与 005 之间均无重叠。 |

## 2026-11-30 三套花屋放大 3 倍

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R03 | 三套实例三轴等比改为 **3.0**（1.0 → 3.0），GLB 与材质**未重新导出**：缩放是节点变换，不改源资产。因此 `runtime_path` / `glb_sha256` / `triangles` 全部不变，只有摆位变了。[交付记录](../../development/2026-11-30_flower_houses_scale3.md)。 |
| SEA-ASSET-R04 | 缩放绕节点原点，源甲板面 z 同步被乘 3，故 Y 偏移必须重算：太阳能 0.656×3 → Y=−0.728；热带 0.685×3 → Y=−0.815；清新 1.365×3 → Y=−2.855。三栋 Y 值不同属正常（源基准不同），但甲板落到世界坐标后统一在 **1.240**（高出水面 0.12）。 |
| SEA-ASSET-R05 | 放大后相互间距与既有建筑间距：三对中心距 41.8/55.6/47.5 vs 半径和 35.3/38.6/31.3，最小余量 6.5 m；与小镇建筑 05 最近 59.1 m（余量 28.6）。原手摆位中心距只有 11.6–25.4 m，装不下放大后的半径和，故沿原排布方向往东南等比拉开。 |
| SEA-ASSET-R06 | 水面阻挡按世界坐标栅格（cell 0.4），缩放后实测 35/21/39 个矩形（1 倍时 23/18/9），未触发单面 4000 格跳过阈值。船壳碰撞盒本地 size 不变但 `CollisionShape3D` 继承 3.0 世界缩放，竖直射线实测边界与理论值误差 ≤0.3 m；**未做开船撞击实测**。 |
| — | 位置台账、`zones.json` origin 同步；`main.tscn` 与 `zones.json` 两处有意修改的哈希移入 `previous_sha256` 并写 `audit_note`。位置台账 47 结构仍只剩 sea_supply、water_building_001 两条既有偏差；契约 662 项，与放大前同数。 |

## 2026-11-30 小镇建筑05工整建模与外凸单段

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R06 | 小镇建筑05制作源 v002。建筑主体工整对齐，取消收分要求，外露卡通边以单段几何向外过渡。197 块铺面砖保留平直拼边，名义砖缝 1 厘米；平台外圈有连续斜边。已核铺面、门洞、五层底座、水线对接与 216 帧落装。[制作源与验收记录](../../development/2026-11-30_town_building_05_edges.md)。 |

## 2026-11-30 小镇建筑05 v002 重导与远程合并

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R01 | 从远程 `621f3075` 快进合并 19 个文件，含用户修正后的 v002 源（3 个 blend，2.29 MB / 0.16 MB / 2.39 MB）与建模规则改动。本地 600+ 未提交改动按性质分流：3 个行尾幻影还原、`scenes.json` 与 `current_source_index.json` 只采纳远程 3 条 005 记录、`asset/ledger.md` 三方合并（本地各节在前、远程 v002 一节在后）。三个新 blend 用 `git hash-object` 逐个校验与提交 SHA 一致。 |
| SEA-ASSET-R06 | v002 落实新规则「外露凸棱向外凸出的单段实体倒角」：`component_plan.json` 里 `platform_outer_rim` 与 `stair_tread_outer_edges` 为 `outward/1 段`，`deck_tile_joints` 与 `underwater_window_reveals` 为 `square/0 段`。197 块铺面砖、名义砖缝 1 cm，主体上下壳宽 10.24 m 无收分。 |
| SEA-ASSET-R04 | 导出改取「场景 01 的全部网格」并按落装帧定帧（水上 216 / 水下 38）—— v002 取消了大集合改按 01–37 分组，且零件带落装动画，不定帧量到的包围盒与姿态都不对。水上 195,376 三角面、水下 4,122，与源 manifest 逐位一致；GLB 52 MB → 14.56 MB。 |
| SEA-ASSET-R03 | 预制体材质覆盖改为从 Godot 实际导入节点树读取。v002 有 25 件对象的重名后缀由 `_001` 变为 `.001`，且 `木制陈列柜 2.001/2.002` 两件材质槽顺序互换 —— 按名字或按顺序推断都会错。实测 116 个表面**全部**覆盖 ShaderMaterial，无白模。`water_building_005_import.py` 改为从 export_manifest 读版本与包围盒，碰撞盒按 18.416×2.0×12.946 推导。[交付记录](../../development/2026-11-30_town_building_05_v002_import.md)。 |
| SEA-ASSET-R06 | 位置台账按「main.tscn 为唯一真值」同步用户手摆：005 → `(147.08, −1.373, 111.39)`、缩放 1.555；另同步 tunnel_floor_03 / floating_shop / rooftop_arcade / 两套花屋的实测位，参考位不动。**已知问题**：005 新位海床仅 −21.06 m，水下基座 47.24×1.555=73.5 m 会插进海床约 52 m；水下件无碰撞不可见，未擅自改标高。 |
| — | `World/SeaStructures/solar_flower_house` 节点在 main.tscn 中已不存在，来源待用户确认（非本次拉取所删）。校验：46 结构、2 项位置失败（water_building_001 既有偏差 + 上述缺失）；契约 **660** 项（拉取前 662，差值来自修掉两处既有不一致，无新增）；架构 PASS。 |

## 2026-11-30 工坊香樟场景引用

承接 SEA-ASSET-R02/R03。正式 Main 只引用五份现有 `workshop_plants/camphor-01` 至 `camphor-05` 的 `revision_0001/plant.tscn`，不改原配方、材质及贴图。五份已进入实际运行的 PackedScene 与 Main 的哈希定点登记到运行清单；来源授权、跨场景正式资产化仍待核验，不发行 AssetID，不改写工坊 manifest。摆位与实测见 [SEA-WORLD](../world/ledger.md#2026-11-30-五棵香樟装配进正式-main)。

## 2026-11-30 工坊香樟动态风版

承接上条与 SEA-ASSET-R02/R03。Main 改用五份 `revision_0002/plant_wind.tscn`，同目录 `plant.recipe.json`、`plant.manifest.json` 一并登记运行清单。动态版由树木工坊 `Store.save_animated()` 从同一配方导出，`recipe/geometry/uv/material` 四项指纹与 `revision_0001` 完全一致，只增加 `src/plant_authoring/wind_runtime.gd` 运行风绑定（0.35 幅度、1.0 速度、世界风强 1.1）与顶点权重。静态 revision 不覆盖；授权、跨场景正式资产化仍待核验，不发 AssetID。

## 2026-12-03 隧道楼层区01局部资产修订

承接 SEA-ASSET-R01/R03/R05。两份 v008 防闪铺面变体保留旧版源与运行资源，从独立优化副本重新导出，继续绑定共用色板；修改仅用于已确认重叠的五个铺面实例。正式预制体删除圈出的栏杆、补棚下局部实体和六个夜灯，不覆盖 v006 总装母版。Godot 导入退出 0，设施专项 77/0、游戏实窗 83/0。[交付与实测](../../development/2026-12-03_tunnel_floor_01_polish.md)。

## 2026-12-03 海底纪念品 v001

承接 SEA-ASSET-R01/R02/R03/R05/R23。首批 20 件各独立 Blender 源、GLB 和包装，合计 34,108 三角面；公共 PaletteUV，成色只由 ItemDB 表达。资产在 [items 分账本](../../../assets/registry/ledgers/items.json) 各一条，不把可拾取刚体归作水下观赏建筑。独立 Godot 组件 323/0，正式画面和运行见 [SEA-KEEPSAKE](../keepsakes/ledger.md) 与[交付记录](../../development/2026-12-03_seabed_keepsakes.md)。

## 2026-12-04 运行与源哈希重登记（P0）

承接 SEA-ASSET-R03。全工程检查发现 597 条运行资源哈希漂移与 14 条源哈希漂移；逐条用 `git log -1 -- <path>` 核对提交依据后重登记，追不到提交的一律跳过并单列，未批量接受未知变更。

- `scripts/refresh_runtime_inventory.py`：重登记 594 条（覆盖 30 个不同提交），`runtime_resource_inventory.json` 现 2920 条、复查 0 漂移。
- `scripts/refresh_asset_source_hashes.py`：重登记 14 条，涉及 scenes / ui / characters / vfx 四个分账本；同时重建 `assets/registry/current_source_index.json`（九个分账本的只读投影，账本一变必须重建，否则契约报 `source index differs from asset ledger`）。
- 授权字段未动：`license` 仍逐条保留 pending，不因哈希更新而代签；`stage` / `runtime_status` 语义未改。

两个工具均为默认 dry-run，先出「旧哈希 → 新哈希 + 最后提交 + 提交说明」明细，确认后才写回。[交付](../../development/2026-12-04_p0_audit_repair.md)

## 2026-12-04 海上咖啡屋 coffehouse v001

承接 SEA-ASSET-R01/R02/R03/R04/R05/R06。按用户参考图在 Blender 5.3.0 内经 Blender MCP（safe mode 开启）完成船形咖啡屋建模、室内结构与物件、组装下落动画、逐组件打包与登记；设施名 **coffehouse**，AssetID `SEA-SCENE-CFH`。

- **源与规模**：`art_source/scenes/coffehouse/v001/coffehouse.blend`（890,648 bytes，sha256 `f8d3f768…6c50`）。50 个组件（建筑结构 24 / 固定设施与陈设 23 / 花草 3）、60 个静态实例；母版 810 个网格全部闭合流形，39,346 多边形 / 72,946 三角面，边界边、线边、非流形边、非流形顶点、游离顶点、反绕边均为 0。
- **海上建筑分类**：`building_class: above_water`。水层按 `tools/apply_water_layer.py` 新登记的 `SEA-SCENE-CFH` 规则：总成 `amphibious/entity`；船壳等 46 件 `surface/part`；水下龙骨 `SEA-SCENE-CFH-KEEL` 为 `submerged/part` 并加入 `UNDERWATER_VISUAL_COMPONENTS`；屋顶咖啡树、藤蔓、盆栽三件 `none/none`（不承担建筑空间职责）。
- **室内结构与物件**：23 件家具与陈设各自独立 AssetID 并进账本，含 L 形吧台、意式咖啡机、磨豆机、手冲壶、蛋糕台、咖啡豆罐、吊杯架、背墙货架、咖啡豆袋、卧室床铺、床头灯、挂画、净水设备、喷壶等；舱门净洞 0.8×1.5 m 与圆角窗洞 1.1×1.0 m 为真实开口（由六块墙板围出，非贴图）。
- **组装动画**：`spring_drop_v4`，1–222 帧 / 24 fps，固定正交镜头，60 个实例只对 `location` Z 打关键帧、无可见性轨道。七阶段到位数 0/1/7/14/22/44/60 严格递增，末帧与静态总成 0 偏差（`MATRIX_TOL=1e-4`）；竖直运动 13,320 帧样本 0 错误，最小画外余量 0.16 m，最小连续穿越上沿 2.58 帧。成片 `promo/coffehouse/coffehouse_assembly_spring_drop_v4.mp4`。
- **校验**：`finish.py verify --require-packages` 通过（50 个独立包与优化副本重开全过）；`validate_sea_scene.py` 的 16 项 PaletteUV / 材质检查全过，四材质角色 `SEA_Matte` / `SEA_Metal` / `SEA_Gloss` / `SEA_Emission`，色板外链共用已登记的 `SEA-PALETTE-COZY-64`，未新建、未复制进包。
- **倾斜风格化例外**：现行 skill 为「工整优先」，按用户指令让倾斜只落在船体舷侧外飘、顶棚立柱与旗杆外倾、顶棚布面下垂、种植箱与货架微倾、招牌与菜单板斜挂，承重主体保持水平垂直；例外登记在 `component_plan.json` 的 `form_style_notes`。`stylized_form` 用 `rule_version: 2`，`check_stylized_form.py` 结论 0 项超限。
- **交付范围**：不含海水网格、不含草对象（游戏内刷）、不含人物。
- **登记**：51 条源记录进 `scenes.json`，`current_source_index.json` 同步重建，`buildings_above_water.json` +47、`buildings_underwater.json` +1（龙骨），`building_names.md` 水上第 22 栋。契约检查登记前后均 **54 issues，零新增**（源资产 1287 → 1338）。
- **未签**：`runtime_integration: pending`（Godot 未接入，`runtime_path` 为 `None`）；承重与支撑接触、角色净空、碰撞及穿插均未验证；`reference_license` 与 `visual_acceptance` 待用户确认。[交付记录](../../development/2026-12-04_coffehouse.md)。

### 2026-12-04 海上咖啡屋 coffehouse v001 第二轮修改（按用户参考图反馈）

承接同日首次登记。用户反馈 5 条：屋顶种植要有培养土与木头箱子、一楼顶棚太大往里收、灯笼没有、旗子位置不对、
部分穿插穿模要修复、咖啡店内装饰要工整。全部按参考图逐区域核对后改完并重跑完整交付链路。

- **屋顶种植箱**：改为敞口浅木箱（四壁 + 底板 + 箱沿压条 + 三道铁箍带 + 咖啡豆徽标），培养土面抬到只比箱沿低 0.055 m
  并起 5 处小土堆，俯视与斜视均可见成片深色土；咖啡树根颈沉进土面以下 0.05 m，从土里长出。
- **一楼顶棚**：前伸由 2.5 m 收到 0.77 m（`y_front` `-3.05` → `-1.78`），`x` 由 `[-2.45, 1.55]` 收到 `[-1.30, 1.60]`，
  后缘改搭屋檐封檐板，不再探出船舷。
- **灯笼**：尺寸加大并整体发光，原点改到顶部吊环；摆位由船外 `(-4.35, -2.95)` 改到吊灯臂末端 `(-3.35, -1.00, 3.28)`，
  落在船头护栏内侧上方。
- **旗子位置**：参考图该物件是挂在屋顶左前角檐口下的**竖直橙色咖啡豆幡**，非甲板上的横飘旗；改为挂在檐口梁外侧
  `x ∈ [-2.28, -1.44]`、`z ∈ [2.68, 3.22]`，两根短吊杆 + 金色挂饰，幡面朝正面竖直展开。
- **穿插穿模修复**（逐项量世界包围盒确认）：木架立柱后移不再插种植箱；屋顶绳栏四边内缩 0.10 m；绳梯移到屋顶右端之外
  不再穿屋顶板；网兜移到舱体右墙外侧不再与绳梯相交；菜单板移到承重柱正面不再撞舱门；顶棚立柱移到船头护栏内侧
  甲板不再与吧台 / 边桌重叠、斜拉绳不再擦灯笼；边桌移回护栏内侧；咖啡豆幡收到顶棚左端之外。
- **装饰工整化**：吧凳改等距并去掉随机旋转；长凳、屋顶木箱 / 豆袋 / 喷壶、种植箱与咖啡树全部对齐网格。
- **重跑结果**：源文件更新为 897,193 bytes、sha256 `88d74cdf…1652`；母版 823 网格全闭合流形、40,104 多边形 /
  74,278 三角面、边界 / 线 / 非流形 / 游离 / 反绕边均为 0；`verify --require-packages` 通过（60 实例末帧 0 偏差、
  竖直运动 13,320 帧样本 0 错误、最小画外余量 0.16 m）；`validate_sea_scene.py` 16 项全过；10 张规范视图、222 帧动画
  与 MP4 已重出；51 条源记录重新登记（哈希随源更新）。契约检查 `--sync` 与只读版本均 **1 issue**，即
  `tools/apply_water_layer.py` 的 runtime hash drift（该登记项 `audit_note` 已自述待提交后重新登记，未重算掩盖）。
- **未签**：`runtime_integration: pending`；碰撞、角色净空与承重接触仍未验证；`reference_license` 与 `visual_acceptance` 待用户确认。
  [交付记录](../../development/2026-12-04_coffehouse.md)。

### 2026-12-04 海上咖啡屋 coffehouse v001 第三轮修改（按用户截图反馈）

承接同日第二轮。用户反馈 3 条：里屋缺少装饰、净水桶穿模要调整、顶蓬往里收一点然后角度高一些。

- **净水桶穿模**：摆位改到 `(3.55, -1.05)`，贴在舱体正面窗下墙外、整体落在甲板内；复测世界包围盒
  `min[3.29,-1.41,0.90] max[4.29,-0.81,1.80]` 完全在甲板内，不碰舷墙与登船踏步。
  *遗留*：改位后净水设备在 Cabin 视图里挡住床铺下半部分；用户只要求不穿模，此项已达成，未擅自再调摆位。
- **里屋补装饰**：在舱体左墙外侧（墙面 `x = CABIN_X0 = 1.70`，朝 −X）补挂画、藤蔓、货架与吊灯，物件绕 Z 转
  `−90°` 让正面转向 −X，全部贴墙不外飘；**复用已登记组件，未新增组件**（单套件预算 50 已满）。
- **顶棚内收 + 抬高**：`AWN_Y_FRONT` `-1.78` → `-1.63`、`AWN_Z_FRONT` `2.80` → `3.02`，徽标移到
  `(-0.15, -1.34, 3.22)`、倾角 `0.72`；参数同步进 `component_plan.json` 的 `dimensions.awning_*`。

### 2026-12-05 海上咖啡屋 coffehouse v001 第四轮：导入游戏并布置进主场景

承接前三轮。用户指令：「完成后布置在游戏中」。**`runtime_integration` 由 `pending` 转为已接入**，
总成行 `runtime_path` / `prefab` 由 `None` 改为 `godot/scenes/facilities/coffehouse.tscn`，
`stage` 由 `source_verified_runtime_pending` 改为 `source_runtime_verified_provenance_pending`，
`consumer_features` 增加 `SEA-WORLD`。

- **导入与包装**：50 个组件各自 `godot/assets/models/facilities/coffehouse/<key>/<key>.glb` 与
  `godot/scenes/components/facilities/coffehouse/<key>.tscn`；总成包装场景 64 个组件实例。
  碰撞由 `godot/tools/author_coffehouse_collision.gd` 从**实际几何**派生（`ActorCollision` layer 8192、
  `HullContact` layer 4096），未手写碰撞盒。
- **水面阻挡**：`Blockers.target_path` 原只指 `hull_shell_002`，但登船踏台局部 z 1.84..3.44 伸出舷墙外沿
  1.24 m 且 y −0.32..0.90 完整落在水线带内 —— 船能直接开进踏台底下。改指整个 `Visual/Structure` 后派生包络
  由 `z −2.20..2.20` 扩到 `z −2.20..3.40`，踏台伸出段覆盖率 100%。水下龙骨所在 `Visual/UnderwaterVisual`
  标 `visual_only`，`BlockerSet._scan` 跳过。
- **行走面**：三个 WalkArea 全部开 `local_surface_height = true`。coffehouse 局部原点 y=0 即水面，
  摆在 `WATER_LEVEL = 1.12`；关掉该开关会把 `surface_y` 当绝对世界高度，导航面掉到水面下 0.18 m / 0.77 m，
  `native_route` 的 `ENDPOINT_TOLERANCE = 0.25` 直接判空。
- **布置**：`godot/scenes/main.tscn` 加节点 `World/SeaStructures/coffehouse`（`unique_id = 2026120401`，
  `(95, 1.12, 60)`），由 `probe_coffehouse_placement.gd` 实测 15 个候选点净空选定（离最近既有结构
  `tropical_flower_house` 17.98 m、离岸线形状 64.77 m、离家园 112.4 m）；`zones.json` 15 → 16 条；
  `play_scope.gd` 白名单加 `coffehouse`（不加会被 `_apply_play_scope` 整栋隐藏并 `PROCESS_MODE_DISABLED`）。
  `placed_positions.md` 已登记参考位与实测位（偏差 0 m）。
- **验收**：`verify_coffehouse_scene` 82/0、`verify_coffehouse_blocking` 20/0、`verify_coffehouse_main` 29/0、
  `capture_coffehouse` 11/0（6 张实际场景截图）、`check_placed_positions` PASS 52 / 0 warning、
  `check_stylized_form` 0 项超限、`finish.py verify --require-packages` 通过。
  实测甲板导航面世界高度 2.060（= 水面 1.12 + 局部 0.94）、泊位→甲板可达域路径 38 点、终点偏差 0.000、
  船头不可达域导航拒绝、靠泊交接成功（`dock_above_water = 0.35`、`park_in_docking_box = true`）、
  coffehouse 阻挡并入 `_water_shapes`（208 个形状）。**不需要**登记进 `berth_acceptance.json`。
- **产物重出**：源 blend 于 23:57 改过而渲染图 / 动画帧停在 20:5x，已重出 10 张规范视图、222 帧动画与
  `promo/coffehouse/coffehouse_assembly_spring_drop_v4.mp4`。
- **账本**：新增 `tools/blender/coffehouse/make_runtime_manifest.py` → `runtime_export_manifest.json`
  （5 sources / 50 components，哈希全部现算）；总成行补齐 `runtime_sha256` / `prefab_sha256` / `runtime_version` /
  `optimization_manifest` / `collision` / `interactive`；重新登记 51 条源记录。
- **契约**：`check_feature_contracts.py --sync` 与只读版本均由 6 issues 收敛到 **0 issues**。
  做法是按 `refresh_runtime_inventory.py` 的规则**先提交、再登记哈希**，未用重算哈希掩盖任何 drift；
  第二轮基线遗留的 `tools/apply_water_layer.py` drift（CFH 水层规则自第一轮起停在工作区未提交）一并清零。
- **回归**：`test_core` 422 / 0。`test_feature_modules` 3 failures（`no production Autoload` 等）经 `c1cd41c9`
  隔离工作树实测对照确认为**既有基线红**，非本轮引入。
- **未签**：`reference_license` 与 `visual_acceptance` 仍待用户确认；舱门与屋顶按 `rooftop_arcade`
  「室内与阁楼仅作展示」先例处理（`zones.json` 的 `purpose` 已写明）。
  [交付记录](../../development/2026-12-04_coffehouse.md)。

### 2026-12-05 海上咖啡屋 coffehouse v001 第五轮：净水设备改挂船尾外侧

承接第四轮。用户指令：「净水设备挪到船外面来悬挂」，并确认舱门与屋顶保持「仅作展示」。

- **改动范围**：只动 `water_purifier` 一个组件。`tools/blender/coffehouse/furniture.py` 给它加吊具
  （背板 `mount plate` / 托架 `mount bracket low` / 两根吊带 `mount strap` / 两根立柱 `mount upright` /
  两个吊环 `mount eye`）—— **组件预算 50 已满，吊具并进本组件，不新增组件**；
  `tools/blender/coffehouse/house.py` 摆位由甲板内 `(3.55, -1.05, DECK)` 改为船尾横梁外侧
  `(5.08, -0.45, 0.50)` 并绕 Z 转 `+90°`（正面滤芯/屏幕朝船外 `+X`，背板贴 transom）。
- **实测几何**（`water_purifier.manifest.json`，含吊具）：局部 `x[-0.35, 0.74] y[-0.362, 0.25] z[0, 1.19]`，
  摆位后世界 `x[4.830, 5.442] y[-0.800, 0.290] z[0.500, 1.690]`。距 transom cap 外表面 4.82 留 0.010 m
  （不穿模也不悬空）；离救生圈 y 下沿 0.475 净空 0.185 m、离排水管 y 上沿 −1.010 净空 0.210 m
  （`oy` 取 −0.45 让两侧最均衡；初版 −0.35 离救生圈只 0.085 m 太贴）；整机仍在船尾板半宽 1.35 以内；
  底面离水面 0.50 m，顶 1.69 m 略高于船体接触带上沿 1.6（船壳本身已挡住来船，无需额外阻挡）。
- **碰撞**：净水桶从 `author_coffehouse_collision.gd` 的 `ACTOR_SOLID` 移除 —— 船外没有可行走面，
  留着只会在船外生成实体三角面。重新派生后 `per key` 已无 `water_purifier`（actor 33015 / hull 6178 三角面）。
- **可达域变化**：甲板可达矩形 45 个 / 1.514 m²（`free` 由 7.575 升到 7.593 m²，原位腾空）；
  导航多边形 750 → 1045；泊位→甲板路径 38 → 43 点。`verify_coffehouse_scene` 的「净水桶本体」阻挡断言
  改为两条：「净水桶原甲板位已腾空」与「船尾外挂点无角色实体」，checks 82 → **83 / 0**。
- **产物**：重跑 `mcp_build` 三段（**必须按序全跑** —— 单独重跑 `interior` 段会因 `recover()` 不清旧对象
  产生 `.001` 副本，`finish.py package` 报 82 项「仍有未应用的 BEVEL 修改器」）→ `finish.py package`
  （50 组件 / 64 实例）→ `analyze_walkable.py` → `build_coffehouse_scene.py` → 同步 GLB → `--editor --quit`
  重新导入 → `author_coffehouse_collision.gd` → `register.py`。**50 个 GLB 中只有 `water_purifier.glb` 字节变化**
  （126160 → 179240），其余 49 个完全一致。
- **验收**：`verify_coffehouse_scene` **83/0**、`verify_coffehouse_blocking` 20/0、`verify_coffehouse_main` 29/0、
  `capture_coffehouse` 11/0、`test_core` 422/0、`test_formal_facility_berths` **106/0**、
  `finish.py verify --require-packages` 通过、契约 `--sync` 与只读均 **0 issues**。
  截图已逐张查看：净水桶挂在船尾外侧、吊挂立柱可见、高于水面、与救生圈有明显间隙；舱室窗下原位已腾空、
  床铺完整可见。
- **未签**：`reference_license` 与 `visual_acceptance` 仍待用户确认。
  [交付记录](../../development/2026-12-04_coffehouse.md)。

## 2026-12-05 海上咖啡屋 v002 放大、加宽与可用座位

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R108 | 已在 Blender MCP 安全模式完成 v002；船体长、高 ×1.68，短轴 ×2.10，按实际角色保留座凳、台面和低位泊位尺度。船壳实测约 16.12×9.25 m（v001 为 9.59×4.41 m，不含舷外码头），50 个组件、64 个实例及原 AssetID 保持。880 个母版网格全部闭合，77,176 三角面；展开 118,144 三角面。16 项 PaletteUV/材质检查、母版及 50 个独立包重开通过；222 帧组装动画逐实例采样 14,208 次、0 错误。新版 50 个 GLB 与稳定 PackedScene 已正式接入，导入专项 0 错误、实窗 25/0，退出码均为 0。运行碰撞及坐席玩法按 SEA-WORLD-R100、SEA-MOVE-R49 等相应条款验证。51 条主记录更新至 v002，保留 `previous_source` 与 v001 文件；用户参考图授权和美术确认仍 pending。 [第六轮交付与证据](../../development/2026-12-04_coffehouse.md#第六轮放大加宽四座位与咖啡师)。 |

本条只签新版咖啡屋的已测范围。装配动画交付为 Blender 时间线及 MP4，不增加正式游戏中的建造流程或自动落装时机；不提升整个 SEA-ASSET 的登记头状态。

## 2026-12-06 咖啡屋 v003 咖啡棕船壳

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R109 | 公共色盘中 `bark`（`#8C5436`）用于外板，`darkwood`（`#704536`）用于近水色带与防擦木，`wood_dark` 和 `wood_mid` 用于过渡与压边。只改船壳 15 个网格的 1,908 面 UV；33 个网格的顶点、法线与索引缓冲保持一致。v003 母版、优化件、独立船壳和 49 件 v002 旧包均重开通过；41,728 个面岛全部合规。50 组件、64 实例及原 222 帧落装时间线保留，仅更新总成与船壳两条资产主记录。`coffehouse-import` 零错误、实窗对照通过，均退出 0；保留 v002，参考图权属与人工美术确认待定。[实拍与验收](../../development/2026-12-04_coffehouse.md#第八轮咖啡棕船身与随风挂件)。 |

## 2026-12-07 隧道区 01 临海砖地与断轨

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R110 | 隧道区 01 原 `SEA-SCENE-TFL1-ASSEMBLY` 总成登记局部运行修订：共享色板的岸边倒角错缝砖、断轨及碎砖为本地程序网格；不重导 Blender、无实体或航行职责。实窗 125/0、水层 2844/0，均退出 0。原参考授权仍待核验。[实拍与范围](../../development/2026-12-03_tunnel_floor_01_polish.md#2026-12-07-立体铺砖入水断轨与两层居民)。 |

## 2026-12-08 隧道区 01 码头砖块留白

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R111 | 东侧码头 48 块旧密铺替换为 5 块手摆的低矮单色方砖，前后错开、大小不一，各有真实楼板支撑且不占船岸实体。原断轨和碎砖维持既有实现。实窗 149/0、水层 2844/0，均退出 0。[实拍与验证](../../development/2026-12-03_tunnel_floor_01_polish.md#2026-12-08-东侧码头砖块留白)。 |


## 2026-12-11 导入发型资产换版

| 条款 ID | 当前实施与证据 |
|---|---|
| SEA-ASSET-R112 | `SEA-CHAR-HAIR-001` 升 v005：源由程序化网格改为 `godot/src/avatar/avatar_hair.gd` + `godot/src/avatar/avatar_hair_models.gd` + `godot/assets/models/avatar/hair/`，7 个 GLB 顶点保持源 FBX 原值，只由 `hair_fit.json` 的三轴缩放与平移落座，零旋转、不改网格点。运行时源指纹 7 款全部匹配。源 FBX 10 个主体中 g2 / g4 / g9 内部实心未接入，已在账本如实登记。avatar-customization 3558/0、npc-appearance 2469/0、avatar 185/0、avatar-restart 8/0、avatar-graphic 389/0、onboarding 38/0，visual-avatar-customization 354/0、visual-avatar 49/0、visual-npc-appearance 241 PNG，均 exit 0。[交付与实测](../../development/2026-12-11_imported_hair_models.md)。 |

## 2026-12-14 · 漫画与共用蒙皮

| 对应设计条款 | 实施与边界 | 证据 |
|---|---|---|
| SEA-ASSET-R113 | `SEA-UI-HOMECOMING-001` v001 已隔离导入和实拍；商业权利 pending。`SEA-CHAR-RIG-001` v008 承接 v007 分账本和旧 v006 manifest。`UI-NOTEBOOK-001` v002 含已入库图鉴与邻居页，复用图标授权 pending。 | 分账本、原编号 manifest、源索引和逐项运行记录；不签商业发行；[记录](../../development/2026-12-14_morning.md) |

## 2026-12-14 · 回乡梦剪纸母图与派生图集

承接 SEA-ASSET-R113。经索引定位 UI 分账本，`SEA-UI-HOMECOMING-001` v002 为 Seedream 5.5 单次生成的 2048×2304 无字剪纸母图；v003 保留该母图，本地抠取雨片、信封、双层纸云与四翼风车，连同补底写入 1536×1360 透明图集。未调用 Nano Banana 3 或重新生成。两次隔离导入均退出 0，`visual-avatar` 最终 138/0。母图和派生指纹分别见[清单](../../../assets/registry/manifests/sea-ui-homecoming-001.json)，沿用原 AssetID，商业许可 pending。运行审核组 `papercut_20261214` 与 `papercut_motion_20261214` 分记两版，见[实测记录](../../development/2026-12-14_papercut.md)。

## 2026-12-14 · 问好之后

承接 SEA-ASSET-R113。`UI-NOTEBOOK-001` v003 更新资料和图标依赖；主源 `notebook.gd` 和原画未动，复用图标许可仍 pending。花材取 ItemDB 和原口袋画法。审核组 `neighbor_visits_20261214` 记录前签名和五处旧字节数差异。实窗 `visual-npc-visits` 599/0、`visual-shop-grid` 53/0。

[本轮实现、实际报告与未测范围](../../development/2026-12-14_neighbors.md)

## 2026-12-14 · 居民交谈：只列当前回应

承接 SEA-ASSET-R03/R23。按登记索引核对，`resident_chat_20261214` 只更新本次 14 条运行签名，另补登原有 `test_npc_profile_ui.gd`。14 份脚本与五批隔离工程逐份对照；挂接的七人回访数据另留独立原件。场景分账本中居民服务引用属于观赏鱼旧快照差异，保留历史。不改源资产、编号、清单许可或用户手摆场景。

[交谈流程、复拍与验收范围](../../development/2026-12-14_resident_chat.md)

## 2026-12-16 · 海岛笔记 v004：第九幅画

承接 SEA-ASSET-R02、R03、R113。经 `ledger_index.json` 解析 [UI 分账本](../../../assets/registry/ledgers/ui.json)，继续使用 `UI-NOTEBOOK-001`。原六个标签不变，增补手记与信件草稿；[同编号清单](../../../assets/registry/manifests/ui_notebook_001.json) 保留 v003 和旧依赖记录。船票依赖在 v003 后还经过 `resident_chat_20261214` 更新；本次登记已核对该次记录、HEAD 及最终实录副本。复用图标许可仍 pending；原收藏品 20 份模型及 items 分账本未动。`8851844a` + 工作区，19:07:50 `return-ticket` 239/0、`ninth-picture` 32/0；19:20:40 `visual-keepsake-story-video` 282/0，均退出 0。[实录与范围](../../development/2026-12-16_keepsake_story.md#video)。


## 2026-12-16 · 潮汐通信与第一畦菜

| 对应设计条款 | 本版实施 | 验证入口 |
|---|---|---|
| SEA-ASSET-R114 | UI-TIDE-RECEIVER-001、SEA-CHAR-DANGER-FISH-001 v001；UI-NOTEBOOK-001 v005、SEA-FARM-SOIL-CELL v002。新增控制器清单行，旧源逐项核对。 | `dive-progression`, `tide-post`, `visual-tide-post-video` |

[实录、退出码、失败复测及未测范围](../../development/2026-12-16_tide_post.md#checks)。仅承接上述增量。

```ledger-update
{
  "feature_id": "SEA-ASSET",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "dive-progression",
    "tide-post",
    "visual-tide-post-video"
  ]
}
```

<a id="coffehouse-runtime-remove-ledger-20261218"></a>
## 2026-12-18 · 咖啡屋运行移除布幔的资产登记

接 [SEA-ASSET-R115](spec.md#coffehouse-runtime-remove-20261218)。

| 对应设计条款 | 本版实施与边界 | 验证 |
|---|---|---|
| SEA-ASSET-R115 | `art_source/scenes/coffehouse/v003/component_plan.json` 在 `runtime_revision` 追加 `removed_instances: ["pergola_canopy_018"]` 及原因；`asset_manifest.json` 的 `plan` 记录更新为当前字节；`runtime_export_manifest.json` 重新生成，场景哈希更新、`runtime_scene.instance_count` 63、`source_instance_count` 64，并登记 `runtime_removed_instances`；`scenes.json` 仅 `SEA-SCENE-CFH` 行的 `runtime_sha256`/`prefab_sha256` 更新。`SEA-SCENE-CFH-PERGOLA-CANOPY` 行、源文件、GLB、组件包装与 v001/v002 历史均保留。 | `coffehouse-import` 0 错误（50 组件、880 表面、源 64/运行 63 实例、船壳换色 15 网格）；`SEA-SCENE-CFH` 哈希与 `coffehouse.tscn` 一致。 |

## 2026-12-20 · 家园四季与冬夜引航

[家园设计](../../systems/ranch.md) · [本版证据](../../development/2026-12-20_home_review.md)

| 条款 | 实施与验证 |
|---|---|
| SEA-ASSET-R116 | 新增 18 条程序源记录，补鸟屋版本、渔场场景和作物运行引用。以 [家园资产规范](../../../assets/registry/HOME.md) 与 [逐件索引](../../generated/home_assets.md) 定位。check_home_assets.py 只写派生视图。 |

## 2026-12-21 · 外海观赏动物

| 条款 | 资产与职责 |
|---|---|
| SEA-ASSET-R117 | [场景分账本](../../../assets/registry/ledgers/scenes.json) 的 surface_animal_decoration 分类，统一前缀 SEA-DECO-ANIMAL-。FLYING-FISH 飞鱼、SPERM-WHALE 抹香鲸、DOLPHIN 海豚、SHARK 鲨鱼、SILVER-SHOAL 银色鱼群、STORM-ARMS 风暴触手。复用 BIRD 飞鸟。登记与核验见[外海观赏资产记录](../../development/2026-12-21_pelagic_review.md)。 |

## 2026-12-21 · 飞鱼出水与抹香鲸下潜

[实机记录](../../development/2026-12-21_breach.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R117 | 外海六项共用程序源更新为 v003，原编号不变，记录 v002 指纹。飞鱼体长更新，鲸鱼清单增加两套水面依赖。 |

<a id="sunroom-seabed-600m-asset-ledger"></a>
## 2026-12-22 · 阳光房海底 v004 模组变体与邻近色图集登记

[设计条款](spec.md#sunroom-seabed-600m-asset) · [实施与验收记录](../../development/2026-12-22_sunroom_seabed_600m.md)

```ledger-update
{
  "feature_id": "SEA-ASSET",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "sunroom-underwater",
    "visual-sunroom-underwater",
    "sunroom-ambience",
    "sunroom-collision",
    "visual-sunroom-600m"
  ],
  "code_paths": [
    "art_source/tideward/atlas.py",
    "art_source/tideward/variants.py",
    "art_source/tideward/build.py",
    "godot/scenes/underwater/sunroom_region.tscn",
    "godot/scenes/underwater/sunroom_region/outer_city_layout.tscn"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R118 | Tideward.blend 重新构建并经 art_source/tideward/audit.py 校验原 62 款包围盒误差 <1mm 及新增 v0..v11 12 款 UV/顶点色/面数一致；SEA-SCENE-SUNROOM-UNDERWATER-REGION 在 scenes.json 与组件 manifest 更新至 v004 并保留历史指纹，本次涉及的水下运行文件在 runtime_resource_inventory.json 同步哈希。 |

<a id="coastal-city"></a>

## 2026-12-27 · 四向近海的沉没街区

[功能条款](spec.md#coastal-city) · [逐区检查与影像](../../development/2026-12-27_submerged_city.md)

```ledger-update
{
  "feature_id": "SEA-ASSET",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "art_source/scenes/submerged_city/v001/build.py",
    "art_source/scenes/submerged_city/v001/audit.py",
    "art_source/scenes/submerged_city/v001/component_plan.json",
    "art_source/scenes/submerged_city/v001/component_instances.json",
    "art_source/scenes/submerged_city/v001/assemble.py",
    "godot/shaders/submerged_city.gdshader"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R119 | 63 件 SEA-SCENE-SUBCITY 组件及实例清单已登记，四张独立场景使用同一套资源。模型、UV、贴图重定位和预制件三角数检查通过，授权复核待审。 |

<a id="coastal-lod"></a>

## 2026-12-27 · 近海四区水下精修与分级模型

[实施与核验](../../development/2026-12-27_submerged_city_lod.md)

```ledger-update
{
  "feature_id": "SEA-ASSET",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "art_source/scenes/submerged_city/v002/build.py",
    "art_source/scenes/submerged_city/v002/audit.py",
    "art_source/scenes/submerged_city/v002/assemble.py",
    "art_source/scenes/submerged_city/v002/component_plan.json",
    "art_source/scenes/submerged_city/v002/render.py",
    "art_source/scenes/submerged_city/v002/asset_manifest.json"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R120 | 63 件 v002 组件和 189 个 GLB 已核对，源件重开与三档三角面递减检查通过。 |

## 2026-12-27 · 海上家园圆楼与八期树冠

SEA-SCENE-ORF7-ASSEMBLY v015 沿用牧场入口。SEA-SCENE-ORF7-ROUND 与 SEA-SCENE-ORF7-ROUND-STOREY 分别归水上、水下，树木程序件升至 v002。母版与 51 件独立包已重开，四图、分期动画、碰撞代理和实机核对见[圆形家园验收](../../development/2026-12-27_round_home.md)。新图集商业授权待复核。

<a id="underwater-optics"></a>

## 2026-12-28 · 独立潜水关卡水深与光影

[制作标准](../../standards/underwater-lighting.md) · [四区实测](../../development/2026-12-28_underwater_optics.md)

```ledger-update
{
  "feature_id": "SEA-ASSET",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city"
  ],
  "code_paths": [
    "godot/assets/materials/underwater_environment.tres",
    "godot/shaders/uw_direct_sun.gdshaderinc",
    "godot/shaders/uw_water_color.gdshaderinc",
    "godot/shaders/tideward.gdshader",
    "godot/shaders/submerged_city.gdshader",
    "art_source/scenes/submerged_city/v002/assemble.py"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R121 | 家园海底场景 v005，四区组件沿用 v002。共享环境按场景隔离，三档 LOD 沿用同一表面处理。Blender 用现有清单重组四区，输出逐字节一致。 |

## 2026-12-28 · 顶层牧场整圆装配

沿用 SEA-SCENE-ORF7-ASSEMBLY，装配 v016 关联圆楼源件 v002。修缮组件内收，护栏与船阻跟随同一圆周。保留 v001 作为过程记录。[整圆验收](../../development/2026-12-28_round_home.md) 关联分期、安装点、贴图和通行证据。

## 2026-12-28 · 圆楼结构复核

SEA-SCENE-ORF7-ASSEMBLY v017 关联圆楼源件 v003，延续 96 段圆周和二十层水下外观。复用原图集色样，调整玻璃材质，分离外窗、受力构件与五块修复区网格。详见[结构、贴图与实机证据](../../development/2026-12-28_round_home_structure.md)。

<a id="coastal-reef-reuse"></a>

## 2026-12-28 · 近海四区复用阳光房海底生态

[植被标准](../../standards/植被视效制作规范.md#coastal-reef-reuse) · [四区实测](../../development/2026-12-28_coastal_reef_reuse.md)

```ledger-update
{
  "feature_id": "SEA-ASSET",
  "from_status": "partial",
  "status": "partial",
  "verification": [
    "submerged-city",
    "visual-submerged-city",
    "sunroom-ambience",
    "sunroom-underwater",
    "offshore-grid",
    "dive-maps"
  ],
  "code_paths": [
    "godot/src/diving/submerged_city_gardens.gd",
    "godot/src/diving/submerged_city_region.gd",
    "godot/src/diving/outer_reef_landscape.gd",
    "godot/src/diving/seaweed_patch.gd",
    "godot/tools/review_city_levels.gd"
  ]
}
```

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R122 | 直接引用阳光房三份礁群与草甸模型、海草三套图集及对应着色器。实机逐批核对网格引用、图集、三档海草 LOD 和水位参数。没有新增模型与纹理。 |

<a id="subsea-damage"></a>
## 2026-12-29 · 独立海底关卡建筑破损

[逐栋验收规范](../../standards/海底建筑破损验收规范.md) · [工具验证](../../development/2026-12-29_underwater_workflow.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R123 | 已建立按实例登记、分别量算结构和玻璃的表格及校验工具，覆盖边界、漏项和原本无玻璃等情况。四区已预列候选。历史楼房尚未按新标准逐栋量算、改模或签收，造型、支承、碰撞、三档与水下实拍须随实际关卡复验。 |

<a id="reef-spacing"></a>

## 2026-12-29 · 海草与珊瑚分片留白

[植被规范](../../standards/植被视效制作规范.md#reef-spacing) · [四区实测](../../development/2026-12-29_garden_spacing.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R124 | 保留阳光房原模型与材质，调整四区装配及落点。检查三档冠幅、草叶最大伸展和同高度群落，实窗复核实例数量与间隙。 |

<a id="road-collapse"></a>

## 2026-12-30 · 近海断路与斜搭废墟

[制作与验收](../../standards/海底场景制作流程.md#road-collapse) · [实测记录](../../development/2026-12-30_road_falls.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R125 | 五件原路与码头升至 v003，增加三款外围街段。沿用原色板和光雾。8 件源、24 档模型、固定碰撞和支承检查通过。原有参考授权待复核。 |

<a id="road-shallows"></a>

## 2026-12-30 · 道路浅沉降与支承

[制作与验收](../../standards/海底场景制作流程.md#road-collapse) · [四区实测](../../development/2026-12-30_road_shallows.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R126 | 8 件原组件升至 v004。14 组造型、三档模型和固定碰撞抽测 112 组端部支承。S1 前街单侧收回 0.60 米避让桥墩。保留原有授权待复核状态。 |

<a id="road-debris"></a>

## 2026-12-30 · 海底残块分组与留白

[制作与验收](../../standards/海底场景制作流程.md#debris) · [四区复核](../../development/2026-12-30_road_debris.md)

| 条款 | 实施与核验 |
|---|---|
| SEA-ASSET-R127 | 四区 v004 道路源布局中，21 处有 1 块额外残块，41 处有 3 块。三档投影合计占比 12.40%–18.46%。已加入数量、占地与路心留白检查，未改运行资产。 |

## 2026-12-30 · 近海建筑 v005

[SEA-ASSET-R123 执行记录](../../development/2026-12-30_city_polish.md) 记录 17 款建筑和 468 处组件实例，更新三档几何与固定碰撞。五向投影抽样在目标范围内，重复实例按组件引用。精确逐面净面积和逐栋支承仍待签收。

## 2026-12-30 · 近海建筑 v006 正式生态复用

[四区验收记录](../../development/2026-12-30_coastal_native.md) 更新 17 款建筑的近中景，清除随楼导出的简化叶片和叠盘，撤销随机墙贴。八处台面复用阳光房海草和草甸。保留三档分级、原碰撞和关卡布局。
