# 废墟楼栋底座模块 v001

- 参考图：用户本轮附件（建筑概念图），按图中标注测量并记录为宽约 18.0m、进深约 22.0m、可见总高约 24.0m、五层错落体量；门框比例约 3.1m × 1.8m，层间基准 5.1m。
- Blender 源：`art_source/scenes/ruined_floor_building/v001/ruined_floor_building_v001.blend`。
- 组件计划：`art_source/scenes/ruined_floor_building/v001/component_plan.json`。
- 预览：`sea-work/ruined_floor_building_v001/ruined_floor_building_front.png`。
- 实例追溯：`sea-work/ruined_floor_building_v001/component_instances.json`。
- 资产 ID：`SEA-SCENE-RFB-001`（待总索引正式登记）。

## 制作内容

通过 Blender MCP 在运行中的 Blender 会话直接完成建模：四层错落主楼体、屋顶小体量、破损错层板块、门框与六级入口台阶、梯形倾向的窗体/窗框、空调外机、屋顶水箱、天线、青绿色水平色带、藤蔓、叶簇、碎石和独立水下底座。建筑、设施、植物、展示环境分集合；建立了实体倒角、SF-B 形体收分及独立材质角色。

## 证据

- Blender MCP 服务已确认监听 `127.0.0.1:9876`。
- 动手前保存副本：`sea-work/ruined_floor_building_v001/pre_model_backup.blend`。
- MCP 执行成功，保存源文件并渲染 768×768 前视图；活动场景探针复核 `119` 个对象、`225` 个网格、`12` 个材质，源路径指向上述 v001 文件。
- 当前只完成 Blender 源级视觉制作。Godot GLB、PackedScene、碰撞、通路、泊位、导航、运行验证、商业授权和最终美术验收均保持 pending。

## 备注

参考图是二维概念图，进深和不可见背面只能按标注、透视和海上底座模块职责做合理推定；这些测量值写入计划作为制作基准，不作为用户手动摆位的运行时硬坐标。
