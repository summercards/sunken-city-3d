# 近海沉城 v006 · 建筑与立面

从 v002 的 17 款现代建筑重新导出，保留原模型局部原点、场景实例、原色板和三档距离。道路继续使用 v004。四区各五张既有概念的来源与待审授权见 v002/production_plan.json。只替换 17 款建筑的近中景 GLB，原预制、碰撞和远景保持不变，主场景和区域布局不回写。

在工程外候选副本放置原目录结构的 v002、v006 与 art_source/shared/palettes，运行 Blender 5.3 后台命令 `blender -b --factory-startup --python-exit-code 1 -P art_source/scenes/submerged_city/v006/build.py`。脚本写入该副本的 Godot 运行目录。保留原版源，不直接在工作树重建。组件库 components 是近景，buildings_lod.blend 保存中景和远景集合。按各 GLB 单表面导出，碰撞只从近景实体提取。建筑各档均不烘入海草、苔藓或盘状珊瑚。植被由 submerged_city_gardens.gd 绑定阳光房正式资产和指定实体支承。

component_plan.json 的 surface_estimate_m2 依次记录结构和玻璃，每行是原投影面积、损失投影面积和百分比。对完整原型按 0.15 m 网格从上方及四面采样首个可见面，按法线主轴归类，原始玻璃单独计，结构只取实体。对破损几何在倒角前做最近面检查，容差 8 mm。斜面、深凹背面、小于步距的窗格和窗框会产生偏差。数字用于筛查，不等同逐面展开的精确净面积。连接筛查只用于排除小型游离件，不等同结构受力模拟。重复实例沿用同一个组件的切口，方向由既有摆位决定。

验收记录见 docs/development/2026-12-30_coastal_native.md。
