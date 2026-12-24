# 2026-12-22 · 阳光房海底直径 600 米城市规划扩展与邻近色建筑配色

[主文档](../../GDD_V1.0.md) · [潜水条款](../features/dive/spec.md#sunroom-seabed-600m) · [潜水账本](../features/dive/ledger.md#sunroom-seabed-600m-ledger) · [资产条款](../features/asset/spec.md#sunroom-seabed-600m-asset)

## 1. 海图与规则对齐（直径 600 m = 半径 300 m）

- 对照总海域分区海图（docs/features/dive/ocean_regions.md），中心家园圈 H 阳光小屋 的规划范围为离阳光小屋中心参考点 0–300 米（直径 600 米），外沿与 N1 / NE1 / E1 / SE1 / S1 / SW1 / W1 / NW1 八个第一环扇区在 r=300m 无缝相接；海面现有的水上商店、霓虹花园、隧道楼层 01/03、水上建筑 001/005、热带花房等设施均分布在该 600 米直径圆域内。
- godot/src/diving/dive_grid.gd：将 REGIONS.home_seabed 扩为覆盖 [-300, 300] × [-300, 300] 的 Rect2i(-3, -3, 12, 12)，resolve() 对离中心半径 <= 300.0 米全域返回世界 1:1 对齐的 home_seabed 路由，消除原内圈未配置空白带。
- godot/scenes/underwater/sunroom_region.tscn 与 godot/src/diving/sunroom_region.gd：city_bounds 扩为 Rect2(-300, -300, 600, 600)；水深采用径向加深契约——内城保留 viewer_min_y = -18.412558（水深 120.0m）街面基准与往返耗氧预算，外圈 r = 125..298m 随海床斜坡平滑加深至 outer_viewer_min_y = -48.412558（可游水深 150.0m），外圈海床与深谷废墟延伸至 -62.0m（水深 163.6m）。

## 2. 建筑邻近色统一配色与低反差明度调整

- 原 art_source/tideward/atlas.py 将非墙面图块转为偏暖灰阶（含 #f6ebce 亮白与 #39413e / #293f41 深炭黑），与冷蓝墙面色相割裂且深浅跳变过重；同时 tideward.gdshader 对非混凝土图块叠加了 0.86 的顶点接触遮蔽。
- 本次将 atlas.py 全部 64 格建筑构件（保留 57–59 三格珊瑚点缀色）重调为海雾蓝—粉岩蓝—浅海青邻近色系（墙面 RGB 落在 (145..159, 175..185, 188..199)，窗台压顶柔亮至 #b4cedc，窗框百叶深部收敛在 #7292a7..#7d9eb3，压平极端黑白反差）；weather.py 接触底亮由 0.32 提至 0.58，tideward.gdshader 顶点遮蔽权重收敛至 0.18 / 0.22 / 0.30，由水下折射日光、投影焦散与水深雾自然塑造体积。

## 3. 12 款扩展变体模组与直径 600 米城市规划

- 在保留内城 ExistingModels/SunkenCity 全部 423 处既有实例、39 处手摆变换、27 栋可进入室内及 20 件收藏品 / 12 处物资点不动的前提下，于 art_source/tideward/variants.py 新增 v0..v11 共 12 款 Blender 模组（Tideward.blend 统一打包导出 GLB 与 godot/scenes/underwater/tideward/v0..v11.tscn）：
  - 错层与居住变体：v0 庭院别墅（10.6m）、v1 骑楼连廊排屋（15.2m）、v2 五层退台公寓（24.6m，衔接内城高塔与中圈低层天际线）；
  - 公共留白与阶梯护岸：v3 街心敞亭广场（8.2m）、v10 四级沉降石阶护岸；
  - 跨谷高架桥系：v4 双柱门架高架标准跨（28m 跨、22m 高）、v11 高架枢纽墩台、v5 外圈断落坍塌高架跨；
  - 外圈沉降倾斜与坍塌废墟：v6 沉降倾斜四层公寓、v7 斜向半坍塌错层楼、v8 叠合倒塌大厅、v9 深海淤埋残垣基址。
- godot/scenes/underwater/sunroom_region/outer_city_layout.tscn（ExistingModels/OuterCity，273 处实例，接入 RegionCollision 精确三角网格碰撞）按城市规划由内向外组织：
  1. 内城外沿过渡街坊与顺坡环射街道网：紧贴内城四侧布置退台与排屋打破方框边界，两条顺地形坡度贴合的环形林荫道与八条放射街巷串联街坊；
  2. 五条连续弧长跨谷高架桥线：东海湾、北岸海沟、西南跨礁、西岸观景、东南环湾五条高架线带深谷下部承台桥墩，在外圈深谷边缘自然断裂坍塌并散落倾覆电车与碎石；
  3. 五处留白公共广场与海草礁坪空地：东北潮汐大广场、西侧海草阶梯公园、南岸滨海开阔地、西北珊瑚礁坪空地、东南观海阶梯坪，留出开阔水下视线；
  4. 外圈沉降倾斜带与深海坍塌带（r=180..290m）：建筑密度向外递减，顺海底坡向倾斜、半坍塌，至 -56..-62m 最外圈过渡为叠合倒塌废墟与残垣基址。

## 4. 全域珊瑚、巨藻、海草与鱼群景观扩展

- godot/src/diving/outer_reef_landscape.gd + godot/assets/baked/outer_reef_landscape.json：按 64m 空间分块以 MultiMeshInstance3D 铺设外圈珊瑚礁架 616 处、海扇/管海绵/发光水母 586 处、海床草甸 1,714 处（共 2,916 处）。
- seaweed_layout.tscn：新增 10 丛 21–31m 外圈宽叶巨藻林、6 处外圈海草草甸与 4 处海苔斑块（全图合计 61 丛）。
- fish_paths.tscn：新增 12 条外圈高架、公园与深谷巡游鱼群路线（全图合计 58 条路线、551 群、5,298 尾观赏鱼，覆盖全部 17 个鱼种）。

## 5. 运行验证记录（真实渲染、预期故障、未执行项与退出码）

全部通过 scripts/run_verification.py 在工程外 sea-work/verification/ 隔离用户数据执行：

| 验证批次 | 检查项 | 类型 | 结果与退出码 |
|---|---|---|---|
| 20261222-142054-sunroom-600-batchA2-1cb42a | offshore-grid | 逻辑契约（710 项） | PASS，exit=0 |
| 20261222-142118-sunroom-600-batchB-d30f2e | visual-sunroom-underwater、visual-sunroom-seaweed-layout、visual-tideward、seabed-materials | Metal Forward+ 真实渲染与采集契约 | PASS，全部 exit=0 |
| 20261222-143109-sunroom-600-batchB2-898454 | sunroom-underwater、dive-maps、underwater-experience、visual-underwater-experience、visual-diver-touch、home-seabed-keepsakes、dive-pickup-spacing | 逻辑与 Metal Forward+ 真实渲染（含全 20 件收藏品与补给耗氧往返） | PASS，全部 exit=0 |
| 20261222-145343-sunroom-600-final2-657cf1 | sunroom-ambience（939 项）、sunroom-collision（精确碰撞抽样与下界） | 终版布局下的生态与物理碰撞契约 | PASS，全部 exit=0 |
| 20261222-145408-sunroom-600-final3-cf17eb | visual-sunroom-600m | Metal Forward+ 真实渲染：2048² 正交顶视图、8 张分区实拍与 792 帧实机漫游/外圈深潜游泳录制 | PASS，exit=0 |

- 真实渲染产物与验收视频（工程外 /Users/zyq/work/sea-work/sunroom-600-20261222/）：
  - 实机 2048×2048 正交顶视图：sunroom_600m_ortho_topdown.png
  - 城市规划与海面 1:1 对应总平面顶视图：sunroom_600m_plan_topdown.png
  - 分区实拍图：capture/still_01_palette_harmony.jpg 至 still_08_deep_kelp_ruins.jpg
  - 实机验收视频：sunroom_600m_acceptance.mp4（H.264 yuv420p，1280×720，24 fps，792 帧 / 33.0 秒，已解码 video_review_sheet.jpg 逐镜回看确认）
- 预期故障 / 工作区既有未提交项：check_feature_contracts.py 报告的 4 条 SEA-UI-QUICKTOOLS-* 源哈希漂移属工作区在本任务前已存在的 ui 未提交改动，按协作约定不跨功能代刷哈希掩盖；本功能涉及的 SEA-SCENE-SUNROOM-UNDERWATER-REGION 与全部水下运行资源哈希均为 0 漂移。
- 未执行项：未在低端集显设备上做实时帧率基准测试，未覆盖全海域 28 张外海白盒的连续长航程手操联调。
