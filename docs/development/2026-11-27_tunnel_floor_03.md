# 隧道楼层区03

归 SEA-ASSET-R107 与 SEA-WORLD-R63，资产 ID 为 `SEA-SCENE-TFL3-ASSEMBLY`。按用户提供的主透视、四立面和分层平面制作海上小镇的独立建筑。街层设商铺和备餐空间，楼上设起居和卫浴，屋顶设遮阳露台和水塔。临水平台使用错缝实体砌石，外梯、方柱栏杆、条纹雨棚和门窗按各自组件制作。

## 制作范围

- 公共暖木色板通过 `PaletteUV` 表现奶油灰墙、陶红屋面、青绿外梯及各材质的邻近色。方柱和墙体采用轻微收分，篷和挂件沿参考做局部倾斜。
- 盆栽和垂藤作为独立对象。由游戏散布的草、海水网格及室内灯饰省略。
- 临水平台及码头踏面高出局部水线 0.3 米。木码头组件保存上岸点、停船位与靠泊区候选标记。实体通行、船岸交接和正式 Main 摆位待 Godot 装配实测。[海上建筑与设施交互规范](../standards/海上建筑与设施交互规范.md)

## Blender 源与落装

在运行中的 Blender 内通过 MCP 制作并保存 v001。文件保存了完工总装、首层商铺剖视和二层住宅剖视三个场景。`construction` 从第 1 帧到第 217 帧，24 fps，共 9 秒。打开完工总装场景时默认停在第 217 帧。从第 1 帧播放，各实例由完工位置上方错峰下落。[Blender 母版](../../art_source/scenes/tunnel_floor_03/v001/tunnel_floor_03_v001.blend) · [组件计划](../../art_source/scenes/tunnel_floor_03/v001/component_plan.json) · [实例清单](../../art_source/scenes/tunnel_floor_03/v001/component_instances.json)

| Blender 验收 | 实测结果 |
|---|---|
| 母版重开 | 18,209 项，0 项失败。覆盖 43 个母版、496 个实例、组件原点、材质、5,466 个 PaletteUV 面以及分层剖视。 |
| 逐件重开与交换导出 | 43 个组件源重开，43 个 GLB 无内嵌贴图。完工总装 893,180 三角面。 |
| `construction` 落装 | 第 1、55、109、163、217 帧分别有 0、268、359、418、496 件到位。重开逐件核对水平位置、旋转和最终落地位姿。 |
| SF-B 形体 | 0 项超限，主体专项、接缝申报和轮廓面数占比三项跳过。检查器 33 条反例及 1 条正例符合预期。 |

源级证据和逐件交换文件保存在工程外。商业参考授权待核验。Godot 运行状态为 `pending_godot_import`。[母版重开报告](/Users/zyq/work/sea-work/tunnel_floor_03/v001/qa/source_verification.json) · [组件与动画报告](/Users/zyq/work/sea-work/tunnel_floor_03/v001/blender_validation.json) · [形体报告](/Users/zyq/work/sea-work/tunnel_floor_03/v001/form.log) · [交换文件](/Users/zyq/work/sea-work/tunnel_floor_03/v001/exchange)

实渲覆盖外景、商铺和住宅剖视、屋顶、立面细节及第 107 帧落装。落装短片每 3 帧取样一次。[外景](/Users/zyq/work/sea-work/tunnel_floor_03/v001/01_exterior.png) · [商铺剖视](/Users/zyq/work/sea-work/tunnel_floor_03/v001/02_shop_cutaway.png) · [住宅剖视](/Users/zyq/work/sea-work/tunnel_floor_03/v001/03_home_cutaway.png) · [屋顶](/Users/zyq/work/sea-work/tunnel_floor_03/v001/04_rooftop.png) · [立面细节](/Users/zyq/work/sea-work/tunnel_floor_03/v001/05_facade_detail.png) · [落装短片](/Users/zyq/work/sea-work/tunnel_floor_03/v001/construction.mp4)

## 账本校验

场景分账本和来源索引增加 44 条记录，含总成和 43 个组件。全库同步和普通检查均退出 1，分别报告 617 和 618 项。普通检查逐条对照制作前基线，新增 0 项。[总成清单](../../art_source/scenes/tunnel_floor_03/v001/asset_manifest.json) · [同步日志](/Users/zyq/work/sea-work/tunnel_floor_03/v001/contracts_sync.log) · [全库检查日志](/Users/zyq/work/sea-work/tunnel_floor_03/v001/contracts_check.log)
