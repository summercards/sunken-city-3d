# 小镇建筑05外凸单段与工整结构

更新 [场景制作技能](../../.agents/skills/sea-scene-component-authoring/SKILL.md) 与 [SEA-ASSET-R06](../features/asset/spec.md)。工整体量允许保持上下等宽及横平竖直。卡通外凸边只在选取的外露棱做单段；功能直角和拼缝按设计校对。

[合体 Blender 母版](../../art_source/scenes/water_building_005/v002/water_building_005_v002.blend) · [水上独立源](../../art_source/scenes/water_building_005/v002/component_packages/above_water/water_building_005_above_water.blend) · [水下独立源](../../art_source/scenes/water_building_005/v002/component_packages/underwater/water_building_005_underwater.blend)

水上重做铺面、楼梯、墙体边线、门窗和固定陈设。平台外圈单段外凸，内部 197 块方边砖保持 Z=2.00 顶面与 1 厘米名义拼缝。水下沿用 v004 工整连续实体以及五层楼板、大块斜断面。三份源保留同一 Z=0 装配接口，总成时间线 216 帧、24 fps。

重开三份 Blender 文件后查逐面色板、铺面几何、外凸斜面、门洞、水下整体连通性、五个楼板标高和三个水线承托点。合体和独立源的几何统计一致。水上为 82 个网格、195376 个三角面；水下为 2 个网格、4122 个三角面。另以同机位渲染旧版及新版铺面，查内外边的轮廓及连续性。正式 Godot 接入与色板转换待验。
