# 潮汐小筑 · 2026-12-21

[建造规则](../features/building/spec.md) · [建造账本](../features/building/ledger.md) · [家园资产索引](../generated/home_assets.md) · [场景主账本](../../assets/registry/ledgers/scenes.json)

## 在制造区造一栋独居海屋

按 K 打开「潮汐小筑图纸」。从原有制造区接出引桥，十期依次确认。先铺 35 × 25 米的海上平台，安排东西各 24 畦和四个补水桶。然后立墙、留门窗、建左梯和二楼楼板、围卧室、接右梯和天台，最后添置家具。全程需要 1,727 木材、96 泥土，仍受旅程解锁、体力与占用限制。

- 一楼在 15 × 10 米的室内留出两开间相通的大客厅，右侧是独立厨房。二楼靠窗只有一张床，书房和种花区各占一侧。临海长廊可以坐下休息。右梯接三块平台组成的观景天台，另四块屋顶拼成完整的双坡茅顶。
- 「建造」放置承重、围护、楼梯及种植地格。「设施」里选家具、灯饰、花木、水电与工具。设施按实际占地选位置、转向和搬移，仍须落在合法支撑面上。新窗帘随图纸的外窗装配。花箱复用珊瑚花盛放阶段与白雏菊，枝条沿根部响应世界风。两侧种植池复用树工坊的樟树与枫树，叶片由 PlantWindRuntime 驱动。
- 靠近设施按 E。客厅沙发能坐，船灯与窗帘可切换。厨房用一份蔬菜煮汤，最多恢复 20 点体力。主动在二楼睡觉会从床边醒来。接通天台太阳能板后，早上 6 点至傍晚 6 点前可用 30 米内的海水净化器补满浇水壶。当前没有储电或跨夜供电。
- 门前的油漆桶提供原色与六种漆色。点击色卡或按 1 至 7，再点墙板、门套、屋面、木台、梁柱、楼梯或栏杆。按 1 再点选恢复原色，右键或 Esc 收起。存档按构件编号保存漆色与开关状态。
- 已经搭到第六期及以后的旧庄园继续原图纸，避免重排玩家已建的房子。新档以及只建到双园的旧档按新图纸继续。同一存档沿用一处庄园锚点。主场景已有节点的手摆位置保持不变。

## 资产交接

共七件可搬移设施、四件立面和窗帘、四个屋面模块。每项的编号可打开制作清单。结构装饰沿用 5 米构件的承重、碰撞和门洞。可搬设施自带独立碰撞与互动范围。资产使用项目色板，参考图未作为贴图导入。立面系列的参考授权保留待复核状态，运行验证只说明项目内接入结果。

[立面母文件](../../art_source/scenes/cottage_facade/v001/cottage_facade.blend) · [家具母文件](../../art_source/scenes/cottage_furnishings/v001/cottage_furnishings.blend) · [设施规格](../../godot/assets/data/cottage_kit.json)

| 资产 | 编号与清单 | Blender 源件 | 导出 | Godot |
|---|---|---|---|---|
| 亚麻单人床 | [SEA-KIT-COTTAGE-BED](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_bed/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_bed/cottage_bed.blend) | [GLB](../../godot/assets/models/building_kit/cottage_bed/cottage_bed.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_bed.tscn) |
| 藤编沙发 | [SEA-KIT-COTTAGE-SOFA](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_sofa/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_sofa/cottage_sofa.blend) | [GLB](../../godot/assets/models/building_kit/cottage_sofa/cottage_sofa.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_sofa.tscn) |
| 海盐厨房 | [SEA-KIT-COTTAGE-KITCHEN](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_kitchen/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_kitchen/cottage_kitchen.blend) | [GLB](../../godot/assets/models/building_kit/cottage_kitchen/cottage_kitchen.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_kitchen.tscn) |
| 老船灯 | [SEA-KIT-COTTAGE-LANTERN](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_lantern/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_lantern/cottage_lantern.blend) | [GLB](../../godot/assets/models/building_kit/cottage_lantern/cottage_lantern.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_lantern.tscn) |
| 太阳能板 | [SEA-KIT-COTTAGE-SOLAR](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_solar/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_solar/cottage_solar.blend) | [GLB](../../godot/assets/models/building_kit/cottage_solar/cottage_solar.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_solar.tscn) |
| 海水净化器 | [SEA-KIT-COTTAGE-PURIFIER](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_purifier/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_purifier/cottage_purifier.blend) | [GLB](../../godot/assets/models/building_kit/cottage_purifier/cottage_purifier.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_purifier.tscn) |
| 海岛油漆桶 | [SEA-KIT-COTTAGE-PAINT](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_paint/asset_manifest.json) | [v001](../../art_source/scenes/cottage_furnishings/v001/component_packages/cottage_paint/cottage_paint.blend) | [GLB](../../godot/assets/models/building_kit/cottage_paint/cottage_paint.glb) | [预制件](../../godot/scenes/buildables/kit/cottage_paint.tscn) |
| 海沫百叶花窗 | [SEA-SCENE-COAST-WINDOW](../../art_source/scenes/cottage_facade/v001/components/window/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/window/window.blend) | [GLB](../../godot/assets/models/cottage_facade/window.glb) | [预制件](../../godot/scenes/components/cottage_facade/window.tscn) |
| 珊瑚法式门套 | [SEA-SCENE-COAST-DOOR](../../art_source/scenes/cottage_facade/v001/components/door/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/door/door.blend) | [GLB](../../godot/assets/models/cottage_facade/door.glb) | [预制件](../../godot/scenes/components/cottage_facade/door.tscn) |
| 海松石竖板墙 | [SEA-SCENE-COAST-WALL](../../art_source/scenes/cottage_facade/v001/components/wall/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/wall/wall.blend) | [GLB](../../godot/assets/models/cottage_facade/wall.glb) | [预制件](../../godot/scenes/components/cottage_facade/wall.tscn) |
| 奶油绑带双层帘 | [SEA-SCENE-COAST-DRAPERY](../../art_source/scenes/cottage_facade/v001/components/drapery/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/drapery/drapery.blend) | [GLB](../../godot/assets/models/cottage_facade/drapery.glb) | [预制件](../../godot/scenes/components/cottage_facade/drapery.tscn) |
| 麦浪茅顶 · 前左 | [SEA-SCENE-COAST-THATCH-SW](../../art_source/scenes/cottage_facade/v001/components/thatch_sw/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/thatch_sw/thatch_sw.blend) | [GLB](../../godot/assets/models/cottage_facade/thatch_sw.glb) | [预制件](../../godot/scenes/components/cottage_facade/thatch_sw.tscn) |
| 麦浪茅顶 · 前右 | [SEA-SCENE-COAST-THATCH-SE](../../art_source/scenes/cottage_facade/v001/components/thatch_se/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/thatch_se/thatch_se.blend) | [GLB](../../godot/assets/models/cottage_facade/thatch_se.glb) | [预制件](../../godot/scenes/components/cottage_facade/thatch_se.tscn) |
| 麦浪茅顶 · 后左 | [SEA-SCENE-COAST-THATCH-NW](../../art_source/scenes/cottage_facade/v001/components/thatch_nw/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/thatch_nw/thatch_nw.blend) | [GLB](../../godot/assets/models/cottage_facade/thatch_nw.glb) | [预制件](../../godot/scenes/components/cottage_facade/thatch_nw.tscn) |
| 麦浪茅顶 · 后右 | [SEA-SCENE-COAST-THATCH-NE](../../art_source/scenes/cottage_facade/v001/components/thatch_ne/asset_manifest.json) | [v001](../../art_source/scenes/cottage_facade/v001/components/thatch_ne/thatch_ne.blend) | [GLB](../../godot/assets/models/cottage_facade/thatch_ne.glb) | [预制件](../../godot/scenes/components/cottage_facade/thatch_ne.tscn) |

## 验收依据

使用 Godot 4.7.2 项目验证器的独立工程和用户目录，禁用自动存档。验证副本采用 APFS 克隆，关闭副本的磁盘着色器缓存。证据在工作区相邻的 sea-work/verification/<批次>/ 下，各项保留运行日志和 report.json。

| 批次 | 通过项目 |
|---|---|
| 20261221-142426-tide-sleep-dc0842 | asset-import 及 building-estate，确认导入、过夜和床边恢复 |
| 20261221-142959-tide-final-2dfbb8 | building-construction 2366、building-ui-unified 99、keyboard-building 52、building-5m-rules 453、building-5m-experience 637、building-save-compat 39、building-integration 48 |
| 20261221-143148-tide-flowers-89a57a | 合并窗下花簇后，building-estate 176 项通过 |
| 20261221-143628-tide-glass-d1f5e1 | 最终玻璃版 building-estate 178、building-interior 38、building-kit 262、building-life 53，均通过 |
| 20261221-143623-tide-film-b-edc1a6 | visual-estate 163 项通过，录制 2,564 帧。建造 42.50 秒，入住 64.33 秒，两段均完整解码，无丢帧 |

首轮接线时脚本未齐，早期试录也遇到同名函数和超时。首次交互测试抢在施工动画前，随后补测了施工完成的状态。带独立花瓣的窗户曾延迟完工，导致潮汐小筑早期回归中的拉帘与还原两项失败。现按每簇一个共享网格装配。第一版实录发现玻璃遮挡海景，改用低透明度的独立窗玻璃，再核对实际帘布显隐和保存。门框、墙端及横竖窗框保留前次的错面修复。

录制入口为 godot/tools/record_estate.gd。过程在独立主场景按键、点击手册、扣料、逐期施工，再播种与浇水。演示补给物料和体力、加速作物成熟，镜头间重新定位演员并切换时段。两段楼梯与二楼长廊由角色移动控制器行走。换色通过真实按钮和鼠标射线选取墙面，设施调用游戏内互动。视频为无声的 1600 × 900、24 帧实机画面。

## 查看结果

- 建造录像保存在工作区 sea-work/TideCottage/build.mp4，入住录像保存在 sea-work/TideCottage/home.mp4。
- 入住短片约第 12 秒分区上漆，第 21 秒切换船灯，第 26 秒从室内拉帘，第 35 秒进入卧室，第 51 秒展示太阳能和净水设备，最后从天台看日落。
- 家园索引校验通过，覆盖 152 件资产及 290 个运行路径。原主场景文件散列未变。全项目同步检查另报 QUICKTOOLS 的 BUILD、DEMOLISH、FISH 和 DIVE 四个图标源文件与账本摘要不符。未改动这些图标或代其更新哈希。
