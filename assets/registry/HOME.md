# 家园资产制作、装配与登记

[设计总览](../../docs/systems/ranch.md) · [逐件索引](../../docs/generated/home_assets.md) · [路由](ledger_index.json) · [生产条款](../../docs/features/asset/spec.md) · [生产账本](../../docs/features/asset/ledger.md)

## 从画面找到文件

例如要改小浪的家，先在逐件索引查 `SEA-SCENE-ORF2-COOP`。点编号看来源清单，点「源」找 v004 独立 Blender 文件，点「打开」找实际预制体。缩放、跟随屋顶和飞行动画去看 [rooftop_pet_view.gd](../../godot/src/facilities/rooftop_pet_view.gd)。领养和搬家条件查 [SEA-RANCH](../../docs/features/ranch/spec.md)。这样可以只改小浪的动作，保持楼顶原装配不变。

| 要改的内容 | 源与域 | 装配、复用和验收边界 |
|---|---|---|
| 木屋与出发点 | [场景账本](ledgers/scenes.json) 的 SEA-REF-FACILITY-SOLAR-CABIN、SEA-SCENE-SBR-ASSEMBLY、SEA-REF-FACILITY-SALVAGE-STATION | 木屋交互根与外观共享实例表。渔场在打捞台原址升级。不要重复放一座或搬动泊位 |
| 菜箱、培养土、房屋 | SEA-FARM-SOIL-CELL、SEA-FARM-CULTIVATION-DECK、SEA-KIT 系列 | [旧套件](../../godot/assets/data/building_kit.json)和[五米套件](../../godot/assets/data/building_kit_5m.json)合计 33 条有编号的构件源。保留旧档承接件。新品种和新配方是否显示由旅程决定，菜单项数不能用源数量代替 |
| 六种作物 | [作物账本](ledgers/crops.json) 与[品种定义](../../godot/assets/data/crops.json) | 三种菜各有四个阶段 GLB，三种花各有独立预制体，共用花卉绘制脚本。检查播种、幼苗、抽叶、成熟和收获手持。种价与生长天数只改品种定义 |
| 水边鱼池 | SEA-FISHERY-ASSEMBLY 和 12 件独立组件 | v001 原始源、优化副本、GLB、包装场景分开。围网与岸坪由设施总成承担空间职责，装饰鱼不计入库存 |
| 破损、修好与总装 | [v014 总成清单](../../art_source/scenes/ocean_rooftop_farm/v014/asset_manifest.json) 和 [实例表](../../art_source/scenes/ocean_rooftop_farm/v014/component_instances.json) | SEA-SCENE-ORF7-ASSEMBLY 与 59 个源组件。相同组件的多次摆放、破损与完好切换沿用来源。八处修复与总装后复核通行、落装和切档 |
| 树、梯、檐下和猫 | [程序源清单](manifests/home) 中的 GROVE 系列 | 树从砖下旧土发芽。枝干由 grove_geometry 生成，叶片复用 grove_foliage 着色器。木梯和避风台的结构与行走归 GROVE-DECK，栏上花藤归 TRELLIS，汤桌与晾布归 PORCH。树干阻挡和切档由 grove_view 管理 |
| 鸟屋、小浪与野鸟 | [鸟屋单件](../../art_source/scenes/ocean_rooftop_farm/v004/component_packages/coop/asset_manifest.json) · [导出记录](../../art_source/scenes/ocean_rooftop_farm/v004/export/v004/export_manifest.json) | 鸟屋 v004 的 48 三角面模型沿用 ORF2 编号和原 v002、v003 历史。楼顶原有环境鸥群、树上野鸟、宠物分别装配。白海鸟用 SEABIRDS，燕子和金雀用 COLONY。复用 [bird.gd](../../godot/src/ambient/bird.gd)，动物无生产和通行职责 |
| 小满与海虫 | [角色账本](ledgers/characters.json) 的 SEA-CHAR-NPC-XIAOMAN 和 SEA-CHAR-SEA-WORM-001 | 小满是 GARDENER 外观配置，复用 NPC-ACTOR 与 NPC-ACCESSORIES，保留常驻交互。海虫有独立预制体及 15 节蒙皮，按表面朝向爬行，拾取取虫身中段。物品数量归背包 |
| 家书与经营 | [界面账本](ledgers/ui.json) 的 UI-HOME 系列、UI-NOTEBOOK-001、UI-HUD-CORNERS-001 | 插画、信页、现场操作页各有来源。沿用项目的纸张、图标、字体、按钮和对话。食材数量从背包查询，界面不写进度。覆盖键鼠、取消、重复点击、读档收起 |
| 节庆 | FEAST-TABLE、FEAST-MENU、FEAST-GARLANDS、SUMMER-JELLIES、WINTER-BEACONS | 桌、菜、挂饰按季节与筹备阶段变化。夏夜水母、冬季引航浮标独立。水面仅采样波高与坡度，不额外造水、阻挡或可打捞物。宴客复用角色形象，不重复生成交易入口 |

## 如何维护

1. **先分清资产和玩法。** 源资产按 [ledger_index](ledger_index.json) 路由进域账本。一个 AssetID 一条主记录，保留 domain、category、category_label、版本、来源、授权、使用方及证据。物品售价、作物数值、成长和日历留在各玩法目录。关卡摆放、控制器、共用着色器、参数材质和烘焙表不因多处使用再发一套编号。
2. **模型与程序源分别登记。** 独立模型留存原始源、优化副本、导出记录、稳定预制体与碰撞责任。按[场景组件分类](SCENE_COMPONENTS.md)和[水层规则](../../docs/standards/水层分类与空间职责.md)核对。程序源将实际脚本作为 source，清单记录依赖和复用编号。树的五段成长、菜品的不同摆法和同一群动物的数量变化都不重复登记。脚本换版同时更新主行、清单和来源索引。
3. **对齐运行路径。** 在[运行清单](runtime_resource_inventory.json)核准路径、字节数、SHA-256 和实际消费者。共用文件保留原 asset_id，shared_asset_ids 枚举所有主记录。清单 asset_ledger 必须回到域账本及原编号。先对照旧源和测试副本，发现字节差异时查明原因，不能从工作区批量接受新指纹。
4. **保护手摆。** [main.tscn](../../godot/scenes/main.tscn) 的手摆变换优先。局部新增物跟随现有根。楼梯验双向通行、旧档护栏、猫窝净空和船体避让，不能凭装饰位置自动增设泊位。见[设施规范](../../docs/standards/海上建筑与设施交互规范.md)和[位置台账](../../docs/features/world/placed_positions.md)。
5. **验收后再更新记录。** 按改动选择本页对应专项，记录逻辑、真实渲染、退出码与未测项。场景分类变更同步建筑视图。用下列命令刷新与复核，两个同步命令都不会批准素材或接受哈希漂移。

```sh
python3 scripts/check_home_assets.py --sync
python3 scripts/check_home_assets.py
python3 scripts/check_feature_contracts.py --sync
python3 scripts/check_feature_contracts.py
python3 scripts/check_architecture.py
python3 scripts/check_placed_positions.py
```

## 查阅范围和授权

逐件索引覆盖家园直接使用的主要场景、建造目录、作物、独立程序表现及鸟屋、环境鸥群。共享的 NPC 基础骨架、通用 UI、字体、天气、音乐等按原域和依赖继续查阅。索引不重复收录全部传递依赖，也不作为发行许可。楼体、渔场、鸟屋、木屋参考权利及早期复用资源保留原审查状态。新登记程序源的授权核对单列待审。验收详见[家园复核记录](../../docs/development/2026-12-20_home_review.md)。
