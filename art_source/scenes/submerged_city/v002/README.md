# 四向近海 · v002

本版在 v001 街区基础上深化建筑、植物与珊瑚，保持 1 米单位长度。母版 submerged_city.blend 的 W1、S1、E1、N1 四个场景使用同一套底中心原点的组件，Master 存放组件库。组件和母版是可链接的 Blender 库文件，打开后从场景选择器选区。独立浏览请使用交付目录的 city-preview.blend，默认打开 W1，内嵌色板。

## 源件与导出

- production_plan.json 保存参考图摘要、用色、尺度假设和分件预算。参考图的商业授权复核仍待完成。组件按 shared 和四区分包。component_plan.json 补充实测面数、包围盒、碰撞、实际倒角分级等信息。thickness_m 为最接近 0.18 m 的承重盒截面，其他截面和装饰薄条见各区脚本。
- component_instances.json 同时记录 Blender 与 Godot 的变换。沙床为局部零高程，Godot 关卡扣除各区水深。原点调整对实例和碰撞同步补偿。
- components 是近景独立包。export/v002/submerged_city_optimized_v002.blend 保存中、远景两个场景。GLB 位于 godot/assets/models/submerged_city，近景沿用原名，中远景分别以 _lod1、_lod2 结尾。源件分离自发光岛，运行时按 PaletteUV 识别四种材质以共享一个渲染表面。
- 完整工程中用 Blender 5.3 后台运行 build.py 可重建所有模型与场景，写入当前版本的 Godot 文件。计划已冻结，只有更新参考图或预算时才需重新运行 plan.py，届时需要 v001 与参考图。audit.py 重开源件、独立包与三档导出自检，render.py 各区出四张源级校验图。
- 修改复用模型后需同步复验所有使用该模型的区域。复验和交付说明见 docs/development/2026-12-27_submerged_city_lod.md。
